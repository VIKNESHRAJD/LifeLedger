import 'package:material_ui/material_ui.dart';

import 'atlas_appearance.dart';
import 'aura_model.dart';
import 'synapse_page.dart';
import 'ledger_data.dart';
import 'scholar_store.dart';
import 'scholar_page.dart';
import 'horizon_store.dart';
import 'horizon_page.dart';
import 'rhythm_model.dart';
import 'rhythm_page.dart';
import 'nexus_model.dart';
import 'nexus_page.dart';
import 'moments_store.dart';
import 'organiser_page.dart';

class AuraPage extends StatefulWidget {
  final LedgerStore store;
  const AuraPage({super.key, required this.store});
  @override
  State<AuraPage> createState() => _AuraPageState();
}

class _AuraPageState extends State<AuraPage> {
  final query = TextEditingController();
  AuraContext data = const AuraContext();
  String selected = 'Today';
  bool loading = true;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final unavailable = <String>{};
    var scholar = const ScholarData();
    var horizon = const HorizonData();
    var rhythm = const RhythmData();
    var nexus = const NexusData();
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
    try {
      nexus = await (await NexusStore.open()).read();
    } catch (_) {
      unavailable.add('Nexus');
    }
    if (!mounted) {
      return;
    }
    final organiser = widget.store.organiser;
    setState(() {
      data = AuraContext(
        agenda: auraAgenda(organiser, scholar, horizon),
        records: nexusItems(
          data: nexus,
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

  void ask(String value) {
    FocusScope.of(context).unfocus();
    setState(() => selected = value.trim());
  }

  Future<void> open(String source) async {
    final page = switch (source) {
      'Scholar' => const ScholarPage(),
      'Horizon' => const HorizonPage(),
      'Rhythm' => RhythmPage(store: widget.store),
      'Organiser' => OrganiserPage(store: widget.store),
      _ => NexusPage(store: widget.store),
    };
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) {
      setState(() => loading = true);
      await load();
    }
  }

  IconData iconFor(String source) => switch (source) {
    'Scholar' => Icons.school_outlined,
    'Horizon' => Icons.flag_outlined,
    'Rhythm' => Icons.multiline_chart,
    'Organiser' => Icons.event_outlined,
    _ => Icons.hub_outlined,
  };
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now(), s = Theme.of(context).colorScheme;
    final answer = auraAnswer(selected, data, now);
    final shown = answer.rows.take(100).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('A U R A'),
        actions: [
          IconButton(
            onPressed: loading
                ? null
                : () {
                    setState(() => loading = true);
                    load();
                  },
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'About Aura',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('On-device assistant'),
                content: const Text(
                  'Aura reads saved schedules, notes, goals, habits, people and focus logs. It uses keyword search, not a cloud AI model. Journal, Selene, ledger transactions and vault records are excluded. No queries are saved.',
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
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                itemCount: shown.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AtlasGlass(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Daily brief',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              if (data.unavailable.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 8,
                                    bottom: 12,
                                  ),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final label in ['Today', 'Overdue'])
                                        ActionChip(
                                          label: Text(
                                            '${auraWindow(data.agenda, label, now).length} $label',
                                          ),
                                          onPressed: () => ask(label),
                                        ),
                                    ],
                                  ),
                                ),
                              TextField(
                                controller: query,
                                textInputAction: TextInputAction.search,
                                onSubmitted: ask,
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.search),
                                  hintText: 'Ask or find…',
                                  suffixIcon: IconButton(
                                    tooltip: 'Search',
                                    icon: const Icon(Icons.arrow_forward),
                                    onPressed: () => ask(query.text),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            leading: Icon(Icons.hub_outlined, color: s.primary),
                            title: const Text('Recommended next steps'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    SynapsePage(store: widget.store),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final p in auraPrompts)
                              ChoiceChip(
                                label: Text(p),
                                selected: selected == p,
                                onSelected: (_) {
                                  query.clear();
                                  ask(p);
                                },
                              ),
                          ],
                        ),
                        if (data.unavailable.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Partial results · unavailable: ${data.unavailable.join(', ')}',
                              style: TextStyle(color: s.error),
                            ),
                          ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                answer.title,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            Text('${answer.rows.length}'),
                          ],
                        ),
                        if (shown.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              data.unavailable.isEmpty
                                  ? answer.empty
                                  : 'No results from available sources.',
                            ),
                          ),
                        if (answer.rows.length > 100)
                          const Text('Showing first 100 · refine search'),
                        const SizedBox(height: 8),
                      ],
                    );
                  }
                  final item = shown[index - 1];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(iconFor(item.source), color: s.primary),
                      title: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${item.source} · ${item.detail}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => open(item.source),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
