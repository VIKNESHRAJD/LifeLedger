import 'elite_analysis.dart';
import 'elite_report.dart';
import 'elite_privacy.dart';
import 'rose_touch.dart';

import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'luna_store.dart';
import 'selene_analysis.dart';

const lunaPink = Color(0xFFBF0050);
const lunaPale = Color(0xFFFFE0EA);
const lunaCanvas = Color(0xFFFFF5F8);

class LunaShortcut extends StatelessWidget {
  const LunaShortcut({super.key});
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.calendar_month_outlined),
      title: const Text(
        'S E L E N E',
        style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => const LunaPage())),
    ),
  );
}

class LunaPage extends StatelessWidget {
  final LunaStore? repository;
  const LunaPage({super.key, this.repository});
  @override
  Widget build(BuildContext context) => repository != null
      ? LunaContent(repository: repository)
      : const EliteGate(child: LunaContent());
}

class LunaContent extends StatefulWidget {
  final LunaStore? repository;
  const LunaContent({super.key, this.repository});
  @override
  State<LunaContent> createState() => _LunaPageState();
}

class _LunaPageState extends State<LunaContent> {
  late final LunaStore store = widget.repository ?? LunaStore();
  LunaData data = const LunaData();
  bool loading = true, failed = false, busy = false;
  int section = 0;
  bool get dark =>
      const ['Dark rose', 'Ruby glass'].contains(data.appearance) ||
      (data.appearance == 'System' &&
          Theme.of(context).brightness == Brightness.dark);
  Color get accent => data.appearance == 'Barbie glass'
      ? const Color(0xFFB50059)
      : data.appearance == 'Ruby glass'
      ? const Color(0xFFFF88AB)
      : dark
      ? const Color(0xFFFF98C8)
      : const Color(0xFF9C2859);
  Color get canvas => data.appearance == 'Ruby glass'
      ? const Color(0xFF26000E)
      : data.appearance == 'Barbie glass'
      ? const Color(0xFFFFE5F2)
      : dark
      ? const Color(0xFF160711)
      : lunaCanvas;
  Color get recordedColor => dark ? const Color(0xFFC40049) : lunaPink;
  Color get forecastColor => dark ? const Color(0xFF56304B) : lunaPale;
  ThemeData get roseTheme => ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: data.appearance == 'Ruby glass'
          ? const Color(0xFFDF1747)
          : data.appearance == 'Barbie glass'
          ? const Color(0xFFFF1493)
          : lunaPink,
      brightness: dark ? Brightness.dark : Brightness.light,
    ),
    scaffoldBackgroundColor: canvas,
  );
  SeleneAnalysis get analysis =>
      SeleneAnalysis.from(data, today: DateTime.now());
  EliteForecast get elite => EliteForecast.from(data, today: DateTime.now());
  Future<T?> roseDialog<T>(WidgetBuilder builder) => showDialog<T>(
    context: context,
    builder: (c) => Theme(
      data: roseTheme,
      child: Builder(builder: builder),
    ),
  );
  late DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  late String selected = lunaDay(DateTime.now());
  String get today => lunaDay(DateTime.now());
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final result = await store.read();
      if (mounted) {
        setState(() {
          data = result;
          loading = false;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> commit(LunaData next) async {
    if (busy || failed) {
      return;
    }
    setState(() => busy = true);
    try {
      final changedPeriods =
          data.ordered.map((p) => '${p.start}/${p.end}').join('|') !=
          next.ordered.map((p) => '${p.start}/${p.end}').join('|');
      await store.save(next);
      if (changedPeriods) {
        try {
          await ElitePlatform.cancelForecast();
        } catch (_) {
          message('Period saved. Check the previous reminder in Privacy.');
        }
      }
      if (mounted) {
        setState(() => data = next);
      }
    } catch (_) {
      message(
        'Unable to save securely. The existing records have not been replaced.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> clear() async {
    final yes = await roseDialog<bool>(
      (c) => AlertDialog(
        title: const Text('Erase all Selene records?'),
        content: const Text(
          'All periods and daily logs will be permanently removed from this device. Other LifeLedger data is unaffected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Erase all'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await store.clear();
      try {
        await ElitePlatform.clearReminders();
      } catch (_) {
        message("Data erased. Check reminders in Android settings.");
      }
      if (mounted) {
        setState(() {
          data = const LunaData();
          failed = false;
        });
      }
    } catch (_) {
      message('Could not confirm that all records were erased. Please retry.');
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> period([LunaPeriod? original]) async {
    final result = await roseDialog<LunaPeriod>(
      (_) => LunaPeriodEditor(
        initial: original ?? LunaPeriod(start: selected),
        validate: (p) {
          data.setPeriod(p, replace: original?.start);
        },
      ),
    );
    if (result != null && mounted) {
      await commit(data.setPeriod(result, replace: original?.start));
    }
  }

  Future<void> remove(LunaPeriod value) async {
    final yes = await roseDialog<bool>(
      (c) => AlertDialog(
        title: const Text('Delete this period?'),
        content: const Text('Daily symptom logs will be kept.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await commit(data.removePeriod(value.start));
    }
  }

  Future<void> log() async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute<LunaLog>(
        builder: (_) => Theme(
          data: roseTheme,
          child: LunaLogEditor(
            initial: data.log(selected) ?? LunaLog(day: selected),
          ),
        ),
      ),
    );
    if (result != null && mounted) {
      await commit(data.setLog(result));
    }
  }

  Widget panel(Widget child, {bool blur = false}) {
    final radius = BorderRadius.circular(24);
    final glass = !MediaQuery.of(context).highContrast;
    final content = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: radius,
        color: glass ? null : roseTheme.colorScheme.surfaceContainer,
        gradient: glass
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? [
                        const Color(0xFF781345).withValues(alpha: .84),
                        const Color(0xFF291124).withValues(alpha: .88),
                      ]
                    : [
                        Colors.white.withValues(alpha: .85),
                        const Color(0xFFFFDAE9).withValues(alpha: .76),
                      ],
              )
            : null,
        border: Border.all(color: accent.withValues(alpha: .25)),
      ),
      child: child,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: blur && glass
          ? ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: content,
              ),
            )
          : content,
    );
  }

  Widget summary() {
    final predicted = elite;
    final recent = data.ordered.isEmpty ? null : data.ordered.last;
    final ongoing = recent != null && recent.end == null;
    final expired = predicted.expired(DateTime.now());
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.nightlight_round, color: accent),
              const SizedBox(width: 8),
              const Expanded(child: Text('Next period')),
            ],
          ),
          const SizedBox(height: 12),
          if (recent != null && ongoing)
            Text(
              'Ongoing since ${recent.start}',
              style: TextStyle(fontWeight: FontWeight.w600, color: accent),
            ),
          if (recent != null)
            Text(
              'Days since last recorded start: ${lunaDate(today).difference(lunaDate(recent.start)).inDays.clamp(0, 99999)}',
            ),
          if (predicted.center == null)
            Text(
              'Record ${(3 - data.periods.length).clamp(0, 3)} more period starts to personalise estimates.',
            ),
          if (predicted.center != null) ...[
            Text(
              expired ? 'Previous estimate' : 'Estimated start',
              style: roseTheme.textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            Text(
              MaterialLocalizations.of(context)
                  .formatMediumDate(predicted.center!),
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w700,
                fontSize: 30,
              ),
            ),
            Text(
              '${lunaDay(predicted.earliest!)} – ${lunaDay(predicted.latest!)}',
            ),
            const SizedBox(height: 6),
            Text(
              '${predicted.estimatedLength} days · ${predicted.lengths.length} observed cycles',
            ),
            if (expired)
              const Text(
                'Window passed. Record your next actual start to update it.',
              ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: busy ? null : () => period(ongoing ? recent : null),
              icon: Icon(ongoing ? Icons.edit_calendar_outlined : Icons.add),
              label: Text(ongoing ? 'Edit / end period' : 'Log period'),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Estimate only; actual dates may differ. Not for contraception.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
      blur: true,
    );
  }

  Widget insights() {
    final a = analysis;
    final logs = data.logs.where((l) => l.day.compareTo(today) <= 0).toList();
    final pain = logs.where((l) => l.pain != null).map((l) => l.pain!).toList();
    return Column(
      children: [
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Cycle lengths', style: roseTheme.textTheme.titleLarge),
              const SizedBox(height: 10),
              if (a.lengths.isEmpty)
                const Text('Record two starts to see the first interval.'),
              for (final length in a.lengths)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      SizedBox(width: 70, child: Text('$length days')),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value:
                                length /
                                a.lengths.reduce((x, y) => x > y ? x : y),
                            minHeight: 10,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              if (a.averageBleeding != null)
                Text(
                  'Average recorded bleeding: ${a.averageBleeding!.toStringAsFixed(1)} days',
                ),
              Text(
                '${a.durations.length} completed periods · ${a.loggedDays} daily logs',
              ),
            ],
          ),
        ),
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Symptom patterns', style: roseTheme.textTheme.titleLarge),
              const SizedBox(height: 8),
              if (a.symptoms.isEmpty)
                const Text('Your logged symptoms will appear here.'),
              for (final e in a.symptoms.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(child: Text(e.key)),
                      Text('${e.value} days'),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              const Text('Counts are reported days, not diagnoses.'),
            ],
          ),
        ),
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Wellness trends', style: roseTheme.textTheme.titleLarge),
              const SizedBox(height: 8),
              if (pain.isNotEmpty)
                Text(
                  'Average reported pain: ${(pain.reduce((a, b) => a + b) / pain.length).toStringAsFixed(1)}/10 · ${pain.length} days',
                ),
              for (final item in [
                ('Heavy flow', logs.where((l) => l.flow == 'Heavy').length),
                ('Low energy', logs.where((l) => l.energy == 'Low').length),
                ('Poor sleep', logs.where((l) => l.sleep == 'Poor').length),
                ('High stress', logs.where((l) => l.stress == 'High').length),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(child: Text(item.$1)),
                      Text('${item.$2} logged days'),
                    ],
                  ),
                ),
              const Text('Unlogged days are not included.'),
            ],
          ),
        ),
        panel(
          const Text(
            'The next-period estimate uses the median of recent intervals and a range widened by past errors. Missing records or changing cycles can make estimates unreliable.',
          ),
        ),
      ],
    );
  }

  Widget calendar() {
    final first = DateTime(month.year, month.month, 1);
    final offset = first.weekday - 1;
    final count = DateTime(month.year, month.month + 1, 0).day;
    final estimate = elite;
    final activeEstimate =
        estimate.center != null && !estimate.expired(DateTime.now())
        ? estimate
        : null;
    return panel(
      Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: month.year == 1900 && month.month == 1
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
                  style: roseTheme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: month.year == 2100 && month.month == 12
                    ? null
                    : () => setState(
                        () => month = DateTime(month.year, month.month + 1),
                      ),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final label in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(child: Text(label, textAlign: TextAlign.center)),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: offset + count,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 3,
              mainAxisSpacing: 4,
              childAspectRatio: 0.95,
            ),
            itemBuilder: (context, index) {
              final day = index - offset + 1;
              if (day < 1) {
                return const SizedBox.shrink();
              }
              final key = lunaDay(DateTime(month.year, month.month, day));
              final actual = data.recorded(key, today);
              final approximate =
                  activeEstimate != null &&
                  !actual &&
                  key.compareTo(today) >= 0 &&
                  key.compareTo(lunaDay(activeEstimate.earliest!)) >= 0 &&
                  key.compareTo(lunaDay(activeEstimate.latest!)) <= 0;
              final chosen = selected == key;
              final logged = data.log(key) != null;
              return Semantics(
                label:
                    '$key${actual ? ', recorded period' : ''}${approximate ? ', estimated start range' : ''}${logged ? ', daily log' : ''}',
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: busy || key.compareTo(today) > 0
                      ? null
                      : () => setState(() => selected = key),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: actual
                          ? recordedColor
                          : approximate
                          ? forecastColor
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: chosen ? accent : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$day',
                          style: TextStyle(
                            color: actual
                                ? Colors.white
                                : roseTheme.colorScheme.onSurface,
                            fontWeight: chosen
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                        if (logged)
                          Icon(
                            Icons.circle,
                            size: 5,
                            color: actual ? Colors.white : accent,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _LunaLegend(color: recordedColor, label: 'Recorded'),
              _LunaLegend(color: forecastColor, label: 'Estimated start'),
            ],
          ),
        ],
      ),
    );
  }

  Widget selectedLog() {
    final entry = data.log(selected);
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            MaterialLocalizations.of(context)
                .formatFullDate(lunaDate(selected)),
            style: roseTheme.textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          if (entry == null) const Text('No daily log for this date.'),
          if (entry != null) ...[
            Text('Flow: ${entry.flow}'),
            if (entry.pain != null) Text('Pain: ${entry.pain}/10'),
            if (entry.mood != 'Not recorded') Text('Mood: ${entry.mood}'),
            if (entry.energy != 'Not recorded') Text('Energy: ${entry.energy}'),
            if (entry.sleep != 'Not recorded') Text('Sleep: ${entry.sleep}'),
            if (entry.stress != 'Not recorded') Text('Stress: ${entry.stress}'),
            if (entry.discharge != 'Not recorded')
              Text('Discharge: ${entry.discharge}'),
            if (entry.symptoms.isNotEmpty)
              Wrap(
                spacing: 6,
                children: entry.symptoms
                    .map((s) => Chip(label: Text(s)))
                    .toList(),
              ),
            if (entry.notes.isNotEmpty) Text(entry.notes),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : log,
            icon: const Icon(Icons.edit_note),
            label: Text(entry == null ? 'Log symptoms' : 'Edit daily log'),
          ),
        ],
      ),
    );
  }

  Widget history() => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Period history', style: roseTheme.textTheme.titleLarge),
        const SizedBox(height: 8),
        if (data.periods.isEmpty)
          const Text('Your recorded periods will appear here.'),
        for (final p in data.ordered.reversed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${p.start} – ${p.end ?? 'Ongoing'}'),
            subtitle: p.duration == null ? null : Text('${p.duration} days'),
            onTap: busy ? null : () => period(p),
            trailing: IconButton(
              tooltip: 'Delete period',
              onPressed: busy ? null : () => remove(p),
              icon: const Icon(Icons.delete_outline),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => RoseTouch(child: content(context));
  Widget content(BuildContext context) => Theme(
    data: roseTheme,
    child: Scaffold(
      appBar: AppBar(
        title: const Text(
          'S E L E N E',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.8),
        ),
        backgroundColor: canvas,
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Selene appearance',
            enabled: !busy && !loading && !failed,
            icon: const Icon(Icons.palette_outlined),
            onSelected: (value) => commit(data.withAppearance(value)),
            itemBuilder: (_) => [
              for (final v in lunaAppearances)
                PopupMenuItem(value: v, child: Text(v)),
            ],
          ),
          if (data.enabled || failed)
            IconButton(
              tooltip: 'Erase Selene data',
              onPressed: busy || loading ? null : clear,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : failed
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Selene’s secure store could not be opened. Existing records have not been overwritten.',
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () {
                              setState(() => loading = true);
                              load();
                            },
                      child: const Text('Retry'),
                    ),
                    TextButton(
                      onPressed: busy ? null : clear,
                      child: const Text('Erase unreadable Selene data'),
                    ),
                  ],
                ),
              ),
            )
          : !data.enabled
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 32),
                const Icon(Icons.nightlight_round, size: 80, color: lunaPink),
                const SizedBox(height: 24),
                Text(
                  'A space for your cycle',
                  style: roseTheme.textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                panel(
                  const Text(
                    'Record periods, flow and symptoms only if you choose. Selene uses on-device encrypted storage, with a key kept by Android. No cloud backup, no fertility forecasts, and no automatic tracking based on your gender.',
                  ),
                ),
                FilledButton(
                  onPressed: busy ? null : () => commit(data.activate()),
                  child: const Text('Enable Selene'),
                ),
              ],
            )
          : Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: data.appearance == 'Ruby glass'
                      ? const [
                          Color(0xFF26000E),
                          Color(0xFF720B2A),
                          Color(0xFF200009),
                        ]
                      : data.appearance == 'Barbie glass'
                      ? const [
                          Color(0xFFFFE5F2),
                          Color(0xFFFF8CC9),
                          Color(0xFFFFEAF4),
                        ]
                      : dark
                      ? const [
                          Color(0xFF160711),
                          Color(0xFF73003B),
                          Color(0xFF120810),
                        ]
                      : const [
                          Color(0xFFFFF7FA),
                          Color(0xFFFF99C8),
                          Color(0xFFFFF6FA),
                        ],
                ),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final item in [
                            'Cycle',
                            'Daily log',
                            'Insights',
                            'History',
                            'Phases',
                            'Monthly report',
                            'Privacy',
                          ].asMap().entries)
                            ChoiceChip(
                              label: Text(item.value),
                              selected: section == item.key,
                              onSelected: (_) =>
                                  setState(() => section = item.key),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        key: PageStorageKey<int>(section),
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 40),
                        children: [
                          if (section == 0) ...[
                            summary(),
                            calendar(),
                            selectedLog(),
                          ],
                          if (section == 1) ...[calendar(), selectedLog()],
                          if (section == 2) insights(),
                          if (section == 3) history(),
                          if (section == 5) EliteReport(data: data),
                          if (section == 6)
                            ElitePrivacyPanel(
                              forecast: elite,
                              ongoing:
                                  data.ordered.isNotEmpty &&
                                  data.ordered.last.end == null,
                            ),
                          if (section == 4) ...[
                            panel(
                              CycleGuide(data: data, day: selected),
                              blur: true,
                            ),
                            calendar(),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    ),
  );
}

