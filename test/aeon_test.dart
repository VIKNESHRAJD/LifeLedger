import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/aeon_model.dart';
import 'package:vikneshrajd/horizon_store.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/rhythm_model.dart';

void main() {
  final now = DateTime(2026, 12, 18, 12);
  final window = AeonWindow.of(AeonRange.week, now);
  test('Ranges handle leap years and start/end dates', () {
    expect(window.length, 7);
    expect(aeonKey(window.start), '2026-12-12');
    expect(AeonWindow.of(AeonRange.month, DateTime(2024, 3, 1)).length, 30);
    expect(AeonWindow.of(AeonRange.year, DateTime(2024, 12, 31)).length, 366);
  });
  test(
    'Aggregation uses actual recorded dates and excludes future sessions',
    () {
      final report = AeonReport.build(
        window: window,
        now: now,
        entries: const [
          Entry(
            title: 'private title',
            category: 'Food',
            date: '2026-12-18',
            paise: 12500,
            income: false,
          ),
          Entry(
            title: 'income',
            category: 'Salary',
            date: '2026-12-12',
            paise: 20000,
            income: true,
          ),
          Entry(
            title: 'old',
            category: 'Food',
            date: '2026-12-11',
            paise: 100,
            income: false,
          ),
        ],
        focus: const RhythmData(
          sessions: [
            RhythmSession(
              id: '1',
              day: '2026-12-18',
              category: 'Study',
              minute: 480,
              duration: 25,
              focus: 4,
            ),
            RhythmSession(
              id: '2',
              day: '2026-12-17',
              category: 'Reading',
              minute: 480,
              duration: 45,
              focus: 4,
            ),
            RhythmSession(
              id: '3',
              day: '2026-12-18',
              category: 'Study',
              minute: 900,
              duration: 60,
              focus: 4,
            ),
          ],
        ),
        horizon: const HorizonData(
          habits: [
            HorizonHabit(
              id: 'h',
              title: 'private habit',
              start: '2026-12-12',
              days: {'2026-12-12', '2026-12-18', '2026-12-19'},
            ),
          ],
        ),
      );
      expect(report.total.net, 7500);
      expect(report.total.studyMinutes, 25);
      expect(report.total.minutes, 70);
      expect(report.total.focusDays, 2);
      expect(report.total.habitChecks, 2);
      expect(report.days.length, 7);
      expect(report.csv(includeMoney: false), isNot(contains('income_inr')));
      final csv = report.csv(includeMoney: true);
      expect(csv, contains('125.00'));
      expect(csv, isNot(contains('private')));
    },
  );
  test('Unavailable sources are blank in export and not fabricated', () {
    final result = AeonReport.build(window: window, now: now, entries: []);
    expect(result.focusAvailable, false);
    expect(result.habitsAvailable, false);
    expect(
      result.csv(includeMoney: false).split('\r\n')[1],
      '2026-12-12,no,no,,,,',
    );
    expect(result.days.any((d) => d.active(money: false)), false);
  });
  test('Monthly buckets preserve each day and partial periods', () {
    final result = AeonReport.build(
      window: AeonWindow.of(AeonRange.month, now),
      now: now,
      entries: [],
    );
    expect(result.buckets(AeonRange.month).map((b) => b.length), [
      7,
      7,
      7,
      7,
      2,
    ]);
    final year = AeonReport.build(
      window: AeonWindow.of(AeonRange.year, now),
      now: now,
      entries: [],
    );
    expect(year.buckets(AeonRange.year).length, 12);
    expect(year.buckets(AeonRange.year).last.length, 18);
  });
  test('Goal pace never invents a historical completion rate', () {
    const goal = HorizonGoal(
      id: 'a',
      title: 'Study',
      deadline: '2026-12-24',
      steps: [HorizonStep('a', done: true), HorizonStep('b'), HorizonStep('c')],
    );
    final pace = AeonPace.forGoal(goal, now);
    expect(pace.days, 7);
    expect(pace.stepsPerWeek, 2);
    expect(AeonPace.forGoal(goal, DateTime(2026, 12, 25)).overdue, true);
    expect(
      AeonPace.forGoal(
        const HorizonGoal(id: 'b', title: 'Manual', manual: 60),
        now,
      ).stepsPerWeek,
      isNull,
    );
    expect(
      AeonPace.forGoal(
        const HorizonGoal(id: 'c', title: 'Done', manual: 100),
        now,
      ).complete,
      true,
    );
  });
}
