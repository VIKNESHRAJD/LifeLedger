import 'chronos_page.dart';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'atlas_appearance.dart';
import 'atlas_page.dart';
import 'ledger_data.dart';
import 'scholar_store.dart';
import 'horizon_store.dart';
import 'rhythm_model.dart';

class RhythmShortcut extends StatelessWidget {
  final LedgerStore store;
  const RhythmShortcut({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.multiline_chart),
      title: const Text('Rhythm'),
      subtitle: const Text('Focus patterns and suggested schedules'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => RhythmPage(store: store))),
    ),
  );
}

class RhythmPage extends StatefulWidget {
  final LedgerStore store;
  final RhythmStore? repository;
  const RhythmPage({super.key, required this.store, this.repository});
  @override
  State<RhythmPage> createState() => _RhythmPageState();
}

class _RhythmPageState extends State<RhythmPage> {
  RhythmStore? repo;
  RhythmData data = const RhythmData();
  ScholarData scholar = const ScholarData();
  HorizonData horizon = const HorizonData();
  bool busy = false,
      loading = true,
      failed = false,
      scholarFailed = false,
      horizonFailed = false;
  int tab = 0, duration = 45, earliest = 7, latest = 22;
  String category = 'Study';
  late DateTime day = DateTime.now().add(const Duration(days: 1));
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
    try {
      final r = widget.repository ?? await RhythmStore.open();
      final d = await r.read();
      if (!mounted) {
        return;
      }
      repo = r;
      data = d;
      failed = false;
    } catch (_) {
      failed = true;
    }
    try {
      scholar = await (await ScholarStore.open()).read();
      scholarFailed = false;
    } catch (_) {
      scholarFailed = true;
    }
    try {
      horizon = await (await HorizonStore.open()).read();
      horizonFailed = false;
    } catch (_) {
      horizonFailed = true;
    }
    if (mounted) {
      setState(() => loading = false);
    }
  }

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> save(RhythmData next) async {
    if (busy || failed || repo == null) {
      return;
    }
    setState(() => busy = true);
    try {
      await repo!.save(next);
      if (mounted) {
        setState(() => data = next);
      }
    } catch (_) {
      notice('Could not save Rhythm data. Please try again.');
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> log([RhythmSession? existing]) async {
    final result = await showDialog<RhythmSession>(
      context: context,
      builder: (_) => _RhythmLogEditor(initial: existing),
    );
    if (result != null && mounted) {
      final overlap = data.sessions.any(
        (s) =>
            s.id != result.id &&
            s.day == result.day &&
            RhythmBlock(
              s.minute,
              s.minute + s.duration,
            ).overlaps(result.minute, result.duration),
      );
      if (overlap) {
        notice(
          'This overlaps another logged session. Edit the existing entry instead.',
        );
        return;
      }
      await save(data.add(result));
    }
  }

  Future<bool> confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> clear() async {
    final yes = await confirm(
      'Clear Rhythm history?',
      'All logged sessions and recommendation feedback will be removed. Accepted calendar events and other LifeLedger records are retained.',
    );
    if (yes && mounted) {
      await save(const RhythmData());
    }
  }

  Future<void> remove(RhythmSession s) async {
    final yes = await confirm(
      'Delete this session?',
      'It will no longer contribute to your learned patterns.',
    );
    if (yes && mounted) {
      await save(data.remove(s.id));
    }
  }

  Future<void> chooseDay() async {
    final now = DateTime.now(),
        first = DateTime(now.year, now.month, now.day),
        last = DateTime(now.year, now.month, now.day + 30);
    final initial = day.isBefore(first) || day.isAfter(last) ? first : day;
    final value = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (value != null && mounted) {
      setState(() => day = value);
    }
  }

  int? parseTime(String raw) {
    final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(raw);
    if (match == null) {
      return null;
    }
    final h = int.parse(match[1]!), m = int.parse(match[2]!);
    return h < 24 && m < 60 ? h * 60 + m : null;
  }

  List<RhythmBlock> blocks(String date) {
    final items = <RhythmBlock>[];
    for (final o in widget.store.organiser.where(
      (o) => o.scheduled && !o.done && o.date == date,
    )) {
      final minute = parseTime(o.time);
      if (minute == null) {
        continue;
      }
      // Other Organiser items have no duration field; reserve one hour.
      final known = o.id.startsWith('rhythm-')
          ? RegExp(r'RHYTHM duration: (\d+) min').firstMatch(o.details)
          : null;
      final length = known == null ? 60 : int.tryParse(known[1]!) ?? 60;
      items.add(RhythmBlock(minute, minute + length.clamp(1, 360).toInt()));
    }
    for (final t in scholar.tasks.where((t) => !t.done && t.due > 0)) {
      final due = DateTime.fromMillisecondsSinceEpoch(t.due);
      if (rhythmDay(due) == date) {
        final minute = due.hour * 60 + due.minute;
        items.add(RhythmBlock(minute - 15, minute + 15));
      }
    }
    return items;
  }

  Future<void> accept(RhythmSuggestion s) async {
    final yes = await confirm(
      'Add focus session?',
      'Add ${s.category} on ${s.day}, ${rhythmTime(s.minute)} for ${s.duration} minutes to your existing Organiser calendar?',
    );
    if (!yes || !mounted || busy || failed || repo == null) {
      return;
    }
    if (scholarFailed) {
      notice('Scholar task dates are unavailable. Refresh before accepting.');
      return;
    }
    if (!rhythmAt(s.day, s.minute).isAfter(DateTime.now()) ||
        blocks(s.day).any((b) => b.overlaps(s.minute, s.duration))) {
      notice('This slot is no longer available. Choose another time.');
      refresh();
      return;
    }
    if (widget.store.organiser.any((o) => o.id == s.eventId)) {
      notice('This event already exists in your calendar.');
      return;
    }
    setState(() => busy = true);
    var created = false;
    try {
      await widget.store.saveOrganiser(
        OrganiserItem(
          id: s.eventId,
          kind: 'Event',
          title: '${s.category} focus',
          date: s.day,
          time: rhythmTime(s.minute),
          details:
              'RHYTHM duration: ${s.duration} min. Suggested focus session; approved by you.',
        ),
      );
      created = true;
      final next = data.respond(
        RhythmFeedback(
          day: s.day,
          category: s.category,
          status: 'Accepted',
          minute: s.minute,
          duration: s.duration,
        ),
      );
      await repo!.save(next);
      if (mounted) {
        setState(() => data = next);
      }
      notice('Added to Atlas and Organiser.');
    } catch (_) {
      notice(
        created
            ? 'Event saved, but feedback could not be recorded. Check Atlas.'
            : 'Could not create the event. Check Atlas before trying again.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> skip(RhythmSuggestion s) => save(
    data.respond(
      RhythmFeedback(
        day: s.day,
        category: s.category,
        status: 'Skipped',
        minute: s.minute,
        duration: s.duration,
      ),
    ),
  );
  Widget metric(String value, String label) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: Theme.of(context).textTheme.headlineMedium),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
  Widget learn() {
    final now = DateTime.now(),
        recent = rhythmRecent(data, now),
        week = rhythmRecent(data, now, days: 7);
    final minutes = rhythmWeeklyMinutes(data, now);
    final maxMinutes = minutes.fold<int>(1, (a, b) => a > b ? a : b);
    final counts = List<int>.filled(24, 0);
    for (final s in recent) {
      counts[s.minute ~/ 60]++;
    }
    final best = List.generate(24, (i) => i)
      ..sort((a, b) {
        final compare = counts[b].compareTo(counts[a]);
        return compare != 0 ? compare : a.compareTo(b);
      });
    final active = recent.where((s) => s.minute ~/ 60 == best.first).toList();
    final evidence =
        active.length >= 3 && active.map((s) => s.day).toSet().length >= 2;
    final today = rhythmDay(now);
    final cutoff = rhythmDay(DateTime.utc(now.year, now.month, now.day - 6));
    final habitMarks = horizon.habits.fold<int>(
      0,
      (sum, h) =>
          sum +
          h.days
              .where((d) => d.compareTo(cutoff) >= 0 && d.compareTo(today) <= 0)
              .length,
    );
    final organiserMarks = widget.store.organiser
        .where((o) => o.kind == 'Habit')
        .fold<int>(
          0,
          (sum, h) =>
              sum +
              h.marks
                  .where(
                    (d) => d.compareTo(cutoff) >= 0 && d.compareTo(today) <= 0,
                  )
                  .length,
        );
    final overdue = scholar.tasks
        .where(
          (t) => !t.done && t.due > 0 && t.due < now.millisecondsSinceEpoch,
        )
        .length;
    final s = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AtlasGlass(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Last 7 days',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  metric(
                    '${minutes.fold<int>(0, (a, b) => a + b)} min',
                    'Focus time',
                  ),
                  metric('${week.length}', 'Sessions'),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          children: [
                            Text(
                              '${minutes[i]}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: 3.0 + 64.0 * minutes[i] / maxMinutes,
                              decoration: BoxDecoration(
                                color: minutes[i] == 0
                                    ? s.outlineVariant
                                    : s.primary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              DateFormat('E').format(
                                DateTime(now.year, now.month, now.day - 6 + i),
                              ),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: const Icon(Icons.insights_outlined),
            title: Text(
              evidence
                  ? 'Most recorded start hour: ${rhythmTime(best.first * 60)}'
                  : 'Learning your routine',
            ),
            subtitle: Text(
              evidence
                  ? '${active.length} recorded sessions in this hour across ${active.map((s) => s.day).toSet().length} days (last 60 days).'
                  : 'Log completed focus sessions. Repeated observations across different days are needed before a time is learned.',
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.check_circle_outline),
            title: Text(
              horizonFailed
                  ? 'Horizon unavailable'
                  : '${habitMarks + organiserMarks} habit check-ins',
            ),
            subtitle: const Text(
              'Existing Horizon and Organiser records · last 7 days',
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.school_outlined),
            title: Text(
              scholarFailed
                  ? 'Scholar unavailable'
                  : '$overdue overdue study tasks',
            ),
            subtitle: const Text(
              'Current due dates, not a history of postponements',
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Only your logged focus sessions and recommendation feedback influence time suggestions. Habit totals and task deadlines are context, not evidence of actual start times.',
        ),
      ],
    );
  }

  Widget plan() {
    final date = rhythmDay(day), now = DateTime.now();
    final proposals = rhythmRecommend(
      data: data,
      now: now,
      date: day,
      category: category,
      duration: duration,
      earliest: earliest * 60,
      latest: latest * 60,
      blocked: blocks(date),
    );
    final untimed = widget.store.organiser
        .where(
          (o) => o.scheduled && !o.done && o.date == date && o.time.isEmpty,
        )
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AtlasGlass(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Plan a focus session',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: busy ? null : chooseDay,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(DateFormat('EEE, d MMM yyyy').format(day)),
              ),
              DropdownButton<String>(
                isExpanded: true,
                value: category,
                items: [
                  for (final c in rhythmCategories)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: busy
                    ? null
                    : (v) {
                        if (v != null) {
                          setState(() => category = v);
                        }
                      },
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final n in rhythmDurations)
                    ChoiceChip(
                      label: Text('$n min'),
                      selected: duration == n,
                      onSelected: busy
                          ? null
                          : (_) => setState(() => duration = n),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const Text('Available hours'),
              Row(
                children: [
                  Expanded(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: earliest,
                      items: [
                        for (var h = 0; h < latest; h++)
                          DropdownMenuItem(
                            value: h,
                            child: Text(rhythmTime(h * 60)),
                          ),
                      ],
                      onChanged: busy
                          ? null
                          : (v) {
                              if (v != null) {
                                setState(() => earliest = v);
                              }
                            },
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('to'),
                  ),
                  Expanded(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: latest,
                      items: [
                        for (var h = earliest + 1; h <= 24; h++)
                          DropdownMenuItem(
                            value: h,
                            child: Text(rhythmTime(h * 60)),
                          ),
                      ],
                      onChanged: busy
                          ? null
                          : (v) {
                              if (v != null) {
                                setState(() => latest = v);
                              }
                            },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (scholarFailed)
          const Text(
            'Scholar unavailable. Suggestions cannot be accepted until task dates are refreshed.',
          ),
        if (untimed > 0)
          Text(
            '$untimed untimed Organiser items on this day; check their availability manually.',
          ),
        if (proposals.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'No available slots. Choose different hours or a different day.',
            ),
          ),
        for (final slot in proposals)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${rhythmTime(slot.minute)} – ${rhythmTime(slot.minute + slot.duration)}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    slot.learned
                        ? 'Learned preference · ${slot.evidence} nearby sessions over ${slot.days} days'
                        : 'Starter suggestion · not enough local evidence',
                  ),
                  if (slot.minute +
                              slot.duration +
                              (slot.duration >= 60 ? 10 : 5) <=
                          latest * 60 &&
                      !blocks(date).any(
                        (b) => b.overlaps(
                          slot.minute + slot.duration,
                          slot.duration >= 60 ? 10 : 5,
                        ),
                      ))
                    Text(
                      'Optional break: ${slot.duration >= 60 ? 10 : 5} min from ${rhythmTime(slot.minute + slot.duration)}',
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: busy || scholarFailed
                            ? null
                            : () => accept(slot),
                        icon: const Icon(Icons.event_available),
                        label: const Text('Add to calendar'),
                      ),
                      TextButton(
                        onPressed: busy ? null : () => skip(slot),
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          '${data.feedback.where((f) => f.status == 'Accepted').length} accepted · ${data.feedback.where((f) => f.status == 'Skipped').length} skipped',
        ),
        const SizedBox(height: 8),
        const Text(
          'Timed Organiser entries reserve one hour unless created by Rhythm. Scholar deadlines reserve 15 minutes either side. Untimed items and external calendars cannot be checked.',
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: busy
              ? null
              : () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AtlasPage(store: widget.store),
                    ),
                  );
                  if (mounted) {
                    setState(() => loading = true);
                    await load();
                  }
                },
          icon: const Icon(Icons.calendar_month_outlined),
          label: const Text('Open Atlas'),
        ),
      ],
    );
  }

  Widget history() {
    final rows = data.sessions.toList()
      ..sort((a, b) {
        final date = b.day.compareTo(a.day);
        return date != 0 ? date : b.minute.compareTo(a.minute);
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text(
              'No sessions recorded. Log a completed session to begin.',
            ),
          ),
        for (final s in rows.take(150))
          Card(
            child: ListTile(
              title: Text('${s.category} · ${s.duration} min'),
              subtitle: Text(
                '${s.day} · ${rhythmTime(s.minute)} · Focus ${s.focus}/5',
              ),
              onTap: busy ? null : () => log(s),
              trailing: IconButton(
                tooltip: 'Delete session',
                onPressed: busy ? null : () => remove(s),
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          ),
        if (rows.length > 150)
          const Text(
            'Showing your latest 150 sessions. All valid sessions are still retained.',
          ),
        TextButton(
          onPressed: busy ? null : clear,
          child: const Text('Clear Rhythm history'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'R H Y T H M',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      actions: [
        IconButton(
          tooltip: 'Open Chronos',
          onPressed: busy || loading
              ? null
              : () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ChronosPage(store: widget.store, source: repo),
                    ),
                  );
                  if (mounted) {
                    setState(() => loading = true);
                    await load();
                  }
                },
          icon: const Icon(Icons.timer_outlined),
        ),
        IconButton(
          tooltip: 'Refresh sources',
          onPressed: busy || loading
              ? null
              : () {
                  setState(() => loading = true);
                  load();
                },
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    floatingActionButton: loading || busy || failed
        ? null
        : FloatingActionButton.extended(
            onPressed: () => log(),
            icon: const Icon(Icons.add),
            label: const Text('Log session'),
          ),
    body: SafeArea(
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : failed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Rhythm records could not be opened. Nothing was overwritten.',
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() => loading = true);
                      load();
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 100),
              children: [
                if (busy) const LinearProgressIndicator(),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.timer_outlined),
                    title: const Text('Focus timer'),
                    subtitle: const Text(
                      'Focus timer, weekly planner & insights',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: busy
                        ? null
                        : () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ChronosPage(
                                  store: widget.store,
                                  source: repo,
                                ),
                              ),
                            );
                            if (mounted) {
                              setState(() => loading = true);
                              await load();
                            }
                          },
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < 3; i++)
                      ChoiceChip(
                        label: Text(['Patterns', 'Plan', 'History'][i]),
                        selected: tab == i,
                        onSelected: (_) => setState(() => tab = i),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (tab == 0) learn() else if (tab == 1) plan() else history(),
                const SizedBox(height: 16),
                const Text(
                  'Offline and opt-in. No background monitoring or access to Selene, finance, contacts or journal content.',
                ),
              ],
            ),
    ),
  );
}

