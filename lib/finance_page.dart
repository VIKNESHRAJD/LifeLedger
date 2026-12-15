import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'ledger_data.dart';

String _money(int n) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
).format(n / 100);
const _colors = [
  Color(0xff527D68),
  Color(0xffBD6045),
  Color(0xff7465AD),
  Color(0xffB08630),
  Color(0xff4C819A),
];

class FinancePage extends StatefulWidget {
  final LedgerStore store;
  final DateTime month;
  final Future<void> Function(Future<void> Function()) guarded;
  final bool busy;
  const FinancePage({
    super.key,
    required this.store,
    required this.month,
    required this.guarded,
    required this.busy,
  });
  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  LedgerStore get s => widget.store;
  String get month => dateKey(widget.month).substring(0, 7);
  int section = 0;
  List<String> get expenseCats => {
    ...categories,
    ...s.custom,
    ...s.entries.where((e) => !e.income).map((e) => e.category),
  }.toList();
  Future<void> action(Future<void> Function() f) async {
    if (!widget.busy) {
      await widget.guarded(f);
    }
  }

  Future<void> account([MoneyAccount? a]) async {
    final fields = await _ask('Account details', [
      _Field('name', 'Account name', initial: a?.name ?? '', max: 60),
      _Field(
        'kind',
        'Account type',
        initial: a?.kind ?? accountKinds.first,
        choices: accountKinds,
      ),
      _Field(
        'opening',
        'Opening balance (₹)',
        initial: ((a?.opening ?? 0) / 100).toStringAsFixed(2),
        number: true,
        zero: true,
        signed: true,
      ),
    ], context);
    if (fields == null || !mounted) {
      return;
    }
    await action(
      () => s.saveAccount(
        MoneyAccount(
          a?.id ?? newId(),
          fields['name']!,
          fields['kind']!,
          _signed(fields['opening']!)!,
        ),
      ),
    );
  }

  Future<void> transfer([MoneyTransfer? t]) async {
    if (s.accounts.length < 2) {
      return;
    }
    final labels = {for (final a in s.accounts) '${a.name} · ${a.id}': a.id};
    String label(String id) =>
        labels.entries.firstWhere((e) => e.value == id).key;
    final choices = labels.keys.toList();
    final fields = await _ask('Move money', [
      _Field(
        'from',
        'From',
        initial: t == null ? choices.first : label(t.from),
        choices: choices,
      ),
      _Field(
        'to',
        'To',
        initial: t == null ? choices[1] : label(t.to),
        choices: choices,
      ),
      _Field(
        'amount',
        'Amount (₹)',
        initial: t == null ? '' : (t.paise / 100).toStringAsFixed(2),
        number: true,
      ),
      _Field(
        'date',
        'Date (YYYY-MM-DD)',
        initial: t?.date ?? dateKey(DateTime.now()),
        date: true,
      ),
    ], context);
    if (fields == null || !mounted) {
      return;
    }
    await action(
      () => s.saveTransfer(
        MoneyTransfer(
          t?.id ?? newId(),
          labels[fields['from']]!,
          labels[fields['to']]!,
          fields['date']!,
          parsePaise(fields['amount']!)!,
        ),
      ),
    );
  }

  Future<void> budget([SpendingBudget? b]) async {
    final cs = {
      'All expenses',
      ...expenseCats,
      if (b != null) b.category,
    }.toList();
    final fields = await _ask('Monthly budget', [
      _Field(
        'category',
        'Category',
        initial: b?.category ?? cs.first,
        choices: cs,
        locked: b != null,
      ),
      _Field(
        'amount',
        'Limit (₹)',
        initial: b == null ? '' : (b.limit / 100).toStringAsFixed(2),
        number: true,
      ),
    ], context);
    if (fields == null || !mounted) {
      return;
    }
    await action(
      () => s.saveBudget(
        SpendingBudget(
          month,
          fields['category']!,
          parsePaise(fields['amount']!)!,
        ),
      ),
    );
  }

  Future<void> goal([SavingsGoal? g]) async {
    final fields = await _ask('Savings goal', [
      _Field('name', 'Goal name', initial: g?.name ?? '', max: 60),
      _Field(
        'target',
        'Target (₹)',
        initial: g == null ? '' : (g.target / 100).toStringAsFixed(2),
        number: true,
      ),
      _Field(
        'saved',
        'Already saved (₹)',
        initial: ((g?.saved ?? 0) / 100).toStringAsFixed(2),
        number: true,
        zero: true,
      ),
    ], context);
    if (fields == null || !mounted) {
      return;
    }
    await action(
      () => s.saveGoal(
        SavingsGoal(
          g?.id ?? newId(),
          fields['name']!,
          parsePaise(fields['target']!)!,
          parseNonnegative(fields['saved']!)!,
        ),
      ),
    );
  }

  Future<void> category() async {
    final fields = await _ask('Custom category', [
      const _Field('name', 'Category name', max: 40),
    ], context);
    if (fields == null || !mounted) {
      return;
    }
    await action(() => s.addCategory(fields['name']!));
  }

