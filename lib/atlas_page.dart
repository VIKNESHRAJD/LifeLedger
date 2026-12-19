import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'atlas_appearance.dart';
import 'atlas_model.dart';
import 'nexus_model.dart';
import 'nexus_page.dart';
import 'ledger_data.dart';
import 'organiser_page.dart';
import 'scholar_store.dart';
import 'scholar_page.dart';
import 'moments_store.dart';
import 'moments_page.dart';
import 'horizon_store.dart';
import 'horizon_page.dart';
import 'bloom_profile.dart';
import 'bloom_page.dart';

class AtlasShortcut extends StatelessWidget {
  final LedgerStore store;
  const AtlasShortcut({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.calendar_month_outlined),
      title: const Text('Atlas'),
      subtitle: const Text('Calendar and life timeline'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => AtlasPage(store: store))),
    ),
  );
}

class AtlasPage extends StatefulWidget {
  final LedgerStore store;
  const AtlasPage({super.key, required this.store});
  @override
  State<AtlasPage> createState() => _AtlasPageState();
}

class _AtlasPageState extends State<AtlasPage> {
  DateTime selected = DateTime.now();
  late DateTime month = DateTime(selected.year, selected.month);
  final enabled = <String>{
    'Schedule',
    'Scholar',
    'Moments',
    'Horizon',
    'Birthday',
    'People',
  };
  ScholarData scholar = const ScholarData();
  MomentsData moments = const MomentsData();
  HorizonData horizon = const HorizonData();
  String birthday = '';
  NexusData people = const NexusData();
  List<String> unavailable = [];
  bool loading = true, busy = false, upcoming = false;
  @override
  void initState() {
    super.initState();
    widget.store.addListener(refresh);
    load();
  }

  @override
  void dispose() {
    widget.store.removeListener(refresh);
    super.dispose();
  }

  void refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> load() async {
    final failed = <String>[];
    var s = const ScholarData(),
        m = const MomentsData(),
        h = const HorizonData();
    var b = '';
    await Future.wait([
      () async {
        try {
          s = await (await ScholarStore.open()).read();
        } catch (_) {
          failed.add('Scholar');
        }
      }(),
      () async {
        try {
          m = await (await MomentsStore.open()).read();
        } catch (_) {
          failed.add('Moments');
        }
      }(),
      () async {
        try {
          h = await (await HorizonStore.open()).read();
        } catch (_) {
          failed.add('Horizon');
        }
      }(),
      () async {
        try {
          b = (await (await BloomProfileStore.open()).read()).birthDate;
        } catch (_) {
          failed.add('Birthday');
        }
      }(),
    ]);
    try {
      people = await (await NexusStore.open()).read();
    } catch (_) {
      people = const NexusData();
      failed.add('People');
    }
    if (mounted) {
      setState(() {
        scholar = s;
        moments = m;
        horizon = h;
        birthday = b;
        unavailable = failed;
        loading = false;
      });
    }
  }

  void select(DateTime day) {
    setState(() {
      selected = day;
      month = DateTime(day.year, day.month);
    });
  }

  void move(int delta) {
    final next = DateTime(month.year, month.month + delta);
    if (next.year < 1900 || next.year > 2200) {
      return;
    }
    final last = DateTime(next.year, next.month + 1, 0).day;
    select(
      DateTime(
        next.year,
        next.month,
        selected.day > last ? last : selected.day,
      ),
    );
  }

