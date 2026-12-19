import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/aura_model.dart';
import 'package:vikneshrajd/nexus_model.dart';
import 'package:vikneshrajd/horizon_store.dart';
import 'package:vikneshrajd/rhythm_model.dart';
import 'package:vikneshrajd/synapse_model.dart';

void main() {
  final now = DateTime(2026, 12, 17, 18);
  test('empty data never fabricates suggestions', () {
    expect(synapseRecommend(const AuraContext(), now), isEmpty);
  });
  test('calendar urgency is ordered and far future excluded', () {
    const data = AuraContext(
      agenda: [
        AuraEvent('Late', 'Scholar', '2026-12-16'),
        AuraEvent('Today', 'Organiser', '2026-12-17'),
        AuraEvent('Soon', 'Horizon', '2026-12-19'),
        AuraEvent('Far', 'Scholar', '2027-01-01'),
      ],
    );
    expect(synapseRecommend(data, now).map((r) => r.title), [
      'Late',
      'Today',
      'Soon',
    ]);
  });
  test('topic matching excludes generic words and private records', () {
    const data = AuraContext(
      agenda: [AuraEvent('Database assignment', 'Scholar', '2026-12-17')],
      records: [
        NexusItem(
          key: '1',
          source: 'Scholar',
          kind: 'Note',
          title: 'Database normalisation',
        ),
        NexusItem(
          key: '2',
          source: 'Scholar',
          kind: 'Note',
          title: 'Assignment checklist',
        ),
        NexusItem(
          key: '3',
          source: 'Moments',
          kind: 'Memory',
          title: 'Database journal',
        ),
      ],
    );
    final rows = synapseRecommend(
      data,
      now,
    ).where((r) => r.category == 'Study').toList();
    expect(rows.single.title, 'Database normalisation');
    expect(rows.single.reason, contains('Database assignment'));
  });
  test('only unfinished active habits are suggested', () {
    const data = AuraContext(
      horizon: HorizonData(
        habits: [
          HorizonHabit(id: 'a', title: 'Read', start: '2026-12-16'),
          HorizonHabit(
            id: 'b',
            title: 'Done',
            start: '2026-12-16',
            days: {'2026-12-17'},
          ),
          HorizonHabit(id: 'c', title: 'Future', start: '2026-12-18'),
        ],
      ),
    );
    expect(synapseRecommend(data, now).single.title, 'Read');
  });
  test(
    'focus uses recorded completed sessions and respects unavailable source',
    () {
      const rhythm = RhythmData(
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
      );
      expect(
        synapseRecommend(const AuraContext(rhythm: rhythm), now).single.reason,
        contains('45 min'),
      );
      expect(
        synapseRecommend(
          const AuraContext(rhythm: rhythm, unavailable: {'Rhythm'}),
          now,
        ),
        isEmpty,
      );
    },
  );
}
