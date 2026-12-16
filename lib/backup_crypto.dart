import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

import 'security_policy.dart';

const backupIterations = 600000;
const encryptedBackupFormat = 'LifeLedgerEncrypted';
final _aad = utf8.encode(
  'LifeLedgerEncrypted/1/PBKDF2-SHA256/AES-256-GCM/600000',
);
Future<SecretKey> _key(String password, List<int> salt) => Pbkdf2.hmacSha256(
  iterations: backupIterations,
  bits: 256,
).deriveKeyFromPassword(password: password, nonce: salt);
Future<String> encryptBackup(String source, String password) =>
    compute(_encrypt, [source, password]);
Future<String> decryptBackup(String source, String password) =>
    compute(_decrypt, [source, password]);
Future<String> _encrypt(List<String> args) async {
  if (args[1].length < 12) {
    throw const FormatException('Use a passphrase of at least 12 characters');
  }
  if (utf8.encode(args[0]).length > 14 * 1024 * 1024) {
    throw const FormatException('Backup exceeds supported size');
  }
  final random = Random.secure();
  final salt = List.generate(16, (_) => random.nextInt(256));
  final algorithm = AesGcm.with256bits();
  final box = await algorithm.encrypt(
    utf8.encode(args[0]),
    secretKey: await _key(args[1], salt),
    aad: _aad,
  );
  return jsonEncode({
    'format': encryptedBackupFormat,
    'version': 1,
    'iterations': backupIterations,
    'salt': base64Encode(salt),
    'nonce': base64Encode(box.nonce),
    'ciphertext': base64Encode(box.cipherText),
    'tag': base64Encode(box.mac.bytes),
  });
}

bool isEncryptedBackup(String source) {
  checkEncryptedEnvelope(source);
  final m = jsonDecode(source);
  return m is Map && m['format'] == encryptedBackupFormat;
}

Future<String> _decrypt(List<String> args) async {
  try {
    checkEncryptedEnvelope(args[0]);
    final m = jsonDecode(args[0]);
    if (m is! Map ||
        m['format'] != encryptedBackupFormat ||
        m['version'] != 1 ||
        m['iterations'] != backupIterations) {
      throw const FormatException('Unsupported encrypted backup');
    }
    List<int> bytes(String key) {
      final int? exact = switch (key) {
        'salt' => 16,
        'nonce' => 12,
        'tag' => 16,
        _ => null,
      };
      final value = m[key];
      if (!validBackupField(
        value,
        exact ?? backupPlaintextLimit,
        exactBytes: exact,
      )) {
        throw const FormatException('Invalid encrypted backup field');
      }
      return base64Decode(value as String);
    }

    final salt = bytes('salt'),
        nonce = bytes('nonce'),
        tag = bytes('tag'),
        data = bytes('ciphertext');
    if (salt.length != 16 ||
        nonce.length != 12 ||
        tag.length != 16 ||
        data.length > 14 * 1024 * 1024) {
      throw const FormatException('Invalid encrypted backup');
    }
    final clear = await AesGcm.with256bits().decrypt(
      SecretBox(data, nonce: nonce, mac: Mac(tag)),
      secretKey: await _key(args[1], salt),
      aad: _aad,
    );
    return utf8.decode(clear);
  } catch (_) {
    throw const FormatException('Wrong passphrase or damaged encrypted backup');
  }
}
