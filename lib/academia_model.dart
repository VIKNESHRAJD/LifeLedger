import 'dart:convert';
import 'dart:math' as math;

const academicKinds = [
  'Semester',
  'Subject',
  'Note',
  'Syllabus',
  'Exam',
  'Assignment',
  'Flashcard',
  'Grade',
  'Project',
  'Reference',
  'PDF',
];
const academiaPdfLimit = 4 * 1024 * 1024;
String academicDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime academicDate(String s) {
  final d = DateTime.tryParse(s);
  if (d == null || academicDay(d) != s) {
    throw const FormatException('Invalid date');
  }
  return DateTime.utc(d.year, d.month, d.day);
}

class AcademicRecord {
  final String id, kind, title, subject, semester, body, date, file;
  final bool done;
  final double credits, marks, maximum, grade, ease;
  final int reviews, interval;
  const AcademicRecord({
    required this.id,
    required this.kind,
    required this.title,
    this.subject = '',
    this.semester = '',
    this.body = '',
    this.date = '',
    this.file = '',
    this.done = false,
    this.credits = 0,
    this.marks = 0,
    this.maximum = 0,
    this.grade = 0,
    this.ease = 2.5,
    this.reviews = 0,
    this.interval = 0,
  });
  Map<String, Object> toMap() => {
    'id': id,
    'kind': kind,
    'title': title,
    'subject': subject,
    'semester': semester,
    'body': body,
    'date': date,
    'file': file,
    'done': done,
    'credits': credits,
    'marks': marks,
    'maximum': maximum,
    'grade': grade,
    'ease': ease,
    'reviews': reviews,
    'interval': interval,
  };
  factory AcademicRecord.fromMap(Map<String, dynamic> m) {
    String str(String key, int limit) {
      final v = m[key];
      if (v is! String || v.length > limit) {
        throw const FormatException('Invalid academic text');
      }
      return v;
    }

    double number(String key, double max) {
      final v = m[key];
      if (v is! num || !v.isFinite || v < 0 || v > max) {
        throw const FormatException('Invalid academic number');
      }
      return v.toDouble();
    }

    final r = AcademicRecord(
      id: str('id', 80),
      kind: str('kind', 20),
      title: str('title', 200),
      subject: str('subject', 200),
      semester: str('semester', 200),
      body: str('body', 24000),
      date: str('date', 10),
      file: str('file', (academiaPdfLimit * 4 / 3).ceil() + 4),
      done: m['done'] as bool,
      credits: number('credits', 100),
      marks: number('marks', 100000),
      maximum: number('maximum', 100000),
      grade: number('grade', 10),
      ease: number('ease', 100),
      reviews: m['reviews'] as int,
      interval: m['interval'] as int,
    );
    if (r.id.isEmpty ||
        r.title.trim().isEmpty ||
        !academicKinds.contains(r.kind) ||
        r.marks > r.maximum ||
        r.ease < 1.3 ||
        r.reviews < 0 ||
        r.interval < 0 ||
        r.interval > 36500 ||
        (r.kind == 'Grade' && (r.maximum <= 0 || r.credits <= 0))) {
      throw const FormatException('Invalid academic record');
    }
    if (r.date.isNotEmpty) {
      academicDate(r.date);
    }
    if (['Exam', 'Assignment', 'Flashcard'].contains(r.kind) &&
        r.date.isEmpty) {
      throw const FormatException('A due date is required');
    }
    if (r.kind == 'PDF') {
      final b = base64Decode(r.file);
      if (b.length < 5 ||
          b.length > academiaPdfLimit ||
          ascii.decode(b.take(5).toList(), allowInvalid: true) != '%PDF-') {
        throw const FormatException('Invalid PDF');
      }
    } else if (r.file.isNotEmpty) {
      throw const FormatException('Unexpected attachment');
    }
    return r;
  }
  AcademicRecord update(Map<String, Object> fields) =>
      AcademicRecord.fromMap({...toMap(), ...fields});
  AcademicRecord review(int quality, DateTime today) {
    if (kind != 'Flashcard' || quality < 0 || quality > 5) {
      throw ArgumentError('Invalid review');
    }
    final nextEase = math.max(
      1.3,
      ease + 0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02),
    );
    final nextReviews = quality < 3 ? 0 : reviews + 1;
    final nextInterval = quality < 3 || nextReviews == 1
        ? 1
        : nextReviews == 2
        ? 6
        : (interval * nextEase).round().clamp(1, 36500).toInt();
    return update({
      'ease': nextEase,
      'reviews': nextReviews,
      'interval': nextInterval,
      'date': academicDay(
        DateTime.utc(today.year, today.month, today.day + nextInterval),
      ),
    });
  }
}

