import 'dart:isolate';

import 'package:material_ui/material_ui.dart';

import 'chronos_adaptive_model.dart';
import 'chronos_adaptive_page.dart';
import 'chronos_adaptive_sources.dart';
import 'chronos_adaptive_store.dart';
import 'chronos_adaptive_surface.dart';
import 'cortex_model.dart';
import 'horizon_store.dart';
import 'ledger_data.dart' show LedgerStore;

Future<CortexReport> _compute(
  ChronoData data,
  List<HorizonHabit> habits,
  List<Spend> expenses,
  DateTime now,
) => Isolate.run(() => CortexReport(data, habits, expenses, now));

class CortexPage extends StatefulWidget {
  final LedgerStore store;
  const CortexPage({super.key, required this.store});
  @override
  State<CortexPage> createState() => _CortexPageState();
}

class _CortexPageState extends State<CortexPage> {
  CortexReport? report;
  List<ChronoSuggestion> choices = [];
  final votes = <int, int>{};
  bool busy = false, failed = false;
  int hour = 0, week = 7;
  String tab = 'Focus';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final d = await (await ChronoRepository.open()).read();
      final h = await (await HorizonStore.open()).read();
      if (!mounted) {
        return;
      }
      final store = widget.store, now = DateTime.now();
      final inputs = await chronoInputs(store, now);
      if (!mounted) {
        return;
      }
      final rows = <Spend>[
        for (final e in store.entries)
          if (!e.income) (e.date, e.category, e.paise),
      ];
      final r = await _compute(d, h.habits, rows, now);
      if (!mounted) {
        return;
      }
      final proposals = inputs.safe
          ? ChronoPlan.build(
              data: d,
              now: now,
              calendar: inputs.calendar,
              focus: inputs.focus,
              untimed: inputs.untimed,
            ).suggestions
          : <ChronoSuggestion>[];
      setState(() {
        report = r;
        choices = proposals.toList();
        hour = r.hours.indexOf(r.hours.reduce((a, b) => a > b ? a : b));
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          failed = true;
          report = null;
        });
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> review() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChronosAdaptivePage(store: widget.store),
      ),
    );
    if (mounted) {
      await load();
    }
  }

  Widget panel(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: ChronoSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );

  Widget detail(String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(
      value,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );

  Widget metric(String value) => Text(
    value,
    style: Theme.of(context).textTheme.headlineSmall
        ?.copyWith(fontWeight: FontWeight.w700),
  );

  List<Widget> focus(CortexReport r) {
    final maxCount = r.hours.reduce((a, b) => a > b ? a : b);
    final colors = Theme.of(context).colorScheme;
    final fit = r.completion;
    double rank(ChronoSuggestion a) {
      final h = a.minute ~/ 60;
      return (fit?.predict(chronoAt(a.day, a.minute), a.duration) ?? 0) +
          (votes[h] ?? 0) * 0.15;
    }

    final ranked =
        choices.where((s) => (votes[s.minute ~/ 60] ?? 0) >= 0).toList()..sort((
          a,
          b,
        ) {
          final cmp = rank(b).compareTo(rank(a));
          return cmp != 0
              ? cmp
              : chronoAt(a.day, a.minute).compareTo(chronoAt(b.day, b.minute));
        });
    final pick = ranked.isEmpty ? null : ranked.first;
    final next = r.upcoming;
    return [
      panel('Focus hours', [
        if (r.days.length >= 3)
          metric('${chronoTime(r.hours.indexOf(maxCount) * 60)} · most starts'),
        detail(
          '${r.days.length} active days in 8 weeks. Tap an hour to see completed session starts.',
        ),
        LayoutBuilder(
          builder: (context, box) {
            final cols = box.maxWidth >= 600
                ? 12
                : box.maxWidth >= 312
                ? 6
                : 4;
            return Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (var i = 0; i < 24; i++)
                  SizedBox(
                    width: (box.maxWidth - 4 * (cols - 1)) / cols,
                    child: Semantics(
                      selected: hour == i,
                      label: 'Hour $i, ${r.hours[i]} starts',
                      button: true,
                      child: Material(
                        color: Color.lerp(
                          colors.surfaceContainerHighest,
                          colors.primaryContainer,
                          maxCount == 0 ? 0.0 : r.hours[i] / maxCount,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: i == hour
                                ? colors.primary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: InkWell(
                          onTap: () => setState(() => hour = i),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              i.toString().padLeft(2, '0'),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        detail('${chronoTime(hour * 60)} · ${r.hours[hour]} starts'),
      ]),
      panel('Next approved block', [
        if (next == null)
          detail('Approve a session in CHRONOS to see estimates here.')
        else ...[
          metric(
            '${chronoDay(next)} · ${chronoTime(next.hour * 60 + next.minute)}',
          ),
          detail('${r.planned} minutes planned'),
          if (fit != null)
            metric(
              '${(fit.predict(next, r.planned) * 100).round()}% estimated completion',
            ),
          if (r.duration != null)
            metric(
              '≈ ${r.duration!.predict(next, r.planned).clamp(1, 360).round()} min if completed',
            ),
        ],
        detail(
          '${r.outcomes} resolved blocks · ${r.finished} completed. Outcomes compare completion with postponement.',
        ),
        detail(
          fit?.evidence ?? 'Completion estimate withheld. Needs 24 outcomes, both outcomes in training and a lower error than the average.',
        ),
        detail(
          r.duration?.evidence ?? 'Duration estimate withheld until 24 completions and a better result than the average.',
        ),
      ]),
      panel('Study & work suggestions', [
        if (pick == null)
          detail(
            'No available suggestion. Check deadlines and availability in CHRONOS.',
          )
        else ...[
          metric('${pick.day} · ${chronoTime(pick.minute)}'),
          detail(
            '${pick.duration} min · ${fit == null ? "CHRONOS availability" : "Ranked by completion estimates using time, weekday and length"}.',
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => setState(() => votes[pick.minute ~/ 60] = 1),
                child: const Text('Prefer this hour'),
              ),
              TextButton(
                onPressed: () => setState(() => votes[pick.minute ~/ 60] = -1),
                child: const Text('Skip this hour'),
              ),
            ],
          ),
        ],
        if (votes.isNotEmpty)
          TextButton(
            onPressed: () => setState(votes.clear),
            child: const Text('Reset hour preferences'),
          ),
        detail(
          'Preferences adjust this visit only. Review and approve sessions in CHRONOS.',
        ),
        FilledButton(
          onPressed: review,
          child: const Text('Open adaptive planner'),
        ),
      ]),
    ];
  }

  List<Widget> money(CortexReport r) {
    final maxSpend = r.weeks.reduce((a, b) => a > b ? a : b);
    final colors = Theme.of(context).colorScheme;
    return [
      panel('Next 7 days', [
        if (r.forecast != null) metric('≈ ₹${r.forecast!.toStringAsFixed(2)}'),
        detail(
          r.comparison.isEmpty
              ? 'Forecast needs expenses in eight consecutive weeks and 16 recorded days.'
              : r.comparison,
        ),
        if (r.forecast == null && r.comparison.isNotEmpty)
          detail(
            'Smoothing did not improve on the average. Forecast withheld.',
          ),
        detail('Recorded expenses only. Missing dates count as zero.'),
      ]),
      panel('Weekly expenses', [
        SizedBox(
          height: 132,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 8; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == week,
                    label:
                        'Week ${i + 1}, ₹${(r.weeks[i] / 100).toStringAsFixed(2)}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => week = i),
                      child: Container(
                        height: 132,
                        alignment: Alignment.bottomCenter,
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Container(
                          height:
                              4 +
                              (maxSpend == 0
                                  ? 0.0
                                  : 128 * r.weeks[i] / maxSpend),
                          decoration: BoxDecoration(
                            color: i == week
                                ? colors.primary
                                : colors.secondaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        detail(
          'Oldest → latest · Week ${week + 1} · ₹${(r.weeks[week] / 100).toStringAsFixed(2)}',
        ),
      ]),
      panel('Unusual expenses', [
        detail(
          'Last 7 complete days compared with the prior 49 days. Requires eight earlier entries in a category.',
        ),
        if (r.flags.isEmpty) const Text('No flags in eligible categories.'),
        for (final line in r.flags)
          ListTile(contentPadding: EdgeInsets.zero, title: Text(line)),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final r = report;
    return Scaffold(
      appBar: AppBar(
        title: const Text('CORTEX'),
        actions: [
          IconButton(
            tooltip: 'Refresh insights',
            onPressed: busy ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final label in const ['Focus', 'Money', 'Habits'])
                      ChoiceChip(
                        label: Text(label),
                        selected: tab == label,
                        onSelected: (_) => setState(() => tab = label),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (busy)
                  const LinearProgressIndicator()
                else if (failed)
                  const Text(
                    'Local records could not be read. Refresh to retry.',
                  )
                else if (r != null) ...[
                  if (tab == 'Focus')
                    ...focus(r)
                  else if (tab == 'Money')
                    ...money(r)
                  else
                    panel('Today’s check-ins', [
                      detail(
                        'Estimated chance of logging a check-in today. Unmarked days count as zero.',
                      ),
                      if (r.checks.isEmpty)
                        const Text(
                          'No eligible open habits. Each needs 24 days and better results than the historical average.',
                        ),
                      for (final line in r.checks)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(line),
                        ),
                    ]),
                  detail(
                    'Calculated on this device. Estimates are experimental. Refresh after changes.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
