import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/ledger_export.dart';
import 'package:vikneshrajd/backup_crypto.dart';
import 'package:excel/excel.dart';

void main() {
  const bank = MoneyAccount('bank', 'Bank', 'Bank', 1000000);
  const cash = MoneyAccount('cash', 'Cash', 'Cash', 0);
  const salary = Entry(
    title: 'Salary',
    category: 'Salary',
    date: '2026-12-01',
    paise: 500000,
    income: true,
    accountId: 'bank',
  );
  const food = Entry(
    title: 'Food',
    category: 'Food',
    date: '2026-12-02',
    paise: 30000,
    income: false,
    accountId: 'cash',
  );
  const transfer = MoneyTransfer('t', 'bank', 'cash', '2026-12-01', 100000);
  const snapshot = LedgerSnapshot(
    entries: [salary, food],
    accounts: [legacyAccount, bank, cash],
    transfers: [transfer],
    budgets: [SpendingBudget('2026-12', 'Food', 200000)],
    goals: [SavingsGoal('g', 'Trip', 500000, 100000)],
    rules: [
      RecurringRule('r', 'Rent', 'Bills', 'bank', '2026-12-31', 100000, false),
    ],
    custom: ['Travel'],
  );
  test('Internal transfers do not alter cash flow or combined balance', () {
    expect(Totals.of(snapshot.entries).net, 470000);
    expect(accountBalance(bank, snapshot.entries, snapshot.transfers), 1400000);
    expect(accountBalance(cash, snapshot.entries, snapshot.transfers), 70000);
    expect(
      snapshot.accounts.fold<int>(
        0,
        (n, a) => n + accountBalance(a, snapshot.entries, snapshot.transfers),
      ),
      1470000,
    );
  });
  test('Same-account transfers rejected', () {
    expect(
      () => MoneyTransfer.fromMap({...transfer.toMap(), 'destination': 'bank'}),
      throwsFormatException,
    );
  });
  test('Version 1 backups migrate into the unassigned account', () {
    final v1 = jsonEncode({
      'format': 'LifeLedger',
      'version': 1,
      'entries': [
        {
          'title': 'Old',
          'category': 'Food',
          'date': '2026-12-01',
          'paise': 123,
          'income': 0,
        },
      ],
    });
    final restored = LedgerSnapshot.decode(v1);
    expect(restored.entries.single.accountId, defaultAccount);
    expect(restored.accounts.single.id, defaultAccount);
    expect(restored.entries.single.paise, 123);
  });
  test('Version 2 full snapshot round-trips', () {
    final restored = LedgerSnapshot.decode(jsonEncode(snapshot.toMap()));
    expect(restored.entries.length, 2);
    expect(restored.transfers.single.paise, 100000);
    expect(restored.budgets.single.limit, 200000);
    expect(restored.goals.single.saved, 100000);
    expect(restored.rules.single.account, 'bank');
    expect(restored.custom, ['Travel']);
  });
  test('Reject orphaned references before restore', () {
    final m = snapshot.toMap();
    m['accounts'] = [legacyAccount.toMap(), bank.toMap()];
    expect(() => LedgerSnapshot.decode(jsonEncode(m)), throwsFormatException);
  });
  test('Recurring dates clamp to last day of month', () {
    expect(nextMonthlyDate('2026-01-31'), '2026-02-28');
    expect(nextMonthlyDate('2028-01-31'), '2028-02-29');
    expect(nextMonthlyDate('2026-12-31'), '2027-01-31');
  });
  test('Extended workbook contains numeric balances and transfer sheet', () {
    final book = Excel.decodeBytes(
      buildWorkbook(snapshot.entries, snapshot: snapshot),
    );
    expect(
      book.tables.keys,
      containsAll([
        'Dashboard',
        'Transactions',
        'Monthly totals',
        'Categories',
        'Accounts',
        'Transfers',
        'Budgets',
        'Goals',
        'Recurring',
      ]),
    );
    expect(
      book['Accounts'].cell(CellIndex.indexByString('D3')).value,
      anyOf(const IntCellValue(14000), const DoubleCellValue(14000.0)),
    );
    expect(
      book['Transfers'].cell(CellIndex.indexByString('D2')).value,
      anyOf(const IntCellValue(1000), const DoubleCellValue(1000.0)),
    );
  });
  test('Encrypted backup round-trips; rejects incorrect password', () async {
    const password = 'a unique test phrase';
    final source = jsonEncode(snapshot.toMap());
    final encrypted = await encryptBackup(source, password);
    expect(isEncryptedBackup(encrypted), true);
    expect(encrypted.contains('Salary'), false);
    expect(await decryptBackup(encrypted, password), source);
    await expectLater(
      decryptBackup(encrypted, 'wrong password'),
      throwsFormatException,
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
