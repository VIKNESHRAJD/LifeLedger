import 'dart:math' as math;

import 'chronos_model.dart';
import 'horizon_store.dart';
import 'ledger_data.dart';
import 'rhythm_model.dart';
import 'scholar_store.dart';

class OracleSettings {
  final String category;
  final int cap, duration, earliest, latest, breakMinutes;
  final bool adaptive;
  const OracleSettings({
    this.category = 'Study',
    this.cap = 90,
    this.duration = 25,
    this.earliest = 480,
    this.latest = 1320,
    this.breakMinutes = 10,
    this.adaptive = true,
  });
  bool get valid =>
      rhythmCategories.contains(category) &&
      rhythmDurations.contains(duration) &&
      cap >= duration &&
      cap <= 360 &&
      earliest >= 0 &&
      latest <= 1440 &&
      latest > earliest &&
      breakMinutes >= 0 &&
      breakMinutes <= 60;
}

class OracleRoutine {
  final int? median;
  final int observedDays, budget;
  const OracleRoutine(this.median, this.observedDays, this.budget);
  factory OracleRoutine.from(
    RhythmData history,
    DateTime now,
    OracleSettings settings,
  ) {
    final byDay = <String, int>{};
    for (final s in rhythmRecent(history, now, days: 28)) {
      // Today's partial total must not bias the historical daily budget.
      if (s.day == rhythmDay(now)) {
        continue;
      }
      byDay.update(s.day, (v) => v + s.duration, ifAbsent: () => s.duration);
    }
    final totals = byDay.values.toList()..sort();
    if (totals.length < 5) {
      return OracleRoutine(null, totals.length, settings.cap);
    }
    final middle = totals.length ~/ 2;
    final median = totals.length.isOdd
        ? totals[middle]
        : ((totals[middle - 1] + totals[middle]) / 2).round();
    final adaptiveBudget = math.min(
      settings.cap,
      math.max(settings.duration, median),
    );
    return OracleRoutine(
      median,
      totals.length,
      settings.adaptive ? adaptiveBudget : settings.cap,
    );
  }
}

int? oracleDuration(OrganiserItem item) {
  if (!item.id.startsWith('rhythm-')) {
    return null;
  }
  final match = RegExp(r'RHYTHM duration: (\d+) min').firstMatch(item.details);
  final duration = match == null ? null : int.tryParse(match[1]!);
  return duration != null && duration > 0 && duration <= 360 ? duration : null;
}

class OracleDay {
  final DateTime date;
  final int budget,
      recordedMinutes,
      plannedMinutes,
      blockedMinutes,
      untimed,
      assumed,
      taskDue,
      goalDue;
  final List<RhythmSuggestion> suggestions;
  const OracleDay({
    required this.date,
    required this.budget,
    required this.recordedMinutes,
    required this.plannedMinutes,
    required this.blockedMinutes,
    required this.untimed,
    required this.assumed,
    required this.taskDue,
    required this.goalDue,
    required this.suggestions,
  });
  int get proposedMinutes => suggestions.fold(0, (sum, s) => sum + s.duration);
  int get remaining =>
      math.max(0, budget - recordedMinutes - plannedMinutes - proposedMinutes);
}

class OraclePlan {
  final OracleRoutine routine;
  final List<OracleDay> days;
  final int overdueTasks, overdueGoals;
  const OraclePlan(
    this.routine,
    this.days,
    this.overdueTasks,
    this.overdueGoals,
  );

