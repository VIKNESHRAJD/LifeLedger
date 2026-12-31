import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'aeon_page.dart';
import 'atlas_appearance.dart';
import 'chronos_adaptive_page.dart';
import 'chronos_focus.dart';
import 'chronos_model.dart';
import 'ledger_data.dart';
import 'ledger_export.dart';
import 'rhythm_model.dart';
import 'scholar_store.dart';

class ChronosPage extends StatefulWidget {
  final LedgerStore store;
  final RhythmStore? source;
  const ChronosPage({super.key, required this.store, this.source});
  @override
  State<ChronosPage> createState() => _ChronosPageState();
}

class _ChronosPageState extends State<ChronosPage> {
  RhythmStore? repository;
  RhythmData history = const RhythmData();
  ScholarData scholar = const ScholarData();
  bool loading = true, historyOk = false, tasksOk = false, busy = false;
  int tab = 0, duration = 25, earliest = 7, latest = 22, period = 7;
  String category = 'Study';
  DateTime day = DateTime.now();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) {
      setState(() => loading = true);
    }
    var hasHistory = false, hasTasks = false;
    try {
      final r = widget.source ?? await RhythmStore.open();
      final data = await r.read();
      repository = r;
      history = data;
      hasHistory = true;
    } catch (_) {
      /* Don't overwrite an unreadable file. */
    }
    try {
      scholar = await (await ScholarStore.open()).read();
      hasTasks = true;
    } catch (_) {
      /* Don't show incomplete booking suggestions as safe. */
    }
    if (mounted) {
      setState(() {
        historyOk = hasHistory;
        tasksOk = hasTasks;
        loading = false;
      });
    }
  }

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Widget pane(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AtlasGlass(
      padding: const EdgeInsets.all(16),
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
  Widget pair(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
  List<RhythmBlock> blocks(String key) {
    final items = <RhythmBlock>[];
    for (final item in widget.store.organiser.where(
      (o) => o.scheduled && !o.done && o.date == key,
    )) {
      final min = chronosMinute(item.time);
      if (min == null) {
        continue;
      }
      final known = item.id.startsWith('rhythm-')
          ? RegExp(r'RHYTHM duration: (\d+) min').firstMatch(item.details)
          : null;
      final length = known == null ? 60 : int.tryParse(known[1]!) ?? 60;
      items.add(RhythmBlock(min, min + length.clamp(1, 360).toInt()));
    }
    for (final t in scholar.tasks.where((t) => !t.done && t.due > 0)) {
      final due = DateTime.fromMillisecondsSinceEpoch(t.due);
      if (rhythmDay(due) == key) {
        final min = due.hour * 60 + due.minute;
        items.add(RhythmBlock(min - 15, min + 15));
      }
    }
    return items;
  }

  int untimed(String key) => widget.store.organiser
      .where(
        (o) =>
            o.scheduled &&
            !o.done &&
            o.date == key &&
            chronosMinute(o.time) == null,
      )
      .length;

  Future<void> chooseDay() async {
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    final last = DateTime(today.year, today.month, today.day + 23);
    final initial = day.isBefore(today) || day.isAfter(last) ? today : day;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: last,
    );
    if (picked != null && mounted) {
      setState(() => day = picked);
    }
  }

  Future<void> accept(RhythmSuggestion slot) async {
    if (busy || !historyOk || !tasksOk) {
      return;
    }
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add to calendar?'),
        content: Text(
          '${slot.category} · ${slot.day}\n${rhythmTime(slot.minute)} · ${slot.duration} min\nCheck any untimed commitments before confirming.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (answer != true || !mounted || busy) {
      return;
    }
    setState(() => busy = true);
    var created = false;
    try {
      scholar = await (await ScholarStore.open()).read();
      final latestData = await repository!.read();
      if (!mounted) {
        return;
      }
      if (!rhythmAt(slot.day, slot.minute).isAfter(DateTime.now()) ||
          blocks(slot.day).any((b) => b.overlaps(slot.minute, slot.duration)) ||
          widget.store.organiser.any((item) => item.id == slot.eventId) ||
          latestData.feedback.any((f) => f.key == slot.key)) {
        notice('Slot changed. Refresh suggestions and choose again.');
        return;
      }
      await widget.store.saveOrganiser(
        OrganiserItem(
          id: slot.eventId,
          kind: 'Event',
          title: '${slot.category} focus',
          date: slot.day,
          time: rhythmTime(slot.minute),
          details:
              'RHYTHM duration: ${slot.duration} min. CHRONOS suggestion; approved by you.',
        ),
      );
      created = true;
      await repository!.save(
        latestData.respond(
          RhythmFeedback(
            day: slot.day,
            category: slot.category,
            status: 'Accepted',
            minute: slot.minute,
            duration: slot.duration,
          ),
        ),
      );
      notice('Session added to Atlas.');
    } catch (_) {
      notice(
        created
            ? 'Calendar event created; feedback could not be saved.'
            : 'Could not add the session. Check your calendar.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
        await load();
      }
    }
  }

  Future<void> skip(RhythmSuggestion slot) async {
    if (busy || !historyOk || repository == null) {
      return;
    }
    setState(() => busy = true);
    try {
      final data = await repository!.read();
      if (!data.feedback.any((f) => f.key == slot.key)) {
        await repository!.save(
          data.respond(
            RhythmFeedback(
              day: slot.day,
              category: slot.category,
              status: 'Skipped',
              minute: slot.minute,
              duration: slot.duration,
            ),
          ),
        );
      }
      notice('Suggestion skipped.');
    } catch (_) {
      notice('Could not save feedback.');
    } finally {
      if (mounted) {
        setState(() => busy = false);
        await load();
      }
    }
  }

  Widget overview(DateTime now) {
    final rows = chronosDays(history, now, 7);
    final total = rows.fold<int>(0, (a, b) => a + b.minutes);
    final tasks = scholar.tasks.where((t) => !t.done && t.due > 0).toList()
      ..sort((a, b) => a.due.compareTo(b.due));
    final overdue = tasks
        .where((t) => t.due < now.millisecondsSinceEpoch)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        pane('Focus this week', [
          if (historyOk) ...[
            Text(
              '$total min',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            pair(
              'Completed sessions',
              '${rows.fold<int>(0, (a, b) => a + b.sessions)}',
            ),
            pair(
              'Active days',
              '${rows.where((d) => d.sessions > 0).length}/7',
            ),
          ] else
            const Text('History unavailable.'),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: !historyOk
                  ? null
                  : () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              ChronosFocusPage(repository: repository!),
                        ),
                      );
                      if (mounted) {
                        await load();
                      }
                    },
              icon: const Icon(Icons.timer_outlined),
              label: const Text('Start focus timer'),
            ),
          ),
        ]),
        pane('Study priorities', [
          if (!tasksOk)
            const Text('Scholar records unavailable.')
          else ...[
            pair('Overdue', '$overdue'),
            if (tasks.isEmpty) const Text('No dated unfinished tasks.'),
            for (final t in tasks.take(6))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  t.due < now.millisecondsSinceEpoch
                      ? Icons.warning_amber_rounded
                      : Icons.school_outlined,
                ),
                title: Text(
                  t.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  DateFormat('EEE, d MMM · HH:mm')
                      .format(DateTime.fromMillisecondsSinceEpoch(t.due)),
                ),
              ),
            const Text('Sorted by deadline; not inferred importance.'),
          ],
        ]),
      ],
    );
  }

  Widget planner(DateTime now) {
    final key = rhythmDay(day);
    final start = rhythmDay(now) == key
        ? ((now.hour * 60 + now.minute + 1) > earliest * 60
              ? now.hour * 60 + now.minute + 1
              : earliest * 60)
        : earliest * 60;
    final free = chronosFree(
      earliest: start,
      latest: latest * 60,
      blocked: blocks(key),
    );
    final suggestions = historyOk && tasksOk
        ? chronosWeek(
            data: history,
            now: now,
            start: day,
            category: category,
            duration: duration,
            earliest: earliest * 60,
            latest: latest * 60,
            blocked: blocks,
          )
        : <RhythmSuggestion>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        pane('Study & routine planner', [
          OutlinedButton.icon(
            onPressed: busy ? null : chooseDay,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(DateFormat('EEE, d MMM').format(day)),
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
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final n in rhythmDurations)
                ChoiceChip(
                  label: Text('$n min'),
                  selected: n == duration,
                  onSelected: busy ? null : (_) => setState(() => duration = n),
                ),
            ],
          ),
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
        ]),
        pane('Available windows · ${DateFormat('d MMM').format(day)}', [
          if (!tasksOk)
            const Text('Refresh Scholar before reviewing availability.')
          else if (free.isEmpty)
            const Text('No open window in these hours.')
          else
            for (final b in free)
              pair(
                '${rhythmTime(b.start)} – ${rhythmTime(b.end)}',
                '${b.end - b.start} min',
              ),
          if (untimed(key) > 0)
            Text(
              '${untimed(key)} untimed commitments must be checked manually.',
            ),
          const Text(
            'Only local timed events and study deadlines are checked. Normal calendar items reserve 60 minutes; deadlines reserve 15 minutes either side.',
          ),
        ]),
        pane('Seven-day suggestions', [
          if (suggestions.isEmpty)
            const Text(
              'No suggestions available. Check source availability or change hours.',
            ),
          for (final slot in suggestions) ...[
            const Divider(),
            pair(
              DateFormat('EEE, d MMM').format(rhythmDate(slot.day)),
              '${rhythmTime(slot.minute)} · ${slot.duration} min',
            ),
            Text(
              slot.learned
                  ? 'Learned from ${slot.evidence} sessions over ${slot.days} days'
                  : 'Starter suggestion · limited evidence',
            ),
            if (untimed(slot.day) > 0)
              Text('${untimed(slot.day)} untimed commitments'),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: busy ? null : () => accept(slot),
                  icon: const Icon(Icons.event_available),
                  label: const Text('Add'),
                ),
                TextButton(
                  onPressed: busy ? null : () => skip(slot),
                  child: const Text('Skip'),
                ),
              ],
            ),
          ],
        ]),
      ],
    );
  }

  Future<void> exportReport(DateTime now) async {
    if (busy || !historyOk) {
      return;
    }
    final days = chronosDays(history, now, period);
    final rows = [
      'Date,Recorded focus minutes,Sessions',
      for (final d in days) '${rhythmDay(d.date)},${d.minutes},${d.sessions}',
    ];
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export productivity report?'),
        content: const Text(
          'Daily focus totals only. The CSV is not encrypted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Export'),
          ),
        ],
      ),
    );
    if (!mounted || answer != true || busy) {
      return;
    }
    setState(() => busy = true);
    try {
      final ok = await saveDocument(
        'LifeLedger-Chronos-${rhythmDay(days.first.date)}-${rhythmDay(days.last.date)}.csv',
        'text/csv',
        Uint8List.fromList(utf8.encode(rows.join('\r\n'))),
      );
      if (ok) {
        notice('Report saved.');
      }
    } catch (_) {
      notice('Could not export report.');
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Widget activityCell(ChronosDay d, int max, ColorScheme theme) {
    final color = d.minutes == 0
        ? theme.surfaceContainerHighest
        : Color.alphaBlend(
            theme.primary.withValues(alpha: 0.2 + 0.65 * d.minutes / max),
            theme.surface,
          );
    final foreground = color.computeLuminance() > 0.179
        ? Colors.black
        : Colors.white;
    final label = '${DateFormat('d MMM').format(d.date)}: ${d.minutes} min';
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: color,
          ),
          alignment: Alignment.center,
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${d.date.day}', style: TextStyle(color: foreground)),
            ),
          ),
        ),
      ),
    );
  }

  Widget insights(DateTime now) {
    final days = chronosDays(history, now, period);
    final total = days.fold<int>(0, (a, b) => a + b.minutes);
    final categories = chronosCategories(history, now, period);
    final theme = Theme.of(context).colorScheme;
    final max = days.fold<int>(1, (a, b) => a > b.minutes ? a : b.minutes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final n in [7, 28])
              ChoiceChip(
                label: Text('$n days'),
                selected: period == n,
                onSelected: busy ? null : (_) => setState(() => period = n),
              ),
          ],
        ),
        const SizedBox(height: 12),
        pane('Recorded focus', [
          Text('$total min', style: Theme.of(context).textTheme.headlineLarge),
          pair(
            'Active days',
            '${days.where((d) => d.minutes > 0).length}/$period',
          ),
          pair('Sessions', '${days.fold<int>(0, (a, b) => a + b.sessions)}'),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 5,
            mainAxisSpacing: 5,
            children: [for (final d in days) activityCell(d, max, theme)],
          ),
          const SizedBox(height: 8),
          const Text(
            'Stronger colour indicates more recorded focus time. Days with no sessions are unrecorded, not assumed inactive.',
          ),
          OutlinedButton.icon(
            onPressed: busy ? null : () => exportReport(now),
            icon: const Icon(Icons.download_outlined),
            label: const Text('Export daily totals'),
          ),
        ]),
        pane('By category', [
          if (categories.isEmpty)
            const Text('Log a focus session to see your breakdown.'),
          for (final entry in categories.entries) ...[
            pair(entry.key, '${entry.value} min'),
            LinearProgressIndicator(
              value: total == 0 ? 0.0 : entry.value / total,
              minHeight: 7,
            ),
            const SizedBox(height: 8),
          ],
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Focus timer'),
        actions: [
          IconButton(
            tooltip: 'Open AEON',
            onPressed: loading || busy
                ? null
                : () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => AeonPage(
                          store: widget.store,
                          rhythmSource: widget.source,
                        ),
                      ),
                    );
                  },
            icon: const Icon(Icons.insights),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: loading || busy ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (!historyOk)
                    const Text(
                      'Rhythm history unavailable. Refresh before logging or planning.',
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final item in [
                        'Today',
                        'Plan',
                        'Insights',
                      ].asMap().entries)
                        ChoiceChip(
                          label: Text(item.value),
                          selected: tab == item.key,
                          onSelected: busy
                              ? null
                              : (_) => setState(() => tab = item.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (busy) const LinearProgressIndicator(),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.schedule),
                      title: const Text('Adaptive planner'),
                      subtitle: const Text('Adaptive planning & routines'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: busy || loading
                          ? null
                          : () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      ChronosAdaptivePage(store: widget.store),
                                ),
                              );
                            },
                    ),
                  ),
                  const SizedBox(height: 8),

                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.insights),
                      title: const Text('Activity insights'),
                      subtitle: const Text('Life analytics & reviews'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: busy
                          ? null
                          : () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => AeonPage(
                                    store: widget.store,
                                    rhythmSource: widget.source,
                                  ),
                                ),
                              );
                            },
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (tab == 0)
                    overview(now)
                  else if (tab == 1)
                    planner(now)
                  else if (historyOk)
                    insights(now),
                ],
              ),
      ),
    );
  }
}
