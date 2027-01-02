import 'meridian_page.dart';
import 'meridian_report.dart';
import 'category_plan.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'atlas_appearance.dart';
import 'finance_studio_model.dart';
import 'lumen_finance_summary.dart';
import 'ledger_data.dart';
import 'ledger_export.dart';
import 'harmony_ui.dart';

const studioIcons = <String, IconData>{
  'Meal': Icons.restaurant_outlined,
  'Travel': Icons.directions_bus_outlined,
  'Shopping': Icons.shopping_bag_outlined,
  'Home': Icons.home_outlined,
  'Health': Icons.favorite_border,
  'Study': Icons.school_outlined,
  'Leisure': Icons.movie_outlined,
  'Work': Icons.work_outline,
  'Gift': Icons.card_giftcard,
  'Cash': Icons.payments_outlined,
  'Bank': Icons.account_balance_outlined,
  'Phone': Icons.phone_android,
  'Sport': Icons.sports_basketball_outlined,
  'Pet': Icons.pets,
  'More': Icons.category_outlined,
};

class FinanceStudioPage extends StatefulWidget {
  final LedgerStore store;
  const FinanceStudioPage({super.key, required this.store});
  @override
  State<FinanceStudioPage> createState() => _FinanceStudioPageState();
}

class _FinanceStudioPageState extends State<FinanceStudioPage> {
  String preset = 'This month', search = '';
  String? account;
  int tab = 0;
  bool hidden = false, busy = false, iconsReady = false;
  late StudioRange range = StudioRange.preset(preset, DateTime.now());
  Map<String, String> icons = {};
  LedgerStore get store => widget.store;
  Future<File> iconFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/finance-studio-icons.json');
  }

  @override
  void initState() {
    super.initState();
    loadIcons();
  }

  Future<void> loadIcons() async {
    try {
      final file = await iconFile();
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString());
        if (raw is! Map<String, dynamic>) {
          throw const FormatException('Invalid icons');
        }
        icons = {
          for (final e in raw.entries)
            if (studioIcons.containsKey(e.value)) e.key: e.value as String,
        };
      }
      if (mounted) {
        setState(() => iconsReady = true);
      }
    } catch (_) {
      if (mounted) {
        notice('Could not load category icons.');
      }
    }
  }

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String money(int n) => hidden ? '••••••' : '₹${studioDecimal(n)}';
  Widget line(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(child: Text(title)),
        const SizedBox(width: 8),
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
  Future<void> selectRange(String value) async {
    if (value == 'Custom') {
      final now = DateTime.now();
      final result = await showDateRangePicker(
        context: context,
        firstDate: DateTime(1900),
        lastDate: DateTime(now.year, now.month, now.day),
        initialDateRange: DateTimeRange(start: range.start, end: range.end),
      );
      if (result == null || !mounted) {
        return;
      }
      setState(() {
        range = StudioRange(result.start, result.end);
        preset = value;
      });
    } else {
      setState(() {
        preset = value;
        range = StudioRange.preset(value, DateTime.now());
      });
    }
  }

  Future<void> export(List<Entry> rows) async {
    if (busy || hidden) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Export statement?'),
        content: const Text(
          'The CSV contains financial records in plain text. Choose a trusted destination.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Export'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      final csv = studioCsv(rows, {
        for (final a in store.accounts) a.id: a.name,
      });
      final ok = await saveDocument(
        'LifeLedger-statement-${dateKey(range.start)}-${dateKey(range.end)}.csv',
        'text/csv',
        Uint8List.fromList(utf8.encode(csv)),
      );
      if (ok) {
        notice('Statement saved.');
      }
    } catch (_) {
      notice('Could not export statement.');
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  IconData categoryIcon(String key) {
    final defaults = {
      'Food': 'Meal',
      'Transport': 'Travel',
      'Shopping': 'Shopping',
      'Bills': 'Home',
      'Health': 'Health',
      'Education': 'Study',
      'Leisure': 'Leisure',
      'Salary': 'Work',
      'Gift': 'Gift',
    };
    return studioIcons[icons[key] ?? defaults[key]] ?? Icons.category_outlined;
  }

  Future<void> chooseIcon(String category) async {
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(category),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in studioIcons.entries)
                  SizedBox(
                    width: 85,
                    child: TextButton(
                      onPressed: () => Navigator.pop(c, e.key),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(e.value),
                          Text(e.key, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      final next = {...icons, category: result}, file = await iconFile();
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(next), flush: true);
      await tmp.rename(file.path);
      if (mounted) {
        setState(() => icons = next);
      }
    } catch (_) {
      notice('Unable to save icon.');
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> addCategory() async {
    var name = '';
    final value = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('New category'),
        content: TextField(
          onChanged: (v) => name = v,
          maxLength: 40,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, name.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (value == null || value.isEmpty || !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await store.addCategory(value);
    } catch (_) {
      notice('Category could not be added. Use a unique name.');
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Widget statements() {
    final selected = store.accounts.any((a) => a.id == account)
        ? account
        : null;
    final rows = range.select(store.entries, account: selected, search: search);
    final t = Totals.of(rows);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final label in [
              'This month',
              'Financial year',
              'Last 3 months',
              'Last 6 months',
              'Custom',
            ])
              ChoiceChip(
                label: Text(label),
                selected: preset == label,
                onSelected: busy ? null : (_) => selectRange(label),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text('${dateKey(range.start)} – ${dateKey(range.end)}'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: selected ?? '',
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Account'),
          items: [
            const DropdownMenuItem(value: '', child: Text('All accounts')),
            for (final a in store.accounts)
              DropdownMenuItem(
                value: a.id,
                child: Text(a.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: busy
              ? null
              : (v) => setState(() => account = v == '' ? null : v),
        ),
        const SizedBox(height: 10),
        TextField(
          onChanged: (v) => setState(() => search = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search title or category',
          ),
        ),
        const SizedBox(height: 14),
        AtlasGlass(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              LumenFinanceSummary(
                income: t.income,
                expenses: t.expense,
                net: t.net,
                count: rows.length,
                hidden: hidden,
                money: money,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy || hidden || rows.isEmpty
                      ? null
                      : () => export(rows),
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Export CSV'),
                ),
              ),
              MeridianExportButtons(
                rows: rows,
                range: range,
                names: {for (final a in store.accounts) a.id: a.name},
                account: selected == null
                    ? 'All accounts'
                    : store.accounts.firstWhere((a) => a.id == selected).name,
                search: search,
                disabled: hidden || busy,
              ),
              if (hidden) const Text('Unhide amounts to export.'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('Preview', style: Theme.of(context).textTheme.titleLarge),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('No matching transactions.'),
          ),
        if (rows.isNotEmpty)
          HarmonySection(
            rows: [
              for (final e in rows.take(25))
                HarmonyValueRow(
                  icon: categoryIcon(e.category),
                  title: e.title,
                  subtitle: '${e.date} · ${e.category}',
                  value: money(e.income ? e.paise : -e.paise),
                ),
            ],
          ),
        if (rows.length > 25)
          Text(
            'Showing 25 of ${rows.length}. Export includes all matching rows.',
          ),
      ],
    );
  }

  Widget accounts() {
    final balances = {
      for (final a in store.accounts)
        a.id: accountBalance(a, store.entries, store.transfers),
    };
    final assets = balances.values
        .where((v) => v > 0)
        .fold<int>(0, (a, b) => a + b);
    final debts = balances.values
        .where((v) => v < 0)
        .fold<int>(0, (a, b) => a - b);
    return Column(
      children: [
        AtlasGlass(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              line('Positive balances', money(assets)),
              line('Negative balances', money(-debts)),
              const Divider(),
              line('Net balance', money(assets - debts)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (store.accounts.isNotEmpty)
          HarmonySection(
            rows: [
              for (final a in store.accounts)
                HarmonyValueRow(
                  icon: Icons.account_balance_wallet_outlined,
                  title: a.name,
                  subtitle: a.kind,
                  value: money(balances[a.id]!),
                  onTap: () => setState(() {
                    account = a.id;
                    tab = 0;
                  }),
                ),
            ],
          ),
        const SizedBox(height: 8),
        const Text(
          'Includes opening balances, recorded entries and transfers.',
        ),
      ],
    );
  }

  Widget categoriesPage() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Card(
        child: ListTile(
          leading: const Icon(Icons.pie_chart_outline),
          title: Text(
            hidden ? 'Show amounts to view budgets' : 'Monthly budgets',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: hidden
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CategoryPlan(store: store),
                  ),
                ),
        ),
      ),

      Row(
        children: [
          Expanded(
            child: Text(
              'Category icons',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          TextButton.icon(
            onPressed: busy ? null : addCategory,
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
        ],
      ),
      for (final group in [
        ('Expense', [...categories, ...store.custom]),
        ('Income', incomeCategories),
      ]) ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(group.$1, style: Theme.of(context).textTheme.titleMedium),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cat in group.$2.toSet())
              SizedBox(
                width: 100,
                child: Card(
                  margin: EdgeInsets.zero,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: busy || !iconsReady ? null : () => chooseIcon(cat),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          Icon(categoryIcon(cat)),
                          const SizedBox(height: 6),
                          Text(
                            cat,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
      const SizedBox(height: 12),
      const Text('Icons apply to Finance Studio previews.'),
    ],
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Finance studio'),
      actions: [
        IconButton(
          tooltip: hidden ? 'Show amounts' : 'Hide amounts',
          onPressed: busy ? null : () => setState(() => hidden = !hidden),
          icon: Icon(
            hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: HarmonyContent(
        child: AnimatedBuilder(
          animation: store,
          builder: (context, _) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final e in [
                      'Statements',
                      'Accounts',
                      'Categories',
                      'Intelligence',
                    ].asMap().entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: tab == e.key,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => tab = e.key),
                      ),
                  ],
                ),
              ),
              if (busy) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: ListView(
                  key: PageStorageKey<int>(tab),
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (tab == 0) statements(),
                    if (tab == 1) accounts(),
                    if (tab == 2) categoriesPage(),
                    if (tab == 3) MeridianPanel(store: store, hidden: hidden),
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
