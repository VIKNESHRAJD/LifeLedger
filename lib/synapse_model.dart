import 'aura_model.dart';
import 'nexus_model.dart';
import 'rhythm_model.dart';

class SynapseSuggestion {
  final String category, title, reason, source;
  const SynapseSuggestion(this.category, this.title, this.reason, this.source);
}

const synapseFilters = ['All', 'Priorities', 'Study', 'Habits', 'Focus'];

const _commonWords = {
  'with',
  'from',
  'this',
  'that',
  'your',
  'have',
  'study',
  'task',
  'notes',
  'project',
  'complete',
  'prepare',
  'review',
  'today',
  'tomorrow',
  'work',
  'read',
  'finish',
  'exam',
  'assignment',
};
Set<String> synapseWords(String text) =>
    RegExp(r'[a-z0-9]+')
        .allMatches(text.toLowerCase())
        .map((m) => m.group(0)!)
        .where((w) => w.length >= 4 && !_commonWords.contains(w))
        .toSet();

/// Rank by calendar urgency, then keyword overlap with note titles or folder tags.
/// No inferred medical, financial or personal traits. Nothing is scheduled automatically.
List<SynapseSuggestion> synapseRecommend(AuraContext context, DateTime now) {
  final today = nexusDate(now);
  final overdue = auraWindow(context.agenda, 'Overdue', now);
  final due = auraWindow(context.agenda, 'Today', now);
  final upcoming = auraWindow(
    context.agenda,
    'Next 7 days',
    now,
  ).where((e) => e.day != today).toList();
  final result = <SynapseSuggestion>[
    for (final e in overdue.take(3))
      SynapseSuggestion('Priorities', e.title, 'Overdue · ${e.day}', e.source),
    for (final e in due.take(3))
      SynapseSuggestion(
        'Priorities',
        e.title,
        ['Due today', if (e.time.isNotEmpty) e.time].join(' · '),
        e.source,
      ),
    for (final e in upcoming.take(2))
      SynapseSuggestion('Priorities', e.title, 'Upcoming · ${e.day}', e.source),
  ];
  final notes = context.records
      .where((r) => r.source == 'Scholar' && r.kind == 'Note')
      .toList();
  final used = <String>{};
  for (final e in [
    ...overdue,
    ...due,
    ...upcoming,
  ].where((e) => e.source == 'Scholar' || e.source == 'Horizon').take(12)) {
    final words = synapseWords(e.title);
    if (words.isEmpty) {
      continue;
    }
    final matches = <NexusItem, int>{};
    for (final n in notes) {
      if (used.contains(n.key)) {
        continue;
      }
      final overlap = words
          .intersection(synapseWords([n.title, ...n.tags].join(' ')))
          .length;
      if (overlap > 0) {
        matches[n] = overlap;
      }
    }
    final ranked = matches.keys.toList()
      ..sort((a, b) {
        final score = matches[b]!.compareTo(matches[a]!);
        return score != 0 ? score : a.key.compareTo(b.key);
      });
    if (ranked.isNotEmpty) {
      final n = ranked.first;
      used.add(n.key);
      result.add(
        SynapseSuggestion(
          'Study',
          n.title,
          'Shared topic with ${e.title}',
          'Scholar',
        ),
      );
      if (used.length >= 3) {
        break;
      }
    }
  }
  for (final h
      in context.horizon.habits
          .where(
            (h) => h.start.compareTo(today) <= 0 && !h.days.contains(today),
          )
          .take(3)) {
    result.add(
      SynapseSuggestion('Habits', h.title, 'Not checked in today', 'Horizon'),
    );
  }
  if (!context.unavailable.contains('Rhythm')) {
    final sessions = rhythmRecent(context.rhythm, now, days: 7);
    final totals = <String, int>{};
    final counts = <String, int>{};
    for (final s in sessions) {
      totals.update(
        s.category,
        (n) => n + s.duration,
        ifAbsent: () => s.duration,
      );
      counts.update(s.category, (n) => n + 1, ifAbsent: () => 1);
    }
    final areas = totals.keys.toList()
      ..sort((a, b) {
        final order = totals[b]!.compareTo(totals[a]!);
        return order != 0 ? order : a.compareTo(b);
      });
    for (final area in areas.take(2)) {
      result.add(
        SynapseSuggestion(
          'Focus',
          area,
          '${totals[area]} min across ${counts[area]} sessions in 7 days · Review focus plan',
          'Rhythm',
        ),
      );
    }
  }
  return result;
}
