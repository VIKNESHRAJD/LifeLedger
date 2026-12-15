import 'ledger_data.dart';

String assistantMoney(int paise) => '₹${(paise / 100).toStringAsFixed(2)}';

class ExpenseDraft {
  final String title, date, category;
  final int paise;
  const ExpenseDraft(this.title, this.date, this.category, this.paise);
  Entry entry(String account, String chosenCategory) => Entry(
    title: title,
    date: date,
    category: chosenCategory,
    paise: paise,
    income: false,
    accountId: account,
  );
}

String suggestExpenseCategory(String title) {
  final s = title.toLowerCase();
  const rules = <String, String>{
    'food|lunch|dinner|breakfast|coffee|restaurant|tea|snack': 'Food',
    'bus|train|petrol|fuel|taxi|uber|transport': 'Transport',
    'medicine|pharmacy|hospital|doctor': 'Health',
    'book|college|course|tuition': 'Education',
    'electricity|internet|recharge|rent|bill': 'Bills',
    'shopping|clothes|supermarket|grocery|groceries': 'Shopping',
    'movie|cinema|game': 'Leisure',
  };
  for (final rule in rules.entries) {
    if (RegExp('\\b(?:${rule.key})\\b').hasMatch(s)) {
      return rule.value;
    }
  }
  return 'Other';
}

// Deliberately narrow grammar: no guessing multiple amounts or dates.
ExpenseDraft? parseExpenseCommand(String raw, DateTime now) {
  final s = raw.trim();
  final match = RegExp(
    r'^(?:spent|paid|add expense)\s+(?:₹\s*|(?:rs\.?|inr)\s+)?([0-9]+(?:\.[0-9]{1,2})?)\s+(?:on|for)\s+(.+)$',
    caseSensitive: false,
  ).firstMatch(s);
  if (match == null) {
    return null;
  }
  final amount = parsePaise(match.group(1)!);
  if (amount == null) {
    return null;
  }
  var title = match.group(2)!.trim();
  var day = DateTime(now.year, now.month, now.day);
  final suffix = RegExp(
    r'\s+(today|yesterday|\d{4}-\d{2}-\d{2})$',
    caseSensitive: false,
  ).firstMatch(title);
  if (suffix != null) {
    title = title.substring(0, suffix.start).trim();
    final date = suffix.group(1)!.toLowerCase();
    if (date == 'yesterday') {
      day = DateTime(day.year, day.month, day.day - 1);
    } else if (date != 'today') {
      try {
        day = DateTime.parse(checkedDate(date));
      } on FormatException {
        return null;
      }
      if (dateKey(day).compareTo(dateKey(now)) > 0) {
        return null;
      }
    }
  }
  if (title.isEmpty ||
      title.length > 120 ||
      RegExp(
        r'\d|\b(?:and|tomorrow|yesterday|today|last|next|ago|on monday|on tuesday|on wednesday|on thursday|on friday|on saturday|on sunday)\b',
        caseSensitive: false,
      ).hasMatch(title)) {
    return null;
  }
  return ExpenseDraft(
    title,
    dateKey(day),
    suggestExpenseCategory(title),
    amount,
  );
}

bool possibleExpenseDuplicate(ExpenseDraft draft, Iterable<Entry> entries) =>
    entries.any(
      (e) => !e.income && e.date == draft.date && e.paise == draft.paise,
    );

class SpendingAlert {
  final Entry entry;
  final int baseline;
  const SpendingAlert(this.entry, this.baseline);
}

class AssistantReport {
  final LedgerSnapshot snapshot;
  final DateTime now;
  AssistantReport(this.snapshot, this.now);
  String get today => dateKey(now);
  String get month => today.substring(0, 7);
  List<Entry> get monthRows => snapshot.entries
      .where((e) => e.date.startsWith(month) && e.date.compareTo(today) <= 0)
      .toList();
  List<Entry> get previousRows =>
      forMonth(snapshot.entries, DateTime(now.year, now.month - 1));
  Totals get totals => Totals.of(monthRows);
  List<OrganiserItem> get due =>
      snapshot.organiser.where((e) => e.dueBy(today)).toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  List<OrganiserItem> get upcoming =>
      snapshot.organiser
          .where(
            (e) =>
                e.scheduled &&
                !e.done &&
                e.date.compareTo(today) >= 0 &&
                e.date.compareTo(
                      dateKey(DateTime(now.year, now.month, now.day + 7)),
                    ) <=
                    0,
          )
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  List<RecurringRule> get dueRules =>
      snapshot.rules.where((e) => e.nextDate.compareTo(today) <= 0).toList();
  int budgetUsed(SpendingBudget b) => monthRows
      .where(
        (e) =>
            !e.income &&
            (b.category == 'All expenses' || e.category == b.category),
      )
      .fold(0, (sum, e) => sum + e.paise);
  List<SpendingBudget> get currentBudgets =>
      snapshot.budgets.where((b) => b.month == month).toList();
  // Compare current-month expenses to median of at least 5 previous same-category entries within 90 days.
  List<SpendingAlert> get alerts {
    final result = <SpendingAlert>[];
    for (final e in monthRows.where((e) => !e.income)) {
      final day = DateTime.parse(e.date);
      final start = dateKey(DateTime(day.year, day.month, day.day - 90));
      final values =
          snapshot.entries
              .where(
                (p) =>
                    !p.income &&
                    p.category == e.category &&
                    p.date.compareTo(start) >= 0 &&
                    p.date.compareTo(e.date) < 0,
              )
              .map((p) => p.paise)
              .toList()
            ..sort();
      if (values.length < 5) {
        continue;
      }
      final mid = values.length ~/ 2;
      final median = values.length.isOdd
          ? values[mid]
          : ((values[mid - 1] + values[mid]) / 2).round();
      if (median > 0 && e.paise >= 3 * median && e.paise - median >= 10000) {
        result.add(SpendingAlert(e, median));
      }
    }
    result.sort((a, b) => b.entry.paise.compareTo(a.entry.paise));
    return result;
  }

