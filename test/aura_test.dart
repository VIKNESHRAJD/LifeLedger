import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/aura_model.dart';
import 'package:vikneshrajd/atlas_appearance.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/horizon_store.dart';
import 'package:vikneshrajd/scholar_store.dart';
import 'package:vikneshrajd/nexus_model.dart';
import 'package:vikneshrajd/rhythm_model.dart';

void main() {
  final now = DateTime(2026, 12, 17, 18);
  test('agenda includes only open dated records and handles rollover', () {
    final agenda = auraAgenda(
      const [
        OrganiserItem(
          id: 'a',
          kind: 'Event',
          title: 'Class',
          date: '2026-12-17',
        ),
        OrganiserItem(id: 'b', kind: 'Task', title: 'Late', date: '2026-12-16'),
        OrganiserItem(
          id: 'c',
          kind: 'Task',
          title: 'Done',
          date: '2026-12-17',
          done: true,
        ),
        OrganiserItem(
          id: 'd',
          kind: 'Note',
          title: 'Not a task',
          date: '2026-12-17',
        ),
      ],
      ScholarData(
        tasks: [
          ScholarTask(
            id: 's',
            title: 'Study',
            due: DateTime(2026, 12, 18, 9).millisecondsSinceEpoch,
          ),
          const ScholarTask(id: 'x', title: 'No deadline'),
        ],
      ),
      const HorizonData(
        goals: [
          HorizonGoal(id: 'g', title: 'Project', deadline: '2026-12-20'),
          HorizonGoal(
            id: 'done',
            title: 'Complete',
            deadline: '2026-12-17',
            manual: 100,
          ),
        ],
      ),
    );
    expect(auraWindow(agenda, 'Today', now).single.title, 'Class');
    expect(auraWindow(agenda, 'Tomorrow', now).single.title, 'Study');
    expect(auraWindow(agenda, 'Overdue', now).single.title, 'Late');
    expect(auraWindow(agenda, 'Next 7 days', now).length, 3);
    expect(
      auraWindow(
        const [AuraEvent('New year', 'Organiser', '2027-01-01')],
        'Tomorrow',
        DateTime(2026, 12, 31),
      ).length,
      1,
    );
  });
  test('keyword retrieval and source filters', () {
    const data = AuraContext(
      records: [
        NexusItem(
          key: '1',
          source: 'Scholar',
          kind: 'Note',
          title: 'Database',
          detail: 'SQL normalisation',
        ),
        NexusItem(key: '2', source: 'Nexus', kind: 'Person', title: 'Friend'),
      ],
    );
    expect(auraAnswer('Find SQL', data, now).rows.single.title, 'Database');
    expect(auraAnswer('People', data, now).rows.single.title, 'Friend');
    expect(auraAnswer('Projects', data, now).rows, isEmpty);
    expect(auraAnswer('unknown', data, now).rows, isEmpty);
  });
  test(
    'focus uses completed logged sessions only and habits use check-ins',
    () {
      const data = AuraContext(
        rhythm: RhythmData(
          sessions: [
            RhythmSession(
              id: 'a',
              day: '2026-12-17',
              category: 'Study',
              minute: 600,
              duration: 45,
              focus: 4,
            ),
            RhythmSession(
              id: 'b',
              day: '2026-12-18',
              category: 'Study',
              minute: 600,
              duration: 90,
              focus: 4,
            ),
          ],
        ),
        horizon: HorizonData(
          habits: [
            HorizonHabit(
              id: 'a',
              title: 'Read',
              start: '2026-12-16',
              days: {'2026-12-17'},
            ),
          ],
        ),
      );
      expect(
        auraAnswer('Focus', data, now).rows.single.detail,
        '45 min logged',
      );
      expect(auraAnswer('Habits', data, now).rows.single.detail, 'Completed');
    },
  );
  test('all 36 palettes persist and retain a true black canvas', () {
    expect(AtlasStyle.palettes.length, 37);
    final base = ThemeData(useMaterial3: true, brightness: Brightness.dark);
    for (final name in AtlasStyle.palettes.keys) {
      final style = AtlasStyle(palette: name);
      expect(AtlasStyle.decode(style.encode()).palette, name);
      expect(
        AtlasAppearance.apply(base, true, style).scaffoldBackgroundColor,
        Colors.black,
      );
    }
  });
}
