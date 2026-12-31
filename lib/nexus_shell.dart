import 'academia_page.dart';
import 'prism_style.dart';
import 'open_accessibility.dart';
import 'personalisation_page.dart';
import 'prism_editor.dart';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'ledger_data.dart';
import 'cortex_page.dart';
import 'local_time_builder.dart';
import 'lumen_model.dart';
import 'lumen_navigation.dart';
import 'today_progress.dart';

class NexusFold extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  final List<Widget> children;
  const NexusFold({
    super.key,
    required this.title,
    required this.children,
    this.subtitle = '',
    this.icon = Icons.folder_open_outlined,
  });
  @override
  Widget build(BuildContext context) => Card(
    child: ExpansionTile(
      key: PageStorageKey<String>('fold:$title'),
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      shape: const RoundedRectangleBorder(),
      collapsedShape: const RoundedRectangleBorder(),
      children: children,
    ),
  );
}

class NexusDetailPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const NexusDetailPage({
    super.key,
    required this.title,
    required this.children,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: children,
          ),
        ),
      ),
    ),
  );
}

class NexusModuleTile extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  final WidgetBuilder builder;
  const NexusModuleTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.builder,
  });
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: s.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: s.onPrimaryContainer, size: 22),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: const Icon(Icons.chevron_right, size: 19),
      onTap: () =>
          Navigator.of(context).push(MaterialPageRoute<void>(builder: builder)),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String label;
  const _SectionTitle(this.label);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      header: true,
      child: Text(
        tr(context, label),
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class NexusToday extends StatelessWidget {
  final LedgerStore store;
  final VoidCallback onPlan, onLibrary, onMoney;
  const NexusToday({
    super.key,
    required this.store,
    required this.onPlan,
    required this.onLibrary,
    required this.onMoney,
  });
  @override
  Widget build(BuildContext context) => LocalTimeBuilder(
    builder: (context, now) {
      final s = Theme.of(context).colorScheme;
      return ValueListenableBuilder<PrismStyle>(
        valueListenable: PrismAppearance.style,
        builder: (context, p, _) {
          final visible = p.visible(
            reminders: store.personalisation.showReminders,
          );
          final gap = p.layout == 'Compact' ? 8.0 : 16.0;
          final blocks = <String, Widget>{
            'actions': _QuickActions(
              onPlan: onPlan,
              onLibrary: onLibrary,
              onMoney: onMoney,
            ),
            'agenda': _Agenda(store: store, now: now),
            'progress': TodayProgress(store: store, onPlan: onPlan),
            'tools': Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionTitle('Personal tools'),
                LumenModuleGroup(
                  store: store,
                  ids: const [LumenId.aura, LumenId.synapse],
                ),
              ],
            ),
          };
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('EEEE, d MMMM').format(now),
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: s.onSurfaceVariant),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          store.personalisation.greeting(now),
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: tr(context, 'Personalise home'),
                    icon: const Icon(Icons.tune),
                    onPressed: () {
                      PrismAppearance.tap(context);
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PrismEditor(),
                        ),
                      );
                    },
                  ),
                ],
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.school_outlined),
                  title: const Text('Academia'),
                  subtitle: const Text('Subjects, exams and grades'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AcademiaPage(store: store),
                    ),
                  ),
                ),
              ),
              SizedBox(height: gap),
              if (visible.isEmpty)
                Text(
                  tr(
                    context,
                    'All dashboard cards hidden. Use Personalise home to restore them.',
                  ),
                ),
              LayoutBuilder(
                builder: (context, box) {
                  final scale =
                      MediaQuery.textScalerOf(context).scale(14) /
                      14 *
                      p.textScale;
                  final two =
                      p.layout == 'Adaptive' &&
                      lumenColumns(box.maxWidth, scale, minWidth: 340) == 2;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final id in visible)
                        SizedBox(
                          key: ValueKey('prism:$id'),
                          width: two && (id == 'agenda' || id == 'progress')
                              ? (box.maxWidth - gap) / 2
                              : box.maxWidth,
                          child: blocks[id]!,
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 4),
            ],
          );
        },
      );
    },
  );
}

