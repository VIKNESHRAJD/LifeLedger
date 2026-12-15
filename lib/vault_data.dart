import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'backup_crypto.dart';
import 'receipt_model.dart';

const vaultFileLimit = 4 * 1024 * 1024;
const vaultTotalLimit = 8 * 1024 * 1024;
const vaultCountLimit = 100;
const vaultCategories = [
  'Certificate',
  'Identity',
  'Receipt',
  'Academic',
  'Financial',
  'Other',
];

class VaultItem {
  final String id, name, category, expiry;
  final Uint8List bytes;
  final ReceiptDetails? receipt;
  const VaultItem({
    required this.id,
    required this.name,
    required this.category,
    required this.expiry,
    required this.bytes,
    this.receipt,
  });
  Map<String, Object> toMap() => {
    'id': id,
    'name': name,
    'category': category,
    'expiry': expiry,
    'bytes': base64Encode(bytes),
    if (receipt != null) 'receipt': receipt!.toMap(),
  };
  factory VaultItem.fromMap(Map raw) {
    final id = raw['id'],
        name = raw['name'],
        category = raw['category'],
        expiry = raw['expiry'],
        data = raw['bytes'];
    if (id is! String ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(id) ||
        name is! String ||
        name.trim().isEmpty ||
        name.length > 180 ||
        RegExp(r'[/\\\x00-\x1f\x7f]').hasMatch(name) ||
        category is! String ||
        !vaultCategories.contains(category) ||
        expiry is! String ||
        data is! String ||
        data.length > (vaultFileLimit * 4 / 3).ceil() + 4) {
      throw const FormatException('Invalid document');
    }
    if (expiry.isNotEmpty) {
      final date = DateTime.tryParse(expiry);
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(expiry) ||
          date == null ||
          date.toIso8601String().substring(0, 10) != expiry) {
        throw const FormatException('Invalid expiry date');
      }
    }
    final bytes = base64Decode(data);
    if (bytes.isEmpty || bytes.length > vaultFileLimit) {
      throw const FormatException('Document must be 1 byte to 4 MiB');
    }
    return VaultItem(
      id: id,
      name: name,
      category: category,
      expiry: expiry,
      bytes: bytes,
      receipt: raw['receipt'] == null
          ? null
          : ReceiptDetails.fromMap(
              raw['receipt'] is Map
                  ? raw['receipt'] as Map
                  : (throw const FormatException('Invalid receipt metadata')),
            ),
    );
  }
  String get mime {
    final suffix = name.split('.').last.toLowerCase();
    return switch (suffix) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'txt' => 'text/plain',
      'xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      _ => 'application/octet-stream',
    };
  }
}

List<VaultItem> decodeVault(String raw) {
  final m = jsonDecode(raw);
  if (m is! Map ||
      m['format'] != 'LifeLedgerVault' ||
      m['version'] != 1 ||
      m['documents'] is! List) {
    throw const FormatException('Not a LifeLedger vault archive');
  }
  final list = m['documents'] as List;
  if (list.length > vaultCountLimit) {
    throw const FormatException('Too many documents');
  }
  final result = list.map((e) {
    if (e is! Map) {
      throw const FormatException('Invalid document');
    }
    return VaultItem.fromMap(e);
  }).toList();
  if (result.map((e) => e.id).toSet().length != result.length ||
      result.fold<int>(0, (n, e) => n + e.bytes.length) > vaultTotalLimit) {
    throw const FormatException('Duplicate documents or vault exceeds 8 MiB');
  }
  return result;
}

String encodeVault(List<VaultItem> items) {
  final raw = jsonEncode({
    'format': 'LifeLedgerVault',
    'version': 1,
    'documents': items.map((e) => e.toMap()).toList(),
  });
  decodeVault(raw);
  return raw;
}

Future<String> sealVault(List<VaultItem> items, String passphrase) =>
    encryptBackup(encodeVault(items), passphrase);
Future<List<VaultItem>> unsealVault(String raw, String passphrase) async =>
    decodeVault(await decryptBackup(raw, passphrase));

// Only one authenticated ciphertext envelope is persisted, never individual clear files.
class VaultRepository {
  Future<Database> _open() async => openDatabase(
    p.join(await getDatabasesPath(), 'lifeledger_vault.db'),
    version: 1,
    onCreate: (db, version) => db.execute(
      'CREATE TABLE vault(id INTEGER PRIMARY KEY CHECK(id=1), envelope TEXT NOT NULL)',
    ),
  );
  Future<String?> read() async {
    final db = await _open();
    final rows = await db.query('vault', where: 'id = 1');
    return rows.isEmpty ? null : rows.single['envelope'] as String;
  }

  Future<void> write(String encrypted) async {
    if (!isEncryptedBackup(encrypted)) {
      throw const FormatException('Refusing unencrypted vault');
    }
    final db = await _open();
    await db.insert('vault', {
      'id': 1,
      'envelope': encrypted,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
