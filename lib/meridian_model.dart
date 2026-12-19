import 'dart:math' as math;

import 'ledger_data.dart';

String meridianMonth(DateTime value) => dateKey(value).substring(0, 7);
DateTime meridianShift(DateTime value, int offset) =>
    DateTime(value.year, value.month + offset);
int meridianMedian(Iterable<int> values) {
  final sorted = values.toList()..sort();
  if (sorted.isEmpty) {
    return 0;
  }
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) ~/ 2;
}

class MeridianMonth {
  final String key;
  final int income, expense, count;
  const MeridianMonth(this.key, this.income, this.expense, this.count);
}

class MeridianForecast {
  final List<MeridianMonth> history;
  final int current, elapsed, days;
  const MeridianForecast(this.history, this.current, this.elapsed, this.days);
  List<int> get observed =>
      history.where((m) => m.count > 0).map((m) => m.expense).toList();
  int get sampleCount => observed.length;
  bool get ready => sampleCount >= 3;
  int? get next => ready ? meridianMedian(observed) : null;
  int? get low => ready ? observed.reduce(math.min) : null;
  int? get high => ready ? observed.reduce(math.max) : null;
  int? get currentEstimate => ready ? math.max(current, next!) : null;
  int? get pace => elapsed >= 7 ? (current * days / elapsed).round() : null;
  factory MeridianForecast.from(Iterable<Entry> entries, DateTime now) {
    final grouped = <String, List<Entry>>{};
    final cutoff = dateKey(now);
    for (final entry in entries) {
      if (entry.date.compareTo(cutoff) <= 0) {
        grouped.putIfAbsent(entry.date.substring(0, 7), () => []).add(entry);
      }
    }
    final months = <MeridianMonth>[];
    for (var offset = -6; offset < 0; offset++) {
      final key = meridianMonth(meridianShift(now, offset));
      final rows = grouped[key] ?? const <Entry>[];
      final totals = Totals.of(rows);
      months.add(
        MeridianMonth(key, totals.income, totals.expense, rows.length),
      );
    }
    return MeridianForecast(
      months,
      Totals.of(grouped[meridianMonth(now)] ?? const []).expense,
      now.day,
      DateTime(now.year, now.month + 1, 0).day,
    );
  }
}

class MeridianRecurring {
  final String title, category, accountId;
  final int amount, samples;
  final DateTime last, expected;
  const MeridianRecurring(
    this.title,
    this.category,
    this.accountId,
    this.amount,
    this.samples,
    this.last,
    this.expected,
  );
}

List<MeridianRecurring> meridianDetect(Iterable<Entry> entries, DateTime now) {
  final groups = <String, List<Entry>>{};
  final cutoff = dateKey(now);
  final oldest = dateKey(meridianShift(now, -5));
  for (final entry in entries) {
    if (entry.income ||
        entry.date.compareTo(cutoff) > 0 ||
        entry.date.compareTo(oldest) < 0) {
      continue;
    }
    final title = entry.title.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    if (title.isEmpty) {
      continue;
    }
    final key = [
      title,
      entry.category,
      entry.accountId,
    ].map((p) => '${p.length}:$p').join('|');
    groups.putIfAbsent(key, () => []).add(entry);
  }
  final result = <MeridianRecurring>[];
  for (final group in groups.values) {
    final months = <String, List<Entry>>{};
    for (final entry in group) {
      months.putIfAbsent(entry.date.substring(0, 7), () => []).add(entry);
    }
    final newest = group.reduce(
      (a, b) => a.date.compareTo(b.date) >= 0 ? a : b,
    );
    final last = DateTime.parse(newest.date);
    if (last.isBefore(meridianShift(now, -1))) {
      continue;
    }
    final sequence = <Entry>[];
    for (var offset = 0; offset > -6; offset--) {
      final rows = months[meridianMonth(meridianShift(last, offset))];
      if (rows == null || rows.length != 1) {
        break;
      }
      sequence.add(rows.single);
    }
    if (sequence.length < 3) {
      continue;
    }
    final amounts = sequence.map((e) => e.paise).toList();
    final amount = meridianMedian(amounts);
    if (amount <= 0 ||
        amounts.reduce(math.max) - amounts.reduce(math.min) > amount * 0.20) {
      continue;
    }
    final days = sequence.map((e) => DateTime.parse(e.date).day).toList();
    if (days.reduce(math.max) - days.reduce(math.min) > 7) {
      continue;
    }
    final month = meridianShift(last, 1);
    final expected = DateTime(
      month.year,
      month.month,
      math.min(
        meridianMedian(days),
        DateTime(month.year, month.month + 1, 0).day,
      ),
    );
    result.add(
      MeridianRecurring(
        newest.title,
        newest.category,
        newest.accountId,
        amount,
        sequence.length,
        last,
        expected,
      ),
    );
  }
  return result..sort((a, b) => a.expected.compareTo(b.expected));
}

class MeridianRollover {
  final String category, target;
  final int limit, spent, unused;
  final bool exists;
  const MeridianRollover(
    this.category,
    this.target,
    this.limit,
    this.spent,
    this.unused,
    this.exists,
  );
  int? proposed(bool includeUnused) {
    final value = limit + (includeUnused ? unused : 0);
    return exists || value <= 0 || value > 99999999999 ? null : value;
  }
}

List<MeridianRollover> meridianRollovers(
  Iterable<SpendingBudget> budgets,
  Iterable<Entry> entries,
  DateTime target,
  DateTime now,
) {
  final month = meridianMonth(target);
  if (month.compareTo(meridianMonth(now)) > 0) {
    return [];
  }
  final previous = meridianMonth(meridianShift(target, -1));
  final all = budgets.toList();
  final spending = categoryTotals(
    entries.where((e) => e.date.startsWith(previous)),
  );
  return [
    for (final b in all.where(
      (b) => b.month == previous && b.category != 'All expenses',
    ))
      MeridianRollover(
        b.category,
        month,
        b.limit,
        spending[b.category] ?? 0,
        math.max(0, b.limit - (spending[b.category] ?? 0)),
        all.any(
          (other) => other.month == month && other.category == b.category,
        ),
      ),
  ];
}

int meridianRemaining(int target, int saved) => math.max(0, target - saved);
int meridianContribution(int target, int saved, int months) {
  if (months <= 0) {
    throw ArgumentError.value(months);
  }
  final remaining = meridianRemaining(target, saved);
  return (remaining + months - 1) ~/ months;
}
