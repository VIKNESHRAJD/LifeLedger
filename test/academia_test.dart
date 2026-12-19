import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/academia_model.dart';
import 'package:vikneshrajd/academia_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Semester grade points are weighted by credits', () {
    const d = AcademiaData(
      records: [
        AcademicRecord(
          id: 'a',
          kind: 'Grade',
          title: 'Math',
          semester: 'I',
          credits: 3,
          marks: 80,
          maximum: 100,
          grade: 9,
        ),
        AcademicRecord(
          id: 'b',
          kind: 'Grade',
          title: 'DBMS',
          semester: 'I',
          credits: 4,
          marks: 90,
          maximum: 100,
          grade: 10,
        ),
      ],
    );
    expect(d.gpa(d.records), closeTo(67 / 7, 0.001));
    expect(d.percentage(d.records), 85);
    expect(AcademiaData.decode(d.encode()).records.length, 2);
  });
  test('Spaced repetition has initial, repeat and failed review intervals', () {
    final date = DateTime(2026, 12, 19);
    const card = AcademicRecord(
      id: 'a',
      kind: 'Flashcard',
      title: 'Question',
      body: 'Answer',
      date: '2026-12-19',
    );
    final first = card.review(4, date);
    expect(first.interval, 1);
    expect(first.date, '2026-12-20');
    final second = first.review(4, date);
    expect(second.interval, 6);
    expect(second.review(1, date).reviews, 0);
  });
  test(
    'Revision includes overdue and approaching work, not completed work',
    () {
      const d = AcademiaData(
        records: [
          AcademicRecord(
            id: 'a',
            kind: 'Exam',
            title: 'Exam',
            date: '2026-12-24',
          ),
          AcademicRecord(
            id: 'b',
            kind: 'Assignment',
            title: 'Old',
            date: '2026-12-18',
          ),
          AcademicRecord(
            id: 'c',
            kind: 'Assignment',
            title: 'Done',
            date: '2026-12-18',
            done: true,
          ),
        ],
      );
      expect(d.due(DateTime(2026, 12, 19)).single.id, 'b');
      expect(d.revision(DateTime(2026, 12, 19)).map((r) => r.id), ['b', 'a']);
    },
  );
  test('Invalid calendar, duplicate records and non-PDF files reject', () {
    expect(() => academicDate('2026-02-30'), throwsFormatException);
    const r = AcademicRecord(id: 'a', kind: 'Note', title: 'Test');
    expect(
      () => AcademiaData.decode(const AcademiaData(records: [r, r]).encode()),
      throwsFormatException,
    );
    expect(
      () => AcademicRecord.fromMap(
        AcademicRecord(
          id: 'b',
          kind: 'PDF',
          title: 'Bad',
          file: base64Encode([1, 2, 3]),
        ).toMap(),
      ),
      throwsFormatException,
    );
  });
  test(
    'Archive persists ciphertext and rejects an incorrect password',
    () async {
      final dir = await Directory.systemTemp.createTemp('academia-test');
      try {
        final repo = AcademiaRepository(File('${dir.path}/test.enc'));
        const data = AcademiaData(
          records: [
            AcademicRecord(
              id: 'n',
              kind: 'Note',
              title: 'Private subject',
              body: 'Unique private text',
            ),
          ],
        );
        final sealed = await repo.seal(data, 'long-test-passphrase');
        await repo.write(sealed);
        final raw = (await repo.read())!;
        expect(raw, isNot(contains('Unique private text')));
        expect(
          (await repo.unlock(raw, 'long-test-passphrase')).records.single.body,
          'Unique private text',
        );
        await expectLater(
          repo.unlock(raw, 'wrong-test-passphrase'),
          throwsFormatException,
        );
        expect(await repo.read(), raw);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
}
