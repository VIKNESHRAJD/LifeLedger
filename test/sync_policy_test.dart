import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/sync_policy.dart';

const food = Entry(
  title: 'Lunch',
  category: 'Food',
  date: '2026-12-16',
  paise: 12500,
  income: false,
);
const other = Entry(
  title: 'Train',
  category: 'Transport',
  date: '2026-12-16',
  paise: 25000,
  income: false,
);
const linked = Entry(
  title: 'Receipt',
  category: 'Food',
  date: '2026-12-16',
  paise: 5000,
  income: false,
  receiptRef: '0123456789abcdef0123456789abcdef',
);
LedgerSnapshot ledger(List<Entry> rows) =>
    LedgerSnapshot(entries: rows, accounts: const [legacyAccount]);
void main() {
  test('fingerprint ignores order and export time', () async {
    expect(
      await syncDigest(ledger([food, other])),
      await syncDigest(ledger([other, food])),
    );
  });
  test('duplicate transaction multiplicity is retained', () async {
    expect(
      await syncDigest(ledger([food, food])),
      isNot(await syncDigest(ledger([food]))),
    );
  });
  test('initial import accepts empty target', () async {
    final r = await SyncRevision.create(ledger([food]), null);
    expect(
      await syncDecision(ledger([]), r, desktop: true),
      SyncDecision.initial,
    );
  });
  test('initial import rejects a different nonempty ledger', () async {
    final r = await SyncRevision.create(ledger([food]), null);
    expect(
      await syncDecision(ledger([other]), r, desktop: true),
      SyncDecision.conflict,
    );
  });
  test(
    'initial revision cannot replay into a previously paired empty ledger',
    () async {
      final r = await SyncRevision.create(ledger([food]), null);
      expect(
        await syncDecision(ledger([]), r, desktop: true, paired: true),
        SyncDecision.conflict,
      );
    },
  );
  test('identical revision does not replace rows', () async {
    final r = await SyncRevision.create(ledger([food]), null);
    expect(
      await syncDecision(ledger([food]), r, desktop: true),
      SyncDecision.identical,
    );
  });
  test('next revision applies only on matching baseline', () async {
    final a = await SyncRevision.create(ledger([food]), null);
    final b = await SyncRevision.create(ledger([food, other]), a.marker);
    expect(b.parent, a.digest);
    expect(
      await syncDecision(ledger([food]), b, desktop: true),
      SyncDecision.update,
    );
    expect(
      await syncDecision(ledger([other]), b, desktop: true),
      SyncDecision.conflict,
    );
  });
  test('both devices edit independently: conflict', () async {
    final a = await SyncRevision.create(ledger([food]), null);
    final b = await SyncRevision.create(ledger([food, other]), a.marker);
    expect(
      await syncDecision(ledger([food, food]), b, desktop: true),
      SyncDecision.conflict,
    );
  });
  test('re-export unchanged preserves original parent', () async {
    final a = await SyncRevision.create(ledger([food]), null);
    final b = await SyncRevision.create(ledger([food, other]), a.marker);
    final c = await SyncRevision.create(ledger([other, food]), b.marker);
    expect(c.marker, b.marker);
  });
  test('unknown receipt references blocked on Android', () async {
    final a = await SyncRevision.create(ledger([food]), null);
    final b = await SyncRevision.create(ledger([food, linked]), a.marker);
    expect(
      await syncDecision(ledger([food]), b, desktop: false),
      SyncDecision.missingReceipt,
    );
    expect(
      await syncDecision(ledger([food]), b, desktop: true),
      SyncDecision.update,
    );
  });
  test('valid revision round trip', () async {
    final a = await SyncRevision.create(ledger([food]), null);
    final b = await SyncRevision.decode(a.encode());
    expect(b.marker, a.marker);
  });
  test('altered payload cannot pass fingerprint verification', () async {
    final a = await SyncRevision.create(ledger([food]), null);
    final m = jsonDecode(a.encode()) as Map;
    m['ledger'] = ledger([other]).toMap();
    await expectLater(
      SyncRevision.decode(jsonEncode(m)),
      throwsFormatException,
    );
  });
  test('invalid local marker is rejected', () async {
    await expectLater(
      SyncRevision.create(ledger([food]), 'broken'),
      throwsFormatException,
    );
  });
}
