import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/backup_crypto.dart';
import 'package:vikneshrajd/continuum_model.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/sync_policy.dart';

const food = Entry(
  title: 'Lunch',
  category: 'Food',
  date: '2026-12-16',
  paise: 12500,
  income: false,
);
const train = Entry(
  title: 'Train',
  category: 'Transport',
  date: '2026-12-16',
  paise: 25000,
  income: false,
);
LedgerSnapshot ledger(List<Entry> rows, {List<String> custom = const []}) =>
    LedgerSnapshot(
      entries: rows,
      accounts: const [legacyAccount],
      custom: custom,
    );

void main() {
  test('delta retains duplicate multiplicity and edits', () async {
    final base = ledger([food, food]), target = ledger([food, train]);
    final d = await ContinuumDelta.create(base, target);
    expect(d.additions, 1);
    expect(d.removals, 1);
    final result = await ContinuumDelta.decode(d.encode()).apply(base);
    expect(await syncDigest(result), await syncDigest(target));
    expect(result.entries.length, 2);
  });
  test('unchanged reorder has no changes', () async {
    final d = await ContinuumDelta.create(
      ledger([food, train]),
      ledger([train, food]),
    );
    expect(d.additions + d.removals, 0);
    expect(d.parent, d.digest);
  });
  test('wrong baseline is rejected', () async {
    final d = await ContinuumDelta.create(ledger([food]), ledger([train]));
    await expectLater(d.apply(ledger([])), throwsFormatException);
  });
  test('tampered delta cannot construct target', () async {
    final d = await ContinuumDelta.create(ledger([food]), ledger([train]));
    final map = jsonDecode(d.encode()) as Map;
    (map['added'] as Map)['entries'] = [];
    await expectLater(
      ContinuumDelta.decode(jsonEncode(map)).apply(ledger([food])),
      throwsFormatException,
    );
  });
  test('unknown collections rejected', () async {
    final d = await ContinuumDelta.create(ledger([]), ledger([train]));
    final map = jsonDecode(d.encode()) as Map;
    (map['added'] as Map)['unknown'] = [];
    expect(() => ContinuumDelta.decode(jsonEncode(map)), throwsFormatException);
  });
  test('independent collection changes merge', () {
    final result = continuumMerge(
      ledger([]),
      ledger([food]),
      ledger([], custom: ['Books']),
    );
    expect(result.conflicts, isEmpty);
    expect(result.snapshot!.entries.length, 1);
    expect(result.snapshot!.custom, ['Books']);
  });
  test('divergent same-collection changes remain conflicts', () {
    final result = continuumMerge(ledger([]), ledger([food]), ledger([train]));
    expect(result.snapshot, isNull);
    expect(result.conflicts, ['entries']);
  });
  test('identical changes are never duplicated', () {
    final result = continuumMerge(ledger([]), ledger([food]), ledger([food]));
    expect(result.snapshot!.entries.length, 1);
  });
  test('encrypted delta authenticates and rejects wrong key', () async {
    final base = ledger([food]), target = ledger([train]);
    final delta = await ContinuumDelta.create(base, target);
    final encrypted = await encryptBackup(delta.encode(), 'continuum-test-key');
    expect(encrypted, isNot(contains('Lunch')));
    final decoded = ContinuumDelta.decode(
      await decryptBackup(encrypted, 'continuum-test-key'),
    );
    expect(
      await syncDigest(await decoded.apply(base)),
      await syncDigest(target),
    );
    await expectLater(
      decryptBackup(encrypted, 'wrong-test-key'),
      throwsFormatException,
    );
  });
}
