import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sql;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show sqfliteFfiInit, databaseFactoryFfi;
import 'assistant_page.dart';
import 'backup_crypto.dart';
import 'desktop_policy.dart';
import 'finance_page.dart';
import 'ledger_data.dart';
import 'ledger_export.dart';
import 'nocturne_theme.dart';
import 'organiser_page.dart';
import 'report_page.dart';
import 'sync_page.dart';

final money = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String cash(int paise) => money.format(paise / 100);
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DesktopApp());
}
class DesktopApp extends StatefulWidget {
  const DesktopApp({super.key});
  @override State<DesktopApp> createState() => _DesktopAppState();
}
class _DesktopAppState extends State<DesktopApp> {
  final store = LedgerStore();
  bool ready = false, failed = false;
  @override void initState() { super.initState(); open(); }
  Future<void> open() async {
    setState(() { failed = false; });
    try {
      sqfliteFfiInit();
      sql.databaseFactory = databaseFactoryFfi;
      final support = await getApplicationSupportDirectory();
      final dir = await Directory(p.join(support.path, 'ledger')).create(recursive: true);
      await sql.databaseFactory.setDatabasesPath(dir.path);
      await store.open();
      if (mounted) setState(() => ready = true);
    } catch (_) { if (mounted) setState(() => failed = true); }
  }
  @override Widget build(BuildContext context) => ListenableBuilder(
    listenable: store, builder: (context, _) => MaterialApp(
      debugShowCheckedModeBanner: false, title: 'LifeLedger Desktop',
      theme: Nocturne.theme(false, store.personalisation.palette),
      darkTheme: Nocturne.theme(true, store.personalisation.palette),
      themeMode: store.dark ? ThemeMode.dark : ThemeMode.light,
      home: ready ? DesktopWorkspace(store: store) : Scaffold(body: Center(child: Column(
        mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.account_balance_wallet_outlined, size: 52),
          const SizedBox(height: 16), const Text('LifeLedger Desktop', style: TextStyle(fontSize: 30)),
          const SizedBox(height: 16), if (!failed) const CircularProgressIndicator() else ...[
            const Text('Local storage could not be opened.'), TextButton(onPressed: open, child: const Text('Retry')),
          ],
        ],
      ))),
    ),
  );
}
class DesktopWorkspace extends StatefulWidget {
  final LedgerStore store;
  const DesktopWorkspace({super.key, required this.store});
  @override State<DesktopWorkspace> createState() => _DesktopWorkspaceState();
}
class _DesktopWorkspaceState extends State<DesktopWorkspace> {
  LedgerStore get s => widget.store;
  final search = TextEditingController();
  final focus = FocusNode();
  DateTime month = DateTime.now();
  String mode = 'All';
  int tab = 0;
  bool busy = false;
  List<Entry>? source;
  List<Entry> monthRows = [];
  List<Entry> get rows {
    if (!identical(source, s.entries)) { source = s.entries; monthRows = forMonth(s.entries, month); }
    return monthRows;
  }
  @override void dispose() { search.dispose(); focus.dispose(); super.dispose(); }
  void notice(String text) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text))); }
  Future<void> guard(Future<void> Function() f) async {
    if (busy) return;
    setState(() => busy = true);
    try { await f(); } catch (e) { notice(e is FormatException ? e.message : 'Operation failed. No success was assumed.'); }
    finally { if (mounted) setState(() => busy = false); }
  }
  void shift(int delta) { setState(() { month = DateTime(month.year, month.month + delta); source = null; }); }
  void route(Widget page) { if (!busy) Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)); }
  Future<void> edit([Entry? old]) async {
    if (busy) return;
    final entry = await showDialog<Entry>(context: context, builder: (_) => DesktopEntryEditor(store: s, old: old));
    if (entry != null && mounted) await guard(() => s.save(entry));
  }
  Future<void> remove(Entry e) async {
    if (busy || e.id == null) return;
    final yes = await confirm('Delete transaction?', 'This removes the selected transaction from this computer.');
    if (yes && mounted) await guard(() => s.remove(e.id!));
  }
  Future<bool> confirm(String title, String message) async => await showDialog<bool>(context: context, builder: (c) => AlertDialog(
    title: Text(title), content: Text(message), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Continue'))],
  )) ?? false;
  Future<String?> password(bool creating) async {
    final controller = TextEditingController();
    final form = GlobalKey<FormState>();
    final result = await showDialog<String>(context: context, builder: (c) => AlertDialog(title: Text(creating ? 'Encrypt backup' : 'Unlock backup'),
      content: Form(key: form, child: TextFormField(controller: controller, obscureText: true, autocorrect: false, enableSuggestions: false,
        decoration: const InputDecoration(labelText: 'Backup passphrase'), validator: (v) => (v == null || v.isEmpty || creating && v.length < 12) ? 'Enter ${creating ? 'at least 12 characters' : 'your passphrase'}' : null)),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(c, controller.text); }, child: const Text('Continue'))],
    ));
    // The dialog may still be animating out. Dispose after the route has settled.
    Future<void>.delayed(const Duration(milliseconds: 400), controller.dispose);
    return result;
  }
  Future<void> backup() => guard(() async {
    final pass = await password(true); if (pass == null || !mounted) return;
    final encrypted = await encryptBackup(s.backup(), pass);
    if (!mounted) return;
    if (await saveDocument('LifeLedger-desktop-${dateKey(DateTime.now())}.json', 'application/json', Uint8List.fromList(utf8.encode(encrypted)))) notice('Encrypted ledger backup saved.');
  });
  Future<void> restore() => guard(() async {
    if (!desktopCanImport(s.snapshot)) throw const FormatException('Import is only available on an empty desktop ledger. Export your existing records first; no merge is attempted.');
    final raw = await readBackup(); if (raw == null || !mounted) return;
    if (!isEncryptedBackup(raw)) throw const FormatException('Choose a password-encrypted finance/organiser backup.');
    final pass = await password(false); if (pass == null || !mounted) return;
    final snapshot = LedgerSnapshot.decode(await decryptBackup(raw, pass));
    if (!mounted) return;
    final yes = await confirm('Import ${snapshot.entries.length} transactions?', 'This copies finance and organiser records into the empty desktop ledger. Receipt images, chat history and settings are not imported. No live sync is performed.');
    if (!yes || !mounted) return;
    if (!desktopCanImport(s.snapshot)) throw const FormatException('Desktop ledger is no longer empty.');
    await s.restoreSnapshot(snapshot); notice('Ledger imported.');
  });
  Future<void> excel() => guard(() async {
    if (!await confirm('Export unencrypted Excel?', 'Anyone with access to the file can read the financial information.')) return;
    if (s.entries.length > 20000) throw const FormatException('Export a smaller period through Reporting Studio.');
    final bytes = await compute(_workbook, s.snapshot);
    if (!mounted) return;
    if (await saveDocument('LifeLedger-desktop.xlsx', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', bytes)) notice('Workbook saved.');
  });
  Widget metric(String label, int value, String role) => Expanded(child: Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: Theme.of(context).textTheme.bodyMedium), const SizedBox(height: 12),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(cash(value), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Nocturne.foreground(context, role))))],
  ))));
  Widget overview() {
    final t = Totals.of(rows); final mix = categoryTotals(rows).entries.take(8).toList();
    return ListView(padding: const EdgeInsets.all(24), children: [
      const Text('Your life, in focus.', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -1)), const SizedBox(height: 6),
      const Text('Recorded monthly cash flow · internal transfers excluded.'), const SizedBox(height: 22),
      Row(children: [metric('Income', t.income, 'income'), const SizedBox(width: 12), metric('Expenses', t.expense, 'expense'), const SizedBox(width: 12), metric('Net cash flow', t.net, t.net < 0 ? 'expense' : 'income')]),
      const SizedBox(height: 20), const Text('Spending breakdown', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)), const SizedBox(height: 12),
      if (mix.isEmpty) const Text('No expenses recorded for this period.'),
      for (final e in mix) Padding(padding: const EdgeInsets.only(bottom: 14), child: Column(children: [Row(children: [Expanded(child: Text(e.key)), Text(cash(e.value))]), const SizedBox(height: 8), LinearProgressIndicator(value: t.expense == 0 ? 0 : e.value / t.expense, minHeight: 6)])),
      const SizedBox(height: 16), const Text('Workspace', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
      ListTile(leading: const Icon(Icons.analytics_outlined), title: const Text('Reporting Studio'), subtitle: const Text('Month/year analytics and Excel'), onTap: () => route(ReportingPage(store: s, initialMonth: month))),
      ListTile(leading: const Icon(Icons.calendar_today_outlined), title: const Text('Organiser'), subtitle: const Text('Tasks, bills, subscriptions, notes and habits'), onTap: () => route(OrganiserPage(store: s))),
      ListTile(leading: const Icon(Icons.auto_awesome_outlined), title: const Text('Signal'), subtitle: const Text('Local rule-based financial assistant'), onTap: () => route(AssistantPage(store: s))),
    ]);
  }
  Widget ledger() {
    final filtered = desktopFilter(rows, search.text, mode);
    return Column(children: [Padding(padding: const EdgeInsets.all(20), child: Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
      SizedBox(width: 290, child: TextField(controller: search, focusNode: focus, onChanged: (_) => setState(() {}), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search transactions'))),
      for (final m in ['All', 'Income', 'Expenses']) ChoiceChip(label: Text(m), selected: mode == m, onSelected: (_) => setState(() => mode = m)),
      FilledButton.icon(onPressed: busy ? null : () => edit(), icon: const Icon(Icons.add), label: const Text('New entry')),
    ])), Expanded(child: filtered.isEmpty ? const Center(child: Text('No matching transactions.')) : ListView.separated(itemCount: filtered.length, padding: const EdgeInsets.symmetric(horizontal: 20), separatorBuilder: (_, _) => const Divider(height: 1), itemBuilder: (context, i) {
      final e = filtered[i]; return ListTile(leading: Icon(e.income ? Icons.south_west : Icons.north_east, color: Nocturne.foreground(context, e.income ? 'income' : 'expense')),
        title: Text(e.title), subtitle: Text('${e.date} · ${e.category}${e.receiptRef == null ? '' : ' · receipt reference'}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text(cash(e.paise), style: TextStyle(color: Nocturne.foreground(context, e.income ? 'income' : 'expense'))), IconButton(tooltip: 'Edit', onPressed: busy ? null : () => edit(e), icon: const Icon(Icons.edit_outlined)), IconButton(tooltip: 'Delete', onPressed: busy ? null : () => remove(e), icon: const Icon(Icons.delete_outline))]));
    }))]);
  }
  Widget data() => ListView(padding: const EdgeInsets.all(24), children: [
    const Text('Your data stays here.', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)), const SizedBox(height: 12),
    SwitchListTile(title: const Text('Midnight Black'), subtitle: const Text('Pure black dark appearance'), value: s.dark, onChanged: busy ? null : (v) => guard(() => s.setDark(v))),
    ListTile(leading: const Icon(Icons.file_download_outlined), title: const Text('Export Excel workbook'), subtitle: const Text('Unencrypted · all recorded finance data'), onTap: busy ? null : excel),
    ListTile(leading: const Icon(Icons.lock_outline), title: const Text('Encrypted ledger backup'), subtitle: const Text('Finance and organiser records only'), onTap: busy ? null : backup),
    ListTile(leading: const Icon(Icons.file_upload_outlined), title: const Text('Import encrypted ledger backup'), subtitle: const Text('Empty desktop ledger only · no merge'), onTap: busy ? null : restore),
    ListTile(leading: const Icon(Icons.sync), title: const Text('Life / Relay'), subtitle: const Text('Encrypted cross-device revisions'), onTap: busy ? null : () => route(SyncPage(store: s, desktop: true))),
    const Divider(), const Text('Desktop edition 2.7.0 · independent local SQLite database'), const SizedBox(height: 8),
    const Text('Use your computer account and disk encryption to protect local records. Android biometric lock, receipt OCR, notifications, native PDF export and Google Drive sign-in are not available in this edition. Relay supports manual encrypted revision exchange, not automatic synchronisation.'),
  ]);
  @override Widget build(BuildContext context) => CallbackShortcuts(bindings: {
    const SingleActivator(LogicalKeyboardKey.keyN, control: true): () { if (!busy) edit(); },
    const SingleActivator(LogicalKeyboardKey.keyF, control: true): () { if (!busy) { setState(() => tab = 1); WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) focus.requestFocus(); }); } },
  }, child: Focus(autofocus: true, child: LayoutBuilder(builder: (context, constraints) => Scaffold(body: SafeArea(child: Row(children: [
    NavigationRail(extended: constraints.maxWidth >= 1050, selectedIndex: tab, onDestinationSelected: busy ? null : (v) => setState(() => tab = v),
      leading: const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.account_balance_wallet_outlined, size: 30)),
      destinations: const [NavigationRailDestination(icon: Icon(Icons.dashboard_outlined), label: Text('Overview')), NavigationRailDestination(icon: Icon(Icons.receipt_long_outlined), label: Text('Ledger')), NavigationRailDestination(icon: Icon(Icons.savings_outlined), label: Text('Finance')), NavigationRailDestination(icon: Icon(Icons.settings_outlined), label: Text('Data'))]),
    const VerticalDivider(width: 1), Expanded(child: Column(children: [Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10), child: Row(children: [
      Expanded(child: Text(['Overview', 'Ledger', 'Finance', 'Data & appearance'][tab], overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600))),
      if (tab != 3) ...[IconButton(tooltip: 'Previous month', onPressed: busy ? null : () => shift(-1), icon: const Icon(Icons.chevron_left)), Text(DateFormat('MMM yyyy').format(month)), IconButton(tooltip: 'Next month', onPressed: busy ? null : () => shift(1), icon: const Icon(Icons.chevron_right))],
      IconButton(tooltip: 'Switch appearance', onPressed: busy ? null : () => guard(() => s.setDark(!s.dark)), icon: Icon(s.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined)),
    ])), if (busy) const LinearProgressIndicator(), const Divider(height: 1), Expanded(child: switch (tab) {0 => overview(), 1 => ledger(), 2 => SingleChildScrollView(padding: const EdgeInsets.all(24), child: FinancePage(store: s, month: month, guarded: guard, busy: busy)), _ => data()})]))
  ]))))));
}
Uint8List _workbook(LedgerSnapshot snapshot) => buildWorkbook(snapshot.entries, snapshot: snapshot);
class DesktopEntryEditor extends StatefulWidget {
  final LedgerStore store; final Entry? old;
  const DesktopEntryEditor({super.key, required this.store, this.old});
  @override State<DesktopEntryEditor> createState() => _DesktopEntryEditorState();
}
class _DesktopEntryEditorState extends State<DesktopEntryEditor> {
  final form = GlobalKey<FormState>();
  late final title = TextEditingController(text: widget.old?.title ?? '');
  late final amount = TextEditingController(text: widget.old == null ? '' : (widget.old!.paise / 100).toStringAsFixed(2));
  late final date = TextEditingController(text: widget.old?.date ?? dateKey(DateTime.now()));
  late bool income = widget.old?.income ?? false;
  late String category = widget.old?.category ?? 'Other';
  late String account = widget.old?.accountId ?? widget.store.accounts.first.id;
  @override void dispose() { title.dispose(); amount.dispose(); date.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final choices = { ...(income ? incomeCategories : categories), ...widget.store.custom, category }.toList();
    return AlertDialog(title: Text(widget.old == null ? 'New transaction' : 'Edit transaction'), content: SizedBox(width: 440, child: SingleChildScrollView(child: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
      SwitchListTile(title: const Text('Income'), value: income, onChanged: widget.old?.receiptRef != null ? null : (v) => setState(() { income = v; category = 'Other'; })),
      TextFormField(controller: title, autofocus: true, maxLength: 120, decoration: const InputDecoration(labelText: 'Description'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter a description' : null),
      TextFormField(controller: amount, decoration: const InputDecoration(labelText: 'Amount (INR)'), validator: (v) => parsePaise(v ?? '') == null ? 'Enter a positive amount' : null), const SizedBox(height: 12),
      TextFormField(controller: date, decoration: const InputDecoration(labelText: 'Date (YYYY-MM-DD)'), validator: (v) { try { checkedDate(v); return null; } catch (_) { return 'Enter a valid date'; } }), const SizedBox(height: 12),
      DropdownButtonFormField<String>(key: ValueKey(income), initialValue: category, isExpanded: true, decoration: const InputDecoration(labelText: 'Category'), items: choices.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) { if (v != null) setState(() => category = v); }), const SizedBox(height: 12),
      DropdownButtonFormField<String>(initialValue: account, isExpanded: true, decoration: const InputDecoration(labelText: 'Account'), items: widget.store.accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(), onChanged: (v) { if (v != null) setState(() => account = v); }),
    ])))), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(context, Entry(id: widget.old?.id, title: title.text.trim(), category: category, date: date.text.trim(), paise: parsePaise(amount.text)!, income: income, accountId: account, receiptRef: widget.old?.receiptRef)); }, child: const Text('Save'))]);
  }
}
