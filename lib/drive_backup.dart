import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'security_policy.dart';

const driveScope = 'https://www.googleapis.com/auth/drive.appdata';
const maxDriveBackupBytes = 20 * 1024 * 1024;
const driveClientId = String.fromEnvironment('LIFELEDGER_GOOGLE_WEB_CLIENT_ID');
const _marker = 'lifeledger-encrypted-v1';

enum BackupKind { ledger, vault }

class DriveBackup {
  final String id;
  final BackupKind kind;
  final DateTime created;
  final int size;
  const DriveBackup(this.id, this.kind, this.created, this.size);
  static DriveBackup? parse(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final props = raw['appProperties'];
    if (props is! Map || props['format'] != _marker) {
      return null;
    }
    final id = raw['id'];
    final created = DateTime.tryParse('${raw['createdTime']}');
    final size = int.tryParse('${raw['size']}');
    final kind = switch (props['kind']) {
      'ledger' => BackupKind.ledger,
      'vault' => BackupKind.vault,
      _ => null,
    };
    if (id is! String ||
        !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id) ||
        created == null ||
        size == null ||
        size <= 0 ||
        size > maxDriveBackupBytes ||
        kind == null) {
      return null;
    }
    return DriveBackup(id, kind, created, size);
  }

  String get filename =>
      'LifeLedger-${kind.name}-${created.toUtc().toIso8601String().replaceAll(':', '-')}.json';
}

bool backupDue(DateTime? latest, DateTime now, int days) =>
    (days == 1 || days == 7) &&
    (latest == null || !now.isBefore(latest.add(Duration(days: days))));
DateTime? latestOf(List<DriveBackup> rows, BackupKind kind) {
  DateTime? result;
  for (final row in rows) {
    if (row.kind == kind && (result == null || row.created.isAfter(result))) {
      result = row.created;
    }
  }
  return result;
}

class DriveFailure implements Exception {
  final String message;
  final int? statusCode;
  const DriveFailure(this.message, {this.statusCode});
  @override
  String toString() => message;
}

// Validate the existing V1.2+ envelope structure before network transfer.
// Authenticity is checked by decryptBackup on restore, not by this parser.
void validateDriveEnvelope(String source) {
  if (source.length > maxDriveBackupBytes ||
      utf8.encode(source).length > maxDriveBackupBytes) {
    throw const FormatException('Archive exceeds 20 MiB.');
  }
  try {
    final value = jsonDecode(source);
    if (value is! Map ||
        value['format'] != 'LifeLedgerEncrypted' ||
        value['version'] != 1 ||
        value['iterations'] != 600000) {
      throw const FormatException('Invalid envelope');
    }
    if (!validBackupField(value['salt'], 16, exactBytes: 16) ||
        !validBackupField(value['nonce'], 12, exactBytes: 12) ||
        !validBackupField(value['tag'], 16, exactBytes: 16) ||
        !validBackupField(value['ciphertext'], backupPlaintextLimit)) {
      throw const FormatException('Invalid envelope field');
    }
    final salt = base64Decode(value['salt'] as String);
    final nonce = base64Decode(value['nonce'] as String);
    final tag = base64Decode(value['tag'] as String);
    final ciphertext = base64Decode(value['ciphertext'] as String);
    if (salt.length != 16 ||
        nonce.length != 12 ||
        tag.length != 16 ||
        ciphertext.isEmpty ||
        ciphertext.length > backupPlaintextLimit) {
      throw const FormatException('Invalid envelope');
    }
  } catch (_) {
    throw const FormatException(
      'Not a supported encrypted LifeLedger archive.',
    );
  }
}

// Validate a resumable file-creation URL before sending a bearer token.
bool validDriveUploadSession(Uri? location) {
  if (location == null ||
      location.scheme != 'https' ||
      ![
        'www.googleapis.com',
        'upload.googleapis.com',
      ].contains(location.host) ||
      location.userInfo.isNotEmpty ||
      location.port != 443 ||
      location.hasFragment ||
      location.path != '/upload/drive/v3/files') {
    return false;
  }
  try {
    final ids = location.queryParametersAll['upload_id'];
    return ids != null && ids.length == 1 && ids.single.isNotEmpty;
  } on FormatException {
    return false;
  }
}

