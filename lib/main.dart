import 'prism_style.dart';
import 'open_accessibility.dart';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'ledger_data.dart';
import 'about_page.dart';
import 'sync_page.dart';
import 'bloom_page.dart';
import 'atlas_appearance.dart';
import 'nexus_shell.dart';
import 'lumen_navigation.dart';
import 'finance_studio_page.dart';
import 'luna_page.dart';
import 'ledger_export.dart';
import 'finance_page.dart';
import 'backup_crypto.dart';
import 'organiser_page.dart';
import 'app_security.dart';
import 'receipt_page.dart';
import 'drive_page.dart';
import 'predictive_page.dart';
import 'personalisation_page.dart';
import 'complete_page.dart';
import 'privacy_page.dart';
import 'automation_page.dart';
import 'report_page.dart';
import 'report_motion.dart';
import 'assistant_page.dart';
import 'nocturne_theme.dart';

const ink = Color(0xFF202D3A);

String money(int paise) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
).format(paise / 100);
String monthLabel(DateTime d) => DateFormat('MMMM yyyy').format(d);
String shortDate(String s) => DateFormat('dd MMM').format(DateTime.parse(s));
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(LifeLedgerApp(store: LedgerStore()));
}

class LifeLedgerApp extends StatefulWidget {
  final LedgerStore store;
  const LifeLedgerApp({super.key, required this.store});
  @override
  State<LifeLedgerApp> createState() => _LifeLedgerAppState();
}

