import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'academia_model.dart';
import 'backup_crypto.dart';

class AcademiaRepository {
  final File file;
  AcademiaRepository(this.file);
  static Future<AcademiaRepository> open() async {
    final dir = await getApplicationSupportDirectory();
    return AcademiaRepository(File('${dir.path}/academia-v1.encrypted'));
  }

  Future<String?> read() async {
    if (!await file.exists()) {
      return null;
    }
    if (await file.length() > 14 * 1024 * 1024) {
      throw const FormatException('Academic archive too large');
    }
    return file.readAsString();
  }

  Future<AcademiaData> unlock(String envelope, String passphrase) async =>
      AcademiaData.decode(await decryptBackup(envelope, passphrase));
  Future<String> seal(AcademiaData data, String passphrase) async {
    final raw = data.encode();
    AcademiaData.decode(raw);
    return encryptBackup(raw, passphrase);
  }

  Future<void> write(String envelope) async {
    if (!isEncryptedBackup(envelope) || envelope.length > 14 * 1024 * 1024) {
      throw const FormatException('Invalid encrypted archive');
    }
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(envelope, flush: true);
    await temp.rename(file.path);
  }
}
