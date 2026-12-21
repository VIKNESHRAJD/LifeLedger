import 'dart:math' as math;

import 'chronos_adaptive_model.dart';
import 'horizon_store.dart';

typedef Sample = (List<double>, double);
typedef Spend = (String, String, int);

double _mean(List<double> a) => a.reduce((x, y) => x + y) / a.length;

List<double> _features(DateTime d, int minutes) {
  final angle = (d.hour * 60 + d.minute) * math.pi / 720;
  return [
    1,
    math.sin(angle),
    math.cos(angle),
    if (d.weekday > 5) 1.0 else 0.0,
    (minutes - 45) / 75,
    math.sin(d.weekday * 2 * math.pi / 7),
    math.cos(d.weekday * 2 * math.pi / 7),
  ];
}

double _apply(List<double> w, List<double> x, bool binary) {
  var z = 0.0;
  for (var i = 0; i < w.length; i++) {
    z += w[i] * x[i];
  }
  return binary ? 1 / (1 + math.exp(-z)) : z;
}

List<double> _fit(List<Sample> rows, bool binary) {
  final w = List<double>.filled(rows.first.$1.length, 0);
  for (var epoch = 0; epoch < 100; epoch++) {
    final grad = List<double>.filled(w.length, 0);
    for (final (x, y) in rows) {
      final error = _apply(w, x, binary) - y;
      for (var j = 0; j < w.length; j++) {
        grad[j] += error * x[j];
      }
    }
    for (var j = 0; j < w.length; j++) {
      w[j] -= 0.32 * (grad[j] / rows.length + (j == 0 ? 0.0 : 0.02 * w[j]));
    }
  }
  return w;
}

class CortexFit {
  final List<double> weights;
  final bool binary;
  final int count, held;
  final double baseline, error;
  const CortexFit(
    this.weights,
    this.binary,
    this.count,
    this.held,
    this.baseline,
    this.error,
  );
  double predict(DateTime time, int minutes) =>
      _apply(weights, _features(time, minutes), binary);
  String get evidence =>
      'Last $held of $count records · ${binary ? "Brier score" : "mean absolute error (min)"} ${error.toStringAsFixed(3)} vs ${baseline.toStringAsFixed(3)} for the earlier average. Lower is better.';
}

CortexFit? trainCortex(List<Sample> rows, {required bool binary}) {
  if (rows.length < 24) {
    return null;
  }
  final n = rows.length ~/ 4;
  final train = rows.sublist(0, rows.length - n);
  final ys = train.map((r) => r.$2).toList();
  if (binary &&
      (ys.where((v) => v == 1).length < 4 ||
          ys.where((v) => v == 0).length < 4)) {
    return null;
  }
  final mean = _mean(ys);
  final weights = _fit(train, binary);
  double loss(double e) => binary ? e * e : e.abs();
  var base = 0.0, err = 0.0;
  for (final (x, y) in rows.skip(train.length)) {
    base += loss(mean - y);
    err += loss(_apply(weights, x, binary) - y);
  }
  if (!err.isFinite || err >= base) {
    return null;
  }
  return CortexFit(
    _fit(rows, binary),
    binary,
    rows.length,
    n,
    base / n,
    err / n,
  );
}

