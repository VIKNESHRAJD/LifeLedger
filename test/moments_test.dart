import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/moments_store.dart';

void main() {
  test('Date keys are local calendar dates', () {
    expect(momentDay(DateTime(2026, 1, 2, 23)), '2026-01-02');
  });
  test('One entry per calendar day; edits replace rather than duplicate', () {
    const old = MomentEntry(day: '2026-12-16', title: 'Old');
    final data = const MomentsData(entries: [old])
        .upsert(const MomentEntry(day: '2026-12-16', title: 'New', mood: 3));
    expect(data.entries.length, 1);
    expect(data.onDay('2026-12-16')?.title, 'New');
    expect(data.onDay('2026-12-15'), isNull);
  });
  test('Round trip preserves mood, image, gratitude, tags and favorites', () {
    const item = MomentEntry(
      day: '2026-12-17',
      title: 'Research',
      journal: 'Finished a notebook',
      highlight: 'New result',
      gratitude: 'Friends',
      mood: 4,
      favorite: true,
      image: 'YWJj',
      tags: ['NIT', 'study'],
    );
    final restored = MomentsData.decode(
      const MomentsData(entries: [item]).encode(),
    ).entries.single;
    expect(restored.toJson(), item.toJson());
  });
  test('Search, month and favorite filters', () {
    const data = MomentsData(
      entries: [
        MomentEntry(day: '2026-12-17', title: 'Research', favorite: true),
        MomentEntry(day: '2026-12-16', tags: ['RESEARCH']),
        MomentEntry(day: '2026-11-01', title: 'Research'),
      ],
    );
    expect(data.visible(query: 'research', month: '2026-12').length, 2);
    expect(
      data.visible(query: 'research', favorites: true).single.day,
      '2026-12-17',
    );
    expect(data.remove('2026-12-17').entries.length, 2);
  });
  test('Seven day mood series keeps missing days unscored', () {
    const d = MomentsData(entries: [MomentEntry(day: '2026-12-16', mood: 3)]);
    expect(d.recentMoods(DateTime(2026, 12, 17)), [-1, -1, -1, -1, -1, 3, -1]);
  });
  test('Streak across month boundary and unlogged today', () {
    const d = MomentsData(
      entries: [
        MomentEntry(day: '2026-11-30', mood: 0),
        MomentEntry(day: '2026-12-01', title: 'hello'),
      ],
    );
    expect(d.streak(DateTime(2026, 12, 2)), 2);
    expect(d.streak(DateTime(2026, 12, 3)), 0);
  });
  test('Corrupted journal is not treated as an empty journal', () {
    expect(
      () => MomentsData.decode('{"version":99,"entries":[]}'),
      throwsFormatException,
    );
    expect(
      () => MomentEntry.fromJson(
        const MomentEntry(day: '2026-02-31', mood: 3).toJson(),
      ),
      throwsFormatException,
    );
  });
  test('Store round trip and corrupt file remains on disk', () async {
    final directory = await Directory.systemTemp.createTemp('moments-test-');
    try {
      final store = MomentsStore(File('${directory.path}/journal.json'));
      expect((await store.read()).entries, isEmpty);
      await store.save(
        const MomentsData(entries: [MomentEntry(day: '2026-12-17', mood: 2)]),
      );
      expect((await store.read()).entries.single.mood, 2);
      await store.file.writeAsString('broken');
      await expectLater(store.read(), throwsFormatException);
      expect(await store.file.readAsString(), 'broken');
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
