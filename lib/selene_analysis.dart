import 'dart:math' as math;

import 'luna_store.dart';

/// Recency-weighted observed cycle lengths. No calendar or fertility assumptions.
class SeleneAnalysis {
  final List<int> lengths;
  final List<int> durations;
  final Map<String, int> symptoms;
  final DateTime? center, earliest, latest;
  final int? estimatedLength;
  final int loggedDays;
  const SeleneAnalysis._(
    this.lengths,
    this.durations,
    this.symptoms,
    this.center,
    this.earliest,
    this.latest,
    this.estimatedLength,
    this.loggedDays,
  );
  factory SeleneAnalysis.from(LunaData data, {required DateTime today}) {
    final day = lunaDay(today);
    final periods = data.ordered
        .where((p) => p.start.compareTo(day) <= 0)
        .toList();
    final all = [
      for (var i = 1; i < periods.length; i++)
        lunaDate(periods[i].start)
            .difference(lunaDate(periods[i - 1].start))
            .inDays,
    ];
    final lengths = all.reversed.take(6).toList().reversed.toList();
    final durations = periods
        .where((p) => p.end != null && p.end!.compareTo(day) <= 0)
        .map((p) => p.duration!)
        .toList();
    final logs = data.logs.where((l) => l.day.compareTo(day) <= 0).toList();
    final counts = <String, int>{};
    for (final log in logs) {
      for (final symptom in log.symptoms.toSet()) {
        counts.update(symptom, (v) => v + 1, ifAbsent: () => 1);
      }
    }
    final symptoms = Map.fromEntries(
      counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
    );
    if (lengths.length < 2) {
      return SeleneAnalysis._(
        lengths,
        durations,
        symptoms,
        null,
        null,
        null,
        null,
        logs.length,
      );
    }
    var sum = 0, weights = 0;
    for (var i = 0; i < lengths.length; i++) {
      sum += lengths[i] * (i + 1);
      weights += i + 1;
    }
    final estimate = (sum / weights).round();
    final last = lunaDate(periods.last.start);
    final low = math.max(1, math.min(lengths.reduce(math.min), estimate - 2));
    final high = math.max(lengths.reduce(math.max), estimate + 2);
    return SeleneAnalysis._(
      lengths,
      durations,
      symptoms,
      lunaAdd(last, estimate),
      lunaAdd(last, low),
      lunaAdd(last, high),
      estimate,
      logs.length,
    );
  }
  double? get averageBleeding => durations.isEmpty
      ? null
      : durations.reduce((a, b) => a + b) / durations.length;
  bool expired(DateTime today) =>
      latest != null && lunaDay(latest!).compareTo(lunaDay(today)) < 0;
}