  Future<void> rule([RecurringRule? r]) async {
    final labels = {for (final a in s.accounts) '${a.name} · ${a.id}': a.id};
    final choices = labels.keys.toList();
    final cs = {
      ...expenseCats,
      ...incomeCategories,
      if (r != null) r.category,
    }.toList();
    final fields = await _ask('Monthly recurring entry', [
      _Field('name', 'Description', initial: r?.title ?? '', max: 120),
      _Field(
        'type',
        'Type',
        initial: r?.income == true ? 'Income' : 'Expense',
        choices: const ['Expense', 'Income'],
      ),
      _Field(
        'account',
        'Account',
        initial: r == null
            ? choices.first
            : labels.entries.firstWhere((e) => e.value == r.account).key,
        choices: choices,
      ),
      _Field(
        'category',
        'Category',
        initial: r?.category ?? cs.first,
        choices: cs,
      ),
      _Field(
        'amount',
        'Amount (₹)',
        initial: r == null ? '' : (r.paise / 100).toStringAsFixed(2),
        number: true,
      ),
      _Field(
        'date',
        'Next due date (YYYY-MM-DD)',
        initial: r?.nextDate ?? dateKey(DateTime.now()),
        date: true,
      ),
    ], context);
    if (fields == null || !mounted) {
      return;
    }
    await action(
      () => s.saveRule(
        RecurringRule(
          r?.id ?? newId(),
          fields['name']!,
          fields['category']!,
          labels[fields['account']]!,
          fields['date']!,
          parsePaise(fields['amount']!)!,
          fields['type'] == 'Income',
        ),
      ),
    );
  }

