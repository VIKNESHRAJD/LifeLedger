import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vikneshrajd/drive_backup.dart';
import 'package:vikneshrajd/drive_diagnostics.dart';

void main() {
  test('Build client ID validation rejects empty and placeholder values', () {
    expect(validDriveClientId(''), isFalse);
    expect(
      validDriveClientId('YOUR_WEB_CLIENT_ID.apps.googleusercontent.com'),
      isFalse,
    );
    expect(
      validDriveClientId('1234567890-abc123.apps.googleusercontent.com'),
      isTrue,
    );
  });
  test(
    'Cancellation may be configuration related, no raw exception details',
    () {
      final message = driveErrorMessage(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
          description: 'PRIVATE_TOKEN',
        ),
        'Account selection',
      );
      expect(message, contains('SHA-1'));
      expect(message, contains('Account selection'));
      expect(message, isNot(contains('PRIVATE_TOKEN')));
    },
  );
  test('Configuration error is actionable', () {
    expect(
      driveErrorMessage(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.clientConfigurationError,
        ),
        'Google initialization',
      ),
      contains('same Cloud project'),
    );
  });
  test('Network timeout has safe diagnostic', () {
    expect(
      driveErrorMessage(
        TimeoutException('private URL'),
        'Drive API connection',
      ),
      contains('timed out'),
    );
    expect(
      driveErrorMessage(
        TimeoutException('private URL'),
        'Drive API connection',
      ),
      isNot(contains('private URL')),
    );
  });
  test('401 exposes status for cache invalidation', () async {
    final client = MockClient((_) async => http.Response('', 401));
    addTearDown(client.close);
    await expectLater(
      DriveBackupApi(client, 'sample-token').list(),
      throwsA(isA<DriveFailure>().having((e) => e.statusCode, 'status', 401)),
    );
  });
  test('Disabled API response has actionable diagnostic', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'error': {
            'details': [
              {'reason': 'SERVICE_DISABLED'},
            ],
            'message': 'PRIVATE_PROJECT',
          },
        }),
        403,
      ),
    );
    addTearDown(client.close);
    await expectLater(
      DriveBackupApi(client, 'sample-token').list(),
      throwsA(
        isA<DriveFailure>().having(
          (e) => e.message,
          'message',
          allOf(
            contains('LL-DRIVE-403-API'),
            isNot(contains('PRIVATE_PROJECT')),
          ),
        ),
      ),
    );
  });
  test('Missing scope distinguished from storage quota', () async {
    for (final pair in [
      ('insufficientPermissions', 'LL-DRIVE-403-SCOPE'),
      ('storageQuotaExceeded', 'LL-DRIVE-403-STORAGE'),
    ]) {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': {
              'errors': [
                {'reason': pair.$1},
              ],
            },
          }),
          403,
        ),
      );
      addTearDown(client.close);
      await expectLater(
        DriveBackupApi(client, 'sample-token').list(),
        throwsA(
          isA<DriveFailure>().having(
            (e) => e.message,
            'message',
            contains(pair.$2),
          ),
        ),
      );
    }
  });
  test('New Drive folder may return an empty files collection', () async {
    for (final response in ['{}', '{"files":[]}']) {
      final client = MockClient((_) async => http.Response(response, 200));
      addTearDown(client.close);
      expect(await DriveBackupApi(client, 'sample-token').list(), isEmpty);
    }
  });
}