  Color sourceColor(String source) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (source) {
      'Schedule' => dark ? const Color(0xFF81B5FF) : const Color(0xFF2867B4),
      'Scholar' => dark ? const Color(0xFFC3A7FF) : const Color(0xFF7850B0),
      'Moments' => dark ? const Color(0xFFFFC392) : const Color(0xFFA15620),
      'Horizon' => dark ? const Color(0xFF71DBB2) : const Color(0xFF167858),
      'Finance' => dark ? const Color(0xFFEBD387) : const Color(0xFF8A650D),
      _ => dark ? const Color(0xFFBAC8D5) : const Color(0xFF536B80),
    };
  }

  IconData sourceIcon(String source) => switch (source) {
    'Schedule' => Icons.event_outlined,
    'Scholar' => Icons.school_outlined,
    'Moments' => Icons.book_outlined,
    'Horizon' => Icons.flag_outlined,
    'Finance' => Icons.account_balance_wallet_outlined,
    _ => Icons.cake_outlined,
  };
  Future<void> openSource(String source) async {
    final page = switch (source) {
      'Schedule' => OrganiserPage(store: widget.store),
      'Scholar' => const ScholarPage(),
      'Moments' => const MomentsPage(),
      'Horizon' => const HorizonPage(),
      'Birthday' => const BloomProfilePage(),
      'People' => NexusPage(store: widget.store),
      _ => null,
    };
    if (page == null) {
      return;
    }
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) {
      setState(() => loading = true);
      await load();
    }
  }

  Future<void> add() async {
    final event = await showDialog<OrganiserItem>(
      context: context,
      builder: (_) => _AtlasEventEditor(day: selected),
    );
    if (event == null || !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await widget.store.saveOrganiser(event);
      if (mounted) {
        select(DateTime.parse(event.date));
        setState(() => enabled.add('Schedule'));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to save event.')));
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Widget calendar(Map<String, List<AtlasItem>> index) {
    final scheme = Theme.of(context).colorScheme, dates = atlasMonth(month);
    final today = atlasDay(DateTime.now()), chosen = atlasDay(selected);
    return AtlasGlass(
      padding: const EdgeInsets.fromLTRB(9, 10, 9, 10),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: () => move(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(month),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: () => move(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Row(
            children: [
              for (final label in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var row = 0; row < dates.length ~/ 7; row++)
            Row(
              children: [
                for (final date in dates.skip(row * 7).take(7))
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final key = atlasDay(date),
                            active = key == chosen,
                            events = index[key] ?? const <AtlasItem>[];
                        final marks = events
                            .map((e) => e.source)
                            .toSet()
                            .take(3);
                        return Semantics(
                          button: true,
                          selected: active,
                          label: '$key, ${events.length} items',
                          child: InkWell(
                            onTap: date.year < 1900 || date.year > 2200
                                ? null
                                : () => select(date),
                            borderRadius: BorderRadius.circular(13),
                            child: Container(
                              height: 48,
                              margin: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: active ? scheme.primaryContainer : null,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: key == today
                                      ? scheme.primary
                                      : Colors.transparent,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '${date.day}',
                                    style: TextStyle(
                                      fontWeight: active || key == today
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                      color: active
                                          ? scheme.onPrimaryContainer
                                          : date.month != month.month
                                          ? scheme.onSurfaceVariant
                                          : scheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      for (final source in marks)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 1,
                                          ),
                                          child: Container(
                                            width: 5,
                                            height: 5,
                                            decoration: BoxDecoration(
                                              color: sourceColor(source),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                      if (marks.isEmpty)
                                        const SizedBox(height: 5),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget tile(AtlasItem e) => Card(
    child: ListTile(
      leading: Icon(sourceIcon(e.source), color: sourceColor(e.source)),
      title: Text(
        e.title,
        style: TextStyle(
          decoration: e.done && e.source != 'Finance'
              ? TextDecoration.lineThrough
              : null,
        ),
      ),
      subtitle: Text(
        [
          if (upcoming) DateFormat('d MMM').format(DateTime.parse(e.day)),
          if (e.time.isNotEmpty) e.time,
          e.detail,
          e.source,
        ].join(' · '),
      ),
      trailing: e.source == 'Finance' ? null : const Icon(Icons.chevron_right),
      onTap: e.source == 'Finance' ? null : () => openSource(e.source),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now(), day = atlasDay(selected);
    final items = atlasItems(
      organiser: widget.store.organiser,
      entries: enabled.contains('Finance')
          ? widget.store.entries
          : const <Entry>[],
      scholar: scholar,
      moments: moments,
      horizon: horizon,
      birthday: birthday,
      year: month.year,
    );
    for (final person in people.records.where(
      (r) => r.kind == 'Person' && r.birthday.isNotEmpty,
    )) {
      for (final year in [month.year - 1, month.year, month.year + 1]) {
        final birthday = nexusBirthday(person.birthday, year);
        if (birthday != null) {
          items.add(
            AtlasItem(
              day: atlasDay(birthday),
              title: '${person.title} · Birthday',
              source: 'People',
              detail: 'Annual birthday',
            ),
          );
        }
      }
    }

    // Include the following year's birthday when the selected month crosses December.
    if (birthday.isNotEmpty && (month.month == 12 || month.month == 1)) {
      items.addAll(
        atlasItems(
          organiser: const [],
          entries: const [],
          scholar: const ScholarData(),
          moments: const MomentsData(),
          horizon: const HorizonData(),
          birthday: birthday,
          year: month.year + (month.month == 12 ? 1 : -1),
        ),
      );
    }
    final index = atlasIndex(items, enabled);
    final end = atlasDay(
      DateTime(selected.year, selected.month, selected.day + 30),
    );
    final keys =
        index.keys
            .where((k) => k.compareTo(day) >= 0 && k.compareTo(end) <= 0)
            .toList()
          ..sort();
    final rows = upcoming
        ? [for (final key in keys) ...index[key]!]
        : index[day] ?? const <AtlasItem>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'A T L A S',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh calendar',
            onPressed: loading
                ? null
                : () {
                    setState(() => loading = true);
                    load();
                  },
            icon: const Icon(Icons.refresh),
          ),
          TextButton(onPressed: () => select(now), child: const Text('Today')),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: busy ? null : add,
        icon: const Icon(Icons.add),
        label: const Text('Event'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 100),
          children: [
            if (loading || busy) const LinearProgressIndicator(),
            if (unavailable.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  'Unavailable: ${unavailable.join(', ')}. Refresh to retry.',
                ),
              ),
            calendar(index),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final source in atlasSources)
                    Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: FilterChip(
                        avatar: Icon(
                          sourceIcon(source),
                          size: 16,
                          color: sourceColor(source),
                        ),
                        label: Text(source),
                        selected: enabled.contains(source),
                        onSelected: (value) => setState(() {
                          if (value) {
                            enabled.add(source);
                          } else {
                            enabled.remove(source);
                          }
                        }),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    upcoming
                        ? 'Next 30 days'
                        : DateFormat('EEE, d MMM').format(selected),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => upcoming = !upcoming),
                  child: Text(upcoming ? 'Day view' : 'Upcoming'),
                ),
              ],
            ),
            if (rows.isEmpty && !loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: Text('No items in this view.')),
              ),
            ...rows.take(150).map(tile),
            if (rows.length > 150)
              const Text(
                'Showing first 150 items. Use the day view or source filters.',
              ),
          ],
        ),
      ),
    );
  }
}

class _AtlasEventEditor extends StatefulWidget {
  final DateTime day;
  const _AtlasEventEditor({required this.day});
  @override
  State<_AtlasEventEditor> createState() => _AtlasEventEditorState();
}

class _AtlasEventEditorState extends State<_AtlasEventEditor> {
  final title = TextEditingController(), details = TextEditingController();
  late DateTime day = widget.day;
  TimeOfDay? time;
  @override
  void dispose() {
    title.dispose();
    details.dispose();
    super.dispose();
  }

  Future<void> pickDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200, 12, 31),
    );
    if (value != null && mounted) {
      setState(() => day = value);
    }
  }

  Future<void> pickTime() async {
    final value = await showTimePicker(
      context: context,
      initialTime: time ?? TimeOfDay.now(),
    );
    if (value != null && mounted) {
      setState(() => time = value);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New event'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: title,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Event name'),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: details,
            maxLength: 1000,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Details'),
          ),
          OutlinedButton.icon(
            onPressed: pickDate,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(DateFormat('d MMM yyyy').format(day)),
          ),
          Wrap(
            children: [
              OutlinedButton.icon(
                onPressed: pickTime,
                icon: const Icon(Icons.schedule),
                label: Text(time?.format(context) ?? 'Optional time'),
              ),
              if (time != null)
                IconButton(
                  tooltip: 'Clear time',
                  onPressed: () => setState(() => time = null),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          const Text(
            'Saved in your existing Organiser. No new notification is scheduled.',
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: title.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                OrganiserItem(
                  id: newId(),
                  kind: 'Event',
                  title: title.text.trim(),
                  details: details.text.trim(),
                  date: atlasDay(day),
                  time: time == null
                      ? ''
                      : '${time!.hour.toString().padLeft(2, '0')}:${time!.minute.toString().padLeft(2, '0')}',
                ),
              ),
        child: const Text('Save'),
      ),
    ],
  );
}