  String answer(String raw) {
    final q = raw.toLowerCase().trim().replaceFirst(RegExp(r'[?.!]+$'), '');
    if (q == 'daily briefing' || q == 'briefing') {
      final t = Totals.of(monthRows.where((e) => e.date == today));
      return 'Today ($today): recorded income ${assistantMoney(t.income)}, expenses ${assistantMoney(t.expense)}. ${due.length} organiser items and ${dueRules.length} recurring ledger rules are due or overdue. Planned payments are not counted as actual expenses.';
    }
    if (q == 'upcoming bills' || q == 'upcoming tasks' || q == 'what is due') {
      final items = (q == 'what is due' ? due : upcoming)
          .where(
            (e) => q == 'upcoming bills'
                ? ['Bill', 'Subscription'].contains(e.kind)
                : q == 'upcoming tasks'
                ? e.kind == 'Task' || e.kind == 'Event'
                : true,
          )
          .toList();
      return items.isEmpty
          ? 'No matching recorded items.'
          : '${items.length} matching items (${q == 'what is due' ? 'due or overdue' : 'today through the next 7 days'}):\n${items.take(12).map((e) => '${e.date}: ${e.title}${e.amount > 0 ? ' — ${assistantMoney(e.amount)}' : ''}').join('\n')}${items.length > 12 ? '\nMore items in Organiser.' : ''}';
    }
    if (q == 'budget status' || q == 'budgets') {
      if (currentBudgets.isEmpty) {
        return 'No budgets recorded for $month. Set a monthly limit in Plan.';
      }
      return '$month through $today:\n${currentBudgets.map((b) {
        final left = b.limit - budgetUsed(b);
        return '${b.category}: ${assistantMoney(budgetUsed(b))} of ${assistantMoney(b.limit)}; ${assistantMoney(left.abs())} ${left < 0 ? 'over limit — review upcoming discretionary spending' : 'remaining'}.';
      }).join('\n')}';
    }
    if (q == 'unusual spending') {
      final rows = alerts;
      return rows.isEmpty
          ? 'No expenses met the comparison rule. At least five earlier same-category expenses are needed; this does not establish that spending is normal.'
          : 'Review candidates, not fraud findings:\n${rows.take(10).map((a) => '${a.entry.date}: ${a.entry.title} ${assistantMoney(a.entry.paise)} vs earlier category median ${assistantMoney(a.baseline)}').join('\n')}${rows.length > 10 ? '\nAdditional candidates are omitted from this short response.' : ''}';
    }
    final previous = q.endsWith(' last month');
    final current = q.endsWith(' this month');
    final core = q.replaceFirst(RegExp(r' (?:this|last) month$'), '');
    final rows = previous ? previousRows : monthRows;
    final label = previous
        ? dateKey(DateTime(now.year, now.month - 1)).substring(0, 7)
        : '$month through $today';
    final t = Totals.of(rows);
    if (core == 'income' ||
        core == 'expenses' ||
        core == 'net cash flow' ||
        core == 'how much did i spend' ||
        core == 'how much did i earn') {
      final v = core == 'income' || core == 'how much did i earn'
          ? t.income
          : core == 'net cash flow'
          ? t.net
          : t.expense;
      return '$label: ${assistantMoney(v)} from ${rows.length} recorded ledger entries. Transfers excluded.';
    }
    if (core == 'top categories') {
      final breakdown = categoryTotals(rows);
      return breakdown.isEmpty
          ? 'No recorded expenses for $label.'
          : '$label:\n${breakdown.entries.take(5).map((e) => '${e.key}: ${assistantMoney(e.value)}').join('\n')}';
    }
    final cat = RegExp(r'^(?:spending on|how much did i spend on) (.+)$')
        .firstMatch(core);
    if (cat != null) {
      final name = cat.group(1)!;
      final known = [
        ...categories,
        ...snapshot.custom,
      ].where((c) => c.toLowerCase() == name).toList();
      if (known.isEmpty &&
          !rows.any((e) => !e.income && e.category.toLowerCase() == name)) {
        return 'Unknown category. Choose a category from your ledger.';
      }
      final n = rows
          .where((e) => !e.income && e.category.toLowerCase() == name)
          .fold(0, (sum, e) => sum + e.paise);
      return '$label: ${assistantMoney(n)} recorded for ${known.isEmpty ? name : known.first}.';
    }
    if (q == 'account balances') {
      return 'Recorded balances through $today (not bank-verified):\n${snapshot.accounts.map((a) => '${a.name}: ${assistantMoney(accountBalance(a, snapshot.entries.where((e) => e.date.compareTo(today) <= 0), snapshot.transfers.where((e) => e.date.compareTo(today) <= 0)))}').join('\n')}';
    }
    if (current || previous) {
      return 'Unsupported monthly question. Try Expenses this month or Spending on Food last month.';
    }
    return 'I use a private, limited set of local commands. Try Daily briefing, Expenses this month, Top categories, Account balances, Budget status, Upcoming bills, Upcoming tasks, What is due or Unusual spending. To draft an expense, type Spent 250 on lunch yesterday.';
  }
}
