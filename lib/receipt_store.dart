import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'receipt_model.dart';

const receiptFileLimit = 4 * 1024 * 1024;
const receiptArchiveLimit = 8 * 1024 * 1024;

class StoredReceipt {
  final String id, hash, extension;
  final ReceiptDetails details;
  const StoredReceipt({
    required this.id,
    required this.hash,
    required this.extension,
    required this.details,
  });
  Map<String, Object?> toRow() => {
    'id': id,
    'hash': hash,
    'extension': extension,
    'details': jsonEncode(details.toMap()),
  };
  factory StoredReceipt.fromRow(Map<String, Object?> row) {
    final id = row['id'], hash = row['hash'], ext = row['extension'];
    if (id is! String ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(id) ||
        hash is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{43}=$').hasMatch(hash) ||
        !['jpg', 'png'].contains(ext)) {
      throw const FormatException('Invalid receipt record');
    }
    return StoredReceipt(
      id: id,
      hash: hash,
      extension: ext as String,
      details: ReceiptDetails.fromMap(
        jsonDecode(row['details'] as String) as Map,
      ),
    );
  }
}

String imageExtension(Uint8List bytes) {
  if (bytes.length < 4 || bytes.length > receiptFileLimit) {
    throw const FormatException('Choose an image up to 4 MiB');
  }
  if (bytes[0] == 255 && bytes[1] == 216) {
    return 'jpg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 137 &&
      bytes[1] == 80 &&
      bytes[2] == 78 &&
      bytes[3] == 71 &&
      bytes[4] == 13 &&
      bytes[5] == 10 &&
      bytes[6] == 26 &&
      bytes[7] == 10) {
    return 'png';
  }
  throw const FormatException('Choose a JPEG or PNG receipt');
}

class ReceiptArchiveItem {
  final StoredReceipt record;
  final Uint8List bytes;
  const ReceiptArchiveItem(this.record, this.bytes);
  Map<String, Object?> toMap() => {
    ...record.toRow(),
    'image': base64Encode(bytes),
  };
  static Future<ReceiptArchiveItem> fromMap(Map raw) async {
    final record = StoredReceipt.fromRow(Map<String, Object?>.from(raw));
    final encoded = raw['image'];
    if (encoded is! String ||
        encoded.length > (receiptFileLimit * 4 / 3).ceil() + 4) {
      throw const FormatException('Invalid receipt image');
    }
    final bytes = base64Decode(encoded);
    if (imageExtension(bytes) != record.extension ||
        await receiptHash(bytes) != record.hash) {
      throw const FormatException('Receipt image does not match its record');
    }
    return ReceiptArchiveItem(record, bytes);
  }
}

String encodeReceipts(List<ReceiptArchiveItem> items) {
  if (items.fold<int>(0, (n, i) => n + i.bytes.length) > receiptArchiveLimit) {
    throw const FormatException(
      'Archive exceeds 8 MiB. Export individual receipts instead.',
    );
  }
  return jsonEncode({
    'format': 'LifeLedgerReceipts',
    'version': 1,
    'receipts': items.map((e) => e.toMap()).toList(),
  });
}

Future<List<ReceiptArchiveItem>> decodeReceipts(String raw) async {
  final value = jsonDecode(raw);
  if (value is! Map ||
      value['format'] != 'LifeLedgerReceipts' ||
      value['version'] != 1 ||
      value['receipts'] is! List) {
    throw const FormatException('Not a receipt archive');
  }
  final items = <ReceiptArchiveItem>[];
  final ids = <String>{}, hashes = <String>{};
  var total = 0;
  for (final row in value['receipts'] as List) {
    if (row is! Map) {
      throw const FormatException('Invalid receipt record');
    }
    final item = await ReceiptArchiveItem.fromMap(row);
    total += item.bytes.length;
    if (total > receiptArchiveLimit ||
        !ids.add(item.record.id) ||
        !hashes.add(item.record.hash)) {
      throw const FormatException('Archive too large or duplicate receipts');
    }
    items.add(item);
  }
  return items;
}

/// A duplicate is safe only when the stored identity and image agree.
Future<bool> receiptAlreadyPresent(
  List<Map<String, Object?>> found,
  ReceiptArchiveItem item,
) async {
  if (found.isEmpty) return false;
  final record = item.record;
  if (found.length != 1 ||
      found.single['id'] != record.id ||
      found.single['hash'] != record.hash ||
      found.single['extension'] != record.extension) {
    throw const FormatException(
      'Receipt identity conflict. No receipt merge completed.',
    );
  }
  final image = found.single['image'];
  if (image is! Uint8List ||
      imageExtension(image) != record.extension ||
      await receiptHash(image) != record.hash) {
    throw const FormatException(
      'Existing receipt image is damaged. Keep the source archive.',
    );
  }
  return true;
}

class ReceiptRepository {
  Future<Database> open() async => openDatabase(
    p.join(await getDatabasesPath(), 'lifeledger_receipts.db'),
    version: 1,
    onCreate: (db, v) => db.execute(
      'CREATE TABLE receipts(id TEXT PRIMARY KEY, hash TEXT NOT NULL UNIQUE, extension TEXT NOT NULL, details TEXT NOT NULL, image BLOB NOT NULL)',
    ),
  );
  Future<List<StoredReceipt>> list() async {
    final db = await open();
    final rows = await db.query(
      'receipts',
      columns: ['id', 'hash', 'extension', 'details'],
    );
    return rows.map(StoredReceipt.fromRow).toList()
      ..sort((a, b) => b.details.date.compareTo(a.details.date));
  }

  Future<Uint8List> image(String id) async {
    final db = await open();
    final rows = await db.query(
      'receipts',
      columns: ['image'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) {
      throw const FormatException('Receipt not found');
    }
    return rows.single['image'] as Uint8List;
  }

  Future<void> add(ReceiptArchiveItem item) async {
    final validated = await ReceiptArchiveItem.fromMap(item.toMap());
    final db = await open();
    await db.insert('receipts', {
      ...validated.record.toRow(),
      'image': validated.bytes,
    });
  }

  Future<int> merge(List<ReceiptArchiveItem> items) async {
    final valid = <ReceiptArchiveItem>[];
    for (final item in items) {
      valid.add(await ReceiptArchiveItem.fromMap(item.toMap()));
    }
    final db = await open();
    return db.transaction((tx) async {
      var count = 0;
      for (final item in valid) {
        final row = item.record;
        final found = await tx.query(
          'receipts',
          columns: ['id', 'hash', 'extension', 'image'],
          where: 'id = ? OR hash = ?',
          whereArgs: [row.id, row.hash],
        );
        if (await receiptAlreadyPresent(found, item)) {
          continue;
        }
        await tx.insert('receipts', {...row.toRow(), 'image': item.bytes});
        count++;
      }
      return count;
    });
  }

  Future<void> remove(String id) async {
    final db = await open();
    await db.delete('receipts', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<ReceiptArchiveItem>> archive(List<StoredReceipt> rows) async {
    final list = <ReceiptArchiveItem>[];
    var n = 0;
    for (final row in rows) {
      final data = await image(row.id);
      n += data.length;
      if (n > receiptArchiveLimit) {
        throw const FormatException(
          'Archive exceeds 8 MiB. Export individual receipts instead.',
        );
      }
      if (imageExtension(data) != row.extension ||
          await receiptHash(data) != row.hash) {
        throw const FormatException('Receipt image does not match its record.');
      }
      list.add(ReceiptArchiveItem(row, data));
    }
    return list;
  }
}
