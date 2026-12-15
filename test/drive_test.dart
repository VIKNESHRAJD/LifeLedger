import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vikneshrajd/drive_backup.dart';

const marker = 'lifeledger-encrypted-v1';
// Synthetic structurally valid envelope for transport tests; not real ciphertext.
final testEnvelope = jsonEncode({
  'format': 'LifeLedgerEncrypted',
  'version': 1,
  'iterations': 600000,
  'salt': base64Encode(List.filled(16, 0)),
  'nonce': base64Encode(List.filled(12, 0)),
  'tag': base64Encode(List.filled(16, 0)),
  'ciphertext': base64Encode([1, 2, 3]),
});
Map<String, Object> metadata(
  String id, {
  String kind = 'ledger',
  int size = 100,
}) => {
  'id': id,
  'createdTime': '2026-12-15T10:00:00Z',
  'size': '$size',
  'appProperties': {'format': marker, 'kind': kind},
};
void main() {
  final now = DateTime.utc(2026, 12, 15, 10);
  test('Daily schedule includes the exact due boundary', () {
    expect(backupDue(now.subtract(const Duration(hours: 23)), now, 1), false);
    expect(backupDue(now.subtract(const Duration(days: 1)), now, 1), true);
  });
  test('Weekly and disabled schedule', () {
    expect(backupDue(null, now, 0), false);
    expect(backupDue(null, now, 7), true);
    expect(backupDue(now.subtract(const Duration(days: 6)), now, 7), false);
    expect(backupDue(now.subtract(const Duration(days: 7)), now, 7), true);
  });
  test('Latest ledger and vault archives are calculated separately', () {
    final rows = [
      DriveBackup('a', BackupKind.vault, now, 100),
      DriveBackup(
        'b',
        BackupKind.ledger,
        now.subtract(const Duration(days: 2)),
        100,
      ),
      DriveBackup(
        'c',
        BackupKind.ledger,
        now.subtract(const Duration(days: 1)),
        100,
      ),
    ];
    expect(latestOf(rows, BackupKind.vault), now);
    expect(
      latestOf(rows, BackupKind.ledger),
      now.subtract(const Duration(days: 1)),
    );
  });
  test('Unmarked, oversized and invalid ID archives are rejected', () {
    expect(DriveBackup.parse({'id': 'unrelated'}), isNull);
    expect(DriveBackup.parse(metadata('invalid/path')), isNull);
    expect(
      DriveBackup.parse(metadata('big', size: maxDriveBackupBytes + 1)),
      isNull,
    );
    expect(
      DriveBackup.parse(metadata('ok', kind: 'vault'))?.kind,
      BackupKind.vault,
    );
  });
  test('History uses appDataFolder and handles pagination', () async {
    var count = 0;
    final client = MockClient((request) async {
      count++;
      expect(request.url.queryParameters['spaces'], 'appDataFolder');
      expect(request.headers['authorization'], 'Bearer sample-token');
      return http.Response(
        jsonEncode(
          count == 1
              ? {
                  'nextPageToken': 'next',
                  'files': [metadata('a')],
                }
              : {
                  'files': [
                    metadata('b', kind: 'vault'),
                    {'id': 'unrelated'},
                  ],
                },
        ),
        200,
      );
    });
    addTearDown(client.close);
    final rows = await DriveBackupApi(client, 'sample-token').list();
    expect(count, 2);
    expect(rows.map((e) => e.id).toSet(), {'a', 'b'});
  });
  test('Plaintext cannot be uploaded', () async {
    final client = MockClient(
      (_) async => throw StateError('Network should not be called'),
    );
    addTearDown(client.close);
    await expectLater(
      DriveBackupApi(
        client,
        'sample-token',
      ).upload(BackupKind.ledger, '{"format":"LifeLedger"}'),
      throwsFormatException,
    );
  });
  test('Resumable upload sends only to approved Google host', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response(
        '',
        200,
        headers: {'location': 'https://example.org/steal'},
      );
    });
    addTearDown(client.close);
    await expectLater(
      DriveBackupApi(
        client,
        'sample-token',
      ).upload(BackupKind.vault, testEnvelope),
      throwsA(isA<DriveFailure>()),
    );
    expect(calls, 1);
  });
  test('Resumable upload sets metadata and verifies returned size', () async {
    final envelope = testEnvelope;
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      if (calls == 1) {
        expect(request.method, 'POST');
        expect(request.url.queryParameters['uploadType'], 'resumable');
        final data = jsonDecode(request.body) as Map;
        expect(data['parents'], ['appDataFolder']);
        expect((data['appProperties'] as Map)['kind'], 'ledger');
        return http.Response(
          '',
          200,
          headers: {
            'location': 'https://www.googleapis.com/upload/drive/v3/files?upload_id=sample',
          },
        );
      }
      expect(request.method, 'PUT');
      expect(request.body, envelope);
      return http.Response(
        jsonEncode(metadata('new', size: envelope.length)),
        200,
      );
    });
    addTearDown(client.close);
    final item = await DriveBackupApi(
      client,
      'sample-token',
    ).upload(BackupKind.ledger, envelope);
    expect(calls, 2);
    expect(item.id, 'new');
  });
  test('Download rejects unexpected size and HTTP errors', () async {
    final row = DriveBackup('a', BackupKind.ledger, now, 100);
    final wrong = MockClient((_) async => http.Response('short', 200));
    addTearDown(wrong.close);
    await expectLater(
      DriveBackupApi(wrong, 'sample-token').download(row),
      throwsA(isA<DriveFailure>()),
    );
    final denied = MockClient((_) async => http.Response('', 401));
    addTearDown(denied.close);
    await expectLater(
      DriveBackupApi(denied, 'sample-token').download(row),
      throwsA(isA<DriveFailure>()),
    );
  });
  test('Download preserves encrypted archive exactly', () async {
    final envelope = testEnvelope;
    final client = MockClient((request) async {
      expect(request.url.queryParameters['alt'], 'media');
      return http.Response(envelope, 200);
    });
    addTearDown(client.close);
    expect(
      await DriveBackupApi(
        client,
        'sample-token',
      ).download(DriveBackup('a', BackupKind.ledger, now, envelope.length)),
      envelope,
    );
  });
}
