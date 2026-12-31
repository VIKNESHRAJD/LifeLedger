import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'atlas_appearance.dart';
import 'chronos_adaptive_page.dart';
import 'academia_page.dart';
import 'horizon_store.dart';
import 'ledger_data.dart';
import 'oracle_model.dart';
import 'rhythm_model.dart';
import 'scholar_store.dart';

class OraclePage extends StatefulWidget {
  final LedgerStore store;
  final RhythmStore? rhythmSource;
  const OraclePage({super.key, required this.store, this.rhythmSource});
  @override
  State<OraclePage> createState() => _OraclePageState();
}

class _OraclePageState extends State<OraclePage> {
  RhythmStore? repository;
  RhythmData? history;
  List<ScholarTask>? tasks;
  HorizonData? horizon;
  bool loading = true, busy = false, adaptive = true;
  String category = 'Study';
  int cap = 90, duration = 25, window = 0;
  static const windows = [(480, 1320), (360, 600), (480, 1080), (1080, 1320)];
  static const windowLabels = ['8 am–10 pm', '6–10 am', '8 am–6 pm', '6–10 pm'];

  OracleSettings get settings => OracleSettings(
    category: category,
    cap: cap,
    duration: duration,
    earliest: windows[window].$1,
    latest: windows[window].$2,
    adaptive: adaptive,
  );

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (!mounted) {
      return;
    }
    setState(() => loading = true);
    RhythmData? r;
    List<ScholarTask>? t;
    HorizonData? h;
    try {
      repository = widget.rhythmSource ?? await RhythmStore.open();
      r = await repository!.read();
    } catch (_) {
      /* Preserve unreadable files. */
    }
    try {
      t = (await (await ScholarStore.open()).read()).tasks;
    } catch (_) {
      /* Scheduling cannot proceed. */
    }
    try {
      h = await (await HorizonStore.open()).read();
    } catch (_) {
      /* Goal status unavailable. */
    }
    if (mounted) {
      setState(() {
        history = r;
        tasks = t;
        horizon = h;
        loading = false;
      });
    }
  }

  OraclePlan? plan(DateTime now) {
    final r = history, t = tasks;
    if (r == null || t == null) {
      return null;
    }
    return OraclePlan.build(
      history: r,
      now: now,
      settings: settings,
      calendar: widget.store.organiser,
      tasks: t,
      goals: horizon?.goals ?? const [],
    );
  }

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> respond(RhythmSuggestion slot, {required bool accept}) async {
    if (busy || loading || repository == null) {
      return;
    }
    if (accept) {
      final answer = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Add focus session?'),
          content: Text(
            '${slot.category} · ${slot.day}\n${rhythmTime(slot.minute)} · ${slot.duration} min\nReview calendar commitments; unknown durations are estimated.',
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
    }
    setState(() => busy = true);
    var created = false;
    try {
      final r = await repository!.read();
      final t = (await (await ScholarStore.open()).read()).tasks;
      await widget.store.reload();
      if (!mounted) {
        return;
      }
      final fresh = OraclePlan.build(
        history: r,
        now: DateTime.now(),
        settings: settings,
        calendar: widget.store.organiser,
        tasks: t,
        goals: horizon?.goals ?? const [],
      );
      if (!fresh.contains(slot) ||
          widget.store.organiser.any((o) => o.id == slot.eventId) ||
          r.feedback.any((f) => f.key == slot.key)) {
        notice('Plan changed. Choose a refreshed suggestion.');
        return;
      }
      if (accept) {
        await widget.store.saveOrganiser(
          OrganiserItem(
            id: slot.eventId,
            kind: 'Event',
            title: '${slot.category} focus',
            date: slot.day,
            time: rhythmTime(slot.minute),
            details:
                'RHYTHM duration: ${slot.duration} min. ORACLE suggestion; approved by you.',
          ),
        );
        created = true;
      }
      await repository!.save(
        r.respond(
          RhythmFeedback(
            day: slot.day,
            category: slot.category,
            status: accept ? 'Accepted' : 'Skipped',
            minute: slot.minute,
            duration: slot.duration,
          ),
        ),
      );
      notice(accept ? 'Session added to Atlas.' : 'Suggestion skipped.');
    } catch (_) {
      notice(
        created
            ? 'Calendar event saved; feedback could not be recorded.'
            : 'Could not update the plan. Check your calendar.',
      );
    } finally {
      if (mounted) {
        await load();
      }
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  String time(int n) => n < 60 ? '$n min' : '${n ~/ 60}h ${n % 60}m';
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
        const SizedBox(width: 10),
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

  Widget choices<T>(
    String label,
    List<T> values,
    T selected,
    String Function(T) display,
    void Function(T) change,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final v in values)
              ChoiceChip(
                label: Text(display(v)),
                selected: selected == v,
                onSelected: busy || loading
                    ? null
                    : (_) => setState(() => change(v)),
              ),
          ],
        ),
      ],
    ),
  );

  Widget preferences() => pane('Preferences', [
    choices<String>(
      'Focus type',
      rhythmCategories,
      category,
      (v) => v,
      (v) => category = v,
    ),
    choices<int>(
      'Daily limit',
      const [60, 90, 120, 180],
      cap,
      time,
      (v) => cap = v,
    ),
    choices<int>(
      'Session length',
      const [25, 45, 60],
      duration,
      time,
      (v) => duration = v,
    ),
    choices<int>(
      'Focus window',
      const [0, 1, 2, 3],
      window,
      (v) => windowLabels[v],
      (v) => window = v,
    ),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Adapt to my routine'),
      subtitle: const Text('Use recent logged focus time, within your limit.'),
      value: adaptive,
      onChanged: busy || loading ? null : (v) => setState(() => adaptive = v),
    ),
  ]);

  Widget overview(OraclePlan data) => pane('Next 7 days', [
    LayoutBuilder(
      builder: (context, constraints) {
        final theme = Theme.of(context);
        final width = constraints.maxWidth >= 300
            ? (constraints.maxWidth - 10) / 2
            : constraints.maxWidth;
        Widget metric(String label, String value) => SizedBox(
          width: width,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: theme.textTheme.headlineSmall),
                Text(label),
              ],
            ),
          ),
        );
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            metric('Suggested', time(data.proposedMinutes)),
            metric('Focus sessions', '${data.proposedSessions}'),
            metric('Daily focus budget', time(data.routine.budget)),
            metric('Overdue tasks', '${data.overdueTasks}'),
          ],
        );
      },
    ),
    const SizedBox(height: 8),
    if (data.routine.median != null)
      pair('Median logged focus (active days)', time(data.routine.median!))
    else
      pair('Routine evidence', '${data.routine.observedDays} / 5 days'),
    if (horizon != null)
      pair('Overdue Horizon goals', '${data.overdueGoals}')
    else
      const Text('Horizon goal status unavailable.'),
    const Text('Plans use logged sessions, not a prediction of performance.'),
  ]);

  Widget slotCard(RhythmSuggestion slot) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${rhythmTime(slot.minute)}–${rhythmTime(slot.minute + slot.duration)} • ${time(slot.duration)}',
              style: theme.textTheme.titleMedium,
            ),
            Text(
              slot.learned
                  ? 'Routine match · ${slot.evidence} sessions on ${slot.days} days'
                  : 'Available starter slot',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilledButton.icon(
                  onPressed: busy ? null : () => respond(slot, accept: true),
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                ),
                OutlinedButton(
                  onPressed: busy ? null : () => respond(slot, accept: false),
                  child: const Text('Skip'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget dayCard(
    OracleDay day,
  ) => pane(DateFormat('EEE, d MMM').format(day.date), [
    pair('Tasks due', '${day.taskDue}'),
    if (horizon != null) pair('Goals due', '${day.goalDue}'),
    pair('Calendar / deadline blocks', time(day.blockedMinutes)),
    if (day.recordedMinutes > 0)
      pair('Logged focus', time(day.recordedMinutes)),
    if (day.plannedMinutes > 0) pair('Booked focus', time(day.plannedMinutes)),
    if (day.assumed > 0)
      Text('${day.assumed} calendar durations estimated at 60 min each.'),
    if (day.untimed > 0)
      Text(
        '${day.untimed} untimed commitments — add times in Atlas before planning.',
      )
    else if (day.suggestions.isEmpty)
      const Text('No new session fits the current limit and window.')
    else ...[
      pair('Proposed focus', time(day.proposedMinutes)),
      LinearProgressIndicator(
        value:
            ((day.recordedMinutes + day.plannedMinutes + day.proposedMinutes) /
                    day.budget)
                .clamp(0.0, 1.0)
                .toDouble(),
      ),
      for (final slot in day.suggestions) slotCard(slot),
    ],
  ]);

  @override
  Widget build(BuildContext context) {
    final data = loading ? null : plan(DateTime.now());
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly planner'),
        actions: [
          IconButton(
            tooltip: 'Refresh plan',
            onPressed: busy || loading ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: loading
            ? const Center(child: Text('Building your plan…'))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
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
                      leading: const Icon(Icons.school_outlined),
                      title: const Text('Academia'),
                      subtitle: const Text('Secure student workspace'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: busy
                          ? null
                          : () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      AcademiaPage(store: widget.store),
                                ),
                              );
                              if (mounted) {
                                await load();
                              }
                            },
                    ),
                  ),

                  if (data == null) ...[
                    const Text(
                      'Rhythm or Scholar could not be read. Planning is paused until both sources are available.',
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: busy ? null : load,
                      child: const Text('Retry'),
                    ),
                  ] else ...[
                    overview(data),
                    preferences(),
                    Text(
                      'Proposed schedule',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        '10-minute buffers. Review and add sessions individually.',
                      ),
                    ),
                    for (final day in data.days) dayCard(day),
                  ],
                ],
              ),
      ),
    );
  }
}
