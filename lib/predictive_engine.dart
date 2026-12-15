import 'dart:math' as math;

import 'ledger_data.dart';

String forecastMoney(int paise) => '₹${(paise / 100).toStringAsFixed(2)}';

class MonthRecord {
  final String month;
  final int income, expense, count;
  const MonthRecord(this.month, this.income, this.expense, this.count);
  int get net => income - expense;
}

class Estimate {
  final int centre, low, high;
  final int observations;
  const Estimate(this.centre, this.low, this.high, this.observations);
}

// Equal-weight mean of up to six consecutive completed, recorded months.
// Range is historical min/max, NOT a statistical confidence interval.
Estimate? estimate(List<int> values) {
  if (values.length < 3) {
    return null;
  }
  final centre = (values.reduce((a, b) => a + b) / values.length).round();
  return Estimate(
    centre,
    values.reduce(math.min),
    values.reduce(math.max),
    values.length,
  );
}

class BudgetProjection {
  final SpendingBudget budget;
  final int used;
  final int? projected;
  const BudgetProjection(this.budget, this.used, this.projected);
  bool get exceeded => used >= budget.limit;
  bool get atRisk => projected != null && projected! > budget.limit;
}

class GoalProjection {
  final SavingsGoal goal;
  final int? months;
  const GoalProjection(this.goal, this.months);
}

class PredictiveReport {
  final LedgerSnapshot snapshot;
  final DateTime now;
  const PredictiveReport(this.snapshot, this.now);
  String get today => dateKey(now);
  String get month => today.substring(0, 7);
  List<Entry> get actual =>
      snapshot.entries.where((e) => e.date.compareTo(today) <= 0).toList();
  List<Entry> get current =>
      actual.where((e) => e.date.startsWith(month)).toList();
  Totals get currentTotals => Totals.of(current);
  int get daysInMonth => DateTime(now.year, now.month + 1, 0).day;
  List<MonthRecord> get history {
    final rows = actual;
    return List.generate(6, (i) {
      final key = dateKey(DateTime(now.year, now.month - 6 + i))
          .substring(0, 7);
      final matching = rows.where((e) => e.date.startsWith(key)).toList();
      final totals = Totals.of(matching);
      return MonthRecord(key, totals.income, totals.expense, matching.length);
    });
  }

  // An empty month is unknown coverage, never silently interpreted as zero.
  List<MonthRecord> get training {
    final result = <MonthRecord>[];
    for (final row in history.reversed) {
      if (row.count == 0) {
        break;
      }
      result.add(row);
    }
    return result.reversed.toList();
  }

  Estimate? get nextExpense =>
      estimate(training.map((m) => m.expense).toList());
  Estimate? get nextIncome => estimate(training.map((m) => m.income).toList());
  Estimate? get nextNet => estimate(training.map((m) => m.net).toList());
  int? get monthEndExpense => now.day < 7 || current.isEmpty
      ? null
      : (currentTotals.expense * daysInMonth / now.day).round();
  double? get expenseTrend {
    final rows = training;
    if (rows.length < 2 || rows[rows.length - 2].expense == 0) {
      return null;
    }
    return 100 *
        (rows.last.expense - rows[rows.length - 2].expense) /
        rows[rows.length - 2].expense;
  }

  List<BudgetProjection> get budgets =>
      snapshot.budgets.where((b) => b.month == month).map((b) {
        final used = current
            .where(
              (e) =>
                  !e.income &&
                  (b.category == 'All expenses' || e.category == b.category),
            )
            .fold<int>(0, (sum, e) => sum + e.paise);
        return BudgetProjection(
          b,
          used,
          now.day < 7 || current.isEmpty
              ? null
              : (used * daysInMonth / now.day).round(),
        );
      }).toList();
  // Scenario only: assumes all projected positive net cash flow is saved toward ONE goal.
  List<GoalProjection> get goals => snapshot.goals.map((g) {
    final remaining = g.target - g.saved;
    final net = nextNet?.centre ?? 0;
    return GoalProjection(
      g,
      remaining <= 0
          ? 0
          : net <= 0
          ? null
          : (remaining / net).ceil(),
    );
  }).toList();
  // One-step rolling origin MAE; no future or current-month leakage.
  int? get expenseBacktestMae {
    final rows = training;
    if (rows.length < 4) {
      return null;
    }
    final errors = <int>[];
    for (var i = 3; i < rows.length; i++) {
      final prediction = estimate(rows.take(i).map((m) => m.expense).toList())!;
      errors.add((prediction.centre - rows[i].expense).abs());
    }
    return (errors.reduce((a, b) => a + b) / errors.length).round();
  }
}
