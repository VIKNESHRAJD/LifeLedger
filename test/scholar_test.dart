import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/scholar_store.dart';
import 'package:vikneshrajd/scholar_page.dart';
import 'package:vikneshrajd/nocturne_theme.dart';

void main() {
  test('New notes use independent IDs', () {
    expect(ScholarNote.fresh().id, isNot(ScholarNote.fresh().id));
  });
  test('Notes preserve attachments, folder, formatting and preferences', () {
    final n = ScholarNote.fresh().copyWith(
      title: 'ML',
      body: '# PCA\n**Important**',
      folder: 'Semester 2',
      paper: 'Sky',
      image: 'aGVsbG8=',
      strokes: [
        [4278190080.0, 3, 0.5, 0.7],
      ],
    );
    final d = ScholarData(
      notes: [n],
      prefs: const ScholarPrefs(font: 'Serif', size: 22, layout: 'List'),
    );
    final restored = ScholarData.decode(d.encode());
    expect(restored.notes.single.toJson(), n.toJson());
    expect(restored.prefs.font, 'Serif');
    expect(restored.prefs.size, 22);
    expect(restored.prefs.layout, 'List');
  });
  test('Search is case insensitive and pins are first', () {
    final n = ScholarNote.fresh().copyWith(title: 'Data science', pinned: true);
    final b = ScholarNote.fresh().copyWith(body: 'DATA SCIENCE');
    final d = ScholarData(notes: [b, n]);
    expect(d.visible(query: 'data').first.id, n.id);
    expect(d.visible(query: 'unknown'), isEmpty);
  });
  test('Trash and folders are isolated', () {
    final a = ScholarNote.fresh().copyWith(title: 'A', folder: 'DS');
    final b = ScholarNote.fresh().copyWith(
      title: 'B',
      folder: 'DS',
      trashed: true,
    );
    final c = ScholarNote.fresh().copyWith(title: 'C', folder: 'MBA');
    final d = ScholarData(notes: [a, b, c]);
    expect(d.visible(folder: 'DS').single.id, a.id);
    expect(d.visible(trash: true).single.id, b.id);
  });
  test('Task completion and reminder settings survive serialization', () {
    final t = ScholarTask(
      id: scholarId(),
      title: 'Research',
      due: 1000,
      repeat: 'Weekly',
    ).copyWith(done: true);
    final d = ScholarData(tasks: [t]);
    expect(ScholarData.decode(d.encode()).tasks.single.toJson(), t.toJson());
  });
  test(
    'Repository saves and reloads; invalid files are not treated as empty',
    () async {
      final dir = await Directory.systemTemp.createTemp('scholar-');
      try {
        final store = ScholarStore(File('${dir.path}/notes.json'));
        expect((await store.read()).notes, isEmpty);
        final n = ScholarNote.fresh().copyWith(title: 'Note');
        await store.save(ScholarData(notes: [n]));
        expect((await store.read()).notes.single.title, 'Note');
        await store.file.writeAsString('invalid');
        await expectLater(store.read(), throwsFormatException);
        expect(await store.file.readAsString(), 'invalid');
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  test('Restored appearance has black and neutral white canvas', () {
    expect(
      Nocturne.theme(true, 'field').scaffoldBackgroundColor,
      const Color(0xFF000000),
    );
    expect(
      Nocturne.theme(false, 'field').scaffoldBackgroundColor,
      const Color(0xFFF5F5F7),
    );
  });
  testWidgets('Notes settings exposes font and glitter controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: ScholarSettings(prefs: ScholarPrefs())),
    );
    expect(find.text('Font'), findsOneWidget);
    expect(find.text('Font size'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Completion glitter'), 150);
    expect(find.text('Completion glitter'), findsOneWidget);
  });
}
