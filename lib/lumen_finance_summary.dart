import 'package:material_ui/material_ui.dart';

import 'lumen_model.dart';

/// Displays filtered totals. Privacy mode omits amounts AND proportional charts.
class LumenFinanceSummary extends StatelessWidget {
  final int income, expenses, net, count;
  final bool hidden;
  final String Function(int) money;
  const LumenFinanceSummary({
    super.key,
    required this.income,
    required this.expenses,
    required this.net,
    required this.count,
    required this.hidden,
    required this.money,
  });

  Widget amount(
    BuildContext context,
    String label,
    int value,
    IconData icon,
    Color color,
  ) {
    final theme = Theme.of(context), s = theme.colorScheme;
    final total = income + expenses;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: s.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: s.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 7),
              Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hidden ? '••••••' : money(value),
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (!hidden && total > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: LinearProgressIndicator(
                value: (value / total).clamp(0.0, 1.0).toDouble(),
                color: color,
                minHeight: 6,
                semanticsLabel: '$label share of total recorded flow',
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), s = theme.colorScheme;
    final positive = s.primary, negative = s.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Net for selected period',
          style: theme.textTheme.labelLarge?.copyWith(
            color: s.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          hidden ? '••••••' : money(net),
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: hidden
                ? s.onSurface
                : net < 0
                ? negative
                : s.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$count transactions',
          style: theme.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final a = amount(
              context,
              'Income',
              income,
              Icons.south_west,
              positive,
            );
            final b = amount(
              context,
              'Expenses',
              expenses,
              Icons.north_east,
              negative,
            );
            if (lumenColumns(box.maxWidth, scale, minWidth: 130) == 2) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: a),
                  const SizedBox(width: 12),
                  Expanded(child: b),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [a, const SizedBox(height: 8), b],
            );
          },
        ),
        if (!hidden && income + expenses > 0) ...[
          const SizedBox(height: 6),
          Text(
            'Bars show shares of total income plus expenses.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: s.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
