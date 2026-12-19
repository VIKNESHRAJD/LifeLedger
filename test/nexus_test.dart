import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/nexus_model.dart';
import 'package:vikneshrajd/scholar_store.dart';
import 'package:vikneshrajd/moments_store.dart';
import 'package:vikneshrajd/horizon_store.dart';

void main() {
  const person = NexusRecord(
    id: 'p',
    kind: 'Person',
    title: 'Alex',
    birthday: '2000-02-29',
    tags: ['Research'],
    favorite: true,
  );
  const project = NexusRecord(
    id: 'r',
    kind: 'Project',
    title: 'Research project',
    tags: ['Data science'],
  );
  const scholar = ScholarData(
    notes: [
      ScholarNote(
        id: 'n',
        created: 0,
        modified: 0,
        title: 'Machine Learning',
        body: 'Neural networks',
        folder: 'Semester',
      ),
      ScholarNote(
        id: 'trash',
        created: 0,
        modified: 0,
        title: 'Deleted note',
        trashed: true,
      ),
    ],
  );
  const moments = MomentsData(
    entries: [
      MomentEntry(
        day: '2026-12-17',
        title: 'Private memory',
        journal: 'Journal entry',
      ),
    ],
  );
  test('Search uses original records and journal is opt in', () {
    final data = const NexusData(records: [person, project]);
    final items = nexusItems(
      data: data,
      scholar: scholar,
      moments: moments,
      horizon: const HorizonData(),
      organiser: const [],
      includeJournal: false,
    );
    expect(nexusSearch(items, 'machine neural').single.key, 'note:n');
    expect(nexusSearch(items, 'research').length, 2);
    expect(nexusSearch(items, '', favorites: true).single.key, person.key);
    expect(nexusSearch(items, 'deleted'), isEmpty);
    expect(nexusSearch(items, 'private memory'), isEmpty);
    final withJournal = nexusItems(
      data: data,
      scholar: scholar,
      moments: moments,
      horizon: const HorizonData(),
      organiser: const [],
      includeJournal: true,
    );
    expect(
      nexusSearch(withJournal, 'private memory').single.key,
      'moment:2026-12-17',
    );
  });
  test(
    'Undirected links deduplicate and deletion removes only attached edges',
    () {
      final data = const NexusData(records: [person, project])
          .connect(NexusLink(a: person.key, b: 'note:n'))
          .connect(NexusLink(a: 'note:n', b: person.key, label: 'Research'))
          .connect(NexusLink(a: project.key, b: 'note:n'));
      expect(data.links.length, 2);
      expect(data.remove(person).links.length, 1);
      expect(NexusData.decode(data.encode()).encode(), data.encode());
    },
  );
  test('Leap-day annual birthday and invalid dates', () {
    expect(nexusDate(nexusBirthday(person.birthday, 2027)!), '2027-02-28');
    expect(nexusDate(nexusBirthday(person.birthday, 2028)!), '2028-02-29');
    expect(nexusBirthday('2024-02-31', 2027), isNull);
    expect(nexusBirthday(person.birthday, 1999), isNull);
  });
  test('Storage persists, malformed data is not overwritten', () async {
    final dir = await Directory.systemTemp.createTemp('nexus-test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/nexus.json');
    final repo = NexusStore(file);
    expect((await repo.read()).records, isEmpty);
    await repo.save(const NexusData(records: [person, project]));
    expect((await repo.read()).records.length, 2);
    await file.writeAsString('bad');
    await expectLater(repo.read(), throwsFormatException);
    expect(await file.readAsString(), 'bad');
  });
}
