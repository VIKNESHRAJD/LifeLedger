import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'aegis_model.dart';
import 'backup_crypto.dart';
import 'moments_store.dart';
import 'scholar_store.dart';

class AegisPolicyStore {
  final File file;
  AegisPolicyStore(this.file);
  static Future<AegisPolicyStore> open() async {
    final dir = await getApplicationSupportDirectory();
    return AegisPolicyStore(File('${dir.path}/aegis-policy-v1.json'));
  }

  Future<AegisPolicy> read() async {
    if (!await file.exists()) {
      return const AegisPolicy();
    }
    if (await file.length() > 4096) {
      throw const FormatException('Invalid privacy policy');
    }
    return AegisPolicy.decode(await file.readAsString());
  }

  Future<void> save(AegisPolicy policy) async {
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(policy.encode(), flush: true);
    await temp.rename(file.path);
  }
}

class AegisRecovery {
  static Future<AegisArchive> snapshot(AegisKind kind) async {
    final payload = switch (kind) {
      AegisKind.journal => (await (await MomentsStore.open()).read()).encode(),
      AegisKind.notebook => (await (await ScholarStore.open()).read()).encode(),
    };
    final archive = AegisArchive(kind, payload, DateTime.now());
    archive.validate();
    return archive;
  }

  static Future<AegisArchive> open(String envelope, String password) async {
    if (utf8.encode(envelope).length > aegisEnvelopeLimit) {
      throw const FormatException('Archive too large');
    }
    return AegisArchive.decode(await decryptBackup(envelope, password));
  }

  static Future<String> seal(AegisArchive archive, String password) async {
    final raw = archive.encode();
    final envelope = await encryptBackup(raw, password);
    final opened = await open(envelope, password);
    if (opened.kind != archive.kind || opened.payload != archive.payload) {
      throw const FormatException('Archive verification failed');
    }
    return envelope;
  }

  // All schema checks happen before the existing atomic store save.
  // The existing Aether store encrypts journal and protected notes for this device.
  static Future<void> restore(AegisArchive archive) async {
    if (!Platform.isAndroid) {
      throw const FormatException(
        'Recovery restore requires Android protection',
      );
    }
    archive.validate();
    switch (archive.kind) {
      case AegisKind.journal:
        final repo = await MomentsStore.open();
        await repo.save(MomentsData.decode(archive.payload));
        break;
      case AegisKind.notebook:
        final repo = await ScholarStore.open();
        await repo.save(ScholarData.decode(archive.payload));
        break;
    }
  }
}