class _QuickActions extends StatelessWidget {
  final VoidCallback onPlan, onLibrary, onMoney;
  const _QuickActions({
    required this.onPlan,
    required this.onLibrary,
    required this.onMoney,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final items = [
        _QuickAction(
          icon: PrismAppearance.icon(
            Icons.calendar_month_outlined,
            Icons.calendar_month,
            Icons.calendar_month_rounded,
          ),
          label: tr(context, 'Calendar'),
          onTap: onPlan,
        ),
        _QuickAction(
          icon: PrismAppearance.icon(
            Icons.auto_stories_outlined,
            Icons.auto_stories,
            Icons.auto_stories_rounded,
          ),
          label: tr(context, 'Explore'),
          onTap: onLibrary,
        ),
        _QuickAction(
          icon: PrismAppearance.icon(
            Icons.account_balance_wallet_outlined,
            Icons.account_balance_wallet,
            Icons.account_balance_wallet_rounded,
          ),
          label: tr(context, 'Finances'),
          onTap: onMoney,
        ),
      ];
      if (stackQuickActions(
        box.maxWidth,
        scale,
        PrismAppearance.style.value.layout,
        PrismAppearance.style.value.textScale,
      )) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final w in items)
              Padding(padding: const EdgeInsets.only(bottom: 6), child: w),
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: items[i]),
          ],
        ],
      );
    },
  );
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          PrismAppearance.tap(context);
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 83),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: s.primary, size: 26),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Due rows are based only on saved organiser records, not inferred tasks.
class _Agenda extends StatelessWidget {
  final LedgerStore store;
  final DateTime now;
  const _Agenda({required this.store, required this.now});
  @override
  Widget build(BuildContext context) {
    final day = dateKey(now), s = Theme.of(context).colorScheme;
    final due =
        store.organiser
            .where(
              (item) =>
                  item.scheduled && !item.done && item.date.compareTo(day) <= 0,
            )
            .toList()
          ..sort((a, b) {
            final byDate = a.date.compareTo(b.date);
            return byDate != 0 ? byDate : a.time.compareTo(b.time);
          });
    final lateCount = due.where((e) => e.date.compareTo(day) < 0).length;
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
                    'Agenda',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Open organiser',
                  onPressed: () =>
                      openLumenModule(context, store, LumenId.organiser),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ],
            ),
            if (due.isEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.check_circle_outline, color: s.primary),
                  const SizedBox(width: 9),
                  const Expanded(child: Text('Nothing due today.')),
                ],
              ),
              const SizedBox(height: 12),
            ] else ...[
              Text(
                '${due.length - lateCount} due today · $lateCount overdue',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: s.onSurfaceVariant),
              ),
              const SizedBox(height: 6),
              for (final task in due.take(4))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    task.date.compareTo(day) < 0
                        ? Icons.schedule
                        : Icons.event_note_outlined,
                    color: task.date.compareTo(day) < 0 ? s.error : s.primary,
                  ),
                  title: Text(
                    task.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    task.date.compareTo(day) < 0
                        ? 'Overdue · ${task.date}'
                        : '${task.kind}${task.time.isEmpty ? '' : ' · ${task.time}'}',
                  ),
                  onTap: () =>
                      openLumenModule(context, store, LumenId.organiser),
                ),
              if (due.length > 4)
                TextButton(
                  onPressed: () =>
                      openLumenModule(context, store, LumenId.organiser),
                  child: Text('View all ${due.length} items'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class NexusLibraryHub extends StatelessWidget {
  final LedgerStore store;
  const NexusLibraryHub({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ChronoCortexLink(store: store),
      const SizedBox(height: 16),
      const _SectionTitle('Create & reflect'),
      LumenModuleGroup(
        store: store,
        ids: const [LumenId.scholar, LumenId.moments],
      ),
      const SizedBox(height: 20),
      const _SectionTitle('Connect & discover'),
      LumenModuleGroup(store: store, ids: const [LumenId.nexus, LumenId.aura]),
    ],
  );
}

class NexusPlanHub extends StatelessWidget {
  final LedgerStore store;
  const NexusPlanHub({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _SectionTitle('Schedule'),
      LumenModuleGroup(store: store, ids: const [LumenId.atlas]),
      const SizedBox(height: 18),
      const _SectionTitle('Build momentum'),
      LumenModuleGroup(
        store: store,
        ids: const [LumenId.horizon, LumenId.rhythm, LumenId.synapse],
      ),
    ],
  );
}

class ChronoCortexLink extends StatelessWidget {
  final LedgerStore store;
  const ChronoCortexLink({super.key, required this.store});
  @override
  Widget build(BuildContext context) => Card(
    child: NexusModuleTile(
      title: 'CORTEX',
      subtitle: 'Focus, spending & habits',
      icon: Icons.insights,
      builder: (_) => CortexPage(store: store),
    ),
  );
}
