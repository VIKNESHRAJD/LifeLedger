import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/chronos_adaptive_model.dart';
import 'package:vikneshrajd/chronos_adaptive_store.dart';

const prefs = ChronoPrefs(
  cap: 90,
  earliest: 480,
  latest: 720,
  block: 30,
  rest: 15,
  adaptive: false,
);
final now = DateTime(2026, 12, 19, 7);
const a = ChronoWork('a', 'Statistics', 'Study', '2026-12-25', 180);
const exam = ChronoWork('b', 'Exam', 'Exam', '2026-12-21', 90);
ChronoPlan build(
  ChronoData d, {
  List<ChronoInterval> blocked = const [],
  List<ChronoInterval> focus = const [],
  Set<String> untimed = const {},
}) => ChronoPlan.build(
  data: d,
  now: now,
  calendar: blocked,
  focus: focus,
  untimed: untimed,
);
void main() {
  test('strict date cannot silently normalize', () {
    expect(() => chronoDate('2026-02-30'), throwsFormatException);
    expect(chronoDay(chronoDate('2026-12-19')), '2026-12-19');
  });
  test('cold start does not claim productive hour', () {
    final p = build(const ChronoData(work: [a], prefs: prefs));
    expect(p.routine.bestHour, isNull);
    expect(p.routine.budget, 90);
  });
  test(
    'routine learns only distinct prior completed days and removes overlaps',
    () {
      final rows = <ChronoInterval>[];
      for (var i = 1; i <= 5; i++) {
        final day = chronoDay(chronoPlus(now, -i));
        rows.addAll([
          ChronoInterval(day, 540, 600),
          ChronoInterval(day, 570, 600),
        ]);
      }
      rows.add(const ChronoInterval('2026-12-19', 780, 900));
      final routine = ChronoRoutine.analyse(
        rows,
        const ChronoPrefs(cap: 120),
        now,
      );
      expect(routine.days, 5);
      expect(routine.budget, 60);
      expect(routine.bestHour, 9);
      expect(routine.hours[9], 300);
    },
  );
  test('daily budget and break spacing respected', () {
    final p = build(const ChronoData(work: [a, exam], prefs: prefs));
    for (final day in p.suggestions.map((s) => s.day).toSet()) {
      final rows = p.suggestions.where((s) => s.day == day).toList();
      expect(
        rows.fold<int>(0, (n, s) => n + s.duration),
        lessThanOrEqualTo(90),
      );
      for (var i = 1; i < rows.length; i++) {
        expect(
          rows[i].minute,
          greaterThanOrEqualTo(rows[i - 1].minute + rows[i - 1].duration + 15),
        );
      }
    }
  });
  test('exam sessions finish before exam date', () {
    final p = build(const ChronoData(work: [exam], prefs: prefs));
    expect(p.suggestions, isNotEmpty);
    expect(p.suggestions.every((s) => s.day.compareTo(exam.due) < 0), isTrue);
  });
  test('busy blocks and untimed days guard placement', () {
    final p = build(
      const ChronoData(work: [a], prefs: prefs),
      blocked: [const ChronoInterval('2026-12-19', 480, 720)],
      untimed: {'2026-12-20'},
    );
    expect(
      p.suggestions.any((s) => ['2026-12-19', '2026-12-20'].contains(s.day)),
      isFalse,
    );
  });
  test('proposals do not mutate data and spread study across days', () {
    const d = ChronoData(work: [a], prefs: prefs);
    final before = d.encode(), p = build(d);
    expect(d.encode(), before);
    expect(p.suggestions.map((s) => s.day).toSet().length, greaterThan(1));
    expect(p.suggestions.fold<int>(0, (n, s) => n + s.duration), 180);
  });
  test('approved blocks reserve work and count toward budget', () {
    const block = ChronoSlot(
      '0123456789abcdef0123456789abcdef',
      'a',
      '2026-12-19',
      480,
      60,
    );
    final d = const ChronoData(work: [a], prefs: prefs, slots: [block]);
    expect(d.remaining(a), 120);
    final p = build(d);
    expect(
      p.suggestions
          .where((s) => s.day == block.day)
          .fold<int>(0, (n, s) => n + s.duration),
      lessThanOrEqualTo(30),
    );
    expect(
      p.suggestions.fold<int>(0, (n, s) => n + s.duration),
      lessThanOrEqualTo(120),
    );
  });
  test('postponement releases effort and logs count', () {
    const slot = ChronoSlot(
      '0123456789abcdef0123456789abcdef',
      'a',
      '2026-12-19',
      480,
      60,
    );
    final d = const ChronoData(
      work: [a],
      slots: [slot],
    ).putSlot(slot.finish('Postponed'));
    expect(d.delays(a.id), 1);
    expect(d.reserved(a.id), 0);
    expect(d.remaining(a), 180);
  });
  test('completed duration is actual time, not planned time', () {
    const slot = ChronoSlot(
      '0123456789abcdef0123456789abcdef',
      'a',
      '2026-12-18',
      480,
      60,
    );
    final done = slot.finish(
      'Completed',
      start: DateTime(2026, 12, 18, 10).millisecondsSinceEpoch,
      minutes: 45,
    );
    final d = ChronoData(work: [a], slots: [done]);
    expect(d.completed(a.id), 45);
    expect(d.remaining(a), 135);
    expect(chronoActual(d, now).single.start, 600);
    expect(ChronoData.decode(d.encode()).encode(), d.encode());
  });
  test('past times and missed deadlines not auto-shifted', () {
    const old = ChronoWork('old', 'Past exam', 'Exam', '2026-12-19', 60);
    final d = const ChronoData(work: [a, old], prefs: prefs);
    final p = ChronoPlan.build(
      data: d,
      now: DateTime(2026, 12, 19, 10, 1),
      calendar: [],
      focus: [],
    );
    expect(p.overdue, 1);
    expect(p.suggestions.any((s) => s.workId == 'old'), isFalse);
    expect(
      p.suggestions
          .where((s) => s.day == '2026-12-19')
          .every((s) => s.minute >= 615),
      isTrue,
    );
  });
  test('corrupt and dangling archive rejected', () {
    final json = jsonDecode(const ChronoData(work: [a]).encode()) as Map;
    json['slots'] = [
      const ChronoSlot(
        '0123456789abcdef0123456789abcdef',
        'missing',
        '2026-12-19',
        480,
        30,
      ).toJson(),
    ];
    expect(() => ChronoData.decode(jsonEncode(json)), throwsFormatException);
  });
  test('repository refuses stale write and preserves data', () async {
    final dir = await Directory.systemTemp.createTemp('chronos-test');
    try {
      final r = ChronoRepository(File('${dir.path}/planner.json'));
      final empty = await r.read();
      const next = ChronoData(work: [a]);
      await r.save(next, empty.encode());
      await expectLater(
        r.save(const ChronoData(work: [exam]), empty.encode()),
        throwsFormatException,
      );
      expect((await r.read()).work.single.id, 'a');
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
