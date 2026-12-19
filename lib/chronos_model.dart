import 'dart:math' as math;

import 'rhythm_model.dart';

int? chronosMinute(String time) {
  final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(time);
  if (match == null) {
    return null;
  }
  final hour = int.parse(match[1]!), minute = int.parse(match[2]!);
  return hour < 24 && minute < 60 ? hour * 60 + minute : null;
}

List<RhythmBlock> chronosFree({
  required int earliest,
  required int latest,
  required List<RhythmBlock> blocked,
}) {
  if (earliest < 0 || latest > 1440 || earliest >= latest) {
    return [];
  }
  final sorted =
      blocked
          .where((b) => b.start < b.end && b.end > earliest && b.start < latest)
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
  final result = <RhythmBlock>[];
  var cursor = earliest;
  for (final block in sorted) {
    final start = math.max(earliest, block.start);
    if (start > cursor) {
      result.add(RhythmBlock(cursor, start));
    }
    cursor = math.max(cursor, math.min(latest, block.end));
  }
  if (cursor < latest) {
    result.add(RhythmBlock(cursor, latest));
  }
  return result;
}

class ChronosDay {
  final DateTime date;
  final int minutes, sessions;
  const ChronosDay(this.date, this.minutes, this.sessions);
}

List<ChronosDay> chronosDays(RhythmData data, DateTime now, int count) {
  if (count < 1 || count > 366) {
    throw ArgumentError.value(count);
  }
  final rows = rhythmRecent(data, now, days: count);
  final byDay = <String, List<RhythmSession>>{};
  for (final session in rows) {
    byDay.putIfAbsent(session.day, () => []).add(session);
  }
  return List.generate(count, (i) {
    final day = DateTime(now.year, now.month, now.day - count + 1 + i);
    final sessions = byDay[rhythmDay(day)] ?? const <RhythmSession>[];
    return ChronosDay(
      day,
      sessions.fold<int>(0, (sum, s) => sum + s.duration),
      sessions.length,
    );
  });
}

Map<String, int> chronosCategories(RhythmData data, DateTime now, int count) {
  final totals = <String, int>{};
  for (final row in rhythmRecent(data, now, days: count)) {
    totals.update(
      row.category,
      (v) => v + row.duration,
      ifAbsent: () => row.duration,
    );
  }
  return Map.fromEntries(
    totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
  );
}

String chronosClock(int seconds) {
  final safe = math.max(0, seconds);
  return '${(safe ~/ 60).toString().padLeft(2, '0')}:${(safe % 60).toString().padLeft(2, '0')}';
}

int chronosRemaining(DateTime end, DateTime now, int totalSeconds) =>
    ((end.difference(now).inMilliseconds + 999) ~/ 1000)
        .clamp(0, totalSeconds)
        .toInt();

bool chronosCanStart(DateTime start, int minutes) {
  if (!rhythmDurations.contains(minutes)) {
    return false;
  }
  return rhythmDay(start) == rhythmDay(start.add(Duration(minutes: minutes)));
}

List<RhythmSuggestion> chronosWeek({
  required RhythmData data,
  required DateTime now,
  required DateTime start,
  required String category,
  required int duration,
  required int earliest,
  required int latest,
  required List<RhythmBlock> Function(String day) blocked,
}) {
  final result = <RhythmSuggestion>[];
  for (var i = 0; i < 7; i++) {
    final date = DateTime(start.year, start.month, start.day + i);
    final slots = rhythmRecommend(
      data: data,
      now: now,
      date: date,
      category: category,
      duration: duration,
      earliest: earliest,
      latest: latest,
      blocked: blocked(rhythmDay(date)),
    );
    if (slots.isNotEmpty) {
      result.add(slots.first);
    }
  }
  return result;
}
