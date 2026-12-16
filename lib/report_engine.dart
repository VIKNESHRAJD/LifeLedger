import 'ledger_data.dart';

/// Calendar-period report over recorded income/expenses, never internal transfers.
class ReportPeriod {
  final int year;
  final int? month;
  const ReportPeriod(this.year, [this.month]);
  DateTime get start => DateTime(year, month ?? 1);
  DateTime get end =>
      month == null ? DateTime(year + 1) : DateTime(year, month! + 1);
  String get label => month == null ? '$year' : dateKey(start).substring(0, 7);
  ReportPeriod shift(int offset) {
    if (month == null) {
      return ReportPeriod(year + offset);
    }
    final next = DateTime(year, month! + offset);
    return ReportPeriod(next.year, next.month);
  }
}

class ReportBucket {
  final String key;
  final int income, expense, count;
  const ReportBucket(this.key, this.income, this.expense, this.count);
  int get net => income - expense;
}

class AnalyticsReport {
  final ReportPeriod period;
  final List<Entry> rows;
  final List<ReportBucket> buckets;
  final Map<String, int> categories;
  final Map<String, List<Entry>> expenseRows;
  final int income, expense, activeDays;
  const AnalyticsReport._(
    this.period,
    this.rows,
    this.buckets,
    this.categories,
    this.expenseRows,
    this.income,
    this.expense,
    this.activeDays,
  );
  int get net => income - expense;
  factory AnalyticsReport.build(Iterable<Entry> entries, ReportPeriod period) {
    final start = dateKey(period.start), end = dateKey(period.end);
    final days = period.month == null
        ? 12
        : DateTime(period.year, period.month! + 1, 0).day;
    final sumsIn = List<int>.filled(days, 0),
        sumsOut = List<int>.filled(days, 0),
        counts = List<int>.filled(days, 0);
    final rows = <Entry>[],
        categories = <String, int>{},
        grouped = <String, List<Entry>>{},
        active = <String>{};
    var income = 0, expense = 0;
    for (final e in entries) {
      if (e.date.compareTo(start) < 0 || e.date.compareTo(end) >= 0) {
        continue;
      }
      final index =
          int.parse(
            period.month == null
                ? e.date.substring(5, 7)
                : e.date.substring(8, 10),
          ) -
          1;
      rows.add(e);
      counts[index]++;
      active.add(e.date);
      if (e.income) {
        income += e.paise;
        sumsIn[index] += e.paise;
      } else {
        expense += e.paise;
        sumsOut[index] += e.paise;
        categories.update(
          e.category,
          (n) => n + e.paise,
          ifAbsent: () => e.paise,
        );
        (grouped[e.category] ??= []).add(e);
      }
    }
    final sorted = categories.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        return cmp == 0 ? a.key.compareTo(b.key) : cmp;
      });
    return AnalyticsReport._(
      period,
      List.unmodifiable(rows),
      List.unmodifiable(
        List.generate(
          days,
          (i) => ReportBucket(
            period.month == null
                ? '${period.year}-${(i + 1).toString().padLeft(2, '0')}'
                : '${period.label}-${(i + 1).toString().padLeft(2, '0')}',
            sumsIn[i],
            sumsOut[i],
            counts[i],
          ),
        ),
      ),
      Map.unmodifiable(Map.fromEntries(sorted)),
      Map.unmodifiable(
        grouped.map(
          (key, value) => MapEntry(key, List<Entry>.unmodifiable(value)),
        ),
      ),
      income,
      expense,
      active.length,
    );
  }
}
