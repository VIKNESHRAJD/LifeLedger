part of 'main.dart';

class MonthStrip extends StatelessWidget {
  final DateTime month;
  final ValueChanged<int> onChange;
  const MonthStrip({super.key, required this.month, required this.onChange});
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: s.surfaceContainer,
        border: Border.all(color: s.outlineVariant),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous month',
            onPressed: () => onChange(-1),
            icon: const Icon(Icons.chevron_left),
          ),
          Icon(Icons.calendar_today_outlined, size: 16, color: s.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              monthLabel(month),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            onPressed: () => onChange(1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  final String title, sub;
  const SectionLabel(this.title, this.sub, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(context, title),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -.5,
          ),
        ),
        Text(
          tr(context, sub),
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

class SummaryPanel extends StatelessWidget {
  final Totals totals;
  const SummaryPanel({super.key, required this.totals});
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final amount = totals.income + totals.expense;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: s.surfaceContainer,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(context, 'NET CASH FLOW / MONTH'),
                  style: TextStyle(
                    color: s.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: .5,
                  ),
                ),
              ),
              Icon(
                Icons.account_balance_wallet_outlined,
                color: s.onSurfaceVariant,
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              money(totals.net),
              style: TextStyle(
                color: s.onSurface,
                fontSize: 44,
                fontWeight: FontWeight.w700,
                letterSpacing: -2,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tr(context, 'Recorded income minus expenses'),
            style: TextStyle(color: s.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 22),
          if (amount > 0)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 7,
                child: Row(
                  children: [
                    if (totals.income > 0)
                      Expanded(
                        flex: math.max(
                          1,
                          (totals.income / amount * 1000).round(),
                        ),
                        child: ColoredBox(
                          color: Nocturne.foreground(context, 'income'),
                        ),
                      ),
                    if (totals.expense > 0)
                      Expanded(
                        flex: math.max(
                          1,
                          (totals.expense / amount * 1000).round(),
                        ),
                        child: ColoredBox(
                          color: Nocturne.foreground(context, 'expense'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final income = _Metric(
                'Money in',
                totals.income,
                'income',
                Icons.south_west,
              );
              final expense = _Metric(
                'Money out',
                totals.expense,
                'expense',
                Icons.north_east,
              );
              if (constraints.maxWidth / scale < 280) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [income, const Divider(height: 24), expense],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: income),
                  Container(
                    width: 1,
                    height: 54,
                    color: s.outlineVariant,
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  Expanded(child: expense),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label, role;
  final int value;
  final IconData icon;
  const _Metric(this.label, this.value, this.role, this.icon);
  @override
  Widget build(BuildContext context) {
    final fg = Nocturne.foreground(context, role);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: fg, size: 16),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                tr(context, label),
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            money(value),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class CategoryMix extends StatelessWidget {
  final List<Entry> rows;
  const CategoryMix({super.key, required this.rows});
  @override
  Widget build(BuildContext context) {
    final map = categoryTotals(rows);
    final total = map.values.fold<int>(0, (a, b) => a + b);
    if (total == 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Text('Record an expense to see your spending breakdown.'),
      );
    }
    final items = map.entries.toList();
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: SizedBox(
            height: 20,
            child: Row(
              children: List.generate(
                items.length,
                (i) => Expanded(
                  flex: math.max(1, (items[i].value / total * 10000).round()),
                  child: Container(
                    color: Nocturne.chart(
                      Nocturne.dark(context),
                    )[i % Nocturne.chart(Nocturne.dark(context)).length],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        ...List.generate(
          items.length,
          (i) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  color: Nocturne.chart(
                    Nocturne.dark(context),
                  )[i % Nocturne.chart(Nocturne.dark(context)).length],
                ),
                const SizedBox(width: 9),
                Expanded(child: Text(tr(context, items[i].key))),
                Text('${(items[i].value / total * 100).round()}%'),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    money(items[i].value),
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class DailyBars extends StatelessWidget {
  final List<Entry> rows;
  final DateTime month;
  const DailyBars({super.key, required this.rows, required this.month});
  @override
  Widget build(BuildContext context) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    final values = List<int>.filled(days, 0);
    for (final e in rows.where((e) => !e.income)) {
      values[DateTime.parse(e.date).day - 1] += e.paise;
    }
    final peak = values.fold<int>(0, math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(peak == 0 ? 'No expenses this month' : 'Peak day: ${money(peak)}'),
        const SizedBox(height: 10),
        SizedBox(
          height: 110,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(
              days,
              (i) => Expanded(
                child: Tooltip(
                  message: '${i + 1}: ${money(values[i])}',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: Container(
                      height: peak == 0
                          ? 2
                          : math.max(2.0, values[i] / peak * 110),
                      decoration: BoxDecoration(
                        color: values[i] == peak && peak > 0
                            ? Nocturne.chart(Nocturne.dark(context))[1]
                            : Nocturne.chart(Nocturne.dark(context))[0],
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [const Text('1'), Text('$days')],
        ),
      ],
    );
  }
}

class EmptyLedger extends StatelessWidget {
  final VoidCallback onAdd;
  const EmptyLedger({super.key, required this.onAdd});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).dividerColor),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.edit_note, size: 38),
        const Text(
          'A fresh page.',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const Text('Add your first income or expense to start your ledger.'),
        TextButton(onPressed: onAdd, child: const Text('Create an entry')),
      ],
    ),
  );
}

class EntryTile extends StatelessWidget {
  final Entry entry;
  final VoidCallback onEdit, onDelete;
  const EntryTile({
    super.key,
    required this.entry,
    required this.onEdit,
    required this.onDelete,
  });
  @override
  Widget build(BuildContext context) {
    final role = entry.income ? 'income' : 'expense';
    final fg = Nocturne.foreground(context, role);
    final theme = Theme.of(context);
    final amount = Text(
      '${entry.income ? '+' : '−'}${money(entry.paise)}',
      style: theme.textTheme.titleSmall?.copyWith(
        color: fg,
        fontWeight: FontWeight.w700,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final stacked = HarmonyLayout.stackLedgerAmount(
          constraints.maxWidth,
          scale,
        );
        return Column(
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onEdit,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 4,
                  ),
                  child: Row(
                    children: [
                      HarmonyIcon(
                        icon: entry.income
                            ? Icons.south_west
                            : Icons.north_east,
                        role: role,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${tr(context, entry.category)} · ${displayDate(context, entry.date)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (stacked) ...[const SizedBox(height: 6), amount],
                          ],
                        ),
                      ),
                      if (!stacked) ...[
                        const SizedBox(width: 12),
                        SizedBox(
                          width: constraints.maxWidth * .32,
                          child: Text(
                            '${entry.income ? '+' : '−'}${money(entry.paise)}',
                            textAlign: TextAlign.end,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: fg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                      PopupMenuButton<String>(
                        tooltip: 'Entry actions',
                        onSelected: (action) =>
                            action == 'edit' ? onEdit() : onDelete(),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1, indent: 56),
          ],
        );
      },
    );
  }
}

class MonthComparison extends StatelessWidget {
  final Totals current, previous;
  const MonthComparison({
    super.key,
    required this.current,
    required this.previous,
  });
  @override
  Widget build(BuildContext context) {
    final max = math.max(1, math.max(current.expense, previous.expense));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Month over month', 'Expense comparison'),
        for (final item in [
          (
            'Previous month',
            previous.expense,
            Nocturne.chart(Nocturne.dark(context))[2],
          ),
          (
            'Selected month',
            current.expense,
            Nocturne.chart(Nocturne.dark(context))[1],
          ),
        ]) ...[
          Row(
            children: [
              Expanded(child: Text(item.$1)),
              const SizedBox(width: 8),
              Flexible(child: Text(money(item.$2), textAlign: TextAlign.end)),
            ],
          ),
          const SizedBox(height: 5),
          LinearProgressIndicator(
            value: item.$2 / max,
            minHeight: 9,
            borderRadius: BorderRadius.circular(5),
            color: item.$3,
          ),
          const SizedBox(height: 12),
        ],
        Text(
          previous.expense == 0
              ? 'No previous-month spending to compare.'
              : '${((current.expense - previous.expense) / previous.expense * 100).abs().toStringAsFixed(1)}% ${current.expense >= previous.expense ? 'higher or equal' : 'lower'} spending versus previous month.',
        ),
      ],
    );
  }
}
