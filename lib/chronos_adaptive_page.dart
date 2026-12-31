import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'chronos_adaptive_model.dart';
import 'chronos_adaptive_calendar.dart';
import 'chronos_adaptive_sources.dart';
import 'chronos_adaptive_store.dart';
import 'chronos_adaptive_surface.dart';
import 'ledger_data.dart' show LedgerStore, newId;

class ChronosAdaptivePage extends StatefulWidget {
  final LedgerStore store;
  final List<ChronoWork> academicSeeds;
  const ChronosAdaptivePage({
    super.key,
    required this.store,
    this.academicSeeds = const [],
  });
  @override
  State<ChronosAdaptivePage> createState() => _ChronosAdaptivePageState();
}

class _ChronosAdaptivePageState extends State<ChronosAdaptivePage> {
  ChronoRepository? repo;
  ChronoData? data;
  ChronoInputs? inputs;
  bool busy = false, imported = false;
  int tab = 0;
  String status = '';
  Timer? timer;
  @override
  void initState() {
    super.initState();
    if (widget.academicSeeds.isNotEmpty) {
      tab = 1;
    }
    refresh();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && !busy) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void notice(String message) {
    if (mounted) {
      setState(() => status = message);
    }
  }

  Future<void> run(Future<void> Function() operation) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      status = '';
    });
    try {
      await operation();
    } on FormatException catch (e) {
      notice(e.message);
    } catch (_) {
      notice(
        'Could not complete the operation. Refresh before retrying; existing files are not reset.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> refresh() => run(() async {
    final r = await ChronoRepository.open();
    final d = await r.read();
    await widget.store.reload();
    final sources = await chronoInputs(widget.store, DateTime.now());
    if (mounted) {
      setState(() {
        repo = r;
        data = d;
        inputs = sources;
      });
    }
  });
  ChronoPlan plan(ChronoData d, ChronoInputs c, DateTime now) =>
      ChronoPlan.build(
        data: d,
        now: now,
        calendar: c.calendar,
        focus: c.focus,
        untimed: c.untimed,
      );
  Future<void> save(ChronoData next, ChronoData previous) async {
    if (repo == null) {
      throw const FormatException('Planner not loaded');
    }
    await repo!.save(next, previous.encode());
    if (mounted) {
      setState(() => data = next);
    }
  }

  Future<bool> confirm(String title, String content, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(content),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> edit([ChronoWork? existing]) => run(() async {
    final d = data;
    if (d == null) {
      return;
    }
    if (existing != null && d.reserved(existing.id) > 0) {
      notice(
        'Postpone or cancel planned blocks before editing this work item.',
      );
      return;
    }
    final next = await showDialog<ChronoWork>(
      context: context,
      builder: (_) => _ChronoWorkEditor(existing: existing),
    );
    if (next == null || !mounted) {
      return;
    }
    if (next.estimate < d.completed(next.id)) {
      notice('Estimate cannot be less than completed time.');
      return;
    }
    await save(d.put(next), d);
    notice('Work saved. No calendar records changed.');
  });
  Future<void> removeWork(ChronoWork w) => run(() async {
    final d = data;
    if (d == null || d.slots.any((s) => s.workId == w.id)) {
      return;
    }
    if (!await confirm(
          'Remove work?',
          'This work item has no session history.',
          'Remove',
        ) ||
        !mounted) {
      return;
    }
    await save(d.copy(work: d.work.where((v) => v.id != w.id).toList()), d);
    notice('Work removed.');
  });
  Future<void> importAcademic() => run(() async {
    final d = data;
    if (d == null) {
      return;
    }
    final seeds = widget.academicSeeds
        .where((s) => !d.work.any((w) => w.id == s.id))
        .toList();
    if (seeds.isEmpty) {
      notice('These deadlines are already in the planner.');
      return;
    }
    if (!await confirm(
          'Copy deadlines?',
          'Add ${seeds.length} anonymous exam or assignment deadlines, each with a provisional 120-minute estimate. No exam names, notes or PDFs will be copied.',
          'Add',
        ) ||
        !mounted) {
      return;
    }
    await save(d.copy(work: [...d.work, ...seeds]), d);
    if (mounted) {
      setState(() => imported = true);
    }
    notice('Deadlines copied. Review estimates in Work.');
  });
  Future<void> preferences() => run(() async {
    final d = data;
    if (d == null) {
      return;
    }
    final p = await showDialog<ChronoPrefs>(
      context: context,
      builder: (_) => _ChronoPrefsEditor(value: d.prefs),
    );
    if (p == null || !mounted) {
      return;
    }
    await save(d.copy(prefs: p), d);
    notice('Planning limits saved; approved blocks remain unchanged.');
  });
  Future<void> approve(List<ChronoSuggestion> selected) => run(() async {
    final old = data;
    if (old == null || selected.isEmpty) {
      return;
    }
    final total = selected.fold<int>(0, (n, s) => n + s.duration);
    if (!await confirm(
          'Approve schedule?',
          '${selected.length} session(s), $total min. Only these blocks will be added to CHRONOS. Existing Atlas and Academia records remain unchanged.',
          'Approve',
        ) ||
        !mounted) {
      return;
    }
    final current = await repo!.read();
    if (current.encode() != old.encode()) {
      throw const FormatException('Planner changed; refresh and review again.');
    }
    await widget.store.reload();
    final c = await chronoInputs(widget.store, DateTime.now());
    if (!mounted) {
      return;
    }
    if (!c.safe) {
      notice(c.note);
      return;
    }
    final fresh = plan(current, c, DateTime.now());
    if (selected.map((v) => v.key).toSet().length != selected.length ||
        selected.any((s) => !fresh.contains(s))) {
      notice('Availability changed. Refresh and choose a current suggestion.');
      return;
    }
    final slots = [
      for (final s in selected)
        ChronoSlot(newId(), s.workId, s.day, s.minute, s.duration),
    ];
    await save(current.copy(slots: [...current.slots, ...slots]), current);
    if (mounted) {
      setState(() => inputs = c);
    }
    notice('Approved. Open Schedule to track sessions or set reminders.');
  });
  Future<void> changeSlot(ChronoSlot slot, String action) => run(() async {
    final d = data;
    if (d == null || slot.state != 'Planned') {
      return;
    }
    ChronoSlot next;
    if (action == 'Completed') {
      final logged = await showDialog<ChronoSlot>(
        context: context,
        builder: (_) => _ChronoCompletion(slot: slot),
      );
      if (logged == null || !mounted) {
        return;
      }
      final start = logged.actualStart,
          end = start + logged.actualMinutes * 60000;
      if (d.slots.any(
        (s) =>
            s.state == 'Completed' &&
            s.actualStart < end &&
            s.actualStart + s.actualMinutes * 60000 > start,
      )) {
        notice('This actual time overlaps another completion. Review the log.');
        return;
      }
      next = logged;
    } else {
      if (!await confirm(
            action == 'Postponed'
                ? 'Postpone this block?'
                : 'Cancel this block?',
            'The time will be released for new suggestions. Nothing will be rescheduled until you approve another block.',
            action == 'Postponed' ? 'Postpone' : 'Cancel block',
          ) ||
          !mounted) {
        return;
      }
      next = slot.finish(action);
    }
    await save(d.putSlot(next), d);
    if (chronoNativeReminders) {
      final message = await chronoReminder(slot, cancel: true);
      notice('$action. $message');
    } else {
      notice('$action.');
    }
  });
  Future<void> remind(ChronoSlot s, bool cancel) => run(() async {
    if (s.state != 'Planned' && !cancel) {
      return;
    }
    if (!cancel &&
        (!await confirm(
              'Set reminder?',
              'Android will request a generic task notification ten minutes before this session. Delivery can be delayed and requires notifications to be enabled.',
              'Set',
            ) ||
            !mounted)) {
      return;
    }
    notice(await chronoReminder(s, cancel: cancel));
  });

  String titleOf(String id) {
    for (final w in data?.work ?? const <ChronoWork>[]) {
      if (w.id == id) {
        return w.title;
      }
    }
    return 'Work item';
  }

  Widget pane(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: ChronoSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    ),
  );
  Widget metric(String label, String value) => SizedBox(
    width: 150,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: Theme.of(context).textTheme.headlineSmall),
        Text(label),
      ],
    ),
  );
  List<Widget> dashboard(
    ChronoData d,
    ChronoInputs c,
    ChronoPlan p,
    DateTime now,
  ) {
    final today = chronoDay(now);
    final weekEnd = chronoDay(chronoPlus(now, 6));
    final total = p.suggestions.fold<int>(0, (n, s) => n + s.duration);
    final unplaced = p.unplaced.values.fold<int>(0, (n, v) => n + v);
    final todaySlots = p.suggestions.where((s) => s.day == today).toList();
    final best = p.routine.bestHour;
    return [
      pane('Today', [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            metric(
              'Suggested minutes',
              '${todaySlots.fold<int>(0, (n, s) => n + s.duration)}',
            ),
            metric('Daily focus budget', '${p.routine.budget} min'),
            metric('Overdue work', '${p.overdue}'),
            metric('Missed blocks', '${p.missed}'),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          best == null
              ? 'Log focus on at least three previous days to identify a preferred hour.'
              : 'Most logged focus time: ${chronoTime(best * 60)}–${chronoTime((best + 1) * 60)}.',
        ),
        Text(
          '${p.routine.days} observed days / last 28 days. Routine is based on logged time, not measured performance.',
        ),
      ]),
      pane('Weekly balance', [
        Text('$today – $weekEnd'),
        Text('$total min proposed · $unplaced min not yet placed'),
        for (var i = 0; i < 7; i++)
          Builder(
            builder: (context) {
              final day = chronoDay(chronoPlus(now, i));
              final minutes = p.suggestions
                  .where((s) => s.day == day)
                  .fold<int>(0, (n, s) => n + s.duration);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    SizedBox(width: 65, child: Text(day.substring(5))),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: (minutes / p.routine.budget)
                            .clamp(0.0, 1.0)
                            .toDouble(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 62,
                      child: Text('$minutes min', textAlign: TextAlign.end),
                    ),
                  ],
                ),
              );
            },
          ),
        if (unplaced > 0)
          const Text(
            'Review deadlines, available time or estimates. Work is never forced outside your limits.',
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: busy ? null : preferences,
          icon: const Icon(Icons.tune),
          label: const Text('Planning preferences'),
        ),
      ]),
      pane('Routine by hour', [
        if (best == null) const Text('Not enough logged days yet.'),
        if (best != null)
          for (final h
              in ([for (var i = 0; i < 24; i++) i]..sort(
                    (a, b) => p.routine.hours[b].compareTo(p.routine.hours[a]),
                  ))
                  .where((h) => p.routine.hours[h] > 0)
                  .take(5))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(chronoTime(h * 60)),
              trailing: Text('${p.routine.hours[h]} min'),
            ),
      ]),
      pane('Recommendations', [
        if (d.work.isEmpty)
          const Text('Add study, exam or personal work to start planning.'),
        if (p.overdue > 0)
          const Text(
            'Review overdue work. CHRONOS does not silently extend deadlines.',
          ),
        if (p.missed > 0)
          const Text(
            'Resolve missed blocks by logging completion or postponing them.',
          ),
        for (final w in d.work.where((w) => d.delays(w.id) >= 2).take(10))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: Text(w.title),
            subtitle: Text(
              '${d.delays(w.id)} postponements · consider smaller blocks',
            ),
          ),
        Text(c.note),
        if (c.safe)
          FilledButton(
            onPressed: busy ? null : () => setState(() => tab = 2),
            child: const Text('Review proposed sessions'),
          ),
      ]),
    ];
  }

  List<Widget> workList(ChronoData d, DateTime now) => [
    if (widget.academicSeeds.isNotEmpty && !imported)
      pane('Academic deadlines', [
        Text('${widget.academicSeeds.length} anonymous deadlines available'),
        FilledButton(
          onPressed: busy ? null : importAcademic,
          child: const Text('Copy deadlines'),
        ),
      ]),
    FilledButton.icon(
      onPressed: busy ? null : () => edit(),
      icon: const Icon(Icons.add),
      label: const Text('Add work'),
    ),
    const SizedBox(height: 12),
    if (d.work.isEmpty)
      pane('No work yet', [
        const Text('Enter an estimate and deadline for the planner.'),
      ]),
    for (final w in (d.work.toList()..sort((a, b) => a.due.compareTo(b.due))))
      pane(w.title, [
        Text(
          '${w.kind} · due ${w.due}${w.kind == 'Exam' ? ' · preparation ends before exam day' : ''}',
        ),
        Text(
          '${d.completed(w.id)} / ${w.estimate} min logged · ${d.reserved(w.id)} min reserved',
        ),
        if (d.delays(w.id) > 0) Text('${d.delays(w.id)} postponements'),
        if (w.lastDay.compareTo(chronoDay(now)) < 0 && d.remaining(w) > 0)
          const Text('Deadline passed; revise manually.'),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (d.completed(w.id) / w.estimate).clamp(0.0, 1.0).toDouble(),
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: busy ? null : () => edit(w),
              child: const Text('Edit'),
            ),
            if (!d.slots.any((s) => s.workId == w.id))
              TextButton(
                onPressed: busy ? null : () => removeWork(w),
                child: const Text('Remove'),
              ),
          ],
        ),
      ]),
  ];
  List<Widget> schedule(
    ChronoData d,
    ChronoInputs c,
    ChronoPlan p,
    DateTime now,
  ) {
    final active = d.slots.where((s) => s.state == 'Planned').toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final recent = d.slots.where((s) => s.state != 'Planned').toList()
      ..sort((a, b) => b.start.compareTo(a.start));
    return [
      pane('Approved schedule', [
        if (active.isEmpty) const Text('No approved sessions yet.'),
        for (final s in active.take(100))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titleOf(s.workId),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text('${s.day} · ${chronoTime(s.minute)} · ${s.duration} min'),
                if (!s.start.isAfter(now)) const Text('Due / started'),
                if (c.calendar.any(
                      (v) =>
                          v.day == s.day &&
                          v.overlaps(s.minute, s.minute + s.duration),
                    ) ||
                    c.untimed.contains(s.day))
                  const Text(
                    'Calendar conflict since approval. Review before acting.',
                  ),
                if (s.start.isAfter(now) &&
                    s.start.difference(now) <= const Duration(minutes: 30))
                  const Text('Upcoming within 30 minutes'),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    OutlinedButton(
                      onPressed: busy || s.start.isAfter(now)
                          ? null
                          : () => changeSlot(s, 'Completed'),
                      child: const Text('Log session'),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => changeSlot(s, 'Postponed'),
                      child: const Text('Postpone'),
                    ),
                    TextButton(
                      onPressed: busy ? null : () => changeSlot(s, 'Cancelled'),
                      child: const Text('Cancel block'),
                    ),
                    if (chronoNativeReminders)
                      TextButton(
                        onPressed: busy ? null : () => remind(s, false),
                        child: const Text('Remind 10 min before'),
                      ),
                    if (chronoNativeReminders)
                      TextButton(
                        onPressed: busy ? null : () => remind(s, true),
                        child: const Text('Clear reminder'),
                      ),
                  ],
                ),
                const Divider(),
              ],
            ),
          ),
        if (active.length > 100)
          const Text(
            'Showing first 100 sessions. Resolve earlier sessions to see more.',
          ),
      ]),
      if (!c.safe) pane('Planning paused', [Text(c.note)]),
      if (c.safe)
        for (var i = 0; i < 7; i++)
          Builder(
            builder: (context) {
              final day = chronoDay(chronoPlus(now, i));
              final rows = p.suggestions.where((s) => s.day == day).toList();
              if (rows.isEmpty) {
                return const SizedBox.shrink();
              }
              return pane('Proposed · $day', [
                for (final s in rows)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(titleOf(s.workId)),
                    subtitle: Text(
                      '${chronoTime(s.minute)} · ${s.duration} min',
                    ),
                    trailing: TextButton(
                      onPressed: busy ? null : () => approve([s]),
                      child: const Text('Approve'),
                    ),
                  ),
                FilledButton(
                  onPressed: busy ? null : () => approve(rows),
                  child: const Text('Approve this day'),
                ),
              ]);
            },
          ),
      if (c.safe && p.suggestions.isEmpty)
        pane('Suggestions', [
          const Text(
            'No additional sessions fit the current work, deadlines and availability.',
          ),
        ]),
      if (recent.isNotEmpty)
        pane('Recent session outcomes', [
          for (final s in recent.take(20))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(titleOf(s.workId)),
              subtitle: Text('${s.day} · ${s.state}'),
              trailing: Text(
                s.state == 'Completed'
                    ? '${s.actualMinutes} min'
                    : '${s.duration} min',
              ),
            ),
          if (chronoNativeReminders)
            for (final s in recent.take(20))
              TextButton(
                onPressed: busy ? null : () => remind(s, true),
                child: Text(
                  'Clear reminder · ${titleOf(s.workId)} · ${s.day} ${chronoTime(s.minute)}',
                ),
              ),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = data, c = inputs, now = DateTime.now();
    final p = d == null || c == null ? null : plan(d, c, now);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Adaptive planner'),
        actions: [
          IconButton(
            tooltip: 'Refresh planner',
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Planning preferences',
            onPressed: busy || d == null ? null : preferences,
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (busy) const LinearProgressIndicator(),
            if (status.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(status),
              ),
            if (d == null || c == null || p == null)
              const Text('Planner unavailable. Refresh to retry.')
            else ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final option in const [
                    'Today',
                    'Work',
                    'Schedule',
                  ].asMap().entries)
                    ChoiceChip(
                      label: Text(option.value),
                      selected: tab == option.key,
                      onSelected: busy
                          ? null
                          : (_) => setState(() => tab = option.key),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (tab == 0)
                ...dashboard(d, c, p, now)
              else if (tab == 1)
                ...workList(d, now)
              else
                ...schedule(d, c, p, now),
              const Text(
                'Local planner · suggestions need approval · no automatic cloud upload',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChronoWorkEditor extends StatefulWidget {
  final ChronoWork? existing;
  const _ChronoWorkEditor({this.existing});
  @override
  State<_ChronoWorkEditor> createState() => _ChronoWorkEditorState();
}

class _ChronoWorkEditorState extends State<_ChronoWorkEditor> {
  late final TextEditingController title;
  late final TextEditingController effort;
  late String kind;
  late DateTime due;
  String? error;
  @override
  void initState() {
    super.initState();
    final w = widget.existing;
    title = TextEditingController(text: w?.title ?? '');
    effort = TextEditingController(text: (w?.estimate ?? 120).toString());
    kind = w?.kind ?? 'Study';
    due = w == null ? chronoPlus(DateTime.now(), 7) : chronoDate(w.due);
  }

  @override
  void dispose() {
    title.dispose();
    effort.dispose();
    super.dispose();
  }

  Future<void> chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: due,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (selected != null && mounted) {
      setState(() => due = selected);
    }
  }

  void submit() {
    final n = int.tryParse(effort.text.trim());
    if (title.text.trim().isEmpty ||
        title.text.trim().length > 160 ||
        n == null ||
        n < 15 ||
        n > 1440 ||
        n % 15 != 0) {
      setState(
        () => error = 'Enter a title and 15–1440 minutes in multiples of 15.',
      );
      return;
    }
    Navigator.pop(
      context,
      ChronoWork(
        widget.existing?.id ?? newId(),
        title.text.trim(),
        kind,
        chronoDay(due),
        n,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'New work' : 'Edit work'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: title,
            maxLength: 160,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final k in chronoKinds)
                ChoiceChip(
                  label: Text(k),
                  selected: kind == k,
                  onSelected: (_) => setState(() => kind = k),
                ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: chooseDate,
            icon: const Icon(Icons.calendar_today),
            label: Text('Due ${chronoDay(due)}'),
          ),
          if (kind == 'Exam')
            const Text('Preparation is scheduled before exam day.'),
          TextField(
            controller: effort,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Estimated total minutes',
              errorText: error,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: submit, child: const Text('Save')),
    ],
  );
}

class _ChronoPrefsEditor extends StatefulWidget {
  final ChronoPrefs value;
  const _ChronoPrefsEditor({required this.value});
  @override
  State<_ChronoPrefsEditor> createState() => _ChronoPrefsEditorState();
}

class _ChronoPrefsEditorState extends State<_ChronoPrefsEditor> {
  late int cap, block, earliest, latest, rest;
  late bool adaptive;
  String? error;
  @override
  void initState() {
    super.initState();
    final p = widget.value;
    cap = p.cap;
    block = p.block;
    earliest = p.earliest;
    latest = p.latest;
    rest = p.rest;
    adaptive = p.adaptive;
  }

  Widget choices(
    String label,
    List<int> options,
    int selected,
    void Function(int) change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      Wrap(
        spacing: 6,
        children: [
          for (final value in options)
            ChoiceChip(
              label: Text('$value min'),
              selected: value == selected,
              onSelected: (_) => setState(() => change(value)),
            ),
        ],
      ),
    ],
  );
  Future<void> chooseTime(bool start) async {
    final minute = start ? earliest : latest;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60 % 24, minute: minute % 60),
    );
    if (time != null && mounted) {
      setState(() {
        if (start) {
          earliest = time.hour * 60 + time.minute;
        } else {
          latest = time.hour * 60 + time.minute;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Planning preferences'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          choices(
            'Daily limit',
            const [60, 90, 120, 180, 240, 360],
            cap,
            (v) => cap = v,
          ),
          choices(
            'Session length',
            const [15, 30, 45, 60, 90],
            block,
            (v) => block = v,
          ),
          choices('Break', const [5, 10, 15, 30], rest, (v) => rest = v),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => chooseTime(true),
                child: Text('From ${chronoTime(earliest)}'),
              ),
              OutlinedButton(
                onPressed: () => chooseTime(false),
                child: Text('Until ${chronoTime(latest)}'),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Adapt to logged focus'),
            subtitle: const Text(
              'After five historical days, use the median daily minutes within your limit.',
            ),
            value: adaptive,
            onChanged: (v) => setState(() => adaptive = v),
          ),
          if (error != null) Text(error!),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (earliest >= latest || block > cap || latest - earliest < 15) {
            setState(
              () => error = 'Choose a valid time window and session length within the daily limit.',
            );
            return;
          }
          Navigator.pop(
            context,
            ChronoPrefs(
              cap: cap,
              block: block,
              earliest: earliest,
              latest: latest,
              rest: rest,
              adaptive: adaptive,
            ),
          );
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _ChronoCompletion extends StatefulWidget {
  final ChronoSlot slot;
  const _ChronoCompletion({required this.slot});
  @override
  State<_ChronoCompletion> createState() => _ChronoCompletionState();
}

class _ChronoCompletionState extends State<_ChronoCompletion> {
  late DateTime actual;
  late final TextEditingController minutes;
  String? error;
  @override
  void initState() {
    super.initState();
    actual = widget.slot.start;
    minutes = TextEditingController(text: widget.slot.duration.toString());
  }

  @override
  void dispose() {
    minutes.dispose();
    super.dispose();
  }

  Future<void> pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: actual,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (date != null && mounted) {
      setState(
        () => actual = DateTime(
          date.year,
          date.month,
          date.day,
          actual.hour,
          actual.minute,
        ),
      );
    }
  }

  Future<void> pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(actual),
    );
    if (time != null && mounted) {
      setState(
        () => actual = DateTime(
          actual.year,
          actual.month,
          actual.day,
          time.hour,
          time.minute,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Log actual focus'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Confirm when you really started and how long you worked. This informs future recommendations.',
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: pickDate,
                child: Text(chronoDay(actual)),
              ),
              OutlinedButton(
                onPressed: pickTime,
                child: Text(chronoTime(actual.hour * 60 + actual.minute)),
              ),
            ],
          ),
          TextField(
            controller: minutes,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Actual minutes',
              errorText: error,
            ),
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
        onPressed: () {
          final duration = int.tryParse(minutes.text.trim());
          if (duration == null ||
              duration < 15 ||
              duration > 360 ||
              duration % 15 != 0 ||
              actual.add(Duration(minutes: duration)).isAfter(DateTime.now())) {
            setState(
              () => error = 'Use 15–360 minutes in 15-minute units; the session must have ended.',
            );
            return;
          }
          Navigator.pop(
            context,
            widget.slot.finish(
              'Completed',
              start: actual.millisecondsSinceEpoch,
              minutes: duration,
            ),
          );
        },
        child: const Text('Log'),
      ),
    ],
  );
}
