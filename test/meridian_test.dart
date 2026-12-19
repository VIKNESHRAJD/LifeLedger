import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/meridian_model.dart';
import 'package:vikneshrajd/meridian_report.dart';

Entry entry(
  String date,
  int paise, {
  String title = 'Internet',
  String category = 'Bills',
  bool income = false,
  String account = 'a',
}) => Entry(
  title: title,
  category: category,
  date: date,
  paise: paise,
  income: income,
  accountId: account,
);

void main() {
  final now = DateTime(2026, 12, 18);
  test('Forecast excludes future dates and does not infer zero from missing months', () {
    final f = MeridianForecast.from([
      entry('2026-09-10', 10000),
      entry('2026-10-10', 20000),
      entry('2026-11-10', 30000),
      entry('2026-12-10', 40000),
      entry('2026-12-20', 90000),
    ], now);
    expect(f.sampleCount, 3);
    expect(f.next, 20000);
    expect(f.low, 10000);
    expect(f.high, 30000);
    expect(f.current, 40000);
    expect(f.currentEstimate, 40000);
    expect(MeridianForecast.from([], now).next, isNull);
  });
  test(
    'Detects recent consistent expenses only, not income or separate accounts',
    () {
      final rows = [
        entry('2026-09-28', 50000),
        entry('2026-10-29', 50500),
        entry('2026-11-30', 51000),
      ];
      final result = meridianDetect(rows, now);
      expect(result.single.amount, 50500);
      expect(dateKey(result.single.expected), '2026-12-29');
      expect(
        meridianDetect([...rows, entry('2026-11-15', 51000)], now),
        isEmpty,
      );
      expect(meridianDetect([rows.first, rows.last], now), isEmpty);
      expect(
        meridianDetect([
          rows.first,
          rows[1],
          entry('2026-11-30', 51000, account: 'b'),
        ], now),
        isEmpty,
      );
    },
  );
  test('Rollover never overwrites, never rolls debt or total budget', () {
    final previous = [
      const SpendingBudget('2026-11', 'Bills', 10000),
      const SpendingBudget('2026-11', 'All expenses', 40000),
    ];
    final expenses = [
      entry('2026-11-04', 3000),
      entry('2026-11-10', 5000, income: true),
    ];
    final row = meridianRollovers(previous, expenses, now, now).single;
    expect(row.unused, 7000);
    expect(row.proposed(true), 17000);
    expect(row.proposed(false), 10000);
    expect(
      meridianRollovers(
        [...previous, const SpendingBudget('2026-12', 'Bills', 9000)],
        expenses,
        now,
        now,
      ).single.proposed(true),
      isNull,
    );
    expect(
      meridianRollovers(previous, expenses, DateTime(2027, 1), now),
      isEmpty,
    );
    expect(
      meridianRollovers(
        previous,
        [entry('2026-11-03', 12000)],
        now,
        now,
      ).single.unused,
      0,
    );
  });
  test(
    'Savings contribution rounds up and completed goal has no remaining amount',
    () {
      expect(meridianContribution(10001, 0, 3), 3334);
      expect(meridianRemaining(10000, 12000), 0);
      expect(meridianContribution(10000, 12000, 3), 0);
    },
  );
  test('Statement includes only provided rows and resolves account name', () {
    final lines = meridianStatementLines(
      [entry('2026-11-01', 1000)],
      {'a': 'Cash'},
    );
    expect(lines.join('\n'), contains('Expenses: INR 10.00'));
    expect(lines.join('\n'), contains('Cash'));
    expect(lines.join('\n'), isNot(contains('Bank')));
  });
}
