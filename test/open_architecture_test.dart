import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart' as ledger;
import 'package:vikneshrajd/ledger_models.dart' as models;
import 'package:vikneshrajd/ledger_snapshot.dart' as snapshots;
import 'package:vikneshrajd/main.dart' as app;

void main() {
  const expense = models.Entry(
    title: 'Tea',
    category: 'Food',
    date: '2026-12-01',
    paise: 101,
    income: false,
  );
  const income = models.Entry(
    title: 'Salary',
    category: 'Salary',
    date: '2026-12-02',
    paise: 10001,
    income: true,
  );

  test('Existing ledger imports expose the same domain and snapshot types', () {
    const ledger.Entry legacy = expense;
    const snapshots.LedgerSnapshot snapshot = ledger.LedgerSnapshot(
      entries: [legacy, income],
      accounts: [models.legacyAccount],
    );
    final restored = ledger.validatedLedgerRestore(snapshot);
    expect(restored.entries.map((e) => e.paise), [101, 10001]);
    expect(ledger.Totals.of(restored.entries).net, 9900);
    expect(ledger.parsePaise('1.01'), models.parsePaise('1.01'));
  });

  test('Snapshot reader retains supported historical formats', () {
    final v3 = const snapshots.LedgerSnapshot(
      entries: [expense],
      accounts: [models.legacyAccount],
    ).toMap();
    final v2 = {...v3, 'version': 2}..remove('organiser');
    final v1 = {
      'format': 'LifeLedger',
      'version': 1,
      'entries': [expense.toMap()],
    };
    for (final payload in [v1, v2, v3]) {
      final restored = snapshots.LedgerSnapshot.decode(jsonEncode(payload));
      expect(restored.entries.single.paise, 101);
      expect(restored.entries.single.accountId, models.legacyAccount.id);
      expect(restored.organiser, isEmpty);
    }
    expect(
      () => snapshots.LedgerSnapshot.decode(
        jsonEncode({...v3, 'accounts': []}),
      ),
      throwsFormatException,
    );
  });

  test('Ledger search keeps ordering and case-insensitive matching', () {
    const rows = [expense, income, expense];
    expect(
      models.filterLedgerEntries(rows, filter: 'All', query: 'fOoD'),
      [expense, expense],
    );
    expect(
      models.filterLedgerEntries(rows, filter: 'Income', query: ''),
      [income],
    );
    expect(
      models.filterLedgerEntries(rows, filter: 'Expense', query: 'TEA'),
      [expense, expense],
    );
    expect(
      models.filterLedgerEntries(rows, filter: 'All', query: 'not found'),
      isEmpty,
    );
    expect(rows, [expense, income, expense]);
  });

  test('Receipt identity cannot be changed through ordinary entry editing', () {
    final stored = models.Entry.fromMap({
      ...expense.toMap(),
      'id': 7,
      'receipt_ref': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    });
    final proposed = models.Entry.fromMap({
      ...expense.toMap(),
      'id': 7,
      'paise': 201,
    });
    final values = models.ledgerEntryUpdate(proposed, stored);
    expect(values['paise'], 201);
    expect(values.containsKey('receipt_ref'), isFalse);
    final changedReceipt = models.Entry.fromMap({
      ...proposed.toMap(),
      'receipt_ref': 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
    });
    expect(
      () => models.ledgerEntryUpdate(changedReceipt, stored),
      throwsFormatException,
    );
  });

  test('App entry point retains its public widget constructors', () {
    expect(
      const app.SummaryPanel(totals: models.Totals(10001, 101)),
      isA<app.SummaryPanel>(),
    );
    expect(const app.EntryEditor(existing: expense).existing, expense);
    expect(const app.BackupPasswordDialog(creating: true).creating, isTrue);
    expect(const app.BrandMark().size, 40);
  });
}