class CortexReport {
  final hours = List<int>.filled(24, 0);
  final weeks = List<int>.filled(8, 0);
  final flags = <String>[];
  final checks = <String>[];
  final days = <String>{};
  CortexFit? completion, duration;
  int outcomes = 0, finished = 0;
  double? forecast;
  String comparison = '';
  DateTime? upcoming;
  int planned = 30;
  CortexReport(
    ChronoData data,
    List<HorizonHabit> habits,
    List<Spend> spend,
    DateTime now,
  ) {
    final today = chronoDay(now);
    final slots = data.slots.toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final labels = <Sample>[], lengths = <Sample>[];
    for (final s in slots) {
      if (s.state == 'Planned' && s.start.isAfter(now) && upcoming == null) {
        upcoming = s.start;
        planned = s.duration;
      }
      if (s.day.compareTo(today) >= 0 ||
          !['Completed', 'Postponed'].contains(s.state)) {
        continue;
      }
      final done = s.state == 'Completed';
      final actual = DateTime.fromMillisecondsSinceEpoch(s.actualStart);
      if (done &&
          (!actual.add(Duration(minutes: s.actualMinutes)).isBefore(now) ||
              s.actualMinutes < 1)) {
        continue;
      }
      final x = _features(s.start, s.duration);
      labels.add((x, done ? 1.0 : 0.0));
      if (done) {
        lengths.add((x, s.actualMinutes.toDouble()));
        if (!actual.isBefore(chronoPlus(now, -56))) {
          days.add(chronoDay(actual));
          hours[actual.hour]++;
        }
      }
    }
    outcomes = labels.length;
    finished = lengths.length;
    completion = trainCortex(
      labels.skip(math.max(0, outcomes - 300)).toList(),
      binary: true,
    );
    duration = trainCortex(
      lengths.skip(math.max(0, finished - 300)).toList(),
      binary: false,
    );
    for (final h in habits) {
      if (h.start.compareTo(today) > 0 || h.days.contains(today)) {
        continue;
      }
      final history = <Sample>[];
      for (var i = 84; i > 0; i--) {
        final date = chronoPlus(now, -i);
        final key = chronoDay(date);
        if (key.compareTo(h.start) >= 0) {
          history.add((_features(date, 45), h.days.contains(key) ? 1.0 : 0.0));
        }
      }
      if (history.length < 24) {
        continue;
      }
      final model = trainCortex(history, binary: true);
      if (model != null) {
        checks.add(
          '${h.title} · ${(100 * model.predict(chronoPlus(now, 0), 45)).round()}%\n${model.evidence}',
        );
      }
    }
    final begin = chronoPlus(now, -56);
    final amounts = <String, List<double>>{};
    final recent = <Spend>[];
    final dates = <String>{};
    for (final row in spend) {
      final (date, category, paise) = row;
      if (paise <= 0 ||
          date.compareTo(today) >= 0 ||
          date.compareTo(chronoDay(begin)) < 0) {
        continue;
      }
      final day = chronoDate(date);
      final age = DateTime.utc(
        now.year,
        now.month,
        now.day,
      ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
      weeks[7 - (age - 1) ~/ 7] += paise;
      dates.add(date);
      if (age > 7) {
        (amounts[category] ??= []).add(paise.toDouble());
      } else {
        recent.add(row);
      }
    }
    for (final (date, category, paise) in recent) {
      final prior = amounts[category];
      if (prior == null || prior.length < 8) {
        continue;
      }
      final mid = _median(prior);
      final mad = _median(prior.map((v) => (v - mid).abs()).toList());
      if (paise > mid + math.max(mid * 0.5, 4.45 * mad)) {
        flags.add(
          '$date · $category · ₹${(paise / 100).toStringAsFixed(2)} vs typical ₹${(mid / 100).toStringAsFixed(2)}',
        );
      }
    }
    if (dates.length < 16 || weeks.any((w) => w == 0)) {
      return;
    }
    double smooth(int n) {
      var value = weeks.first.toDouble();
      for (var j = 1; j < n; j++) {
        value = 0.45 * weeks[j] + 0.55 * value;
      }
      return value;
    }

    var err = 0.0, base = 0.0;
    for (var i = 5; i < 8; i++) {
      err += (weeks[i] - smooth(i)).abs();
      base +=
          (weeks[i] - _mean(weeks.take(i).map((v) => v.toDouble()).toList()))
              .abs();
    }
    comparison =
        'Last 3 weeks · average error ₹${(err / 300).toStringAsFixed(2)} vs ₹${(base / 300).toStringAsFixed(2)} for the earlier average.';
    if (err < base) {
      forecast = smooth(8) / 100;
    }
  }
  static double _median(List<double> xs) {
    xs.sort();
    return (xs[(xs.length - 1) ~/ 2] + xs[xs.length ~/ 2]) / 2;
  }
}
