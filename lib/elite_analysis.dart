import 'dart:math' as math;

import 'luna_store.dart';

int _median(List<int> samples) {
  final sorted = [...samples]..sort();
  final middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle]
      : ((sorted[middle - 1] + sorted[middle]) / 2).round();
}

List<int> _recent(List<int> samples, int n) =>
    samples.reversed.take(n).toList().reversed.toList();

/// A descriptive forecast based on observed start dates, never a fertility estimate.
class EliteForecast {
  final List<int> lengths;
  final int? estimatedLength;
  final DateTime? center, earliest, latest;
  final double? historicalError;
  final int errorSamples;
  const EliteForecast._(
    this.lengths,
    this.estimatedLength,
    this.center,
    this.earliest,
    this.latest,
    this.historicalError,
    this.errorSamples,
  );
  factory EliteForecast.from(LunaData data, {required DateTime today}) {
    final periods = data.ordered
        .where((p) => p.start.compareTo(lunaDay(today)) <= 0)
        .toList();
    final all = [
      for (var i = 1; i < periods.length; i++)
        lunaDate(periods[i].start)
            .difference(lunaDate(periods[i - 1].start))
            .inDays,
    ];
    final lengths = _recent(all, 6);
    if (lengths.length < 2) {
      return EliteForecast._(lengths, null, null, null, null, null, 0);
    }
    final median = _median(lengths);
    final errors = <int>[];
    for (var i = 2; i < lengths.length; i++) {
      errors.add((_median(lengths.sublist(0, i)) - lengths[i]).abs());
    }
    final error = errors.isEmpty
        ? null
        : errors.reduce((a, b) => a + b) / errors.length;
    final spread = math.max(2, errors.isEmpty ? 2 : errors.reduce(math.max));
    final first = math.max(
      1,
      math.min(lengths.reduce(math.min), median - spread),
    );
    final last = math.max(lengths.reduce(math.max), median + spread);
    final start = lunaDate(periods.last.start);
    return EliteForecast._(
      List.unmodifiable(lengths),
      median,
      lunaAdd(start, median),
      lunaAdd(start, first),
      lunaAdd(start, last),
      error,
      errors.length,
    );
  }
  int? get variation => lengths.length < 2
      ? null
      : lengths.reduce(math.max) - lengths.reduce(math.min);
  bool expired(DateTime today) =>
      latest != null && lunaDay(latest!).compareTo(lunaDay(today)) < 0;
  DateTime? reminderDate(DateTime today) {
    if (center == null || expired(today)) {
      return null;
    }
    final candidate = lunaAdd(center!, -2);
    final tomorrow = lunaAdd(lunaDate(lunaDay(today)), 1);
    return candidate.isBefore(tomorrow) ? null : candidate;
  }
}

class EliteMonth {
  final int elapsedDays, loggedDays, recordedPeriodDays, periodStarts;
  final Map<String, int> symptoms;
  final int flowDays,
      heavyDays,
      painDays,
      energyDays,
      lowEnergyDays,
      sleepDays,
      poorSleepDays;
  final double? painAverage;
  const EliteMonth._(
    this.elapsedDays,
    this.loggedDays,
    this.recordedPeriodDays,
    this.periodStarts,
    this.symptoms,
    this.flowDays,
    this.heavyDays,
    this.painDays,
    this.energyDays,
    this.lowEnergyDays,
    this.sleepDays,
    this.poorSleepDays,
    this.painAverage,
  );
  factory EliteMonth.from(LunaData data, DateTime month, DateTime today) {
    final first = DateTime.utc(month.year, month.month);
    final next = DateTime.utc(month.year, month.month + 1);
    final cutoff = lunaDate(lunaDay(today));
    final elapsed = math.max(
      0,
      math.min(
        next.difference(first).inDays,
        cutoff.difference(first).inDays + 1,
      ),
    );
    final from = lunaDay(first), until = lunaDay(lunaAdd(first, elapsed));
    bool inside(String d) => d.compareTo(from) >= 0 && d.compareTo(until) < 0;
    final logs = data.logs.where((l) => inside(l.day)).toList();
    final pain = logs.where((l) => l.pain != null).map((l) => l.pain!).toList();
    final counts = <String, int>{};
    for (final log in logs) {
      for (final s in log.symptoms.toSet()) {
        counts.update(s, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final sorted = Map<String, int>.fromEntries(
      counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
    );
    var bleeding = 0;
    for (var i = 0; i < elapsed; i++) {
      if (data.recorded(lunaDay(lunaAdd(first, i)), lunaDay(today))) {
        bleeding++;
      }
    }
    return EliteMonth._(
      elapsed,
      logs.length,
      bleeding,
      data.periods.where((p) => inside(p.start)).length,
      Map.unmodifiable(sorted),
      logs.where((l) => l.flow != 'Not recorded').length,
      logs.where((l) => l.flow == 'Heavy').length,
      pain.length,
      logs.where((l) => l.energy != 'Not recorded').length,
      logs.where((l) => l.energy == 'Low').length,
      logs.where((l) => l.sleep != 'Not recorded').length,
      logs.where((l) => l.sleep == 'Poor').length,
      pain.isEmpty ? null : pain.reduce((a, b) => a + b) / pain.length,
    );
  }
}