class _RhythmLogEditor extends StatefulWidget {
  final RhythmSession? initial;
  const _RhythmLogEditor({this.initial});
  @override
  State<_RhythmLogEditor> createState() => _RhythmLogEditorState();
}

class _RhythmLogEditorState extends State<_RhythmLogEditor> {
  late final now = DateTime.now();
  late final defaultStart = now.subtract(const Duration(minutes: 25));
  late DateTime day = widget.initial == null
      ? DateTime(defaultStart.year, defaultStart.month, defaultStart.day)
      : rhythmDate(widget.initial!.day);
  late int minute =
      widget.initial?.minute ?? defaultStart.hour * 60 + defaultStart.minute;
  late int duration = widget.initial?.duration ?? 25,
      rating = widget.initial?.focus ?? 3;
  late String category = widget.initial?.category ?? 'Study';
  String error = '';
  Future<void> chooseDate() async {
    final n = DateTime.now();
    final choice = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(1900),
      lastDate: n,
    );
    if (choice != null && mounted) {
      setState(() => day = choice);
    }
  }

  Future<void> chooseTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (time != null && mounted) {
      setState(() => minute = time.hour * 60 + time.minute);
    }
  }

  void finish() {
    final key = rhythmDay(day);
    if (minute + duration > 1440 ||
        rhythmAt(key, minute + duration).isAfter(DateTime.now())) {
      setState(() => error = 'Choose a completed session within a single day.');
      return;
    }
    Navigator.pop(
      context,
      RhythmSession(
        id: widget.initial?.id ?? rhythmId(),
        day: key,
        category: category,
        minute: minute,
        duration: duration,
        focus: rating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Log completed session'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButton<String>(
            isExpanded: true,
            value: category,
            items: [
              for (final c in rhythmCategories)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() => category = v);
              }
            },
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: chooseDate,
                child: Text(DateFormat('d MMM yyyy').format(day)),
              ),
              OutlinedButton(
                onPressed: chooseTime,
                child: Text(rhythmTime(minute)),
              ),
            ],
          ),
          Text('Duration: $duration min'),
          Slider(
            min: 5,
            max: 180,
            divisions: 35,
            value: duration.clamp(5, 180).toDouble(),
            label: '$duration min',
            onChanged: (v) => setState(() => duration = v.round()),
          ),
          const Text('How focused did you feel?'),
          Wrap(
            spacing: 5,
            children: [
              for (var i = 1; i <= 5; i++)
                ChoiceChip(
                  label: Text('$i'),
                  selected: rating == i,
                  onSelected: (_) => setState(() => rating = i),
                ),
            ],
          ),
          const Text('1 = low · 5 = very focused'),
          if (error.isNotEmpty)
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: finish, child: const Text('Save')),
    ],
  );
}