  factory OraclePlan.build({
    required RhythmData history,
    required DateTime now,
    required OracleSettings settings,
    required Iterable<OrganiserItem> calendar,
    required Iterable<ScholarTask> tasks,
    required Iterable<HorizonGoal> goals,
  }) {
    if (!settings.valid) {
      throw ArgumentError('Invalid planning preferences');
    }
    final routine = OracleRoutine.from(history, now, settings);
    final today = rhythmDay(now);
    final dueTasks = tasks.where((t) => !t.done && t.due > 0).toList();
    String dueDay(ScholarTask t) =>
        rhythmDay(DateTime.fromMillisecondsSinceEpoch(t.due));
    final dueGoals = goals
        .where((g) => g.progress < 100 && g.deadline.isNotEmpty)
        .toList();
    final recent = RhythmData(
      sessions: rhythmRecent(history, now),
      feedback: history.feedback,
    );
    final completed = recent.sessions.where((s) => s.day == today);
    final existingIds = calendar.map((o) => o.id).toSet();
    final days = <OracleDay>[];
    for (var i = 0; i < 7; i++) {
      final date = DateTime(now.year, now.month, now.day + i);
      final key = rhythmDay(date);
      final rows = calendar
          .where((o) => o.scheduled && !o.done && o.date == key)
          .toList();
      final blocks = <RhythmBlock>[];
      var untimed = 0, assumed = 0, planned = 0;
      for (final item in rows) {
        final minute = chronosMinute(item.time);
        if (minute == null) {
          untimed++;
          continue;
        }
        final duration = oracleDuration(item);
        if (duration == null) {
          assumed++;
        } else {
          planned += duration;
        }
        blocks.add(RhythmBlock(minute, minute + (duration ?? 60)));
      }
      final tasksToday = dueTasks.where((t) => dueDay(t) == key).toList();
      for (final task in tasksToday) {
        final d = DateTime.fromMillisecondsSinceEpoch(task.due);
        final m = d.hour * 60 + d.minute;
        blocks.add(RhythmBlock(m - 15, m + 15));
      }
      final recorded = completed
          .where((s) => s.day == key)
          .fold<int>(0, (sum, s) => sum + s.duration);
      final free = chronosFree(
        earliest: settings.earliest,
        latest: settings.latest,
        blocked: blocks,
      );
      final blockedMinutes =
          settings.latest -
          settings.earliest -
          free.fold<int>(0, (sum, b) => sum + b.end - b.start);
      final padded = [
        for (final b in blocks)
          RhythmBlock(
            b.start - settings.breakMinutes,
            b.end + settings.breakMinutes,
          ),
      ];
      final slots = <RhythmSuggestion>[];
      var remaining = routine.budget - planned - recorded;
      // Unknown-time calendar commitments conservatively suppress suggestions.
      if (untimed == 0) {
        while (remaining >= settings.duration) {
          final available = rhythmRecommend(
            data: recent,
            now: now,
            date: date,
            category: settings.category,
            duration: settings.duration,
            earliest: settings.earliest,
            latest: settings.latest,
            blocked: padded,
          ).where((s) => !existingIds.contains(s.eventId)).toList();
          if (available.isEmpty) {
            break;
          }
          final slot = available.first;
          slots.add(slot);
          padded.add(
            RhythmBlock(
              slot.minute - settings.breakMinutes,
              slot.minute + slot.duration + settings.breakMinutes,
            ),
          );
          remaining -= slot.duration;
        }
      }
      slots.sort((a, b) => a.minute.compareTo(b.minute));
      days.add(
        OracleDay(
          date: date,
          budget: routine.budget,
          recordedMinutes: recorded,
          plannedMinutes: planned,
          blockedMinutes: blockedMinutes,
          untimed: untimed,
          assumed: assumed,
          taskDue: tasksToday.length,
          goalDue: dueGoals.where((g) => g.deadline == key).length,
          suggestions: slots,
        ),
      );
    }
    return OraclePlan(
      routine,
      days,
      dueTasks.where((t) => dueDay(t).compareTo(today) < 0).length,
      dueGoals.where((g) => g.deadline.compareTo(today) < 0).length,
    );
  }
  int get proposedMinutes =>
      days.fold(0, (sum, day) => sum + day.proposedMinutes);
  int get proposedSessions =>
      days.fold(0, (sum, day) => sum + day.suggestions.length);
  bool contains(RhythmSuggestion candidate) => days.any(
    (day) => day.suggestions.any(
      (s) => s.key == candidate.key && s.duration == candidate.duration,
    ),
  );
}