class _LunaLegend extends StatelessWidget {
  final Color color;
  final String label;
  const _LunaLegend({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      const SizedBox(width: 5),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}

class LunaPeriodEditor extends StatefulWidget {
  final LunaPeriod initial;
  final void Function(LunaPeriod) validate;
  const LunaPeriodEditor({
    super.key,
    required this.initial,
    required this.validate,
  });
  @override
  State<LunaPeriodEditor> createState() => _LunaPeriodEditorState();
}

class _LunaPeriodEditorState extends State<LunaPeriodEditor> {
  late String start = widget.initial.start;
  late String? end = widget.initial.end;
  String? error;
  Future<void> choose(bool isStart) async {
    final now = DateTime.now();
    final old = lunaDate(isStart ? start : end ?? start);
    final result = await showDatePicker(
      context: context,
      initialDate: old.isAfter(now) ? now : old,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (result != null && mounted) {
      setState(() {
        if (isStart) {
          start = lunaDay(result);
        } else {
          end = lunaDay(result);
        }
        error = null;
      });
    }
  }

  void submit() {
    try {
      final p = LunaPeriod(start: start, end: end);
      widget.validate(p);
      Navigator.pop(context, p);
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Record period'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('First day'),
            subtitle: Text(start),
            trailing: const Icon(Icons.calendar_today),
            onTap: () => choose(true),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Last day'),
            subtitle: Text(end ?? 'Not ended / unknown'),
            trailing: const Icon(Icons.calendar_today),
            onTap: () => choose(false),
          ),
          if (end != null)
            TextButton(
              onPressed: () => setState(() {
                end = null;
                error = null;
              }),
              child: const Text('Mark as ongoing'),
            ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const Text(
            'Only record dates you know. If you leave the end blank, the calendar marks the period as ongoing.',
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: submit, child: const Text('Save')),
    ],
  );
}

class LunaLogEditor extends StatefulWidget {
  final LunaLog initial;
  const LunaLogEditor({super.key, required this.initial});
  @override
  State<LunaLogEditor> createState() => _LunaLogEditorState();
}

class _LunaLogEditorState extends State<LunaLogEditor> {
  late String flow = widget.initial.flow;
  late String mood = widget.initial.mood,
      energy = widget.initial.energy,
      sleep = widget.initial.sleep,
      stress = widget.initial.stress,
      discharge = widget.initial.discharge;
  late int? pain = widget.initial.pain;
  Widget options(
    String label,
    List<String> values,
    String selected,
    ValueChanged<String> update,
  ) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: DropdownButtonFormField<String>(
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final v in values) DropdownMenuItem(value: v, child: Text(v)),
      ],
      onChanged: (v) {
        if (v != null) {
          setState(() => update(v));
        }
      },
    ),
  );
  late final Set<String> symptoms = widget.initial.symptoms.toSet();
  late final notes = TextEditingController(text: widget.initial.notes);
  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  Future<void> clearLog() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear daily log?'),
        content: const Text(
          'This removes the recorded wellness information for this date.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      Navigator.pop(context, LunaLog(day: widget.initial.day));
    }
  }

  @override
  Widget build(BuildContext context) => RoseTouch(child: content(context));
  Widget content(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Daily log'),
      actions: [
        TextButton(onPressed: clearLog, child: const Text('Clear log')),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Text(
            widget.initial.day,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          const Text('Flow'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final f in lunaFlows)
                ChoiceChip(
                  label: Text(f),
                  selected: flow == f,
                  onSelected: (v) =>
                      setState(() => flow = v ? f : 'Not recorded'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Symptoms'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final s in lunaSymptoms)
                FilterChip(
                  label: Text(s),
                  selected: symptoms.contains(s),
                  onSelected: (v) => setState(() {
                    if (v) {
                      symptoms.add(s);
                    } else {
                      symptoms.remove(s);
                    }
                  }),
                ),
            ],
          ),
          options('Mood', lunaMoods, mood, (v) => mood = v),
          options('Energy', lunaEnergy, energy, (v) => energy = v),
          options('Sleep quality', lunaSleep, sleep, (v) => sleep = v),
          options('Stress', lunaEnergy, stress, (v) => stress = v),
          options(
            'Discharge (optional)',
            lunaDischarge,
            discharge,
            (v) => discharge = v,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  pain == null ? 'Pain · Not recorded' : 'Pain · $pain/10',
                ),
              ),
              TextButton(
                onPressed: () => setState(() => pain = null),
                child: const Text('Clear'),
              ),
            ],
          ),
          Slider(
            value: (pain ?? 0).toDouble(),
            min: 0,
            max: 10,
            divisions: 10,
            label: pain?.toString() ?? 'Not recorded',
            onChanged: (v) => setState(() => pain = v.round()),
          ),
          TextButton(
            onPressed: () => setState(() => pain = 0),
            child: const Text('No pain'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: notes,
            maxLength: 1000,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Personal notes'),
          ),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton(
          onPressed: () => Navigator.pop(
            context,
            LunaLog(
              day: widget.initial.day,
              flow: flow,
              symptoms: symptoms.toList(),
              notes: notes.text.trim(),
              mood: mood,
              energy: energy,
              sleep: sleep,
              stress: stress,
              discharge: discharge,
              pain: pain,
            ),
          ),
          child: const Text('Save daily log'),
        ),
      ),
    ),
  );
}
