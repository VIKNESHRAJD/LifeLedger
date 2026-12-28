import 'dart:math';

import 'package:flutter/foundation.dart' show mapEquals;

import 'finance_models.dart';

const categories = [
  'Food',
  'Transport',
  'Shopping',
  'Bills',
  'Health',
  'Education',
  'Leisure',
  'Other',
];
const incomeCategories = ['Salary', 'Freelance', 'Gift', 'Other'];

class Entry {
  final int? id;
  final String title, category, date, accountId;
  final String? receiptRef;
  final int paise;
  final bool income;
  const Entry({
    this.id,
    required this.title,
    required this.category,
    required this.date,
    required this.paise,
    required this.income,
    this.accountId = defaultAccount,
    this.receiptRef,
  });
  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId && id != null) 'id': id,
    'title': title,
    'category': category,
    'date': date,
    'paise': paise,
    'income': income ? 1 : 0,
    'account_id': accountId,
    if (receiptRef != null) 'receipt_ref': receiptRef,
  };
  factory Entry.fromMap(Map<String, Object?> m) => Entry(
    id: m['id'] as int?,
    title: checkedText(m['title'], 120),
    category: checkedText(m['category'], 40),
    date: checkedDate(m['date']),
    paise: checkedInt(m['paise'], min: 1),
    income: checkedInt(m['income'], max: 1) == 1,
    accountId: checkedText(m['account_id'] ?? defaultAccount, 80),
    receiptRef: checkedReceiptRef(m['receipt_ref']),
  );
}

String? checkedReceiptRef(Object? raw) {
  if (raw == null) {
    return null;
  }
  if (raw is! String || !RegExp(r'^[a-f0-9]{32}$').hasMatch(raw)) {
    throw const FormatException('Invalid receipt reference');
  }
  return raw;
}

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
int? parsePaise(String s) {
  final value = s.trim();
  if (!RegExp(r'^\d{1,9}(\.\d{1,2})?$').hasMatch(value)) {
    return null;
  }
  final parts = value.split('.');
  final amount =
      int.parse(parts[0]) * 100 +
      (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
  return amount > 0 ? amount : null;
}

int? parseNonnegative(String s) {
  if (RegExp(r'^0+(\.0{1,2})?$').hasMatch(s.trim())) {
    return 0;
  }
  return parsePaise(s);
}

String newId() => List.generate(
  16,
  (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();

class Totals {
  final int income, expense;
  const Totals(this.income, this.expense);
  int get net => income - expense;
  factory Totals.of(Iterable<Entry> rows) => Totals(
    rows.where((e) => e.income).fold(0, (a, e) => a + e.paise),
    rows.where((e) => !e.income).fold(0, (a, e) => a + e.paise),
  );
}

Map<String, int> categoryTotals(Iterable<Entry> rows) {
  final result = <String, int>{};
  for (final e in rows.where((e) => !e.income)) {
    result.update(e.category, (v) => v + e.paise, ifAbsent: () => e.paise);
  }
  return Map.fromEntries(
    result.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
  );
}

List<Entry> forMonth(Iterable<Entry> rows, DateTime month) => rows
    .where((e) => e.date.startsWith(dateKey(month).substring(0, 7)))
    .toList();
int accountBalance(
  MoneyAccount account,
  Iterable<Entry> entries,
  Iterable<MoneyTransfer> transfers,
) {
  var n = account.opening;
  for (final e in entries.where((e) => e.accountId == account.id)) {
    n += e.income ? e.paise : -e.paise;
  }
  for (final t in transfers) {
    if (t.from == account.id) {
      n -= t.paise;
    }
    if (t.to == account.id) {
      n += t.paise;
    }
  }
  return n;
}

const legacyAccount = MoneyAccount(
  defaultAccount,
  'Unassigned / legacy',
  'Other',
  0,
);

/// A receipt may only represent an expense.
void validateReceiptExpense(Entry entry) {
  if (entry.income && entry.receiptRef != null) {
    throw const FormatException('A linked receipt must remain an expense');
  }
}

/// Return validated edit values without changing the stored receipt identity.
Map<String, Object?> ledgerEntryUpdate(Entry proposed, Entry stored) {
  Entry.fromMap(proposed.toMap());
  if (proposed.id == null || proposed.id != stored.id) {
    throw const FormatException('Expense or income record no longer exists');
  }
  if (proposed.receiptRef != null && proposed.receiptRef != stored.receiptRef) {
    throw const FormatException('Use receipt linking to change receipt links');
  }
  if (stored.receiptRef != null && proposed.income) {
    throw const FormatException('A linked receipt must remain an expense');
  }
  return proposed.toMap(includeId: false)..remove('receipt_ref');
}

/// Reject a stale confirmation even when the recurrence date did not change.
RecurringRule confirmedDueRule(
  RecurringRule proposed,
  RecurringRule stored,
  DateTime now,
) {
  RecurringRule.fromMap(proposed.toMap());
  if (!mapEquals(proposed.toMap(), stored.toMap()) ||
      stored.nextDate.compareTo(dateKey(now)) > 0) {
    throw const FormatException('Occurrence changed, is not due or was posted');
  }
  return stored;
}


/// Filter a supplied monthly ledger without changing its order or contents.
List<Entry> filterLedgerEntries(
  Iterable<Entry> rows, {
  required String filter,
  required String query,
}) {
  final term = query.toLowerCase();
  return rows
      .where(
        (e) =>
            (filter == 'All' || (filter == 'Income') == e.income) &&
            '${e.title} ${e.category}'.toLowerCase().contains(term),
      )
      .toList();
}