class AcademiaData {
  final List<AcademicRecord> records;
  final List<String> activity;
  const AcademiaData({this.records = const [], this.activity = const []});
  String encode() => jsonEncode({
    'format': 'LifeLedgerAcademia',
    'version': 1,
    'records': records.map((r) => r.toMap()).toList(),
    'activity': activity,
  });
  factory AcademiaData.decode(String raw) {
    if (utf8.encode(raw).length > 8 * 1024 * 1024) {
      throw const FormatException('Academic archive too large');
    }
    final m = jsonDecode(raw) as Map<String, dynamic>;
    if (m['format'] != 'LifeLedgerAcademia' || m['version'] != 1) {
      throw const FormatException('Not an academic archive');
    }
    final rows = m['records'] as List;
    if (rows.length > 2000) {
      throw const FormatException('Too many records');
    }
    final records = rows
        .map((r) => AcademicRecord.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
    if (records.map((r) => r.id).toSet().length != records.length ||
        records
                .where((r) => r.kind == 'PDF')
                .fold<int>(0, (n, r) => n + base64Decode(r.file).length) >
            academiaPdfLimit) {
      throw const FormatException(
        'Duplicate records or PDF storage limit exceeded',
      );
    }
    final events = (m['activity'] as List).cast<String>();
    if (events.length > 100 || events.any((e) => e.length > 100)) {
      throw const FormatException('Invalid history');
    }
    return AcademiaData(records: records, activity: events);
  }
  AcademiaData event(String event) => AcademiaData(
    records: records,
    activity: [
      '${DateTime.now().toIso8601String().substring(0, 19)} · $event',
      ...activity.take(99),
    ],
  );
  AcademiaData put(AcademicRecord row) => AcademiaData(
    records: [...records.where((r) => r.id != row.id), row],
    activity: activity,
  ).event('Record saved');
  AcademiaData remove(String id) => AcademiaData(
    records: records.where((r) => r.id != id).toList(),
    activity: activity,
  ).event('Record removed');
  List<AcademicRecord> of(String kind) =>
      records.where((r) => r.kind == kind).toList();
  List<AcademicRecord> due(DateTime today) =>
      records
          .where(
            (r) =>
                ['Exam', 'Assignment', 'Flashcard'].contains(r.kind) &&
                !r.done &&
                r.date.isNotEmpty &&
                r.date.compareTo(academicDay(today)) <= 0,
          )
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  List<AcademicRecord> revision(DateTime today) =>
      records
          .where(
            (r) =>
                ['Exam', 'Assignment', 'Flashcard'].contains(r.kind) &&
                !r.done &&
                r.date.isNotEmpty &&
                r.date.compareTo(
                      academicDay(
                        DateTime(today.year, today.month, today.day + 7),
                      ),
                    ) <=
                    0,
          )
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  double? gpa(Iterable<AcademicRecord> rows) {
    final grades = rows.where((r) => r.kind == 'Grade');
    final credits = grades.fold<double>(0, (n, r) => n + r.credits);
    return credits <= 0
        ? null
        : grades.fold<double>(0, (n, r) => n + r.credits * r.grade) / credits;
  }

  double? percentage(Iterable<AcademicRecord> rows) {
    final grades = rows.where((r) => r.kind == 'Grade');
    final total = grades.fold<double>(0, (n, r) => n + r.maximum);
    return total <= 0
        ? null
        : 100 * grades.fold<double>(0, (n, r) => n + r.marks) / total;
  }
}
