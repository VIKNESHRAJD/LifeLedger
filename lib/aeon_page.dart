import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'aeon_model.dart';
import 'atlas_appearance.dart';
import 'oracle_page.dart';
import 'horizon_store.dart';
import 'ledger_data.dart';
import 'ledger_export.dart';
import 'rhythm_model.dart';
import 'scholar_store.dart';

class AeonPage extends StatefulWidget {
  final LedgerStore store;
  final RhythmStore? rhythmSource;
  const AeonPage({super.key, required this.store, this.rhythmSource});
  @override
  State<AeonPage> createState() => _AeonPageState();
}

class _AeonPageState extends State<AeonPage> {
  RhythmData? focus;
  HorizonData? horizon;
  List<ScholarTask>? tasks;
  bool loading = true, exporting = false, moneyVisible = false;
  AeonRange range = AeonRange.week;
  int tab = 0, timelineLimit = 30;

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
    HorizonData? h;
    List<ScholarTask>? t;
    try {
      r = await (widget.rhythmSource ?? await RhythmStore.open()).read();
    } catch (_) {
      /* Source unavailable. */
    }
    try {
      h = await (await HorizonStore.open()).read();
    } catch (_) {
      /* Source unavailable. */
    }
    try {
      t = (await (await ScholarStore.open()).read()).tasks;
    } catch (_) {
      /* Source unavailable. */
    }
    if (!mounted) {
      return;
    }
    setState(() {
      focus = r;
      horizon = h;
      tasks = t;
      loading = false;
    });
  }

  String date(DateTime value) => DateFormat('d MMM').format(value);
  String money(int paise) => NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  ).format(paise / 100);
  String time(int minutes) =>
      minutes < 60 ? '$minutes min' : '${minutes ~/ 60}h ${minutes % 60}m';
  Widget heading(String text) =>
      Text(text, style: Theme.of(context).textTheme.titleLarge);
  Widget pane(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AtlasGlass(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [heading(title), const SizedBox(height: 12), ...children],
      ),
    ),
  );
  Widget row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 12),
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
  Widget metric(String title, String value, IconData icon) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(height: 9),
          Text(value, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 3),
          Text(title),
        ],
      ),
    );
  }

  Widget trend(AeonReport report, {required bool finance}) {
    final buckets = report.buckets(range);
    final totals = buckets.map((bucket) => AeonTotal.of(bucket)).toList();
    final cs = Theme.of(context).colorScheme;
    final max = totals.fold<int>(1, (m, t) {
      final value = finance ? t.expense : t.minutes;
      return value > m ? value : m;
    });
    return pane(finance ? 'Spending trend' : 'Focus trend', [
      if (range == AeonRange.month)
        const Text('7-day blocks · last block may be shorter'),
      for (var i = 0; i < buckets.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              row(
                range == AeonRange.year
                    ? DateFormat('MMM').format(buckets[i].first.date)
                    : range == AeonRange.week
                    ? date(buckets[i].first.date)
                    : '${date(buckets[i].first.date)} – ${date(buckets[i].last.date)}',
                finance ? money(totals[i].expense) : time(totals[i].minutes),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value:
                      (finance ? totals[i].expense : totals[i].minutes) / max,
                  minHeight: 7,
                  color: cs.primary,
                  backgroundColor: cs.surfaceContainerHighest,
                ),
              ),
            ],
          ),
        ),
    ]);
  }

  List<Widget> overview(AeonReport report, AeonReport previous) {
    final t = report.total;
    final taskData = tasks;
    final h = horizon;
    final prior = previous.total;
    final weekdayMinutes = <int, int>{};
    for (final d in report.days) {
      if (d.minutes > 0) {
        weekdayMinutes.update(
          d.date.weekday,
          (v) => v + d.minutes,
          ifAbsent: () => d.minutes,
        );
      }
    }
    final ranked = weekdayMinutes.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = <Widget>[
      metric(
        'Focus time',
        report.focusAvailable ? time(t.minutes) : 'Unavailable',
        Icons.timer_outlined,
      ),
      metric(
        'Study time',
        report.focusAvailable ? time(t.studyMinutes) : 'Unavailable',
        Icons.school_outlined,
      ),
      metric(
        'Focus days',
        report.focusAvailable
            ? '${t.focusDays} / ${report.days.length}'
            : 'Unavailable',
        Icons.calendar_today_outlined,
      ),
      metric(
        'Habit check-ins',
        report.habitsAvailable ? '${t.habitChecks}' : 'Unavailable',
        Icons.check_circle_outline,
      ),
    ];
    return [
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 700
              ? 4
              : constraints.maxWidth >= 300
              ? 2
              : 1;
          final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final child in top) SizedBox(width: width, child: child),
            ],
          );
        },
      ),
      const SizedBox(height: 12),
      if (report.focusAvailable) trend(report, finance: false),
      pane('Money', [
        if (!moneyVisible) const Text('Amounts hidden.'),
        if (moneyVisible) ...[
          row('Recorded income', money(t.income)),
          row('Recorded expenses', money(t.expense)),
          row('Net cash flow', money(t.net)),
          row('Transactions', '${t.transactions}'),
          const Text('Excludes transfers and opening balances.'),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Show amounts'),
          value: moneyVisible,
          onChanged: (v) => setState(() => moneyVisible = v),
        ),
      ]),
      if (moneyVisible) trend(report, finance: true),
      pane('Current status', [
        row(
          'Tasks completed',
          taskData == null
              ? 'Unavailable'
              : '${taskData.where((t) => t.done).length} / ${taskData.length}',
        ),
        row(
          'Goals completed',
          h == null
              ? 'Unavailable'
              : '${h.goals.where((g) => g.progress == 100).length} / ${h.goals.length}',
        ),
        row('Tracked habits', h == null ? 'Unavailable' : '${h.habits.length}'),
        const Text('Current snapshot, not a historical completion count.'),
      ]),
      pane('Review', [
        if (report.focusAvailable && prior.sessions > 0 && t.sessions > 0)
          row('Previous equal-length period', time(prior.minutes)),
        if (report.focusAvailable && prior.sessions > 0 && t.sessions > 0)
          row(
            'Focus change',
            '${t.minutes >= prior.minutes ? '+' : '-'}${time((t.minutes - prior.minutes).abs())}',
          ),
        if (moneyVisible && prior.transactions > 0 && t.transactions > 0)
          row('Previous period expenses', money(prior.expense)),
        if (t.sessions >= 5 &&
            ranked.length >= 2 &&
            ranked[0].value > ranked[1].value)
          row(
            'Most logged focus time',
            DateFormat('EEEE').format(DateTime.utc(2024, 1, ranked.first.key)),
          ),
        if (t.sessions >= 5 &&
            ranked.length >= 2 &&
            ranked[0].value > ranked[1].value)
          const Text(
            'Based on logged minutes, not a prediction of future performance.',
          ),
        if (report.focusAvailable && t.sessions == 0)
          const Text(
            'Log a focus session to start measuring your study routine.',
          ),
        if (report.focusAvailable && t.sessions > 0)
          row('Average session', time((t.minutes / t.sessions).round())),
        if (report.habitsAvailable && t.habitChecks == 0)
          const Text('Check in after a habit to see it in your timeline.'),
        if (moneyVisible && t.transactions > 0 && t.expense > t.income)
          const Text(
            'Recorded expenses exceeded income in this period. Review Meridian before planning new costs.',
          ),
        if (h != null &&
            h.goals.any((g) => g.progress < 100 && g.deadline.isNotEmpty))
          const Text(
            'Review the required pace of your dated goals before scheduling more work.',
          ),
        if (!report.focusAvailable ||
            !report.habitsAvailable ||
            taskData == null)
          const Text(
            'Some sources are unavailable. Refresh to retry; missing data is not counted as zero.',
          ),
      ]),
    ];
  }

  List<Widget> timeline(AeonReport report) {
    final active = report.days.reversed
        .where((d) => d.active(money: moneyVisible))
        .toList();
    return [
      heading('Recorded activity'),
      const SizedBox(height: 8),
      if (active.isEmpty)
        const Text('No visible dated activity in this period.'),
      for (final d in active.take(timelineLimit))
        pane(DateFormat('EEE, d MMM yyyy').format(d.date), [
          if (d.sessions > 0)
            row('Focus · ${d.sessions} sessions', time(d.minutes)),
          if (d.habitChecks > 0) row('Habit check-ins', '${d.habitChecks}'),
          if (moneyVisible && d.transactions > 0) ...[
            row('Transactions', '${d.transactions}'),
            row('Net cash flow', money(d.income - d.expense)),
          ],
        ]),
      if (active.length > timelineLimit)
        OutlinedButton(
          onPressed: () => setState(() => timelineLimit += 30),
          child: const Text('Load more'),
        ),
    ];
  }

  List<Widget> goals(DateTime now) {
    final h = horizon;
    if (h == null) {
      return [const Text('Horizon could not be read. Refresh to retry.')];
    }
    if (h.goals.isEmpty) {
      return [const Text('Create goals in Horizon to see them here.')];
    }
    final ordered = [...h.goals]
      ..sort((a, b) {
        if ((a.progress == 100) != (b.progress == 100)) {
          return a.progress == 100 ? 1 : -1;
        }
        if (a.deadline.isEmpty != b.deadline.isEmpty) {
          return a.deadline.isEmpty ? 1 : -1;
        }
        return a.deadline.compareTo(b.deadline);
      });
    return [
      heading('Goal pace'),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'Required pace uses your deadline and remaining steps, not a completion prediction.',
        ),
      ),
      for (final g in ordered) ...[
        pane(g.title, [
          row('Progress', '${g.progress}%'),
          LinearProgressIndicator(
            value: g.progress.clamp(0, 100) / 100,
            minHeight: 8,
          ),
          if (g.deadline.isNotEmpty) row('Deadline', g.deadline),
          if (g.progress == 100)
            const Text('Completed')
          else ...[
            if (g.steps.isNotEmpty)
              row('Steps remaining', '${AeonPace.forGoal(g, now).remaining}'),
            if (AeonPace.forGoal(g, now).overdue)
              const Text('Deadline passed')
            else if (AeonPace.forGoal(g, now).stepsPerWeek != null)
              row(
                'Required steps / week',
                AeonPace.forGoal(g, now).stepsPerWeek!.toStringAsFixed(1),
              )
            else
              const Text(
                'Add steps and a deadline in Horizon to calculate pace.',
              ),
          ],
        ]),
      ],
    ];
  }

  Future<void> exportReport(AeonReport report) async {
    if (exporting) {
      return;
    }
    final includeMoney = moneyVisible;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export AEON report?'),
        content: Text(
          includeMoney
              ? 'Unencrypted CSV: daily focus and habit totals, including financial amounts. No diary, Selene or note content.'
              : 'Unencrypted CSV: daily focus and habit totals only. No financial amounts, diary, Selene or note content.',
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
    if (ok != true || !mounted || exporting) {
      return;
    }
    setState(() => exporting = true);
    try {
      final saved = await saveDocument(
        'LifeLedger-AEON-${aeonKey(report.window.start)}-${aeonKey(report.window.end)}.csv',
        'text/csv',
        Uint8List.fromList(utf8.encode(report.csv(includeMoney: includeMoney))),
      );
      if (mounted && saved) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Report saved.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Could not save report.')));
      }
    } finally {
      if (mounted) {
        setState(() => exporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final report = AeonReport.build(
      window: AeonWindow.of(range, now),
      now: now,
      entries: widget.store.entries,
      focus: focus,
      horizon: horizon,
    );
    final previous = AeonReport.build(
      window: AeonWindow(
        report.window.start.subtract(Duration(days: report.window.length)),
        report.window.start.subtract(const Duration(days: 1)),
      ),
      now: now,
      entries: widget.store.entries,
      focus: focus,
      horizon: horizon,
    );
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity insights'),
        actions: [
          IconButton(
            tooltip: 'Export report',
            onPressed: loading || exporting ? null : () => exportReport(report),
            icon: const Icon(Icons.ios_share),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: loading || exporting ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: loading
            ? const Center(child: Text('Loading local activity…'))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Your life in perspective',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.auto_awesome),
                      title: const Text('Weekly planner'),
                      subtitle: const Text('Adaptive weekly planning'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: loading || exporting
                          ? null
                          : () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => OraclePage(
                                    store: widget.store,
                                    rhythmSource: widget.rhythmSource,
                                  ),
                                ),
                              );
                              if (mounted) {
                                await load();
                              }
                            },
                    ),
                  ),

                  const SizedBox(height: 10),
                  AtlasGlass(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final entry in [
                              '7 days',
                              '30 days',
                              'This year',
                            ].asMap().entries)
                              ChoiceChip(
                                label: Text(entry.value),
                                selected: range.index == entry.key,
                                onSelected: (_) => setState(() {
                                  range = AeonRange.values[entry.key];
                                  timelineLimit = 30;
                                }),
                              ),
                          ],
                        ),
                        Text(
                          '${date(report.window.start)} – ${DateFormat('d MMM yyyy').format(report.window.end)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final entry in [
                        'Overview',
                        'Timeline',
                        'Goals',
                      ].asMap().entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: tab == entry.key,
                          onSelected: (_) => setState(() => tab = entry.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (exporting) const LinearProgressIndicator(),
                  if (tab == 0)
                    ...overview(report, previous)
                  else if (tab == 1)
                    ...timeline(report)
                  else
                    ...goals(now),
                ],
              ),
      ),
    );
  }
}
