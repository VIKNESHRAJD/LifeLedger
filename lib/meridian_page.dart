import 'package:material_ui/material_ui.dart';

import 'atlas_appearance.dart';
import 'ledger_data.dart';
import 'finance_studio_model.dart';
import 'meridian_model.dart';

class MeridianPanel extends StatefulWidget {
  final LedgerStore store;
  final bool hidden;
  const MeridianPanel({super.key, required this.store, required this.hidden});
  @override
  State<MeridianPanel> createState() => _MeridianPanelState();
}

class _MeridianPanelState extends State<MeridianPanel> {
  int tab = 0, goalMonths = 6;
  bool carry = true, saving = false;
  DateTime target = meridianShift(DateTime.now(), 0);
  String money(int amount) => '₹${studioDecimal(amount)}';
  Widget pane(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AtlasGlass(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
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
  Widget bar(double value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0).toDouble(),
        minHeight: 7,
      ),
    ),
  );
  List<Widget> forecast(DateTime today) {
    final f = MeridianForecast.from(widget.store.entries, today);
    final max = f.history.fold<int>(0, (a, m) => a > m.expense ? a : m.expense);
    return [
      pane('Next month', [
        Text(
          f.next == null ? 'Not enough history' : money(f.next!),
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        if (f.ready)
          pair('Observed range', '${money(f.low!)} – ${money(f.high!)}'),
        Text(
          '${f.sampleCount} of 6 closed months with records. At least 3 are needed. Estimates are not guarantees.',
        ),
      ]),
      pane('This month', [
        pair('Spent so far', money(f.current)),
        if (f.currentEstimate != null)
          pair('Estimated month total', money(f.currentEstimate!)),
        if (f.pace != null) pair('At current daily pace', money(f.pace!)),
      ]),
      pane('Six-month spending', [
        for (final month in f.history) ...[
          pair(
            month.key,
            month.count == 0 ? 'No records' : money(month.expense),
          ),
          if (month.count > 0) bar(max == 0 ? 0 : month.expense / max),
        ],
      ]),
    ];
  }

  List<Widget> recurring(DateTime today) {
    final items = meridianDetect(widget.store.entries, today);
    String account(String id) {
      for (final item in widget.store.accounts) {
        if (item.id == id) {
          return item.name;
        }
      }
      return 'Unassigned';
    }

    return [
      pane('Possible recurring expenses', [
        const Text(
          'Based on similar monthly expenses across at least 3 consecutive months. Nothing is posted automatically.',
        ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('No consistent patterns yet.'),
          ),
        for (final item in items) ...[
          const Divider(),
          pair(item.title, money(item.amount)),
          Text('${item.category} · ${account(item.accountId)}'),
          pair('Expected date', dateKey(item.expected)),
          pair('Matching months', '${item.samples}'),
          if (dateKey(item.expected).compareTo(dateKey(today)) < 0)
            const Text('Estimated date has passed. Check your records.'),
        ],
      ]),
      pane('Scheduled rules', [
        if (widget.store.rules.isEmpty) const Text('No scheduled rules.'),
        for (final rule in widget.store.rules) pair(rule.title, rule.nextDate),
      ]),
    ];
  }

  Future<void> apply(MeridianRollover row) async {
    if (saving || widget.hidden) {
      return;
    }
    final useCarry = carry;
    final amount = row.proposed(useCarry);
    if (amount == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create monthly budget?'),
        content: Text(
          '${row.category} · ${row.target}\n${money(amount)}\nThe previous budget will not change.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || widget.hidden || saving) {
      return;
    }
    setState(() => saving = true);
    try {
      await widget.store.createBudget(
        SpendingBudget(row.target, row.category, amount),
        verify: (t) async {
          // Recalculate from persisted records inside the insert transaction.
          final budgets = (await t.query('budgets'))
              .map(SpendingBudget.fromMap)
              .toList();
          final entries = (await t.query('entries')).map(Entry.fromMap);
          final latest = meridianRollovers(
            budgets,
            entries,
            DateTime.parse('${row.target}-01'),
            DateTime.now(),
          ).where((b) => b.category == row.category && b.target == row.target);
          if (latest.length != 1 ||
              latest.single.proposed(useCarry) != amount) {
            throw StateError('Budget changed');
          }
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Budget created.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Budget not created. Refresh and try again.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  List<Widget> budgets(DateTime today) {
    final rows = meridianRollovers(
      widget.store.budgets,
      widget.store.entries,
      target,
      today,
    );
    return [
      pane('Budget rollover', [
        Row(
          children: [
            IconButton(
              onPressed: saving
                  ? null
                  : () => setState(() => target = meridianShift(target, -1)),
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Previous month',
            ),
            Expanded(
              child: Text(meridianMonth(target), textAlign: TextAlign.center),
            ),
            IconButton(
              onPressed: saving || meridianMonth(target) == meridianMonth(today)
                  ? null
                  : () => setState(() => target = meridianShift(target, 1)),
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Next month',
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Include unused amount'),
          value: carry,
          onChanged: saving ? null : (v) => setState(() => carry = v),
        ),
        const Text(
          'Copies category budgets from the previous closed month. Existing budgets are not overwritten.',
        ),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('No previous category budgets.'),
          ),
      ]),
      for (final row in rows)
        pane(row.category, [
          pair('Previous limit', money(row.limit)),
          pair('Spent', money(row.spent)),
          pair('Unused', money(row.unused)),
          if (row.proposed(carry) != null)
            pair('New limit', money(row.proposed(carry)!)),
          OutlinedButton(
            onPressed: saving || row.proposed(carry) == null
                ? null
                : () => apply(row),
            child: Text(
              row.exists
                  ? 'Already set'
                  : row.proposed(carry) == null
                  ? 'Limit unavailable'
                  : 'Create budget',
            ),
          ),
        ]),
    ];
  }

  List<Widget> goals() => [
    pane('Contribution plan', [
      Wrap(
        spacing: 8,
        children: [
          for (final count in [1, 3, 6, 12])
            ChoiceChip(
              label: Text('$count mo'),
              selected: goalMonths == count,
              onSelected: (_) => setState(() => goalMonths = count),
            ),
        ],
      ),
      const Text(
        'Monthly contribution needed to reach each recorded goal. Not an automatic transfer.',
      ),
      if (widget.store.goals.isEmpty)
        const Text('Add a savings goal in Finance to begin.'),
    ]),
    for (final goal in widget.store.goals)
      pane(goal.name, [
        pair('Saved', money(goal.saved)),
        pair('Target', money(goal.target)),
        bar(goal.target <= 0 ? 0 : goal.saved / goal.target),
        pair('Remaining', money(meridianRemaining(goal.target, goal.saved))),
        pair(
          'Per month',
          money(meridianContribution(goal.target, goal.saved, goalMonths)),
        ),
      ]),
  ];
  @override
  Widget build(BuildContext context) {
    if (widget.hidden) {
      return const Text('Show amounts to view intelligence.');
    }
    final today = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'M E R I D I A N',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final item in [
              'Forecast',
              'Recurring',
              'Rollover',
              'Savings',
            ].asMap().entries)
              ChoiceChip(
                label: Text(item.value),
                selected: tab == item.key,
                onSelected: saving
                    ? null
                    : (_) => setState(() => tab = item.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ...(switch (tab) {
          1 => recurring(today),
          2 => budgets(today),
          3 => goals(),
          _ => forecast(today),
        }),
      ],
    );
  }
}
