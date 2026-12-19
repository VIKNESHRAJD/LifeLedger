import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/rhythm_model.dart';

void main() {
  final now = DateTime(2026, 12, 17, 12), tomorrow = DateTime(2026, 12, 18);
  const history = RhythmData(
    sessions: [
      RhythmSession(
        id: 'a',
        day: '2026-12-14',
        category: 'Study',
        minute: 540,
        duration: 45,
        focus: 5,
      ),
      RhythmSession(
        id: 'b',
        day: '2026-12-15',
        category: 'Study',
        minute: 540,
        duration: 60,
        focus: 4,
      ),
      RhythmSession(
        id: 'c',
        day: '2026-12-16',
        category: 'Study',
        minute: 540,
        duration: 45,
        focus: 5,
      ),
    ],
  );
  List<RhythmSuggestion> suggest(
    RhythmData data, {
    List<RhythmBlock> blocked = const [],
    DateTime? date,
    String category = 'Study',
  }) => rhythmRecommend(
    data: data,
    now: now,
    date: date ?? tomorrow,
    category: category,
    duration: 45,
    earliest: 420,
    latest: 1320,
    blocked: blocked,
  );
  test('cold start is labelled starter, not learned', () {
    final result = suggest(const RhythmData());
    expect(result, isNotEmpty);
    expect(result.every((s) => !s.learned), isTrue);
    expect(result.first.minute, 420);
  });
  test('repeated observations learn the actual recorded hour', () {
    final result = suggest(history);
    expect(result.first.learned, isTrue);
    expect(result.first.minute, 540);
    expect(result.first.evidence, 3);
    expect(result.first.days, 3);
    expect(
      suggest(history, category: 'Research').every((s) => !s.learned),
      isTrue,
    );
  });
  test('blocks and elapsed time are excluded', () {
    const block = RhythmBlock(480, 660);
    final result = suggest(history, blocked: const [block]);
    expect(result.every((s) => !block.overlaps(s.minute, s.duration)), isTrue);
    expect(suggest(history, date: now).every((s) => s.minute > 720), isTrue);
  });
  test('skip removes an exact suggestion and feedback is persisted', () {
    final first = suggest(history).first;
    final next = history.respond(
      RhythmFeedback(
        day: first.day,
        category: first.category,
        status: 'Skipped',
        minute: first.minute,
        duration: first.duration,
      ),
    );
    expect(suggest(next).any((s) => s.key == first.key), isFalse);
    expect(RhythmData.decode(next.encode()).feedback.single.status, 'Skipped');
    expect(next.respond(next.feedback.single).feedback.length, 1);
  });
  test('three observations in one day are insufficient', () {
    const sameDay = RhythmData(
      sessions: [
        RhythmSession(
          id: 'a',
          day: '2026-12-16',
          category: 'Study',
          minute: 510,
          duration: 5,
          focus: 3,
        ),
        RhythmSession(
          id: 'b',
          day: '2026-12-16',
          category: 'Study',
          minute: 540,
          duration: 5,
          focus: 3,
        ),
        RhythmSession(
          id: 'c',
          day: '2026-12-16',
          category: 'Study',
          minute: 570,
          duration: 5,
          focus: 3,
        ),
      ],
    );
    expect(suggest(sameDay).every((s) => !s.learned), isTrue);
  });
  test('weekly total and old/future observation filtering', () {
    final more = history
        .add(
          const RhythmSession(
            id: 'old',
            day: '2026-08-01',
            category: 'Study',
            minute: 540,
            duration: 45,
            focus: 3,
          ),
        )
        .add(
          const RhythmSession(
            id: 'future',
            day: '2026-12-18',
            category: 'Study',
            minute: 540,
            duration: 45,
            focus: 3,
          ),
        );
    expect(rhythmRecent(more, now).length, 3);
    expect(rhythmWeeklyMinutes(more, now).fold<int>(0, (a, b) => a + b), 150);
    expect(RhythmData.decode(more.encode()).sessions.length, 5);
  });
  test('storage round trip and corrupt source preserved', () async {
    final dir = await Directory.systemTemp.createTemp('rhythm-test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/rhythm.json');
    final store = RhythmStore(file);
    expect((await store.read()).sessions, isEmpty);
    await store.save(history);
    expect((await RhythmStore(file).read()).encode(), history.encode());
    await file.writeAsString('bad');
    await expectLater(store.read(), throwsFormatException);
    expect(await file.readAsString(), 'bad');
  });
}
