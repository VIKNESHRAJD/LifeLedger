import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'ledger_data.dart';
import 'predictive_engine.dart';
import 'nocturne_theme.dart';

const _ink = Color(0xFF252B48);
const _paper = Color(0xFFF6F2E9);
const _mint = Color(0xFFC8E8D8);
const _ochre = Color(0xFFF0D48C);
const _lilac = Color(0xFFDCD6F6);
const _coral = Color(0xFFF8D5C7);

class PredictivePage extends StatelessWidget {
  final LedgerStore store;
  const PredictivePage({super.key, required this.store});
  Widget heading(String title, String sub) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        Text(sub),
      ],
    ),
  );
  Widget forecastTile(
    BuildContext context,
    String label,
    Estimate? e,
    Color color,
  ) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Nocturne.legacyBackground(context, color),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Nocturne.legacyForeground(context, color),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          e == null ? 'Not enough history' : forecastMoney(e.centre),
          style: TextStyle(
            color: Nocturne.legacyForeground(context, color),
            fontSize: 25,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (e != null)
          Text(
            'Historical range: ${forecastMoney(e.low)} to ${forecastMoney(e.high)}',
            style: TextStyle(
              color: Nocturne.legacyForeground(context, color),
              fontSize: 12,
            ),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final r = PredictiveReport(store.snapshot, DateTime.now());
    final history = r.history;
    final peak = history.fold<int>(1, (p, m) => math.max(p, m.expense));
    final trend = r.expenseTrend;
    final mae = r.expenseBacktestMae;
    final end = r.monthEndExpense;
    return Scaffold(
      appBar: AppBar(title: const Text('Life / Outlook')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Look ahead.',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                letterSpacing: -1,
              ),
            ),
            const Text(
              'Local forecasts from your recorded ledger. Not a promise of future spending.',
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MONTH-END EXPENSE PACE / ${r.month}',
                    style: const TextStyle(
                      color: _mint,
                      fontSize: 12,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    end == null ? 'Too early to estimate' : forecastMoney(end),
                    style: const TextStyle(
                      color: _paper,
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Recorded through ${r.today}: ${forecastMoney(r.currentTotals.expense)}',
                    style: const TextStyle(color: _paper),
                  ),
                  const Text(
                    'Simple calendar-day run rate; available from day 7.',
                    style: TextStyle(color: _mint, fontSize: 12),
                  ),
                ],
              ),
            ),
            heading(
              'Six-month spending record',
              'Completed calendar months; missing months marked unknown.',
            ),
            for (final m in history)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(m.month)),
                        Flexible(
                          child: Text(
                            m.count == 0
                                ? 'No records'
                                : forecastMoney(m.expense),
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    LinearProgressIndicator(
                      value: m.expense / peak,
                      minHeight: 10,
                      color: const Color(0xFF527D68),
                      backgroundColor: Theme.of(context).dividerColor,
                    ),
                  ],
                ),
              ),
            Text(
              trend == null
                  ? 'Month-to-month change unavailable.'
                  : 'Last two recorded completed months: ${trend.toStringAsFixed(1)}% expense change.',
            ),
            heading(
              'Next month',
              'Mean of 3–6 consecutive completed months with records. Historical ranges are not confidence intervals.',
            ),
            Text(
              '${r.training.length} consecutive recorded months available. Check that your ledger is complete.',
            ),
            const SizedBox(height: 10),
            forecastTile(context, 'Expected expenses', r.nextExpense, _coral),
            forecastTile(context, 'Expected income', r.nextIncome, _mint),
            forecastTile(context, 'Expected net cash flow', r.nextNet, _lilac),
            Text(
              mae == null
                  ? 'Historical forecast error needs at least four consecutive recorded months.'
                  : 'Rolling historical expense error (MAE): ${forecastMoney(mae)} across ${r.training.length - 3} evaluation months.',
            ),
            heading(
              'Budget outlook',
              'Pace-based scenarios, not guaranteed exhaustion dates.',
            ),
            if (r.budgets.isEmpty) const Text('No budgets for this month.'),
            for (final p in r.budgets)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.budget.category,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${forecastMoney(p.used)} / ${forecastMoney(p.budget.limit)}',
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: (p.used / p.budget.limit)
                            .clamp(0.0, 1.0)
                            .toDouble(),
                        color: p.exceeded || p.atRisk
                            ? const Color(0xFFAA623C)
                            : const Color(0xFF527D68),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.exceeded
                            ? 'Limit reached or exceeded'
                            : p.projected == null
                            ? 'Pace estimate not available'
                            : p.atRisk
                            ? 'At current pace, limit may be exceeded: ${forecastMoney(p.projected!)}'
                            : 'At current pace: ${forecastMoney(p.projected!)}',
                      ),
                    ],
                  ),
                ),
              ),
            heading(
              'Savings scenarios',
              'Each scenario assumes all estimated positive monthly net cash flow goes to that one goal. Not simultaneous or guaranteed.',
            ),
            if (r.goals.isEmpty) const Text('No savings goals recorded.'),
            for (final g in r.goals)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _ochre,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      g.goal.name,
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${forecastMoney(g.goal.saved)} / ${forecastMoney(g.goal.target)}',
                      style: const TextStyle(color: _ink),
                    ),
                    Text(
                      g.months == null
                          ? 'No positive net forecast available'
                          : g.months == 0
                          ? 'Goal reached'
                          : 'Illustrative time: ${g.months} months',
                      style: const TextStyle(color: _ink),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            const Text(
              'Transfers are excluded. Missing transactions, irregular income, refunds and changes in spending can make these estimates inaccurate. No account or transaction is modified.',
            ),
          ],
        ),
      ),
    );
  }
}