  Future<void> remove(String title, Future<void> Function() f) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: const Text(
          'This removes the selected record from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await action(f);
    }
  }

  Widget heading(String title, String subtitle, String add, VoidCallback tap) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: widget.busy ? null : tap,
                icon: const Icon(Icons.add, size: 18),
                label: Text(add),
              ),
            ],
          ),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
        ],
      );
  Widget panel(Widget child, {Color? accent}) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).dividerColor),
      borderRadius: BorderRadius.circular(12),
      color: accent?.withValues(alpha: .10),
    ),
    child: child,
  );
  Widget progress(
    String title,
    String label,
    int value,
    int target,
    Color color,
    VoidCallback edit,
    VoidCallback delete,
  ) {
    final ratio = value / target;
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit',
                onPressed: widget.busy ? null : edit,
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
              IconButton(
                tooltip: 'Remove',
                onPressed: widget.busy ? null : delete,
                icon: const Icon(Icons.close, size: 19),
              ),
            ],
          ),
          Text(label),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0).toDouble(),
            minHeight: 9,
            borderRadius: BorderRadius.circular(4),
            color: color,
          ),
          const SizedBox(height: 8),
          Text('${(ratio * 100).toStringAsFixed(0)}%'),
        ],
      ),
      accent: color,
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = forMonth(s.entries, widget.month);
    final spent = categoryTotals(rows);
    final selectedBudgets = s.budgets.where((b) => b.month == month).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 5,
          children: List.generate(
            4,
            (i) => ChoiceChip(
              label: Text(['Accounts', 'Budgets', 'Goals', 'Recurring'][i]),
              selected: section == i,
              onSelected: (_) => setState(() => section = i),
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (section == 0) ...[
          heading(
            'Your accounts',
            'All-time recorded balances. Credit card debt is negative.',
            'Add',
            () => account(),
          ),
          for (final a in s.accounts)
            panel(
              Row(
                children: [
                  Icon(
                    a.kind == 'Cash'
                        ? Icons.payments_outlined
                        : a.kind == 'Credit card'
                        ? Icons.credit_card
                        : Icons.account_balance_outlined,
                    color: _colors[s.accounts.indexOf(a) % _colors.length],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(a.kind),
                        Text(
                          _money(accountBalance(a, s.entries, s.transfers)),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit account',
                    onPressed: widget.busy ? null : () => account(a),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ],
              ),
              accent: _colors[s.accounts.indexOf(a) % _colors.length],
            ),
          const SizedBox(height: 12),
          heading(
            'Transfers',
            'Moving money between accounts is not spending or income.',
            'Move',
            () => transfer(),
          ),
          if (s.accounts.length < 2)
            const Text('Add another account to move money.'),
          for (final t in s.transfers.where((e) => e.date.startsWith(month)))
            panel(
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${s.accounts.firstWhere((a) => a.id == t.from).name} → ${s.accounts.firstWhere((a) => a.id == t.to).name}',
                ),
                subtitle: Text('${t.date} · ${_money(t.paise)}'),
                onTap: widget.busy ? null : () => transfer(t),
                trailing: IconButton(
                  tooltip: 'Remove transfer',
                  onPressed: widget.busy
                      ? null
                      : () => remove(
                          'Remove transfer?',
                          () => s.removeTransfer(t.id),
                        ),
                  icon: const Icon(Icons.close),
                ),
              ),
            ),
        ],
        if (section == 1) ...[
          heading(
            'Spending plan',
            'Limits for $month. Category and overall budgets may overlap.',
            'Add',
            () => budget(),
          ),
          if (selectedBudgets.isEmpty)
            const Text('Set a monthly limit to see your progress.'),
          for (final b in selectedBudgets)
            progress(
              b.category,
              '${_money(b.category == 'All expenses' ? Totals.of(rows).expense : spent[b.category] ?? 0)} of ${_money(b.limit)}',
              b.category == 'All expenses'
                  ? Totals.of(rows).expense
                  : spent[b.category] ?? 0,
              b.limit,
              (b.category == 'All expenses'
                          ? Totals.of(rows).expense
                          : spent[b.category] ?? 0) >
                      b.limit
                  ? _colors[1]
                  : _colors[0],
              () => budget(b),
              () => remove('Remove budget?', () => s.removeBudget(b)),
            ),
          const SizedBox(height: 12),
          heading(
            'Custom categories',
            'Available in income and expense entry forms.',
            'Add',
            category,
          ),
          Wrap(
            spacing: 6,
            children: s.custom.map((e) => Chip(label: Text(e))).toList(),
          ),
        ],
        if (section == 2) ...[
          heading(
            'Savings goals',
            'Progress is manually recorded, not a separate bank balance.',
            'Add',
            () => goal(),
          ),
          if (s.goals.isEmpty) const Text('Create your first savings goal.'),
          for (final g in s.goals)
            progress(
              g.name,
              '${_money(g.saved)} of ${_money(g.target)}',
              g.saved,
              g.target,
              _colors[2],
              () => goal(g),
              () => remove('Remove goal?', () => s.removeGoal(g.id)),
            ),
        ],
        if (section == 3) ...[
          heading(
            'Recurring entries',
            'Monthly reminders in-app. Review and post each due occurrence yourself.',
            'Add',
            () => rule(),
          ),
          if (s.rules.isEmpty) const Text('Add rent, subscriptions or salary.'),
          for (final r in s.rules)
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit rule',
                        onPressed: widget.busy ? null : () => rule(r),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Remove rule',
                        onPressed: widget.busy
                            ? null
                            : () => remove(
                                'Remove recurring rule?',
                                () => s.removeRule(r.id),
                              ),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    '${r.income ? 'Income' : 'Expense'} · ${_money(r.paise)}',
                  ),
                  Text('Next due: ${r.nextDate}'),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed:
                        widget.busy ||
                            r.nextDate.compareTo(dateKey(DateTime.now())) > 0
                        ? null
                        : () => action(() => s.postRule(r)),
                    child: const Text('Post due entry'),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

int? _signed(String s) => s.trim().startsWith('-')
    ? switch (parseNonnegative(s.trim().substring(1))) {
        final int n => -n,
        _ => null,
      }
    : parseNonnegative(s);

class _Field {
  final String key, label, initial;
  final int max;
  final List<String>? choices;
  final bool number, zero, signed, date, locked;
  const _Field(
    this.key,
    this.label, {
    this.initial = '',
    this.max = 120,
    this.choices,
    this.number = false,
    this.zero = false,
    this.signed = false,
    this.date = false,
    this.locked = false,
  });
}

Future<Map<String, String>?> _ask(
  String title,
  List<_Field> fields,
  BuildContext context,
) => showDialog<Map<String, String>>(
  context: context,
  builder: (_) => _FormDialog(title, fields),
);

class _FormDialog extends StatefulWidget {
  final String title;
  final List<_Field> fields;
  const _FormDialog(this.title, this.fields);
  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  final form = GlobalKey<FormState>();
  late final Map<String, String> values = {
    for (final f in widget.fields) f.key: f.initial,
  };
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final f in widget.fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: f.choices != null
                    ? DropdownButtonFormField<String>(
                        initialValue: values[f.key],
                        isExpanded: true,
                        decoration: InputDecoration(labelText: f.label),
                        items: f.choices!
                            .map(
                              (x) => DropdownMenuItem(
                                value: x,
                                child: Text(x, overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: f.locked ? null : (v) => values[f.key] = v!,
                      )
                    : TextFormField(
                        initialValue: values[f.key],
                        maxLength: f.number || f.date ? null : f.max,
                        keyboardType: f.number
                            ? TextInputType.numberWithOptions(
                                decimal: true,
                                signed: f.signed,
                              )
                            : TextInputType.text,
                        decoration: InputDecoration(labelText: f.label),
                        onChanged: (v) => values[f.key] = v.trim(),
                        validator: (v) {
                          final s = (v ?? '').trim();
                          if (f.number) {
                            return (f.signed
                                        ? _signed(s)
                                        : f.zero
                                        ? parseNonnegative(s)
                                        : parsePaise(s)) ==
                                    null
                                ? 'Enter a valid amount'
                                : null;
                          }
                          if (f.date) {
                            try {
                              checkedDate(s);
                            } catch (_) {
                              return 'Use YYYY-MM-DD';
                            }
                            return null;
                          }
                          return s.isEmpty ? 'Required' : null;
                        },
                      ),
              ),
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
            if (values['from'] != null && values['from'] == values['to']) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Choose different accounts.')),
              );
              return;
            }
            Navigator.pop(context, values);
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}
