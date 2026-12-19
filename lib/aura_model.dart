import 'ledger_data.dart';
import 'scholar_store.dart';
import 'horizon_store.dart';
import 'rhythm_model.dart';
import 'nexus_model.dart';

class AuraRow {
  final String title, source, detail;
  const AuraRow(this.title, this.source, this.detail);
}

class AuraEvent {
  final String title, source, day, time;
  const AuraEvent(this.title, this.source, this.day, [this.time = '']);
  AuraRow get row =>
      AuraRow(title, source, [day, if (time.isNotEmpty) time].join(' · '));
}

class AuraContext {
  final List<AuraEvent> agenda;
  final List<NexusItem> records;
  final HorizonData horizon;
  final RhythmData rhythm;
  final Set<String> unavailable;
  const AuraContext({
    this.agenda = const [],
    this.records = const [],
    this.horizon = const HorizonData(),
    this.rhythm = const RhythmData(),
    this.unavailable = const {},
  });
}

List<AuraEvent> auraAgenda(
  Iterable<OrganiserItem> organiser,
  ScholarData scholar,
  HorizonData horizon,
) {
  final result = [
    for (final o in organiser)
      if (o.scheduled && !o.done && DateTime.tryParse(o.date) != null)
        AuraEvent(o.title, 'Organiser', o.date, o.time),
    for (final t in scholar.tasks)
      if (!t.done && t.due > 0)
        AuraEvent(
          t.title,
          'Scholar',
          nexusDate(DateTime.fromMillisecondsSinceEpoch(t.due)),
          rhythmTime(
            DateTime.fromMillisecondsSinceEpoch(t.due).hour * 60 +
                DateTime.fromMillisecondsSinceEpoch(t.due).minute,
          ),
        ),
    for (final g in horizon.goals)
      if (g.progress < 100 && g.deadline.isNotEmpty)
        AuraEvent(g.title, 'Horizon', g.deadline),
  ];
  result.sort(
    (a, b) => ('${a.day} ${a.time} ${a.title}').compareTo(
      '${b.day} ${b.time} ${b.title}',
    ),
  );
  return result;
}

List<AuraEvent> auraWindow(
  Iterable<AuraEvent> items,
  String window,
  DateTime now,
) {
  final today = nexusDate(now),
      tomorrow = nexusDate(DateTime(now.year, now.month, now.day + 1)),
      end = nexusDate(DateTime(now.year, now.month, now.day + 7));
  return items
      .where(
        (e) => switch (window) {
          'Today' => e.day == today,
          'Tomorrow' => e.day == tomorrow,
          'Overdue' => e.day.compareTo(today) < 0,
          'Next 7 days' =>
            e.day.compareTo(today) >= 0 && e.day.compareTo(end) < 0,
          _ => false,
        },
      )
      .toList();
}

class AuraAnswer {
  final String title, empty;
  final List<AuraRow> rows;
  const AuraAnswer(
    this.title,
    this.rows, {
    this.empty = 'No matching records.',
  });
}

const auraPrompts = [
  'Today',
  'Tomorrow',
  'Overdue',
  'Next 7 days',
  'Focus',
  'Habits',
  'People',
  'Projects',
];
AuraAnswer auraAnswer(String input, AuraContext data, DateTime now) {
  final q = input.trim().toLowerCase().replaceAll(RegExp(r'[?!]+$'), '').trim();
  final window = switch (q) {
    'today' ||
    'what do i have today' ||
    'what is due today' ||
    'my day' => 'Today',
    'tomorrow' ||
    'what do i have tomorrow' ||
    'what is due tomorrow' => 'Tomorrow',
    'overdue' || 'what is overdue' => 'Overdue',
    'next 7 days' || 'upcoming' => 'Next 7 days',
    _ => null,
  };
  if (window != null) {
    return AuraAnswer(
      window,
      auraWindow(data.agenda, window, now).map((e) => e.row).toList(),
      empty: 'No recorded items in this period.',
    );
  }
  if (q == 'focus' || q == 'study time' || q == 'focus time') {
    final totals = <String, int>{};
    for (final session in rhythmRecent(data.rhythm, now, days: 7)) {
      totals.update(
        session.category,
        (n) => n + session.duration,
        ifAbsent: () => session.duration,
      );
    }
    final ranked = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return AuraAnswer('Focus · last 7 days', [
      for (final entry in ranked)
        AuraRow(entry.key, 'Rhythm', '${entry.value} min logged'),
    ], empty: 'No completed focus sessions recorded.');
  }
  if (q == 'habits') {
    final day = nexusDate(now);
    return AuraAnswer('Habits today', [
      for (final h in data.horizon.habits)
        if (h.start.compareTo(day) <= 0)
          AuraRow(
            h.title,
            'Horizon',
            h.days.contains(day) ? 'Completed' : 'Pending',
          ),
    ], empty: 'No active habits recorded.');
  }
  if (q == 'people' || q == 'projects') {
    final kind = q == 'people' ? 'Person' : 'Project';
    return AuraAnswer(q == 'people' ? 'People' : 'Projects', [
      for (final i in nexusSearch(
        data.records.where((i) => i.kind == kind && i.source == 'Nexus'),
        '',
      ))
        AuraRow(i.title, i.source, i.kind),
    ]);
  }
  final term = q
      .replaceFirst(RegExp(r'^(find|search for|search|show me)\s+'), '')
      .trim();
  if (term.isEmpty) {
    return const AuraAnswer(
      'Search',
      [],
      empty: 'Enter a keyword or choose a prompt.',
    );
  }
  return AuraAnswer('Matches', [
    for (final i in nexusSearch(data.records, term))
      AuraRow(i.title, i.source, i.kind),
  ]);
}
