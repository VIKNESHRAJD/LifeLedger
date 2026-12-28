import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart';

void main() {
  test('UAT fixture balances and reports use exact integer paise', () {
    final fixture = jsonDecode(
      File('docs/uat/finance-fixture.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final accounts = (fixture['accounts'] as List)
        .map(
          (row) => MoneyAccount.fromMap(Map<String, Object?>.from(row as Map)),
        )
        .toList();
    final entries = (fixture['entries'] as List)
        .map((row) => Entry.fromMap(Map<String, Object?>.from(row as Map)))
        .toList();
    final transfers = (fixture['transfers'] as List)
        .map(
          (row) => MoneyTransfer.fromMap(Map<String, Object?>.from(row as Map)),
        )
        .toList();
    final expected = fixture['expected'] as Map<String, dynamic>;
    final rows = forMonth(entries, DateTime(2026, 12));
    final totals = Totals.of(rows);
    expect(totals.income, expected['income']);
    expect(totals.expense, expected['expense']);
    expect(totals.net, expected['net']);
    expect(categoryTotals(rows), expected['categories']);
    final balances = {
      for (final account in accounts)
        account.id: accountBalance(account, entries, transfers),
    };
    expect(balances, expected['account_balances']);
    expect(
      balances.values.fold<int>(0, (a, b) => a + b),
      expected['total_balances'],
    );
    expect(
      (expected['food_budget_limit'] as int) - categoryTotals(rows)['Food']!,
      expected['food_budget_remaining'],
    );
    expect(forMonth(entries, DateTime(2027, 1)), isEmpty);
  });
}
