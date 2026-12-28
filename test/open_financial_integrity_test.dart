import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart';

const receipt = '0123456789abcdef0123456789abcdef';
const cash = MoneyAccount('cash', 'Cash', 'Cash', -1);
const bank = MoneyAccount('bank', 'Bank', 'Bank', 10001);
const expense = Entry(
  id: 1,
  title: 'Tea',
  category: 'Food',
  date: '2026-12-01',
  accountId: 'cash',
  paise: 101,
  income: false,
);
const linked = Entry(
  id: 1,
  title: 'Tea',
  category: 'Food',
  date: '2026-12-01',
  accountId: 'cash',
  paise: 101,
  income: false,
  receiptRef: receipt,
);

Entry change(Entry entry, Map<String, Object?> fields) =>
    Entry.fromMap({...entry.toMap(), ...fields});

LedgerSnapshot candidate(List<Entry> rows) =>
    LedgerSnapshot(accounts: const [legacyAccount, cash, bank], entries: rows);

void main() {
  group('Exact paise and conservation', () {
    test('Money input rejects rounding, sign, exponent and excess digits', () {
      expect(parsePaise('0.01'), 1);
      expect(parsePaise('999999999.99'), 99999999999);
      expect(parsePaise(' 1.10 '), 110);
      for (final value in ['0', '0.001', '-1', '1e3', '1000000000', '1,000']) {
        expect(parsePaise(value), isNull, reason: value);
      }
      expect(parseNonnegative('0.00'), 0);
    });

    test('A thousand one-paise entries sum without fractional drift', () {
      final rows = List.generate(1000, (_) => change(expense, {'paise': 1}));
      expect(Totals.of(rows).expense, 1000);
      expect(categoryTotals(rows), {'Food': 1000});
      expect(forMonth(rows, DateTime(2026, 12)).length, 1000);
      expect(forMonth(rows, DateTime(2027, 1)), isEmpty);
    });

    test('Transfer conserves combined balance even with negative opening', () {
      const transfer = MoneyTransfer('t', 'bank', 'cash', '2026-12-01', 110);
      final rows = [
        expense,
        change(expense, {'income': 1, 'paise': 200}),
      ];
      final total =
          accountBalance(cash, rows, [transfer]) +
          accountBalance(bank, rows, [transfer]);
      expect(total, cash.opening + bank.opening + Totals.of(rows).net);
      expect(accountBalance(cash, rows, [transfer]), 208);
      expect(accountBalance(bank, rows, [transfer]), 9891);
    });
  });

  group('Receipt identity and stale edits', () {
    test('Ordinary edits retain the existing receipt column', () {
      final values = ledgerEntryUpdate(expense, linked);
      expect(values.containsKey('receipt_ref'), isFalse);
      expect(values['paise'], 101);
    });

    test(
      'Income, wrong ID and unapproved receipt replacement are rejected',
      () {
        expect(
          () => ledgerEntryUpdate(change(expense, {'income': 1}), linked),
          throwsFormatException,
        );
        expect(
          () => ledgerEntryUpdate(change(expense, {'id': 2}), linked),
          throwsFormatException,
        );
        expect(() => ledgerEntryUpdate(linked, expense), throwsFormatException);
        expect(
          () => validateReceiptExpense(change(linked, {'income': 1})),
          throwsFormatException,
        );
      },
    );
  });

  group('Recurring confirmation', () {
    const rule = RecurringRule(
      'r',
      'Rent',
      'Bills',
      'bank',
      '2026-12-01',
      10000,
      false,
    );
    final now = DateTime(2026, 12, 1);

    test('Only an unchanged, due occurrence is accepted', () {
      expect(confirmedDueRule(rule, rule, now), same(rule));
      expect(
        () => confirmedDueRule(rule, rule, DateTime(2026, 11, 30)),
        throwsFormatException,
      );
    });

    test(
      'A changed amount, account, name, category, date or direction fails',
      () {
        for (final fields in <Map<String, Object?>>[
          {'paise': 20000},
          {'account_id': 'cash'},
          {'title': 'New rent'},
          {'category': 'Other'},
          {'next_date': '2027-01-01'},
          {'income': 1},
        ]) {
          final stored = RecurringRule.fromMap({...rule.toMap(), ...fields});
          expect(
            () => confirmedDueRule(rule, stored, now),
            throwsFormatException,
            reason: '$fields',
          );
        }
      },
    );

    test('Calendar rollover respects leap years and year boundaries', () {
      expect(nextMonthlyDate('2028-01-31'), '2028-02-29');
      expect(nextMonthlyDate('2027-01-31'), '2027-02-28');
      expect(nextMonthlyDate('2026-12-31'), '2027-01-31');
    });
  });

  group('Restore preflight', () {
    test('Copies data and preserves legitimate identical purchases', () {
      final rows = [expense, expense];
      final clean = validatedLedgerRestore(candidate(rows));
      rows.clear();
      expect(clean.entries.length, 2);
      expect(clean.entries.every((e) => e.id == null), isTrue);
      expect(Totals.of(clean.entries).expense, 202);
    });

    test('Rejects duplicates in receipt links and missing accounts', () {
      expect(
        () => validatedLedgerRestore(candidate([linked, linked])),
        throwsFormatException,
      );
      expect(
        () => validatedLedgerRestore(
          candidate([
            change(expense, {'account_id': 'missing'}),
          ]),
        ),
        throwsFormatException,
      );
      expect(
        () => validatedLedgerRestore(
          candidate([
            change(linked, {'income': 1}),
          ]),
        ),
        throwsFormatException,
      );
    });

    test('Rejects malformed constructed records before deletion', () {
      const bad = Entry(
        title: 'Invalid',
        category: 'Food',
        date: '2026-02-31',
        paise: -1,
        income: false,
      );
      expect(
        () => validatedLedgerRestore(candidate([bad])),
        throwsFormatException,
      );
      expect(
        () => validatedLedgerRestore(
          const LedgerSnapshot(entries: [], accounts: [cash]),
        ),
        throwsFormatException,
      );
    });

    test('Version 1 and current backups preserve integer amounts', () {
      final v1 = LedgerSnapshot.decode(
        jsonEncode({
          'format': 'LifeLedger',
          'version': 1,
          'entries': [expense.toMap(includeId: false)..remove('account_id')],
        }),
      );
      expect(v1.entries.single.accountId, defaultAccount);
      expect(v1.entries.single.paise, 101);
      final current = validatedLedgerRestore(candidate([linked]));
      expect(current.entries.single.receiptRef, receipt);
      expect(current.entries.single.paise, 101);
    });
  });
}
