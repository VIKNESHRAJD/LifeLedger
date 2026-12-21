import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/cortex_model.dart';
import 'package:vikneshrajd/chronos_adaptive_model.dart';

void main() {
  final now = DateTime(2026, 12, 21, 13);
  test('no estimates on empty history', () {
    final r = CortexReport(const ChronoData(), [], [], now);
    expect(r.completion, isNull);
    expect(r.duration, isNull);
    expect(r.forecast, isNull);
    expect(r.checks, isEmpty);
  });
  test('constant outcomes do not create fake skill', () {
    final rows = <Sample>[
      for (var i = 0; i < 40; i++) ([1.0], 1.0),
    ];
    expect(trainCortex(rows, binary: true), isNull);
    expect(trainCortex(rows, binary: false), isNull);
  });
  test('chronological holdout rejects reversed relationship', () {
    final rows = <Sample>[
      for (var i = 0; i < 40; i++)
        ([1.0, i.isEven ? 1.0 : -1.0], (i.isEven == (i < 30)) ? 1.0 : 0.0),
    ];
    expect(trainCortex(rows, binary: true), isNull);
  });
  test('learns session timing from resolved sessions only', () {
    final slots = <ChronoSlot>[];
    for (var i = 1; i <= 60; i++) {
      final d = chronoPlus(now, -i);
      final m = i.isEven ? 540 : 1140;
      slots.add(
        ChronoSlot(
          '$i',
          'w',
          chronoDay(d),
          m,
          30,
          state: i.isEven ? 'Completed' : 'Postponed',
          actualStart: i.isEven
              ? chronoAt(chronoDay(d), m).millisecondsSinceEpoch
              : 0,
          actualMinutes: i.isEven ? 30 : 0,
        ),
      );
    }
    slots.add(const ChronoSlot('future', 'w', '2027-01-01', 540, 30));
    final r = CortexReport(ChronoData(slots: slots), [], [], now);
    expect(r.outcomes, 60);
    expect(r.finished, 30);
    expect(
      r.completion!.predict(DateTime(2027, 1, 1, 9), 30),
      greaterThan(r.completion!.predict(DateTime(2027, 1, 1, 19), 30)),
    );
    expect(r.duration, isNull);
  });
  test('duration fitting beats a mean for predictable lengths', () {
    final rows = <Sample>[
      for (var i = 0; i < 80; i++)
        ([1.0, i.isEven ? 1.0 : -1.0], i.isEven ? 60.0 : 20.0),
    ];
    final f = trainCortex(rows, binary: false)!;
    expect(f.error, lessThan(f.baseline));
    expect(f.held, 20);
  });
  test('recent flags use only prior category and complete dates', () {
    final rows = <Spend>[
      for (var i = 8; i <= 15; i++)
        (chronoDay(chronoPlus(now, -i)), 'Food', 10000),
      ('2026-12-20', 'Food', 45000),
      ('2026-12-20', 'Other', 45000),
      ('2026-12-21', 'Food', 90000),
      ('2027-01-01', 'Food', 90000),
    ];
    final r = CortexReport(const ChronoData(), [], rows, now);
    expect(r.flags, hasLength(1));
    expect(r.weeks.last, 90000);
    expect(r.forecast, isNull);
  });
  test('weekly smoothing can outperform historic mean', () {
    final rows = <Spend>[
      for (var i = 1; i <= 56; i++)
        (chronoDay(chronoPlus(now, -i)), 'Food', (8 - (i - 1) ~/ 7) * 1000),
    ];
    final r = CortexReport(const ChronoData(), [], rows, now);
    expect(r.forecast, isNotNull);
    expect(r.weeks.first, 7000);
    expect(r.weeks.last, 56000);
  });
}
