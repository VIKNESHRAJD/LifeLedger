import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'backup_crypto.dart';
import 'private_account_model.dart';

/// The filename, AES-GCM envelope and plaintext list are compatible with 2.32.
class PrivateAccountStore {
  final File file;
  const PrivateAccountStore(this.file);

  static Future<PrivateAccountStore> open() async {
    final dir = await getApplicationSupportDirectory();
    return PrivateAccountStore(File('${dir.path}/private-accounts-v1.enc'));
  }

  Future<String?> read() async {
    if (!await file.exists()) return null;
    if (await file.length() > PrivateAccount.maxArchiveBytes) {
      throw const FormatException('Private account file exceeds size limit');
    }
    final raw = await file.readAsString();
    return raw;
  }

  static void validateEnvelope(String raw) {
    if (raw.length > PrivateAccount.maxArchiveBytes ||
        !isEncryptedBackup(raw)) {
      throw const FormatException('Not an encrypted private account backup');
    }
  }

  Future<List<PrivateAccount>> decrypt(String raw, String passphrase) async {
    validateEnvelope(raw);
    return PrivateAccount.decode(await decryptBackup(raw, passphrase));
  }

  Future<String> seal(List<PrivateAccount> rows, String passphrase) =>
      encryptBackup(PrivateAccount.encode(rows), passphrase);

  /// Compare against the previous bytes before replacing. Never truncate the
  /// existing archive on a failed write or interrupted operation.
  Future<void> replace(
    String raw, {
    required String? expected,
    required bool Function() active,
  }) async {
    validateEnvelope(raw);
    if (await read() != expected) {
      throw const FormatException('Account records changed. Reopen Accounts.');
    }
    if (!active()) return;
    await file.parent.create(recursive: true);
    final tempDir = await file.parent.createTemp('.accounts-');
    final temp = File('${tempDir.path}/archive.enc');
    try {
      await temp.writeAsString(raw, flush: true);
      if (await read() != expected) {
        throw const FormatException(
          'Account records changed. Reopen Accounts.',
        );
      }
      if (!active()) return;
      await temp.rename(file.path);
    } finally {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    }
  }
}
