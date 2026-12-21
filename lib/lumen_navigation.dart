import 'prism_style.dart';

import 'package:material_ui/material_ui.dart';

import 'atlas_appearance.dart';
import 'atlas_page.dart';
import 'aura_page.dart';
import 'finance_studio_page.dart';
import 'horizon_page.dart';
import 'ledger_data.dart';
import 'aegis_store.dart';
import 'app_security.dart';
import 'lumen_model.dart';
import 'luna_page.dart';
import 'moments_page.dart';
import 'nexus_page.dart';
import 'organiser_page.dart';
import 'rhythm_page.dart';
import 'scholar_page.dart';
import 'synapse_page.dart';

IconData lumenIcon(LumenId id) => switch (id) {
  LumenId.organiser => PrismAppearance.icon(
    Icons.event_note_outlined,
    Icons.event_note,
    Icons.event_note_rounded,
  ),
  LumenId.atlas => PrismAppearance.icon(
    Icons.calendar_month_outlined,
    Icons.calendar_month,
    Icons.calendar_month_rounded,
  ),
  LumenId.scholar => PrismAppearance.icon(
    Icons.school_outlined,
    Icons.school,
    Icons.school_rounded,
  ),
  LumenId.moments => PrismAppearance.icon(
    Icons.book_outlined,
    Icons.book,
    Icons.book_rounded,
  ),
  LumenId.horizon => PrismAppearance.icon(
    Icons.flag_outlined,
    Icons.flag,
    Icons.flag_rounded,
  ),
  LumenId.rhythm => PrismAppearance.icon(
    Icons.multiline_chart,
    Icons.multiline_chart,
    Icons.multiline_chart,
  ),
  LumenId.finance => PrismAppearance.icon(
    Icons.receipt_long_outlined,
    Icons.receipt_long,
    Icons.receipt_long_rounded,
  ),
  LumenId.nexus => PrismAppearance.icon(
    Icons.hub_outlined,
    Icons.hub,
    Icons.hub_rounded,
  ),
  LumenId.aura => PrismAppearance.icon(
    Icons.auto_awesome,
    Icons.auto_awesome,
    Icons.auto_awesome_rounded,
  ),
  LumenId.synapse => PrismAppearance.icon(
    Icons.lightbulb_outline,
    Icons.lightbulb,
    Icons.lightbulb_rounded,
  ),
  LumenId.selene => PrismAppearance.icon(
    Icons.nightlight_round,
    Icons.nightlight_round,
    Icons.nightlight_round,
  ),
  LumenId.appearance => PrismAppearance.icon(
    Icons.palette_outlined,
    Icons.palette,
    Icons.palette_rounded,
  ),
};

Widget lumenPage(LedgerStore store, LumenId id) => switch (id) {
  LumenId.organiser => OrganiserPage(store: store),
  LumenId.atlas => AtlasPage(store: store),
  LumenId.scholar => const ScholarPage(),
  LumenId.moments => const MomentsPage(),
  LumenId.horizon => const HorizonPage(),
  LumenId.rhythm => RhythmPage(store: store),
  LumenId.finance => FinanceStudioPage(store: store),
  LumenId.nexus => NexusPage(store: store),
  LumenId.aura => AuraPage(store: store),
  LumenId.synapse => SynapsePage(store: store),
  LumenId.selene => const LunaPage(),
  LumenId.appearance => AtlasAppearancePage(store: store),
};

Future<void> openLumenModule(
  BuildContext context,
  LedgerStore store,
  LumenId id,
) async {
  if (const ['moments', 'scholar', 'selene'].contains(id.name)) {
    try {
      final policy = await (await AegisPolicyStore.open()).read();
      if (policy.requires(id.name)) {
        final ok = await authenticateDevice();
        if (!ok) {
          return;
        }
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Privacy policy unavailable. Module entry paused.'),
          ),
        );
      }
      return;
    }
  }
  if (!context.mounted) {
    return;
  }

  PrismAppearance.tap(context);
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => lumenPage(store, id)));
}

/// The search route returns the selected module before pushing its editor.
Future<void> openLumenFinder(BuildContext context, LedgerStore store) async {
  final id = await Navigator.of(context).push<LumenId>(
    MaterialPageRoute<LumenId>(builder: (_) => const LumenFinder()),
  );
  if (id != null && context.mounted) {
    await openLumenModule(context, store, id);
  }
}

class LumenFinder extends StatefulWidget {
  const LumenFinder({super.key});
  @override
  State<LumenFinder> createState() => _LumenFinderState();
}

class _LumenFinderState extends State<LumenFinder> {
  final controller = TextEditingController();
  String query = '';
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final modules = lumenSearch(query);
    final s = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Find a feature')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: TextField(
                    key: const ValueKey('lumen-search'),
                    controller: controller,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onChanged: (v) => setState(() => query = v),
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    decoration: InputDecoration(
                      hintText: 'Try notes, habits or expenses',
                      labelText: 'Search features',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                controller.clear();
                                setState(() => query = '');
                              },
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
                if (modules.isEmpty)
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off,
                              color: s.onSurfaceVariant,
                              size: 40,
                            ),
                            const SizedBox(height: 10),
                            const Text('No matching features'),
                            const SizedBox(height: 6),
                            const Text(
                              'Try a different word or clear the search.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: modules.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final m = modules[index];
                        return Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            leading: Icon(lumenIcon(m.id), color: s.primary),
                            title: Text(m.title),
                            subtitle: Text('${m.group} · ${m.description}'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.pop(context, m.id),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LumenModuleCard extends StatelessWidget {
  final LumenModule module;
  final VoidCallback onTap;
  const LumenModuleCard({super.key, required this.module, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), s = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 78),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: s.primaryContainer,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    lumenIcon(module.id),
                    color: s.onPrimaryContainer,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        module.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        module.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: s.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, color: s.onSurfaceVariant, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LumenModuleGroup extends StatelessWidget {
  final LedgerStore store;
  final List<LumenId> ids;
  const LumenModuleGroup({super.key, required this.store, required this.ids});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final cols = lumenColumns(box.maxWidth, scale);
      final width = (box.maxWidth - 12 * (cols - 1)) / cols;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final id in ids)
            SizedBox(
              width: width,
              child: LumenModuleCard(
                module: lumenModule(id),
                onTap: () => openLumenModule(context, store, id),
              ),
            ),
        ],
      );
    },
  );
}

/// Retains the familiar five destinations; caps the dock width on wide screens.
class LumenDock extends StatelessWidget {
  final Widget child;
  const LumenDock({super.key, required this.child});
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: AtlasGlass(radius: 28, blur: true, child: child),
      ),
    ),
  );
}