// Only the app-specific Drive folder is accessible. No broad Drive scope.
class DriveBackupApi {
  final http.Client client;
  final String token;
  DriveBackupApi(this.client, this.token);
  static const _fields = 'id,createdTime,size,appProperties';
  static const _timeout = Duration(seconds: 90);
  Map<String, String> get _auth => {'Authorization': 'Bearer $token'};
  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.https('www.googleapis.com', path, query);
  Future<http.StreamedResponse> _send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    List<int>? body,
  }) async {
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll({..._auth, ...headers});
    if (body != null) {
      request.bodyBytes = body;
    }
    return client.send(request).timeout(_timeout);
  }

  Future<Uint8List> _bytes(http.StreamedResponse response, int limit) async {
    final declared = response.contentLength;
    if (declared != null && declared > limit) {
      throw const DriveFailure('Drive response exceeds the size limit.');
    }
    final out = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(_timeout)) {
      if (out.length + chunk.length > limit) {
        throw const DriveFailure('Drive response exceeds the size limit.');
      }
      out.add(chunk);
    }
    return out.takeBytes();
  }

  Future<void> _success(http.StreamedResponse r) async {
    if (r.statusCode >= 200 && r.statusCode < 300) {
      return;
    }
    String? reason;
    try {
      final payload = jsonDecode(utf8.decode(await _bytes(r, 64 * 1024)));
      if (payload is Map && payload['error'] is Map) {
        final error = payload['error'] as Map;
        final errors = error['errors'];
        if (errors is List && errors.isNotEmpty && errors.first is Map) {
          final value = (errors.first as Map)['reason'];
          if (value is String) {
            reason = value;
          }
        }
        final details = error['details'];
        if (details is List) {
          for (final detail in details) {
            if (detail is Map &&
                detail['reason'] is String &&
                detail['reason'] == 'SERVICE_DISABLED') {
              reason = 'SERVICE_DISABLED';
            }
          }
        }
      }
    } catch (_) {
      /* Do not display arbitrary server response bodies. */
    }
    final message = switch (r.statusCode) {
      401 =>
        'LL-DRIVE-401: Authorization expired or revoked. Retry Drive access.',
      403 => switch (reason) {
        'accessNotConfigured' || 'SERVICE_DISABLED' => 'LL-DRIVE-403-API: Enable Google Drive API in the same OAuth project.',
        'insufficientPermissions' || 'insufficientFilePermissions' => 'LL-DRIVE-403-SCOPE: Drive permission denied. Disconnect and reconnect with the appdata scope.',
        'storageQuotaExceeded' =>
          'LL-DRIVE-403-STORAGE: Google Drive storage is full.',
        'rateLimitExceeded' || 'userRateLimitExceeded' =>
          'LL-DRIVE-403-RATE: Drive rate limit reached. Try again later.',
        _ => 'LL-DRIVE-403: Access denied. Check Drive API, consent, account restrictions and quotas.',
      },
      429 => 'LL-DRIVE-429: Drive is rate limiting requests. Try again later.',
      _ =>
        'LL-DRIVE-${r.statusCode}: Drive request failed. Refresh history before retrying.',
    };
    throw DriveFailure(message, statusCode: r.statusCode);
  }

  Future<Map<String, dynamic>> _object(http.StreamedResponse r) async {
    await _success(r);
    final value = jsonDecode(utf8.decode(await _bytes(r, 2 * 1024 * 1024)));
    if (value is! Map<String, dynamic>) {
      throw const DriveFailure('Unexpected Drive response.');
    }
    return value;
  }

  Future<List<DriveBackup>> list() async {
    final rows = <DriveBackup>[];
    String? page;
    final seen = <String>{};
    do {
      final result = await _object(
        await _send(
          'GET',
          _uri('/drive/v3/files', {
            'spaces': 'appDataFolder',
            'pageSize': '100',
            'orderBy': 'createdTime desc',
            'q': 'trashed = false',
            'fields': 'nextPageToken,files($_fields)',
            'pageToken': ?page,
          }),
        ),
      );
      final files = result['files'] ?? const <Object>[];
      if (files is! List) {
        throw const DriveFailure('Invalid Drive history.');
      }
      for (final raw in files) {
        final item = DriveBackup.parse(raw);
        if (item != null) {
          rows.add(item);
        }
      }
      page = result['nextPageToken'] as String?;
      if (page != null && (!seen.add(page) || seen.length >= 100)) {
        throw const DriveFailure('Drive history is too large to load safely.');
      }
    } while (page != null);
    rows.sort((a, b) => b.created.compareTo(a.created));
    return rows;
  }

  Future<DriveBackup> upload(BackupKind kind, String envelope) async {
    validateDriveEnvelope(envelope);
    final data = utf8.encode(envelope);
    if (data.isEmpty || data.length > maxDriveBackupBytes) {
      throw const FormatException('Archive exceeds 20 MiB.');
    }
    final name =
        'LifeLedger-${kind.name}-${DateTime.now().toUtc().toIso8601String().replaceAll(":", "-")}.json';
    final metadata = utf8.encode(
      jsonEncode({
        'name': name,
        'parents': ['appDataFolder'],
        'mimeType': 'application/json',
        'appProperties': {'format': _marker, 'kind': kind.name},
      }),
    );
    final init = await _send(
      'POST',
      _uri('/upload/drive/v3/files', {
        'uploadType': 'resumable',
        'fields': _fields,
      }),
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
        'X-Upload-Content-Type': 'application/json',
        'X-Upload-Content-Length': '${data.length}',
      },
      body: metadata,
    );
    await _success(init);
    final location = Uri.tryParse(init.headers['location'] ?? '');
    await _bytes(init, 64 * 1024);
    if (location == null || !validDriveUploadSession(location)) {
      throw const DriveFailure('Invalid Drive upload session.');
    }
    final result = await _object(
      await _send(
        'PUT',
        location,
        headers: {
          'Content-Type': 'application/json',
          'Content-Range': 'bytes 0-${data.length - 1}/${data.length}',
        },
        body: data,
      ),
    );
    final backup = DriveBackup.parse(result);
    if (backup == null || backup.kind != kind || backup.size != data.length) {
      throw const DriveFailure(
        'Upload could not be verified. Refresh history before retrying.',
      );
    }
    return backup;
  }

  Future<String> download(DriveBackup row) async {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(row.id)) {
      throw const FormatException('Invalid Drive file ID.');
    }
    final r = await _send(
      'GET',
      _uri('/drive/v3/files/${row.id}', {'alt': 'media'}),
    );
    await _success(r);
    final bytes = await _bytes(r, maxDriveBackupBytes);
    if (bytes.length != row.size) {
      throw const DriveFailure(
        'Downloaded archive size does not match history.',
      );
    }
    final text = utf8.decode(bytes);
    validateDriveEnvelope(text);
    return text;
  }
}
