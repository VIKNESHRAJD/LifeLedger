import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/chronos_model.dart';
import 'package:vikneshrajd/rhythm_model.dart';

void main() {
  test('Free windows merge overlaps and clip to allowed hours', () {
    final slots = chronosFree(
      earliest: 480,
      latest: 720,
      blocked: const [
        RhythmBlock(400, 500),
        RhythmBlock(520, 550),
        RhythmBlock(540, 600),
        RhythmBlock(690, 800),
      ],
    );
    expect(slots.map((s) => [s.start, s.end]), [
      [500, 520],
      [600, 690],
    ]);
    expect(chronosFree(earliest: 720, latest: 600, blocked: []), isEmpty);
  });
  test('Reports include recorded completed sessions and retain empty days', () {
    final now = DateTime(2026, 12, 18, 12);
    const history = RhythmData(
      sessions: [
        RhythmSession(
          id: 'a',
          day: '2026-12-18',
          category: 'Study',
          minute: 480,
          duration: 25,
          focus: 3,
        ),
        RhythmSession(
          id: 'b',
          day: '2026-12-17',
          category: 'Reading',
          minute: 480,
          duration: 45,
          focus: 4,
        ),
        RhythmSession(
          id: 'c',
          day: '2026-12-18',
          category: 'Study',
          minute: 1020,
          duration: 60,
          focus: 4,
        ),
      ],
    );
    final days = chronosDays(history, now, 3);
    expect(days.map((d) => d.minutes), [0, 45, 25]);
    expect(chronosCategories(history, now, 7), {'Reading': 45, 'Study': 25});
  });
  test(
    'Week proposes at most one option per day without overlapping commitments',
    () {
      final now = DateTime(2026, 12, 18, 7);
      final rows = chronosWeek(
        data: const RhythmData(),
        now: now,
        start: now,
        category: 'Study',
        duration: 25,
        earliest: 480,
        latest: 600,
        blocked: (_) => const [RhythmBlock(480, 540)],
      );
      expect(rows.length, 7);
      expect(rows.map((r) => r.day).toSet().length, 7);
      expect(
        rows.every((r) => r.minute >= 540 && r.minute + r.duration <= 600),
        isTrue,
      );
      expect(rows.every((r) => !r.learned), isTrue);
    },
  );
  test('Countdown clamps clock changes and formats correctly', () {
    final now = DateTime(2026, 12, 18, 8);
    final end = now.add(const Duration(minutes: 25));
    expect(chronosRemaining(end, now, 1500), 1500);
    expect(
      chronosRemaining(end, now.subtract(const Duration(minutes: 5)), 1500),
      1500,
    );
    expect(chronosRemaining(end, end.add(const Duration(seconds: 5)), 1500), 0);
    expect(chronosClock(65), '01:05');
    expect(chronosClock(-3), '00:00');
    expect(chronosCanStart(DateTime(2026, 12, 18, 23, 50), 25), isFalse);
    expect(chronosCanStart(now, 25), isTrue);
  });
  test('Time parser rejects invalid or missing calendar time', () {
    expect(chronosMinute('09:30'), 570);
    expect(chronosMinute('25:00'), isNull);
    expect(chronosMinute(''), isNull);
  });
}
