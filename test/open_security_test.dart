import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vikneshrajd/app_security.dart';
import 'package:vikneshrajd/drive_backup.dart';

void main() {
  final start = DateTime.utc(2026, 1, 1);
  test('Background events keep the first timestamp', () {
    final guard = AppLockGuard();
    guard.background(start);
    guard.background(start.add(const Duration(seconds: 55)));
    expect(guard.resume(start.add(const Duration(seconds: 60))), isTrue);
    expect(guard.resume(start.add(const Duration(seconds: 61))), isFalse);
  });
  test('Short background interval permits the existing authentication', () {
    final guard = AppLockGuard();
    final generation = guard.generation;
    guard.background(start);
    expect(guard.resume(start.add(const Duration(seconds: 59))), isFalse);
    expect(guard.accepts(generation, start), isTrue);
  });
  test('A backwards clock change requires relocking', () {
    final guard = AppLockGuard();
    guard.background(start);
    expect(guard.resume(start.subtract(const Duration(seconds: 1))), isTrue);
  });
  test('A pending authentication cannot complete after a new lock', () {
    final guard = AppLockGuard();
    final old = guard.generation;
    guard.background(start);
    expect(guard.accepts(old, start.add(const Duration(minutes: 1))), isFalse);
    expect(guard.resume(start.add(const Duration(minutes: 1))), isTrue);
    guard.invalidate();
    expect(guard.accepts(old, start), isFalse);
    expect(guard.accepts(guard.generation, start), isTrue);
  });
  test('Only the expected HTTPS Google upload session is allowed', () {
    for (final host in ['www.googleapis.com', 'upload.googleapis.com']) {
      expect(
        validDriveUploadSession(
          Uri.parse(
            'https://$host/upload/drive/v3/files?uploadType=resumable&upload_id=sample',
          ),
        ),
        isTrue,
      );
    }
    for (final invalid in [
      'http://www.googleapis.com/upload/drive/v3/files?upload_id=sample',
      'https://example.org/upload/drive/v3/files?upload_id=sample',
      'https://www.googleapis.com/other?upload_id=sample',
      'https://www.googleapis.com/upload/drive/v3/files',
      'https://www.googleapis.com/upload/drive/v3/files?upload_id=',
      'https://www.googleapis.com/upload/drive/v3/files?upload_id=a&upload_id=b',
      'https://www.googleapis.com/upload/drive/v3/files?upload_id=a#fragment',
      'https://www.googleapis.com:444/upload/drive/v3/files?upload_id=a',
      'https://account@www.googleapis.com/upload/drive/v3/files?upload_id=a',
    ]) {
      expect(validDriveUploadSession(Uri.parse(invalid)), isFalse);
    }
    expect(validDriveUploadSession(null), isFalse);
  });
  test('Malformed backup envelope does not reach the transport', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response('', 500);
    });
    addTearDown(client.close);
    final envelope = jsonEncode({
      'format': 'LifeLedgerEncrypted',
      'version': 1,
      'iterations': 600000,
      'salt': base64Encode(List<int>.filled(256, 0)),
      'nonce': base64Encode(List<int>.filled(12, 0)),
      'tag': base64Encode(List<int>.filled(16, 0)),
      'ciphertext': base64Encode([1, 2, 3]),
    });
    await expectLater(
      DriveBackupApi(
        client,
        'sample-token',
      ).upload(BackupKind.ledger, envelope),
      throwsFormatException,
    );
    expect(calls, 0);
  });
  test('Wrong Google path never receives the encrypted upload', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      expect(request.method, 'POST');
      return http.Response(
        '',
        200,
        headers: {
          'location': 'https://www.googleapis.com/other?upload_id=sample',
        },
      );
    });
    addTearDown(client.close);
    final envelope = jsonEncode({
      'format': 'LifeLedgerEncrypted',
      'version': 1,
      'iterations': 600000,
      'salt': base64Encode(List<int>.filled(16, 0)),
      'nonce': base64Encode(List<int>.filled(12, 0)),
      'tag': base64Encode(List<int>.filled(16, 0)),
      'ciphertext': base64Encode([1, 2, 3]),
    });
    await expectLater(
      DriveBackupApi(
        client,
        'sample-token',
      ).upload(BackupKind.ledger, envelope),
      throwsA(isA<DriveFailure>()),
    );
    expect(calls, 1);
  });
}
