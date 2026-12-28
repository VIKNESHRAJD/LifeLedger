import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/aegis_model.dart';
import 'package:vikneshrajd/aegis_store.dart';
import 'package:vikneshrajd/moments_store.dart';
import 'package:vikneshrajd/scholar_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final date = DateTime.utc(2026, 12, 19);
  test('Recovery archive preserves module identity and validates payload', () {
    final journal = AegisArchive(
      AegisKind.journal,
      const MomentsData().encode(),
      date,
    );
    final recovered = AegisArchive.decode(journal.encode());
    expect(recovered.kind, AegisKind.journal);
    expect(recovered.validate(), 0);
    final notebook = AegisArchive(
      AegisKind.notebook,
      const ScholarData().encode(),
      date,
    );
    expect(AegisArchive.decode(notebook.encode()).kind, AegisKind.notebook);
    expect(
      () => AegisArchive(AegisKind.notebook, journal.payload, date).encode(),
      throwsA(anything),
    );
  });
  test('Wrong version and invalid module fail before restoration', () {
    final raw = jsonEncode({
      'format': 'LifeLedgerAegis',
      'version': 99,
      'kind': 'journal',
      'created': date.toIso8601String(),
      'payload': const MomentsData().encode(),
    });
    expect(() => AegisArchive.decode(raw), throwsFormatException);
    expect(() => AegisArchive.decode('{}'), throwsFormatException);
  });
  test('Recovery key generated with 24 random bytes', () {
    final a = aegisRecoveryKey(), b = aegisRecoveryKey();
    expect(a.length, 32);
    expect(a, isNot(b));
    expect(base64Url.decode(a).length, 24);
  });
  test(
    'Privacy flags persist independently and reject corrupt policy',
    () async {
      final dir = await Directory.systemTemp.createTemp('aegis-policy');
      try {
        final repo = AegisPolicyStore(File('${dir.path}/policy.json'));
        expect((await repo.read()).journal, false);
        await repo.save(const AegisPolicy().change('moments', true));
        final p = await repo.read();
        expect(p.requires('moments'), true);
        expect(p.requires('scholar'), false);
        expect(p.requires('selene'), false);
        expect(() => AegisPolicy.decode('{}'), throwsFormatException);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  test('Portable ciphertext verifies and wrong key is rejected', () async {
    final archive = AegisArchive(
      AegisKind.journal,
      const MomentsData().encode(),
      date,
    );
    final raw = await AegisRecovery.seal(archive, 'aegis-recovery-test-key');
    expect(raw, isNot(contains('LifeLedgerAegis')));
    expect(
      (await AegisRecovery.open(raw, 'aegis-recovery-test-key')).payload,
      archive.payload,
    );
    await expectLater(
      AegisRecovery.open(raw, 'wrong-recovery-test-key'),
      throwsFormatException,
    );
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final tag = base64Decode(m['tag'] as String);
    tag[0] ^= 1;
    m['tag'] = base64Encode(tag);
    await expectLater(
      AegisRecovery.open(jsonEncode(m), 'aegis-recovery-test-key'),
      throwsFormatException,
    );
  });
}
