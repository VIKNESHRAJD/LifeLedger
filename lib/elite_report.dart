import 'package:material_ui/material_ui.dart';

import 'luna_store.dart';
import 'elite_analysis.dart';

class EliteReport extends StatefulWidget {
  final LunaData data;
  const EliteReport({super.key, required this.data});
  @override
  State<EliteReport> createState() => _EliteReportState();
}

class _EliteReportState extends State<EliteReport> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  Widget metric(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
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
  Widget pane(String title, List<Widget> contents) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          ...contents,
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now(), m = EliteMonth.from(widget.data, month, now);
    final prev = EliteMonth.from(
      widget.data,
      DateTime(month.year, month.month - 1),
      now,
    );
    final f = EliteForecast.from(widget.data, today: now);
    final s = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pane('Monthly wellness', [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: month.year <= 1900 && month.month == 1
                    ? null
                    : () => setState(
                        () => month = DateTime(month.year, month.month - 1),
                      ),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  MaterialLocalizations.of(context).formatMonthYear(month),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: month.year == now.year && month.month == now.month
                    ? null
                    : () => setState(
                        () => month = DateTime(month.year, month.month + 1),
                      ),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          metric('Daily logs', '${m.loggedDays} / ${m.elapsedDays}'),
          LinearProgressIndicator(
            value: m.elapsedDays == 0
                ? 0
                : (m.loggedDays / m.elapsedDays).clamp(0.0, 1.0).toDouble(),
            color: s.primary,
          ),
          metric('Recorded period days', '${m.recordedPeriodDays}'),
          metric('Period starts', '${m.periodStarts}'),
          metric('Heavy flow', '${m.heavyDays} / ${m.flowDays} flow logs'),
          metric(
            'Average pain',
            m.painAverage == null
                ? 'No pain ratings'
                : '${m.painAverage!.toStringAsFixed(1)}/10 · ${m.painDays} ratings',
          ),
          metric('Low energy', '${m.lowEnergyDays} / ${m.energyDays}'),
          metric('Poor sleep', '${m.poorSleepDays} / ${m.sleepDays}'),
          Text(
            'Previous month: ${prev.loggedDays} logged days. Missing entries do not mean symptoms were absent.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ]),
        pane('Cycle pattern', [
          if (f.estimatedLength == null)
            const Text(
              'Record at least three period starts to see a personal estimate.',
            )
          else ...[
            metric('Recent median cycle', '${f.estimatedLength} days'),
            metric('Observed variation', '${f.variation} days'),
            metric(
              'Historical mean absolute error',
              f.historicalError == null
                  ? 'Not enough intervals'
                  : '${f.historicalError!.toStringAsFixed(1)} days · ${f.errorSamples} past checks',
            ),
            Text(
              'The window combines recent observed lengths and past prediction errors. It is descriptive and is not a probability or a fertility forecast.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ]),
        pane('Most logged symptoms', [
          if (m.symptoms.isEmpty)
            const Text('No symptoms logged for this month.'),
          for (final e in m.symptoms.entries.take(8)) ...[
            metric(e.key, '${e.value} days'),
            LinearProgressIndicator(
              value: m.loggedDays == 0
                  ? 0
                  : (e.value / m.loggedDays).clamp(0.0, 1.0).toDouble(),
            ),
          ],
        ]),
        pane('Caring for yourself', [
          const Text(
            'Try gentle movement, a warm compress wrapped in a towel, and rest if comfortable.',
          ),
          const SizedBox(height: 8),
          const Text(
            'Speak with a clinician if bleeding or pain changes, becomes unusually heavy, or affects everyday life. Seek urgent care for severe or worsening pain or if you feel faint with heavy bleeding.',
          ),
          const SizedBox(height: 8),
          Text(
            'Education · NHS period pain and Office on Women’s Health period problems',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ]),
      ],
    );
  }
}
