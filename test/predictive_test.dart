import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/predictive_engine.dart';

Entry row(
  String date,
  int amount, {
  bool income = false,
  String category = 'Food',
}) => Entry(
  title: 'Sample',
  category: category,
  date: date,
  paise: amount,
  income: income,
);
PredictiveReport report(
  List<Entry> entries, {
  List<SpendingBudget> budgets = const [],
  List<SavingsGoal> goals = const [],
  DateTime? now,
  List<MoneyTransfer> transfers = const [],
}) => PredictiveReport(
  LedgerSnapshot(
    entries: entries,
    accounts: const [legacyAccount],
    budgets: budgets,
    goals: goals,
    transfers: transfers,
  ),
  now ?? DateTime(2026, 12, 15),
);
final history = [
  row('2026-09-01', 10000),
  row('2026-10-01', 20000),
  row('2026-11-01', 30000),
];
void main() {
  test('three complete months mean and historical range', () {
    final e = report(history).nextExpense!;
    expect(e.centre, 20000);
    expect(e.low, 10000);
    expect(e.high, 30000);
    expect(e.observations, 3);
  });
  test('two months are insufficient', () {
    expect(report(history.skip(1).toList()).nextExpense, isNull);
  });
  test('missing intervening month breaks history', () {
    expect(report([history.first, history.last]).training.length, 1);
  });
  test('current and future entries excluded from next month training', () {
    final r = report([
      ...history,
      row('2026-12-02', 900000),
      row('2027-01-01', 800000),
    ]);
    expect(r.nextExpense!.centre, 20000);
    expect(r.currentTotals.expense, 900000);
  });
  test('transfers are excluded', () {
    final r = report(
      history,
      transfers: const [MoneyTransfer('t', 'a', 'b', '2026-11-02', 90000)],
    );
    expect(r.nextExpense!.centre, 20000);
  });
  test('month-end pace uses calendar day and excludes future', () {
    expect(
      report([row('2026-12-01', 15000), row('2026-12-30', 99999)])
          .monthEndExpense,
      31000,
    );
  });
  test('no pace in first six days or empty ledger', () {
    expect(
      report([
        row('2026-12-01', 100),
      ], now: DateTime(2026, 12, 6)).monthEndExpense,
      isNull,
    );
    expect(report([]).monthEndExpense, isNull);
  });
  test('budget category projection', () {
    final r = report(
      [row('2026-12-01', 15000), row('2026-12-01', 50000, category: 'Bills')],
      budgets: const [SpendingBudget('2026-12', 'Food', 20000)],
    );
    expect(r.budgets.single.used, 15000);
    expect(r.budgets.single.atRisk, true);
    expect(r.budgets.single.exceeded, false);
  });
  test('goal scenario needs positive net, completed goal is zero', () {
    final r = report(
      history,
      goals: const [
        SavingsGoal('1', 'Trip', 50000, 0),
        SavingsGoal('2', 'Done', 50000, 50000),
      ],
    );
    expect(r.goals.first.months, isNull);
    expect(r.goals.last.months, 0);
  });
  test('positive net scenario uses ceil', () {
    final r = report(
      [
        ...history,
        row('2026-09-01', 40000, income: true),
        row('2026-10-01', 40000, income: true),
        row('2026-11-01', 40000, income: true),
      ],
      goals: const [SavingsGoal('1', 'Trip', 45000, 0)],
    );
    expect(r.nextNet!.centre, 20000);
    expect(r.goals.single.months, 3);
  });
  test('rolling backtest uses prior months only', () {
    final r = report([row('2026-08-01', 10000), ...history]);
    expect(r.expenseBacktestMae, 16667);
    expect(report(history).expenseBacktestMae, isNull);
  });
  test('year rollover and leap month pace', () {
    final r = report([row('2024-02-01', 10000)], now: DateTime(2024, 2, 10));
    expect(r.monthEndExpense, 29000);
    expect(r.history.last.month, '2024-01');
  });
}