class _LifeLedgerAppState extends State<LifeLedgerApp>
    with WidgetsBindingObserver {
  bool ready = false, locked = false, authBusy = false;
  Object? error;
  String? authError;
  final _lockGuard = AppLockGuard();
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _lockGuard.background(DateTime.now());
    }
    if (state == AppLifecycleState.resumed &&
        _lockGuard.resume(DateTime.now())) {
      if (ready && widget.store.appLock) {
        lockNow();
      } else {
        _lockGuard.invalidate();
      }
    }
  }

  void lockNow() {
    if (mounted && widget.store.appLock) {
      _lockGuard.invalidate();
      setState(() {
        locked = true;
        authError = null;
      });
    }
  }

  Future<void> unlock() async {
    if (authBusy) {
      return;
    }
    final generation = _lockGuard.generation;
    setState(() => authBusy = true);
    final ok = await authenticateDevice();
    if (mounted) {
      final accepted = ok && _lockGuard.accepts(generation, DateTime.now());
      setState(() {
        authBusy = false;
        locked = !accepted;
        authError = accepted
            ? null
            : ok
            ? 'Authentication expired. Unlock again.'
            : 'Authentication unsuccessful. Check your Android screen lock and try again.';
      });
    }
  }

  Future<bool> changeLock(bool value) async {
    if (authBusy) {
      return false;
    }
    final generation = _lockGuard.generation;
    setState(() => authBusy = true);
    try {
      final ok = await authenticateDevice();
      if (!mounted) return false;
      if (!ok || !_lockGuard.accepts(generation, DateTime.now())) {
        if (widget.store.appLock) {
          lockNow();
        }
        return false;
      }
      await widget.store.setAppLock(value);
      return true;
    } finally {
      if (mounted) {
        setState(() => authBusy = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(refresh);
    load();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  Future<void> load() async {
    setState(() {
      error = null;
      ready = false;
    });
    try {
      await Future.wait([
        widget.store.open(),
        Future<void>.delayed(
          WidgetsBinding
                  .instance
                  .platformDispatcher
                  .accessibilityFeatures
                  .disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 480),
        ),
      ]);
      if (mounted) {
        setState(() {
          ready = true;
          locked = widget.store.appLock;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.removeListener(refresh);
    super.dispose();
  }

  ThemeData theme(bool dark, {bool highContrast = false}) =>
      AtlasAppearance.apply(
        Nocturne.theme(dark, widget.store.personalisation.palette),
        dark,
        highContrast
            ? AtlasStyle(
                palette: AtlasAppearance.style.value.palette,
                glass: false,
              )
            : null,
      );
  @override
  Widget build(BuildContext context) => AtlasThemeHost(
    builder: (_) => MaterialApp(
      title: 'LifeLedger',
      debugShowCheckedModeBanner: false,
      theme: theme(false),
      darkTheme: theme(true),
      highContrastTheme: theme(false, highContrast: true),
      highContrastDarkTheme: theme(true, highContrast: true),
      themeMode: widget.store.dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        final p = widget.store.personalisation;
        final media = MediaQuery.of(context);
        final content = ready && locked
            ? LockedLedger(unlock: unlock, busy: authBusy, error: authError)
            : child!;
        return PersonalisationScope(
          preferences: p,
          child: MediaQuery(
            data: p.textScale == 1
                ? media
                : media.copyWith(
                    textScaler: TextScaler.linear(
                      media.textScaler.scale(14) / 14 * p.textScale,
                    ),
                  ),
            child: content,
          ),
        );
      },
      home: AnimatedSwitcher(
        duration:
            WidgetsBinding
                .instance
                .platformDispatcher
                .accessibilityFeatures
                .disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 180),
        child: ready
            ? LedgerShell(
                key: const ValueKey('ledger'),
                store: widget.store,
                onSecurity: changeLock,
                onLockNow: lockNow,
              )
            : Splash(key: const ValueKey('splash'), error: error, retry: load),
      ),
    ),
  );
}

class BrandMark extends StatelessWidget {
  final double size;
  final Color color;
  const BrandMark({super.key, this.size = 40, this.color = ink});
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _Mark(color)),
  );
}

class _Mark extends CustomPainter {
  final Color color;
  _Mark(this.color);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .065
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = s.width;
    c.drawPath(
      Path()
        ..moveTo(w * .21, w * .15)
        ..lineTo(w * .21, w * .77)
        ..lineTo(w * .79, w * .77),
      p,
    );
    c.drawPath(
      Path()
        ..moveTo(w * .39, w * .15)
        ..lineTo(w * .39, w * .58)
        ..lineTo(w * .79, w * .58),
      p,
    );
    c.drawCircle(
      Offset(w * .72, w * .29),
      w * .10,
      Paint()..color = const Color(0xFFBF8050),
    );
  }

  @override
  bool shouldRepaint(covariant _Mark old) => old.color != color;
}

class Splash extends StatelessWidget {
  final Object? error;
  final VoidCallback retry;
  const Splash({super.key, this.error, required this.retry});
  @override
  Widget build(BuildContext context) =>
      LedgerOpening(error: error, retry: retry);
}

class LedgerShell extends StatefulWidget {
  final LedgerStore store;
  final Future<bool> Function(bool) onSecurity;
  final VoidCallback onLockNow;
  const LedgerShell({
    super.key,
    required this.store,
    required this.onSecurity,
    required this.onLockNow,
  });
  @override
  State<LedgerShell> createState() => _LedgerShellState();
}

class _LedgerShellState extends State<LedgerShell> {
  int tab = 0;
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  String filter = 'All', query = '';
  bool busy = false;
  List<Entry>? _cachedSource;
  DateTime? _cachedMonth;
  List<Entry> _cachedRows = [];
  List<Entry> get rows {
    final source = widget.store.entries;
    if (!identical(_cachedSource, source) || _cachedMonth != month) {
      _cachedSource = source;
      _cachedMonth = month;
      _cachedRows = forMonth(source, month);
    }
    return _cachedRows;
  }

  void notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> guarded(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      notice(
        'Could not complete the action. ${e is FormatException ? e.message : 'Please try again.'}',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit([Entry? existing]) async {
    if (busy) return;
    final result = await showModalBottomSheet<Entry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => EntryEditor(
        existing: existing,
        accounts: widget.store.accounts,
        custom: widget.store.custom,
      ),
    );
    if (result != null && mounted) {
      await guarded(() async {
        if (![
          ...categories,
          ...incomeCategories,
          ...widget.store.custom,
        ].contains(result.category)) {
          await widget.store.addCategory(result.category);
        }
        await widget.store.save(result);
        notice(
          existing == null ? 'Entry saved on this device.' : 'Entry updated.',
        );
      });
    }
  }

  Future<void> delete(Entry e) async {
    if (busy) return;
    final ok = await confirm(
      'Delete entry?',
      'This removes ${e.title} from your local ledger.',
    );
    if (ok && mounted) {
      await guarded(() async {
        await widget.store.remove(e.id!);
        notice('Entry deleted.');
      });
    }
  }

  Future<bool> confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> export() async {
    final mode = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(context, 'Excel report')),
        content: const Text(
          'Excel files are unencrypted. Select a transaction period. Account balances and savings goals are always current all-time snapshots.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'range'),
            child: const Text('Custom dates'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'month'),
            child: const Text('Selected month'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, 'all'),
            child: const Text('All records'),
          ),
        ],
      ),
    );
    if (mode == null || !mounted) {
      return;
    }
    DateTimeRange? range;
    if (mode == 'range') {
      range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(1900),
        lastDate: DateTime(2100, 12, 31),
      );
      if (range == null || !mounted) {
        return;
      }
    }
    final start = mode == 'month'
        ? dateKey(DateTime(month.year, month.month))
        : range == null
        ? null
        : dateKey(range.start);
    final end = mode == 'month'
        ? dateKey(DateTime(month.year, month.month + 1, 0))
        : range == null
        ? null
        : dateKey(range.end);
    bool included(String d) =>
        (start == null || d.compareTo(start) >= 0) &&
        (end == null || d.compareTo(end) <= 0);
    final selected = widget.store.entries
        .where((e) => included(e.date))
        .toList();
    await guarded(() async {
      final ok = await saveDocument(
        'LifeLedger-${dateKey(DateTime.now())}.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        buildWorkbook(
          selected,
          snapshot: widget.store.snapshot,
          period: start == null ? 'All records' : '$start to $end',
          start: start,
          end: end,
        ),
      );
      if (ok) {
        notice('Excel report saved.');
      }
    });
  }

  Future<String?> passphrase({required bool creating}) async {
    return showDialog<String>(
      context: context,
      builder: (_) => BackupPasswordDialog(creating: creating),
    );
  }

  Future<void> backup() async {
    final password = await passphrase(creating: true);
    if (password == null || !mounted) {
      return;
    }
    await guarded(() async {
      final encoded = await encryptBackup(widget.store.backup(), password);
      final ok = await saveDocument(
        'LifeLedger-backup-${dateKey(DateTime.now())}.json',
        'application/json',
        Uint8List.fromList(utf8.encode(encoded)),
      );
      if (ok) {
        notice('Encrypted backup saved to the selected provider.');
      }
    });
  }

  Future<void> restore() async {
    await guarded(() async {
      var raw = await readBackup();
      if (raw == null || !mounted) {
        return;
      }
      if (isEncryptedBackup(raw)) {
        final password = await passphrase(creating: false);
        if (password == null || !mounted) {
          return;
        }
        raw = await decryptBackup(raw, password);
      }
      final snapshot = LedgerSnapshot.decode(raw);
      if (!mounted) {
        return;
      }
      if (!await confirm(
        'Replace local data?',
        'Restore ${snapshot.entries.length} entries and replace ALL current financial and organiser records (including notes and habits)? Older backups contain no organiser records. Back up first if needed.',
      )) {
        return;
      }
      await widget.store.restoreSnapshot(snapshot);
      notice('Backup restored.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final titles = [
      'Today',
      'Money',
      'Library',
      'Plan',
      'You',
    ].map((label) => tr(context, label)).toList();
    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        toolbarHeight: 56,
        backgroundColor: Colors.transparent,
        flexibleSpace: const AtlasGlass(
          radius: 0,
          blur: true,
          child: SizedBox.expand(),
        ),
        title: Row(
          children: [
            BrandMark(size: 25, color: s.primary),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'LifeLedger',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.7,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Find a feature',
            icon: const Icon(Icons.search),
            onPressed: busy
                ? null
                : () => openLumenFinder(context, widget.store),
          ),
          if (tab == 1)
            IconButton(
              tooltip: 'Finance studio',
              icon: const Icon(Icons.receipt_long_outlined),
              onPressed: busy
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => FinanceStudioPage(store: widget.store),
                      ),
                    ),
            ),
          if (tab == 1)
            IconButton(
              tooltip: tr(context, 'Reports'),
              icon: const Icon(Icons.bar_chart_rounded),
              onPressed: busy
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => NexusDetailPage(
                          title: tr(context, 'Reports'),
                          children: insights(),
                        ),
                      ),
                    ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: tab == 1
                  ? ledgerScroll(titles[tab])
                  : ListView(
                      key: PageStorageKey(tab),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        OpenHeading(titles[tab]),
                        const SizedBox(height: 16),
                        if (tab == 0) ...home(),
                        if (tab == 2) NexusLibraryHub(store: widget.store),
                        if (tab == 3) ...[
                          NexusPlanHub(store: widget.store),
                          const SizedBox(height: 10),
                          organiserLink(),
                          NexusFold(
                            title: 'Budgets & financial plans',
                            subtitle:
                                'Financial goals, accounts and recurring items',
                            icon: Icons.savings_outlined,
                            children: [
                              MonthStrip(
                                month: month,
                                onChange: (delta) => setState(
                                  () => month = DateTime(
                                    month.year,
                                    month.month + delta,
                                  ),
                                ),
                              ),
                              FinancePage(
                                store: widget.store,
                                month: month,
                                guarded: guarded,
                                busy: busy,
                              ),
                            ],
                          ),
                        ],
                        if (tab == 4) ...settings(),
                      ],
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: tab < 2
          ? FloatingActionButton.extended(
              onPressed: busy ? null : () => edit(),
              icon: const Icon(Icons.add),
              label: Text(tr(context, 'Add entry')),
            )
          : null,
      bottomNavigationBar: LumenDock(
        child: NavigationBar(
          animationDuration: PrismAppearance.duration(context, 180),
          labelBehavior:
              compactNavigation(
                MediaQuery.sizeOf(context).width - 24,
                MediaQuery.textScalerOf(context).scale(14) / 14,
              )
              ? NavigationDestinationLabelBehavior.onlyShowSelected
              : NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: tab,
          onDestinationSelected: (i) {
            PrismAppearance.tap(context);
            setState(() => tab = i);
          },
          destinations: [
            NavigationDestination(
              icon: Icon(
                PrismAppearance.icon(
                  Icons.space_dashboard_outlined,
                  Icons.space_dashboard,
                  Icons.space_dashboard_rounded,
                ),
              ),
              selectedIcon: const Icon(Icons.space_dashboard),
              label: titles[0],
            ),
            NavigationDestination(
              icon: Icon(
                PrismAppearance.icon(
                  Icons.account_balance_wallet_outlined,
                  Icons.account_balance_wallet,
                  Icons.account_balance_wallet_rounded,
                ),
              ),
              selectedIcon: const Icon(Icons.account_balance_wallet),
              label: titles[1],
            ),
            NavigationDestination(
              icon: Icon(
                PrismAppearance.icon(
                  Icons.auto_stories_outlined,
                  Icons.auto_stories,
                  Icons.auto_stories_rounded,
                ),
              ),
              selectedIcon: const Icon(Icons.auto_stories),
              label: titles[2],
            ),
            NavigationDestination(
              icon: Icon(
                PrismAppearance.icon(
                  Icons.calendar_month_outlined,
                  Icons.calendar_month,
                  Icons.calendar_month_rounded,
                ),
              ),
              selectedIcon: const Icon(Icons.calendar_month),
              label: titles[3],
            ),
            NavigationDestination(
              icon: Icon(
                PrismAppearance.icon(
                  Icons.person_outline,
                  Icons.person,
                  Icons.person_rounded,
                ),
              ),
              selectedIcon: const Icon(Icons.person),
              label: titles[4],
            ),
          ],
        ),
      ),
    );
  }

  void openOrganiser() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrganiserPage(store: widget.store),
      ),
    );
  }

  Widget receiptLink() => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.receipt_long_outlined),
    title: Text(tr(context, 'Receipts / Scan & history')),
    subtitle: const Text('Camera, gallery and local receipt collection'),
    trailing: const Icon(Icons.chevron_right),
    onTap: busy
        ? null
        : () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ReceiptPage(store: widget.store),
            ),
          ),
  );
  Widget organiserLink() => NocturneLink(
    title: tr(context, 'Life / Organiser'),
    subtitle:
        '${widget.store.organiser.where((i) => i.dueBy(dateKey(DateTime.now()))).length} due or overdue · Tasks, bills & notes',
    role: 'plan',
    icon: Icons.calendar_today_outlined,
    onTap: busy ? null : openOrganiser,
  );

  Widget reminderCard() {
    final now = DateTime.now();
    final today = dateKey(now);
    final limit = dateKey(DateTime(now.year, now.month, now.day + 7));
    final items = widget.store.organiser.where((i) => i.dueBy(limit)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final due = items.where((i) => i.dueBy(today)).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(context, 'Reminders'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            Text(
              '${tr(context, 'Due or overdue')}: $due · ${tr(context, 'Next 7 days')}: ${items.length - due}',
            ),
            if (items.isEmpty) Text(tr(context, 'Nothing due soon.')),
            for (final item in items.take(3))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(item.title),
                subtitle: Text(
                  '${tr(context, item.kind)} · ${displayDate(context, item.date)}',
                ),
              ),
            TextButton(
              onPressed: busy ? null : openOrganiser,
              child: Text(tr(context, 'Open organiser')),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> home() => [
    NexusToday(
      store: widget.store,
      onPlan: () => setState(() => tab = 3),
      onLibrary: () => setState(() => tab = 2),
      onMoney: () => setState(() => tab = 1),
    ),
    if (rows.isEmpty) EmptyLedger(onAdd: () => edit()),
    NexusFold(
      title: 'Monthly money & tools',
      subtitle: 'Overview, assistant and receipt tools',
      icon: Icons.account_balance_wallet_outlined,
      children: [
        MonthStrip(
          month: month,
          onChange: (delta) =>
              setState(() => month = DateTime(month.year, month.month + delta)),
        ),
        ...legacyHome(),
      ],
    ),
  ];
  List<Widget> legacyHome() {
    final t = Totals.of(rows);
    return [
      const SizedBox(height: 16),
      SummaryPanel(totals: t),
      const SizedBox(height: 22),
      const SectionLabel('Your workspace', 'Manage the essentials'),
      NocturneLink(
        title: 'Life / Studio',
        subtitle: 'Cash flow · Reports · Excel & PDF',
        role: 'focus',
        icon: Icons.bar_chart_rounded,
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                reportRoute(
                  ReportingPage(store: widget.store, initialMonth: month),
                ),
              ),
      ),

      NocturneLink(
        title: tr(context, 'Life / Outlook'),
        subtitle: 'Forecasts, spending trends and savings scenarios',
        role: 'income',
        icon: Icons.show_chart,
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PredictivePage(store: widget.store),
                ),
              ),
      ),
      NocturneLink(
        title: tr(context, 'Life / Assistant'),
        subtitle: 'Daily briefing and quick expense entry',
        role: 'focus',
        icon: Icons.lightbulb_outline,
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AssistantPage(store: widget.store),
                ),
              ),
      ),
      NocturneLink(
        title: tr(context, 'Receipts / Scan & history'),
        subtitle: 'Camera, gallery and local receipt collection',
        role: 'receipt',
        icon: Icons.receipt_long_outlined,
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReceiptPage(store: widget.store),
                ),
              ),
      ),
      const SizedBox(height: 12),
      if (widget.store.personalisation.showReminders) reminderCard(),
      if (widget.store.personalisation.showMix) ...[
        const SectionLabel('Spending mix', 'Selected month'),
        CategoryMix(rows: rows),
      ],
      const SizedBox(height: 22),
      if (widget.store.personalisation.showRecent) ...[
        Row(
          children: [
            const Expanded(
              child: SectionLabel('Recent entries', 'Selected month'),
            ),
            TextButton(
              onPressed: () => setState(() => tab = 1),
              child: Text(tr(context, 'See all')),
            ),
          ],
        ),
        if (rows.isEmpty)
          EmptyLedger(onAdd: () => edit())
        else
          ...rows
              .take(5)
              .map(
                (e) => EntryTile(
                  entry: e,
                  onEdit: () => edit(e),
                  onDelete: () => delete(e),
                ),
              ),
      ],
    ];
  }

  Widget ledgerScroll(String title) {
    final term = query.toLowerCase();
    final filtered = rows
        .where(
          (e) =>
              (filter == 'All' || (filter == 'Income') == e.income) &&
              '${e.title} ${e.category}'.toLowerCase().contains(term),
        )
        .toList();
    return ListView.builder(
      key: const PageStorageKey<int>(1),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: filtered.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OpenHeading(title),
              const SizedBox(height: 12),
              MonthStrip(
                month: month,
                onChange: (delta) => setState(
                  () => month = DateTime(month.year, month.month + delta),
                ),
              ),
              const SizedBox(height: 18),
              TextFormField(
                initialValue: query,
                onChanged: (s) => setState(() => query = s),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: tr(context, 'Find an entry'),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: ['All', 'Expense', 'Income']
                    .map(
                      (s) => ChoiceChip(
                        label: Text(tr(context, s)),
                        selected: filter == s,
                        onSelected: (_) => setState(() => filter = s),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              Text('${filtered.length} entries'),
              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 35),
                  child: Text('No matching entries.'),
                ),
            ],
          );
        }
        final e = filtered[index - 1];
        return EntryTile(
          key: ValueKey(e.id ?? e),
          entry: e,
          onEdit: () => edit(e),
          onDelete: () => delete(e),
        );
      },
    );
  }

  List<Widget> insights() {
    final t = Totals.of(rows);
    final previous = Totals.of(
      forMonth(widget.store.entries, DateTime(month.year, month.month - 1)),
    );
    return [
      NocturneLink(
        title: 'Life / Studio',
        subtitle: 'Interactive reports · Excel · PDF',
        role: 'focus',
        icon: Icons.bar_chart_rounded,
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                reportRoute(
                  ReportingPage(store: widget.store, initialMonth: month),
                ),
              ),
      ),
      SummaryPanel(totals: t),
      const SizedBox(height: 18),
      organiserLink(),
      MonthComparison(current: t, previous: previous),
      const SizedBox(height: 22),
      const SectionLabel('Daily outflow', 'Expenses by calendar day'),
      DailyBars(rows: rows, month: month),
      const SizedBox(height: 22),
      const SectionLabel('Where it went', 'Expense categories'),
      CategoryMix(rows: rows),
      const SizedBox(height: 22),
      OutlinedButton.icon(
        onPressed: busy ? null : export,
        icon: const Icon(Icons.download_outlined),
        label: Text(tr(context, 'Export Excel report')),
      ),
    ];
  }

  List<Widget> settings() => [
    BloomProfileCard(fallbackName: widget.store.personalisation.name),
    AtlasAppearanceShortcut(store: widget.store),
    Card(
      child: ListTile(
        leading: const Icon(Icons.tune),
        title: Text(tr(context, 'Personalisation')),

        trailing: const Icon(Icons.chevron_right),
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PersonalisationPage(
                    initial: widget.store.personalisation,
                    onSave: widget.store.savePersonalisation,
                  ),
                ),
              ),
      ),
    ),
    const LunaShortcut(),
    NexusFold(
      title: 'Privacy, backups & data',
      subtitle: 'Security, sync, exports and recovery',
      icon: Icons.shield_outlined,
      children: legacySettings(),
    ),
    const SizedBox(height: 8),
    Card(
      child: ListTile(
        key: const ValueKey('settings-about'),
        leading: const Icon(Icons.info_outline),
        title: Text(tr(context, 'About')),
        trailing: const Icon(Icons.chevron_right),
        onTap: busy
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      AboutPage(preferences: widget.store.personalisation),
                ),
              ),
      ),
    ),
  ];
  List<Widget> legacySettings() => [
    const SizedBox(height: 16),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.sync),
      title: const Text('Life / Continuum'),
      subtitle: const Text('Encrypted device exchange'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SyncPage(
                  store: widget.store,
                  desktop: false,
                  authorize: () async {
                    if (!widget.store.appLock) return true;
                    return authenticateDevice();
                  },
                ),
              ),
            ),
    ),
    const Divider(),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.schedule),
      title: const Text('Background automation'),
      subtitle: const Text('Due reviews and backup reminders'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AutomationPage()),
            ),
    ),
    const Divider(),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.shield_outlined),
      title: const Text('Privacy & security checks'),
      subtitle: const Text('Device protection and recovery status'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PrivacyPage(store: widget.store),
              ),
            ),
    ),
    const Divider(),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.shield_outlined),
      title: const Text('Recovery & reminders'),
      subtitle: const Text('Complete encrypted backup and daily review'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CompletePage(store: widget.store),
              ),
            ),
    ),
    const Divider(),
    const Text(
      'Your records stay in the app on this device unless you choose to export or back them up.',
    ),
    const SizedBox(height: 12),
    const Divider(),
    const SectionLabel('Privacy', 'Optional device protection'),
    receiptLink(),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(tr(context, 'Device authentication')),
      subtitle: const Text(
        'Fingerprint or Android PIN; locks on launch and after 1 minute away',
      ),
      value: widget.store.appLock,
      onChanged: busy
          ? null
          : (value) => guarded(() async {
              if (!await widget.onSecurity(value)) {
                notice(
                  'Authentication cancelled or unavailable. Configure an Android screen lock first.',
                );
              }
            }),
    ),
    if (widget.store.appLock)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.lock_clock),
        title: const Text('Lock LifeLedger now'),
        onTap: busy ? null : widget.onLockNow,
      ),
    const Divider(),
    const SectionLabel('Files & Google Drive', 'Private backup and recovery'),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.cloud_outlined),
      title: Text(tr(context, 'Google Drive backup centre')),
      subtitle: const Text(
        'Encrypted history, recovery and foreground schedules',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DrivePage(store: widget.store),
              ),
            ),
    ),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.table_chart_outlined),
      title: Text(tr(context, 'Excel report')),
      subtitle: const Text('Dashboard, transactions and summaries'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy ? null : export,
    ),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.cloud_upload_outlined),
      title: Text(tr(context, 'Encrypted backup')),
      subtitle: const Text('Save to Google Drive or device storage'),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy ? null : backup,
    ),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.settings_backup_restore),
      title: Text(tr(context, 'Restore a backup')),
      subtitle: const Text(
        'Replaces financial and organiser records only (not receipt images)',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: busy ? null : restore,
    ),
    const Divider(),
    const SizedBox(height: 8),
    const Text(
      'Receipts are stored locally without a vault. Financial records and receipt images are not app-encrypted; exports can be encrypted. Back up receipt images separately from financial data.',
    ),
  ];
}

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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Metric(
                  'Money in',
                  totals.income,
                  'income',
                  Icons.south_west,
                ),
              ),
              Container(
                width: 1,
                height: 54,
                color: s.outlineVariant,
                margin: const EdgeInsets.symmetric(horizontal: 14),
              ),
              Expanded(
                child: _Metric(
                  'Money out',
                  totals.expense,
                  'expense',
                  Icons.north_east,
                ),
              ),
            ],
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
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 2,
            vertical: 3,
          ),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Nocturne.background(context, role),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              entry.income ? Icons.south_west : Icons.north_east,
              color: fg,
            ),
          ),
          title: Text(
            entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            '${tr(context, entry.category)} · ${displayDate(context, entry.date)}',
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${entry.income ? '+' : '−'}${money(entry.paise)}',
                style: TextStyle(color: fg, fontWeight: FontWeight.w700),
              ),
              PopupMenuButton<String>(
                onSelected: (s) => s == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          onTap: onEdit,
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class EntryEditor extends StatefulWidget {
  final Entry? existing;
  final List<MoneyAccount> accounts;
  final List<String> custom;
  const EntryEditor({
    super.key,
    this.existing,
    this.accounts = const [legacyAccount],
    this.custom = const [],
  });
  @override
  State<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<EntryEditor> {
  String typedCategory = '';
  bool get other =>
      const ['other', 'others'].contains(category.trim().toLowerCase());
  String get selectedName {
    final name = typedCategory.trim();
    if (!other || name.isEmpty) {
      return category;
    }
    for (final known in [
      ...categories,
      ...incomeCategories,
      ...widget.custom,
    ]) {
      if (known.toLowerCase() == name.toLowerCase()) {
        return known;
      }
    }
    return name;
  }

  final form = GlobalKey<FormState>();
  late final TextEditingController title, amount;
  late bool income;
  late String category, accountId;
  late DateTime date;
  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    title = TextEditingController(text: e?.title ?? '');
    amount = TextEditingController(
      text: e == null ? '' : (e.paise / 100).toStringAsFixed(2),
    );
    income = e?.income ?? false;
    accountId = e?.accountId ?? defaultAccount;
    category = e?.category ?? categories.first;
    date = e == null ? DateTime.now() : DateTime.parse(e.date);
  }

  @override
  void dispose() {
    title.dispose();
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final choices = {
      ...(income ? incomeCategories : categories),
      ...widget.custom,
    }.toList();
    if (!choices.contains(category)) choices.add(category);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(
                  context,
                  widget.existing == null ? 'New entry' : 'Edit entry',
                ),
                style: const TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(tr(context, 'Expense')),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(tr(context, 'Income')),
                  ),
                ],
                selected: {income},
                onSelectionChanged: (v) => setState(() {
                  income = v.first;
                  category = (income ? incomeCategories : categories).first;
                }),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  labelText: tr(context, 'Amount'),
                ),
                validator: (s) => parsePaise(s ?? '') == null
                    ? 'Enter a positive amount with up to 2 decimals'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: title,
                maxLength: 120,
                decoration: InputDecoration(
                  labelText: tr(context, 'Description'),
                  hintText: 'e.g. Lunch',
                ),
                validator: (s) => s == null || s.trim().isEmpty
                    ? 'Enter a description'
                    : null,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: category,
                key: ValueKey(income),
                decoration: InputDecoration(labelText: tr(context, 'Category')),
                items: choices
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(tr(context, s)),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => category = v!),
              ),
              if (other)
                TextFormField(
                  initialValue: typedCategory,
                  maxLength: 40,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Category name',
                    hintText: 'e.g. Hostel fees',
                    helperText: 'Leave blank to keep Other',
                  ),
                  onChanged: (v) => typedCategory = v,
                  validator: (v) {
                    final name = (v ?? '').trim();
                    return name.toLowerCase() == 'all expenses' ||
                            name.length > 40
                        ? 'Choose another name'
                        : null;
                  },
                ),

              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: accountId,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr(context, 'Account')),
                items: widget.accounts
                    .map(
                      (a) => DropdownMenuItem(
                        value: a.id,
                        child: Text(a.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => accountId = v!),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: date,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2100, 12, 31),
                  );
                  if (selected != null && mounted) {
                    setState(() => date = selected);
                  }
                },
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(DateFormat('dd MMM yyyy').format(date)),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (form.currentState!.validate()) {
                    Navigator.pop(
                      context,
                      Entry(
                        id: widget.existing?.id,
                        title: title.text.trim(),
                        category: selectedName,
                        date: dateKey(date),
                        paise: parsePaise(amount.text)!,
                        income: income,
                        accountId: accountId,
                      ),
                    );
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(tr(context, 'Save on device')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BackupPasswordDialog extends StatefulWidget {
  final bool creating;
  const BackupPasswordDialog({super.key, required this.creating});
  @override
  State<BackupPasswordDialog> createState() => _BackupPasswordDialogState();
}

class _BackupPasswordDialogState extends State<BackupPasswordDialog> {
  final form = GlobalKey<FormState>();
  final one = TextEditingController(), two = TextEditingController();
  @override
  void dispose() {
    one.dispose();
    two.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.creating ? 'Protect your backup' : 'Unlock backup'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.creating
                  ? 'Choose a strong, unique passphrase (12+ characters). It is not stored. If you forget it, this backup cannot be recovered.'
                  : 'Enter the original backup passphrase.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: one,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Passphrase'),
              validator: (v) =>
                  v == null || v.isEmpty || (widget.creating && v.length < 12)
                  ? 'Enter a valid passphrase'
                  : null,
            ),
            if (widget.creating) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: two,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Confirm passphrase',
                ),
                validator: (v) =>
                    v != one.text ? 'Passphrases do not match' : null,
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, one.text);
          }
        },
        child: Text(widget.creating ? 'Encrypt backup' : 'Unlock'),
      ),
    ],
  );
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
              Text(money(item.$2)),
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
