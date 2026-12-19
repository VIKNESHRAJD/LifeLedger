import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

const rhythmCategories = ['Study', 'Research', 'Work', 'Reading', 'Personal'];
const rhythmDurations = [25, 45, 60, 90];
String rhythmDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime rhythmDate(String day) {
  final d = DateTime.tryParse(day);
  if (d == null || rhythmDay(d) != day) {
    throw const FormatException('Invalid day');
  }
  return DateTime(d.year, d.month, d.day);
}

DateTime rhythmAt(String day, int minute) {
  final d = rhythmDate(day);
  return DateTime(d.year, d.month, d.day, minute ~/ 60, minute % 60);
}

String rhythmTime(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
String rhythmId() => List.generate(
  16,
  (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();

class RhythmSession {
  final String id, day, category;
  final int minute, duration, focus;
  const RhythmSession({
    required this.id,
    required this.day,
    required this.category,
    required this.minute,
    required this.duration,
    required this.focus,
  });
  Map<String, Object> toJson() => {
    'id': id,
    'day': day,
    'category': category,
    'minute': minute,
    'duration': duration,
    'focus': focus,
  };
  factory RhythmSession.fromJson(Map<String, dynamic> j) {
    final s = RhythmSession(
      id: j['id'] as String,
      day: j['day'] as String,
      category: j['category'] as String,
      minute: j['minute'] as int,
      duration: j['duration'] as int,
      focus: j['focus'] as int,
    );
    rhythmDate(s.day);
    if (s.id.isEmpty ||
        !rhythmCategories.contains(s.category) ||
        s.minute < 0 ||
        s.minute >= 1440 ||
        s.duration < 1 ||
        s.duration > 360 ||
        s.minute + s.duration > 1440 ||
        s.focus < 1 ||
        s.focus > 5) {
      throw const FormatException('Invalid focus session');
    }
    return s;
  }
}

class RhythmFeedback {
  final String day, category, status;
  final int minute, duration;
  const RhythmFeedback({
    required this.day,
    required this.category,
    required this.status,
    required this.minute,
    required this.duration,
  });
  String get key => '$day-$minute-$category';
  Map<String, Object> toJson() => {
    'day': day,
    'category': category,
    'status': status,
    'minute': minute,
    'duration': duration,
  };
  factory RhythmFeedback.fromJson(Map<String, dynamic> j) {
    final f = RhythmFeedback(
      day: j['day'] as String,
      category: j['category'] as String,
      status: j['status'] as String,
      minute: j['minute'] as int,
      duration: j['duration'] as int,
    );
    rhythmDate(f.day);
    if (!rhythmCategories.contains(f.category) ||
        !['Accepted', 'Skipped'].contains(f.status) ||
        f.minute < 0 ||
        f.minute >= 1440 ||
        !rhythmDurations.contains(f.duration) ||
        f.minute + f.duration > 1440) {
      throw const FormatException('Invalid feedback');
    }
    return f;
  }
}

class RhythmData {
  final List<RhythmSession> sessions;
  final List<RhythmFeedback> feedback;
  const RhythmData({this.sessions = const [], this.feedback = const []});
  RhythmData add(RhythmSession value) => RhythmData(
    sessions: [...sessions.where((s) => s.id != value.id), value],
    feedback: feedback,
  );
  RhythmData remove(String id) => RhythmData(
    sessions: sessions.where((s) => s.id != id).toList(),
    feedback: feedback,
  );
  RhythmData respond(RhythmFeedback value) => RhythmData(
    sessions: sessions,
    feedback: [...feedback.where((f) => f.key != value.key), value],
  );
  String encode() => jsonEncode({
    'version': 1,
    'sessions': sessions.map((s) => s.toJson()).toList(),
    'feedback': feedback.map((f) => f.toJson()).toList(),
  });
  factory RhythmData.decode(String raw) {
    final j = jsonDecode(raw);
    if (j is! Map<String, dynamic> || j['version'] != 1) {
      throw const FormatException('Unsupported Rhythm data');
    }
    final s = (j['sessions'] as List<dynamic>)
        .map((e) => RhythmSession.fromJson(e as Map<String, dynamic>))
        .toList();
    final f = (j['feedback'] as List<dynamic>)
        .map((e) => RhythmFeedback.fromJson(e as Map<String, dynamic>))
        .toList();
    if (s.map((e) => e.id).toSet().length != s.length ||
        f.map((e) => e.key).toSet().length != f.length) {
      throw const FormatException('Duplicate records');
    }
    return RhythmData(sessions: s, feedback: f);
  }
}

class RhythmStore {
  final File file;
  RhythmStore(this.file);
  static const limit = 4 * 1024 * 1024;
  static Future<RhythmStore> open() async {
    final dir = await getApplicationSupportDirectory();
    return RhythmStore(File('${dir.path}/rhythm-v1.json'));
  }

  Future<RhythmData> read() async {
    if (!await file.exists()) {
      return const RhythmData();
    }
    if (await file.length() > limit) {
      throw const FormatException('Rhythm file is too large');
    }
    return RhythmData.decode(await file.readAsString());
  }

  Future<void> save(RhythmData data) async {
    final bytes = utf8.encode(data.encode());
    if (bytes.length > limit) {
      throw const FormatException('Rhythm storage limit reached');
    }
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  }
}

class RhythmBlock {
  final int start, end;
  const RhythmBlock(this.start, this.end);
  bool overlaps(int minute, int duration) =>
      minute < end && minute + duration > start;
}

class RhythmSuggestion {
  final String day, category;
  final int minute, duration, evidence, days;
  final double score;
  const RhythmSuggestion({
    required this.day,
    required this.category,
    required this.minute,
    required this.duration,
    required this.evidence,
    required this.days,
    required this.score,
  });
  String get key => '$day-$minute-$category';
  bool get learned => evidence >= 3 && days >= 2;
  String get eventId => 'rhythm-$key';
}

List<RhythmSession> rhythmRecent(
  RhythmData data,
  DateTime now, {
  int days = 60,
}) {
  final today = DateTime.utc(now.year, now.month, now.day);
  final cutoff = rhythmDay(today.subtract(Duration(days: days - 1)));
  return data.sessions
      .where(
        (s) =>
            s.day.compareTo(cutoff) >= 0 &&
            !rhythmAt(s.day, s.minute + s.duration).isAfter(now),
      )
      .toList();
}

/// Frequency of observed, completed focus sessions; not phone activity surveillance.
/// Score is a heuristic, not a probability or measured cognitive performance.
List<RhythmSuggestion> rhythmRecommend({
  required RhythmData data,
  required DateTime now,
  required DateTime date,
  required String category,
  required int duration,
  required int earliest,
  required int latest,
  required List<RhythmBlock> blocked,
}) {
  final day = rhythmDay(date);
  final recent = rhythmRecent(
    data,
    now,
  ).where((s) => s.category == category).toList();
  final choices = <RhythmSuggestion>[];
  for (var minute = earliest; minute + duration <= latest; minute += 30) {
    if (!rhythmAt(day, minute).isAfter(now) ||
        blocked.any((b) => b.overlaps(minute, duration))) {
      continue;
    }
    if (data.feedback.any((f) => f.key == '$day-$minute-$category')) {
      continue;
    }
    final nearby = recent
        .where((s) => (s.minute - minute).abs() <= 60)
        .toList();
    final distinct = nearby.map((s) => s.day).toSet().length;
    double score = 0;
    for (final s in nearby) {
      final age = DateTime.utc(now.year, now.month, now.day)
          .difference(
            DateTime.utc(
              rhythmDate(s.day).year,
              rhythmDate(s.day).month,
              rhythmDate(s.day).day,
            ),
          )
          .inDays;
      final recency = 1 / (1 + age / 21);
      final distance = 1 - (s.minute - minute).abs() / 120;
      final weekday = rhythmDate(s.day).weekday == date.weekday ? 1.25 : 1.0;
      score +=
          recency *
          distance *
          weekday *
          (0.5 + s.focus / 5) *
          min(1.0, s.duration / duration);
    }
    final learned = nearby.length >= 3 && distinct >= 2;
    // A starter suggestion is deliberately not labelled as a learned preference.
    if (!learned) {
      score = 0;
    }
    final since = rhythmDay(DateTime.utc(now.year, now.month, now.day - 59));
    for (final f in data.feedback.where(
      (f) =>
          f.category == category &&
          f.day.compareTo(since) >= 0 &&
          (f.minute - minute).abs() <= 30,
    )) {
      score += f.status == 'Accepted' ? .25 : -.45;
    }
    choices.add(
      RhythmSuggestion(
        day: day,
        category: category,
        minute: minute,
        duration: duration,
        evidence: nearby.length,
        days: distinct,
        score: score,
      ),
    );
  }
  choices.sort((a, b) {
    if (a.learned != b.learned) {
      return a.learned ? -1 : 1;
    }
    final score = b.score.compareTo(a.score);
    return score != 0 ? score : a.minute.compareTo(b.minute);
  });
  // Offer distinct alternatives rather than three nearly identical times.
  final results = <RhythmSuggestion>[];
  for (final slot in choices) {
    if (results.every(
      (r) => (r.minute - slot.minute).abs() >= max(60, duration),
    )) {
      results.add(slot);
    }
    if (results.length == 3) {
      break;
    }
  }
  return results;
}

List<int> rhythmWeeklyMinutes(RhythmData data, DateTime now) {
  final recent = rhythmRecent(data, now, days: 7);
  final utc = DateTime.utc(now.year, now.month, now.day);
  return List.generate(7, (i) {
    final day = rhythmDay(utc.subtract(Duration(days: 6 - i)));
    return recent
        .where((s) => s.day == day)
        .fold<int>(0, (sum, s) => sum + s.duration);
  });
}
