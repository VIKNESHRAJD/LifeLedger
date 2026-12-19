import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'ledger_data.dart';

Map<String, int> spendingByCategory(Iterable<Entry> entries, String month) {
  final totals = <String, int>{};
  for (final row in entries) {
    if (!row.income && row.date.startsWith('$month-')) {
      totals.update(
        row.category,
        (total) => total + row.paise,
        ifAbsent: () => row.paise,
      );
    }
  }
  return totals;
}

class CategoryPlan extends StatefulWidget {
  final LedgerStore store;
  const CategoryPlan({super.key, required this.store});
  @override
  State<CategoryPlan> createState() => _CategoryPlanState();
}

class _CategoryPlanState extends State<CategoryPlan> {
  DateTime month = DateTime.now();
  String get period => dateKey(month).substring(0, 7);
  final currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );
  String money(int value) => currency.format(value / 100);
  bool busy = false;
  Future<void> edit(String name, SpendingBudget? old) async {
    final key = GlobalKey<FormState>();
    final initial = old == null ? '' : (old.limit / 100).toStringAsFixed(2);
    var input = initial;
    final id = period;
    final store = widget.store;
    final result = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(name),
        content: SingleChildScrollView(
          child: Form(
            key: key,
            child: TextFormField(
              initialValue: initial,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: DateFormat('MMMM yyyy').format(month),
                prefixText: '₹ ',
              ),
              onChanged: (v) => input = v,
              validator: (v) => parsePaise(v ?? '') == null
                  ? 'Enter a positive amount'
                  : null,
            ),
          ),
        ),
        actions: [
          if (old != null)
            TextButton(
              onPressed: () => Navigator.pop(c, 0),
              child: const Text('Remove limit'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(c, parsePaise(input));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      if (result == 0) {
        await store.removeBudget(old!);
      } else {
        await store.saveBudget(SpendingBudget(id, name, result));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this limit.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final spent = spendingByCategory(store.entries, period);
    final limits = {
      for (final b in store.budgets)
        if (b.month == period && b.category != 'All expenses') b.category: b,
    };
    final names = {
      ...categories,
      ...store.custom,
      ...spent.keys,
      ...limits.keys,
    }.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Monthly budgets')),
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                for (final step in [-1, 0, 1])
                  if (step == 0)
                    Expanded(
                      child: Text(
                        DateFormat('MMMM yyyy').format(month),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    )
                  else
                    IconButton(
                      tooltip: step < 0 ? 'Previous month' : 'Next month',
                      onPressed: busy
                          ? null
                          : () => setState(
                              () => month = DateTime(
                                month.year,
                                month.month + step,
                              ),
                            ),
                      icon: Icon(
                        step < 0 ? Icons.chevron_left : Icons.chevron_right,
                      ),
                    ),
              ],
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: names.length,
                itemBuilder: (c, i) {
                  final name = names[i], old = limits[name];
                  final limit = old?.limit;
                  final used = spent[name] ?? 0;
                  final over = limit != null && used > limit;
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      onTap: busy ? null : () => edit(name, old),
                      title: Text(name),
                      trailing: Icon(
                        old == null ? Icons.add : Icons.edit_outlined,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            limit == null
                                ? '${money(used)} spent · Set limit'
                                : '${money(used)} of ${money(limit)}',
                          ),
                          if (limit != null) ...[
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: (used / limit).clamp(0.0, 1.0).toDouble(),
                              color: over
                                  ? Theme.of(c).colorScheme.error
                                  : null,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${money((limit - used).abs())} ${over ? "over" : "left"}',
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
