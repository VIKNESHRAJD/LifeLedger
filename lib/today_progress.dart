import 'package:material_ui/material_ui.dart';

import 'horizon_page.dart';
import 'horizon_store.dart';
import 'ledger_data.dart';

/// Read-only overview. Editing and check-ins remain in Horizon/Organiser.
class TodayProgress extends StatefulWidget {
  final LedgerStore store;
  final VoidCallback onPlan;
  final Future<HorizonData> Function()? loadHorizon;
  const TodayProgress({
    super.key,
    required this.store,
    required this.onPlan,
    this.loadHorizon,
  });
  @override
  State<TodayProgress> createState() => _TodayProgressState();
}

class _TodayProgressState extends State<TodayProgress> {
  late Future<HorizonData> horizon = load();
  Future<HorizonData> load() async {
    final loader = widget.loadHorizon;
    return loader == null ? (await HorizonStore.open()).read() : loader();
  }

  Future<void> openGoals() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const HorizonPage()));
    if (mounted) {
      setState(() => horizon = load());
    }
  }

  Widget progress(
    String label,
    int value,
    int total,
    String empty,
    VoidCallback action,
  ) {
    final theme = Theme.of(context), s = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: action,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
                const SizedBox(width: 8),
                if (total > 0)
                  Text(
                    '$value/$total',
                    style: TextStyle(
                      color: s.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 16, color: s.onSurfaceVariant),
              ],
            ),
            const SizedBox(height: 7),
            if (total == 0)
              Text(
                empty,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: s.onSurfaceVariant,
                ),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: LinearProgressIndicator(
                  value: (value / total).clamp(0.0, 1.0).toDouble(),
                  minHeight: 7,
                  semanticsLabel: label,
                  semanticsValue: '$value of $total',
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final day = dateKey(DateTime.now());
    final tasks = widget.store.organiser
        .where((e) => e.kind == 'Task' && e.date == day)
        .toList();
    final completed = tasks.where((e) => e.done).length;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Daily progress',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh progress',
                  onPressed: () => setState(() => horizon = load()),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            progress(
              'Scheduled tasks',
              completed,
              tasks.length,
              'No tasks scheduled.',
              widget.onPlan,
            ),
            const Divider(height: 1),
            FutureBuilder<HorizonData>(
              future: horizon,
              builder: (context, snapshot) {
                // An unresolved disk read must not run an indefinite animation or block pumpAndSettle.
                if (snapshot.hasError) {
                  return TextButton(
                    onPressed: () => setState(() => horizon = load()),
                    child: const Text('Retry habits & goals'),
                  );
                }
                final data = snapshot.data;
                if (data == null) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text('Loading habits and goals…'),
                  );
                }
                final active = data.habits
                    .where((h) => h.start.compareTo(day) <= 0)
                    .toList();
                final done = active.where((h) => h.days.contains(day)).length;
                final goals = data.goals
                    .where((g) => g.progress < 100)
                    .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    progress(
                      'Habits',
                      done,
                      active.length,
                      'No active habits.',
                      openGoals,
                    ),
                    const Divider(height: 1),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Goals',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        TextButton(
                          onPressed: openGoals,
                          child: const Text('Open'),
                        ),
                      ],
                    ),
                    if (goals.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text('No active goals.'),
                      ),
                    for (final goal in goals.take(3))
                      progress(goal.title, goal.progress, 100, '', openGoals),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
