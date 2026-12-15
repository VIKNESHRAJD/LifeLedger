import 'package:flutter/foundation.dart';

const accountKinds = ['Cash', 'Bank', 'UPI wallet', 'Credit card', 'Other'];
const defaultAccount = 'legacy';

// Money is always integer paise. UPI linked to a bank should use that bank account.
@immutable
class MoneyAccount {
  final String id, name, kind;
  final int opening;
  const MoneyAccount(this.id, this.name, this.kind, this.opening);
  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'kind': kind,
    'opening': opening,
  };
  factory MoneyAccount.fromMap(Map<String, Object?> m) => MoneyAccount(
    checkedText(m['id'], 80),
    checkedText(m['name'], 60),
    checkedChoice(m['kind'], accountKinds),
    checkedInt(m['opening'], min: -99999999999),
  );
}

@immutable
class MoneyTransfer {
  final String id, from, to, date;
  final int paise;
  const MoneyTransfer(this.id, this.from, this.to, this.date, this.paise);
  Map<String, Object?> toMap() => {
    'id': id,
    'source': from,
    'destination': to,
    'date': date,
    'paise': paise,
  };
  factory MoneyTransfer.fromMap(Map<String, Object?> m) {
    final result = MoneyTransfer(
      checkedText(m['id'], 80),
      checkedText(m['source'], 80),
      checkedText(m['destination'], 80),
      checkedDate(m['date']),
      checkedInt(m['paise'], min: 1),
    );
    if (result.from == result.to) {
      throw const FormatException('Transfer accounts must differ');
    }
    return result;
  }
}

@immutable
class SpendingBudget {
  final String month, category;
  final int limit;
  const SpendingBudget(this.month, this.category, this.limit);
  Map<String, Object?> toMap() => {
    'month': month,
    'category': category,
    'amount': limit,
  };
  factory SpendingBudget.fromMap(Map<String, Object?> m) {
    final month = checkedText(m['month'], 7);
    checkedDate('$month-01');
    return SpendingBudget(
      month,
      checkedText(m['category'], 40),
      checkedInt(m['amount'], min: 1),
    );
  }
}

@immutable
class SavingsGoal {
  final String id, name;
  final int target, saved;
  const SavingsGoal(this.id, this.name, this.target, this.saved);
  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'target': target,
    'saved': saved,
  };
  factory SavingsGoal.fromMap(Map<String, Object?> m) => SavingsGoal(
    checkedText(m['id'], 80),
    checkedText(m['name'], 60),
    checkedInt(m['target'], min: 1),
    checkedInt(m['saved']),
  );
}

@immutable
class RecurringRule {
  final String id, title, category, account, nextDate;
  final int paise;
  final bool income;
  const RecurringRule(
    this.id,
    this.title,
    this.category,
    this.account,
    this.nextDate,
    this.paise,
    this.income,
  );
  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'category': category,
    'account_id': account,
    'next_date': nextDate,
    'paise': paise,
    'income': income ? 1 : 0,
  };
  factory RecurringRule.fromMap(Map<String, Object?> m) => RecurringRule(
    checkedText(m['id'], 80),
    checkedText(m['title'], 120),
    checkedText(m['category'], 40),
    checkedText(m['account_id'], 80),
    checkedDate(m['next_date']),
    checkedInt(m['paise'], min: 1),
    checkedInt(m['income'], max: 1) == 1,
  );
}

String checkedText(Object? v, int max) {
  if (v is! String || v.trim().isEmpty || v.length > max) {
    throw const FormatException('Invalid text');
  }
  return v;
}

String checkedChoice(Object? v, List<String> choices) {
  final s = checkedText(v, 60);
  if (!choices.contains(s)) {
    throw const FormatException('Invalid choice');
  }
  return s;
}

int checkedInt(Object? v, {int min = 0, int max = 99999999999}) {
  if (v is! int || v < min || v > max) {
    throw const FormatException('Invalid amount');
  }
  return v;
}

String checkedDate(Object? v) {
  final s = checkedText(v, 10);
  final d = DateTime.tryParse(s);
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s) ||
      d == null ||
      d.toIso8601String().substring(0, 10) != s) {
    throw const FormatException('Invalid date');
  }
  return s;
}

String nextMonthlyDate(String date) {
  final d = DateTime.parse(date);
  final maxDay = DateTime(d.year, d.month + 2, 0).day;
  final next = DateTime(d.year, d.month + 1, d.day > maxDay ? maxDay : d.day);
  return next.toIso8601String().substring(0, 10);
}
