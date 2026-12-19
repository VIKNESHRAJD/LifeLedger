import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/horizon_store.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/oracle_model.dart';
import 'package:vikneshrajd/rhythm_model.dart';
import 'package:vikneshrajd/scholar_store.dart';

void main() {
  final now = DateTime(2026, 12, 19, 7);
  const settings = OracleSettings(
    cap: 90,
    duration: 25,
    earliest: 480,
    latest: 720,
  );
  OraclePlan build({
    RhythmData history = const RhythmData(),
    List<OrganiserItem> calendar = const [],
    List<ScholarTask> tasks = const [],
    List<HorizonGoal> goals = const [],
  }) => OraclePlan.build(
    history: history,
    now: now,
    settings: settings,
    calendar: calendar,
    tasks: tasks,
    goals: goals,
  );

  test('Starter plan respects caps, breaks and time windows', () {
    final plan = build();
    expect(plan.days.length, 7);
    expect(plan.routine.median, isNull);
    expect(plan.days.first.proposedMinutes, 75);
    for (final day in plan.days) {
      for (var i = 0; i < day.suggestions.length; i++) {
        final slot = day.suggestions[i];
        expect(slot.learned, false);
        expect(slot.minute, greaterThanOrEqualTo(480));
        expect(slot.minute + slot.duration, lessThanOrEqualTo(720));
        if (i > 0) {
          final prior = day.suggestions[i - 1];
          expect(
            slot.minute,
            greaterThanOrEqualTo(prior.minute + prior.duration + 10),
          );
        }
      }
    }
  });
  test(
    'Adaptive median requires five previous active days and honors limit',
    () {
      final history = RhythmData(
        sessions: [
          for (var i = 14; i <= 18; i++)
            RhythmSession(
              id: 's$i',
              day: '2026-12-$i',
              category: 'Study',
              minute: 480,
              duration: 45,
              focus: 4,
            ),
          const RhythmSession(
            id: 'today',
            day: '2026-12-19',
            category: 'Study',
            minute: 360,
            duration: 25,
            focus: 4,
          ),
          const RhythmSession(
            id: 'future',
            day: '2026-12-20',
            category: 'Study',
            minute: 480,
            duration: 60,
            focus: 5,
          ),
        ],
      );
      final plan = build(history: history);
      expect(plan.routine.observedDays, 5);
      expect(plan.routine.median, 45);
      expect(plan.routine.budget, 45);
      expect(plan.days.first.recordedMinutes, 25);
      expect(plan.days.first.suggestions, isEmpty);
      expect(plan.days[1].suggestions.single.learned, true);
    },
  );
  test(
    'Existing focus reduces cap and untimed commitments suppress planning',
    () {
      final plan = build(
        calendar: const [
          OrganiserItem(
            id: 'rhythm-existing',
            kind: 'Event',
            title: 'Focus',
            date: '2026-12-19',
            time: '08:00',
            details: 'RHYTHM duration: 60 min',
          ),
          OrganiserItem(
            id: 'b',
            kind: 'Event',
            title: 'Unknown time',
            date: '2026-12-20',
          ),
        ],
      );
      expect(plan.days[0].plannedMinutes, 60);
      expect(plan.days[0].proposedMinutes, 25);
      expect(plan.days[0].suggestions.single.minute, greaterThanOrEqualTo(550));
      expect(plan.days[1].untimed, 1);
      expect(plan.days[1].suggestions, isEmpty);
    },
  );
  test(
    'Deadline buffers, overdue counts and completed tasks are respected',
    () {
      final plan = build(
        tasks: [
          ScholarTask(
            id: 'a',
            title: 'Assignment',
            due: DateTime(2026, 12, 19, 9).millisecondsSinceEpoch,
          ),
          ScholarTask(
            id: 'b',
            title: 'Old',
            due: DateTime(2026, 12, 18).millisecondsSinceEpoch,
          ),
          ScholarTask(
            id: 'c',
            title: 'Done',
            due: DateTime(2026, 12, 18).millisecondsSinceEpoch,
            done: true,
          ),
        ],
        goals: const [
          HorizonGoal(id: 'g', title: 'Goal', deadline: '2026-12-19'),
          HorizonGoal(id: 'old', title: 'Old goal', deadline: '2026-12-18'),
        ],
      );
      expect(plan.overdueTasks, 1);
      expect(plan.overdueGoals, 1);
      expect(plan.days.first.taskDue, 1);
      expect(plan.days.first.goalDue, 1);
      for (final slot in plan.days.first.suggestions) {
        expect(
          const RhythmBlock(515, 565).overlaps(slot.minute, slot.duration),
          false,
        );
      }
    },
  );
  test('Skipped candidate is never proposed again for the same day and invalid settings reject', () {
    final first = build().days.first.suggestions.first;
    final fresh = build(
      history: RhythmData(
        feedback: [
          RhythmFeedback(
            day: first.day,
            category: first.category,
            status: 'Skipped',
            minute: first.minute,
            duration: first.duration,
          ),
        ],
      ),
    );
    expect(fresh.contains(first), false);
    expect(
      () => OraclePlan.build(
        history: const RhythmData(),
        now: now,
        settings: const OracleSettings(cap: 5),
        calendar: [],
        tasks: [],
        goals: [],
      ),
      throwsArgumentError,
    );
  });
}
