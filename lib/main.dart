import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'ledger_data.dart';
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
import 'assistant_page.dart';

const ink = Color(0xFF202D3A),
    paper = Color(0xFFF6F2E9),
    mint = Color(0xFFC8E8D8),
    coral = Color(0xFFF8D5C7),
    lilac = Color(0xFFDCD6F6),
    ochre = Color(0xFFF0D48C);
const chartColors = [
  Color(0xFF527D68),
  Color(0xFFBD6045),
  Color(0xFF7465AD),
  Color(0xFFB08630),
  Color(0xFF4C819A),
  Color(0xFFB56B8C),
  Color(0xFF64748B),
  Color(0xFF85745B),
];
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
  DateTime? backgrounded;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      backgrounded ??= DateTime.now();
    }
    if (state == AppLifecycleState.resumed) {
      final expired = shouldRelock(backgrounded, DateTime.now());
      backgrounded = null;
      if (ready && widget.store.appLock && expired && !authBusy) {
        lockNow();
      }
    }
  }

  void lockNow() {
    if (mounted && widget.store.appLock) {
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
    setState(() => authBusy = true);
    final ok = await authenticateDevice();
    if (mounted) {
      setState(() {
        authBusy = false;
        locked = !ok;
        authError = ok ? null : 'Authentication unsuccessful. Check your Android screen lock and try again.';
      });
    }
  }

  Future<bool> changeLock(bool value) async {
    if (authBusy) {
      return false;
    }
    setState(() => authBusy = true);
    try {
      if (!await authenticateDevice()) {
        if (widget.store.appLock && mounted) {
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
        Future<void>.delayed(const Duration(milliseconds: 850)),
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

  ThemeData theme(bool dark) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: paletteSeed(widget.store.personalisation.palette),
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: widget.store.personalisation.palette == 'field'
              ? (dark ? mint : ink)
              : null,
          surface: dark ? const Color(0xFF1C242A) : paper,
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      dividerColor: dark ? Colors.white24 : ink.withValues(alpha: .16),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? Colors.white10 : Colors.white54,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: widget.store.personalisation.palette == 'field'
            ? (dark ? Colors.white12 : mint)
            : scheme.secondaryContainer,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'LifeLedger',
    debugShowCheckedModeBanner: false,
    theme: theme(false),
    darkTheme: theme(true),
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
      duration: const Duration(milliseconds: 250),
      child: ready
          ? LedgerShell(
              key: const ValueKey('ledger'),
              store: widget.store,
              onSecurity: changeLock,
              onLockNow: lockNow,
            )
          : Splash(key: const ValueKey('splash'), error: error, retry: load),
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
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ink,
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 600),
                builder: (context, v, child) => Opacity(
                  opacity: v,
                  child: Transform.translate(
                    offset: Offset(0, 12 * (1 - v)),
                    child: child,
                  ),
                ),
                child: const BrandMark(size: 92, color: paper),
              ),
              const SizedBox(height: 18),
              const Text(
                'LifeLedger',
                style: TextStyle(
                  color: paper,
                  fontSize: 38,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -2,
                ),
              ),
              const Text(
                'Make room for what matters.',
                style: TextStyle(color: mint, fontSize: 15),
              ),
              const SizedBox(height: 32),
              if (error == null)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(color: mint, strokeWidth: 2),
                )
              else ...[
                const Text(
                  'Could not open local storage.',
                  style: TextStyle(color: paper),
                ),
                TextButton(
                  onPressed: retry,
                  child: const Text('Try again', style: TextStyle(color: mint)),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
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
  List<Entry> get rows => forMonth(widget.store.entries, month);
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
    final titles = [
      'Overview',
      'Ledger',
      'Insights',
      'Plan',
      'Data & settings',
    ].map((v) => tr(context, v)).toList();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 70,
        title: Row(
          children: [
            BrandMark(size: 33, color: Theme.of(context).colorScheme.onSurface),
            const SizedBox(width: 6),
            const Text(
              'LifeLedger',
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -1),
            ),
            const Spacer(),
            Text(
              'LOCAL',
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 2,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 7),
            const Icon(Icons.circle, size: 8, color: Color(0xFF579471)),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                key: PageStorageKey(tab),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                children: [
                  Text(
                    titles[tab],
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.8,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (tab != 4)
                    MonthStrip(
                      month: month,
                      onChange: (delta) => setState(
                        () => month = DateTime(month.year, month.month + delta),
                      ),
                    ),
                  const SizedBox(height: 18),
                  if (tab == 0) ...home(),
                  if (tab == 1) ...ledger(),
                  if (tab == 2) ...insights(),
                  if (tab == 3) organiserLink(),
                  receiptLink(),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      tileColor: const Color(0xFFF0D48C),
                      textColor: ink,
                      iconColor: ink,
                      leading: const Icon(Icons.lightbulb_outline),
                      title: Text(
                        tr(context, 'Life / Assistant'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Daily briefing, questions and quick expense entry',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: busy
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    AssistantPage(store: widget.store),
                              ),
                            ),
                    ),
                  ),
                  if (tab == 3)
                    FinancePage(
                      store: widget.store,
                      month: month,
                      guarded: guarded,
                      busy: busy,
                    ),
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
              backgroundColor: mint,
              foregroundColor: ink,
              icon: const Icon(Icons.add),
              label: Text(tr(context, 'Add entry')),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.space_dashboard_outlined),
            selectedIcon: const Icon(Icons.space_dashboard),
            label: tr(context, 'Home'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            label: tr(context, 'Ledger'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.bar_chart_rounded),
            label: tr(context, 'Insights'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.account_balance_wallet_outlined),
            label: tr(context, 'Plan'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.folder_open_outlined),
            label: tr(context, 'Data'),
          ),
        ],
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
  Widget organiserLink() => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: InkWell(
      onTap: busy ? null : openOrganiser,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: lilac,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_outlined, color: ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(context, 'Life / Organiser'),
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                  Text(
                    '${widget.store.organiser.where((i) => i.dueBy(dateKey(DateTime.now()))).length} due or overdue · Tasks, bills & notes',
                    style: const TextStyle(color: ink, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward, color: ink),
          ],
        ),
      ),
    ),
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

  List<Widget> home() {
    final t = Totals.of(rows);
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          widget.store.personalisation.greeting(DateTime.now()),
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
      ),
      if (widget.store.personalisation.showReminders) reminderCard(),
      SummaryPanel(totals: t),
      const SizedBox(height: 18),
      organiserLink(),
      Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          tileColor: const Color(0xFFC8E8D8),
          textColor: ink,
          iconColor: ink,
          leading: const Icon(Icons.show_chart),
          title: Text(
            tr(context, 'Life / Outlook'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: const Text(
            'Forecasts, spending trends and savings scenarios',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PredictivePage(store: widget.store),
                  ),
                ),
        ),
      ),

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

  List<Widget> ledger() {
    final filtered = rows
        .where(
          (e) =>
              (filter == 'All' || (filter == 'Income') == e.income) &&
              '${e.title} ${e.category}'.toLowerCase().contains(
                query.toLowerCase(),
              ),
        )
        .toList();
    return [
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
        )
      else
        ...filtered.map(
          (e) => EntryTile(
            entry: e,
            onEdit: () => edit(e),
            onDelete: () => delete(e),
          ),
        ),
    ];
  }

  List<Widget> insights() {
    final t = Totals.of(rows);
    final previous = Totals.of(
      forMonth(widget.store.entries, DateTime(month.year, month.month - 1)),
    );
    return [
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
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.tune),
      title: Text(tr(context, 'Personalisation')),
      subtitle: Text(tr(context, 'Make LifeLedger yours.')),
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
    const Divider(),
    const Text(
      'Your records stay in the app on this device unless you choose to export or back them up.',
    ),
    const SizedBox(height: 18),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(tr(context, 'Dark appearance')),
      value: widget.store.dark,
      onChanged: busy ? null : (v) => guarded(() => widget.store.setDark(v)),
    ),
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
    const Text('V2.2.0 • Background Automation'),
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
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'Previous month',
        onPressed: () => onChange(-1),
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Text(
          monthLabel(month),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),
      IconButton(
        tooltip: 'Next month',
        onPressed: () => onChange(1),
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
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
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: ink,
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(context, 'NET CASH FLOW / MONTH'),
                style: const TextStyle(
                  color: mint,
                  fontSize: 11,
                  letterSpacing: 1.8,
                ),
              ),
              const SizedBox(height: 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  money(totals.net),
                  style: const TextStyle(
                    color: paper,
                    fontWeight: FontWeight.w700,
                    fontSize: 42,
                    letterSpacing: -2,
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Text(
                tr(context, 'Recorded income minus expenses'),
                style: const TextStyle(color: paper, fontSize: 12),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _Metric('Money in', totals.income, mint, Icons.south_west),
            ),
            Expanded(
              child: _Metric(
                'Money out',
                totals.expense,
                coral,
                Icons.north_east,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _Metric extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final IconData icon;
  const _Metric(this.label, this.value, this.color, this.icon);
  @override
  Widget build(BuildContext context) => Container(
    color: color,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: ink, size: 18),
        const SizedBox(height: 5),
        Text(
          tr(context, label),
          style: const TextStyle(color: ink, fontSize: 12),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            money(value),
            style: const TextStyle(
              color: ink,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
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
                  child: Container(color: chartColors[i % chartColors.length]),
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
                  color: chartColors[i % chartColors.length],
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
                            ? chartColors[1]
                            : chartColors[0],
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
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: entry.income ? mint : coral,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            entry.income ? Icons.south_west : Icons.north_east,
            color: ink,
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
              style: const TextStyle(fontWeight: FontWeight.w700),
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
                        category: category,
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
          ('Previous month', previous.expense, chartColors[2]),
          ('Selected month', current.expense, chartColors[1]),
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
