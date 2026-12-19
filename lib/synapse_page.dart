import 'package:material_ui/material_ui.dart';

import 'aura_model.dart';
import 'atlas_appearance.dart';
import 'ledger_data.dart';
import 'scholar_store.dart';
import 'scholar_page.dart';
import 'horizon_store.dart';
import 'horizon_page.dart';
import 'rhythm_model.dart';
import 'rhythm_page.dart';
import 'nexus_model.dart';
import 'moments_store.dart';
import 'organiser_page.dart';
import 'synapse_model.dart';

class SynapsePage extends StatefulWidget {
  final LedgerStore store;
  const SynapsePage({super.key, required this.store});
  @override
  State<SynapsePage> createState() => _SynapsePageState();
}

class _SynapsePageState extends State<SynapsePage> {
  AuraContext data = const AuraContext();
  bool loading = true;
  String filter = 'All';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final unavailable = <String>{};
    var scholar = const ScholarData();
    var horizon = const HorizonData();
    var rhythm = const RhythmData();
    try {
      scholar = await (await ScholarStore.open()).read();
    } catch (_) {
      unavailable.add('Scholar');
    }
    try {
      horizon = await (await HorizonStore.open()).read();
    } catch (_) {
      unavailable.add('Horizon');
    }
    try {
      rhythm = await (await RhythmStore.open()).read();
    } catch (_) {
      unavailable.add('Rhythm');
    }
    if (!mounted) {
      return;
    }
    final organiser = widget.store.organiser;
    setState(() {
      data = AuraContext(
        agenda: auraAgenda(organiser, scholar, horizon),
        records: nexusItems(
          data: const NexusData(),
          scholar: scholar,
          moments: const MomentsData(),
          horizon: horizon,
          organiser: organiser,
          includeJournal: false,
        ),
        horizon: horizon,
        rhythm: rhythm,
        unavailable: unavailable,
      );
      loading = false;
    });
  }

  Future<void> open(String source) async {
    final page = switch (source) {
      'Scholar' => const ScholarPage(),
      'Horizon' => const HorizonPage(),
      'Rhythm' => RhythmPage(store: widget.store),
      _ => OrganiserPage(store: widget.store),
    };
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) {
      setState(() => loading = true);
      await load();
    }
  }

  IconData icon(String category) => switch (category) {
    'Priorities' => Icons.event_note_outlined,
    'Study' => Icons.school_outlined,
    'Habits' => Icons.check_circle_outline,
    _ => Icons.multiline_chart,
  };
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), s = theme.colorScheme;
    final rows = synapseRecommend(data, DateTime.now());
    final shown = rows
        .where((r) => filter == 'All' || r.category == filter)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('S Y N A P S E'),
        actions: [
          IconButton(
            tooltip: 'Refresh recommendations',
            onPressed: loading
                ? null
                : () {
                    setState(() => loading = true);
                    load();
                  },
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'How recommendations work',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('How Synapse works'),
                content: const Text(
                  'Suggestions use saved deadlines, matching study-note titles and folders, habit check-ins and completed focus logs. Matches are keyword-based, not AI predictions. No schedules or records are changed automatically.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      Text(
                        'Your next steps',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Based on your saved activity',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: s.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      AtlasGlass(
                        radius: 20,
                        padding: const EdgeInsets.all(8),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final f in synapseFilters)
                              ChoiceChip(
                                label: Text(f),
                                selected: filter == f,
                                onSelected: (_) => setState(() => filter = f),
                              ),
                          ],
                        ),
                      ),
                      if (data.unavailable.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            'Partial results · ${data.unavailable.join(', ')} unavailable',
                            style: TextStyle(color: s.error),
                          ),
                        ),
                      const SizedBox(height: 16),
                      if (shown.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.inbox_outlined,
                                  size: 36,
                                  color: s.onSurfaceVariant,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  data.unavailable.isEmpty
                                      ? 'No suggestions yet'
                                      : 'No suggestions from available records',
                                  style: theme.textTheme.titleMedium,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Add dated tasks, study notes, habits or focus logs.',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      for (final group in synapseFilters.skip(1))
                        if (shown.any((r) => r.category == group)) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8, top: 8),
                            child: Text(
                              group,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              children: [
                                for (final r in shown.where(
                                  (r) => r.category == group,
                                ))
                                  ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 6,
                                    ),
                                    leading: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: s.primaryContainer,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        icon(group),
                                        color: s.onPrimaryContainer,
                                      ),
                                    ),
                                    title: Text(
                                      r.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(r.reason),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => open(r.source),
                                  ),
                              ],
                            ),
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
