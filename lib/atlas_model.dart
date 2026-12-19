import 'package:intl/intl.dart';

import 'ledger_data.dart';
import 'scholar_store.dart';
import 'moments_store.dart';
import 'horizon_store.dart';

const atlasSources = [
  'Schedule',
  'Scholar',
  'Moments',
  'Horizon',
  'Finance',
  'Birthday',
  'People',
];
String atlasDay(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
List<DateTime> atlasMonth(DateTime month) {
  final first = DateTime(month.year, month.month, 1);
  final last = DateTime(month.year, month.month + 1, 0);
  final start = DateTime(
    first.year,
    first.month,
    first.day - (first.weekday - 1),
  );
  final size = ((first.weekday - 1 + last.day + 6) ~/ 7) * 7;
  return List.generate(
    size,
    (i) => DateTime(start.year, start.month, start.day + i),
  );
}

class AtlasItem {
  final String day, title, source, detail, time;
  final bool done;
  const AtlasItem({
    required this.day,
    required this.title,
    required this.source,
    this.detail = '',
    this.time = '',
    this.done = false,
  });
}

List<AtlasItem> atlasItems({
  required Iterable<OrganiserItem> organiser,
  required Iterable<Entry> entries,
  required ScholarData scholar,
  required MomentsData moments,
  required HorizonData horizon,
  String birthday = '',
  required int year,
}) {
  final items = <AtlasItem>[
    for (final i in organiser)
      if (i.scheduled)
        AtlasItem(
          day: i.date,
          title: i.title,
          source: 'Schedule',
          detail: i.kind,
          time: i.time,
          done: i.done,
        ),
    for (final t in scholar.tasks)
      if (t.due > 0)
        AtlasItem(
          day: atlasDay(DateTime.fromMillisecondsSinceEpoch(t.due)),
          title: t.title,
          source: 'Scholar',
          detail: 'Study task',
          time: DateFormat('HH:mm')
              .format(DateTime.fromMillisecondsSinceEpoch(t.due)),
          done: t.done,
        ),
    for (final m in moments.entries)
      if (m.hasContent)
        AtlasItem(
          day: m.day,
          title: m.title.trim().isEmpty ? 'Journal entry' : m.title,
          source: 'Moments',
          detail: 'Journal',
        ),
    for (final g in horizon.goals)
      if (g.deadline.isNotEmpty)
        AtlasItem(
          day: g.deadline,
          title: g.title,
          source: 'Horizon',
          detail: 'Goal · ${g.progress}%',
          done: g.progress == 100,
        ),
    for (final e in entries)
      AtlasItem(
        day: e.date,
        title: e.title,
        source: 'Finance',
        detail: e.income ? 'Income' : 'Expense',
        done: true,
      ),
  ];
  final birth = DateTime.tryParse(birthday);
  if (birth != null && year >= birth.year) {
    final date = DateTime(year, birth.month, birth.day);
    // A leap-day birthday is shown on February 28 in non-leap years.
    items.add(
      AtlasItem(
        day: atlasDay(date.month == birth.month ? date : DateTime(year, 2, 28)),
        title: 'Your birthday',
        source: 'Birthday',
        detail: 'Annual birthday',
      ),
    );
  }
  return items;
}

Map<String, List<AtlasItem>> atlasIndex(
  Iterable<AtlasItem> items,
  Set<String> enabled,
) {
  final days = <String, List<AtlasItem>>{};
  for (final item in items) {
    if (enabled.contains(item.source)) {
      days.putIfAbsent(item.day, () => []).add(item);
    }
  }
  for (final group in days.values) {
    group.sort((a, b) {
      final time = (a.time.isEmpty ? '99:99' : a.time).compareTo(
        b.time.isEmpty ? '99:99' : b.time,
      );
      return time != 0 ? time : a.title.compareTo(b.title);
    });
  }
  return days;
}
