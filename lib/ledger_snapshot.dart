import 'dart:convert';

import 'finance_models.dart';
import 'ledger_models.dart';
import 'organiser_models.dart';

class LedgerSnapshot {
  final List<Entry> entries;
  final List<MoneyAccount> accounts;
  final List<MoneyTransfer> transfers;
  final List<SpendingBudget> budgets;
  final List<SavingsGoal> goals;
  final List<RecurringRule> rules;
  final List<String> custom;
  final List<OrganiserItem> organiser;
  const LedgerSnapshot({
    required this.entries,
    required this.accounts,
    this.transfers = const [],
    this.budgets = const [],
    this.goals = const [],
    this.rules = const [],
    this.custom = const [],
    this.organiser = const [],
  });
  Map<String, Object?> toMap() => {
    'format': 'LifeLedger',
    'version': 3,
    'createdAt': DateTime.now().toUtc().toIso8601String(),
    'entries': entries.map((e) => e.toMap(includeId: false)).toList(),
    'accounts': accounts.map((e) => e.toMap()).toList(),
    'transfers': transfers.map((e) => e.toMap()).toList(),
    'budgets': budgets.map((e) => e.toMap()).toList(),
    'goals': goals.map((e) => e.toMap()).toList(),
    'rules': rules.map((e) => e.toMap()).toList(),
    'custom': custom,
    'organiser': organiser.map((e) => e.toMap()).toList(),
  };
  static LedgerSnapshot decode(String source) {
    final m = jsonDecode(source);
    if (m is! Map ||
        m['format'] != 'LifeLedger' ||
        ![1, 2, 3].contains(m['version'])) {
      throw const FormatException('Unsupported backup');
    }
    List<T> list<T>(String key, T Function(Map<String, Object?>) parse) {
      final raw = m[key];
      if (raw is! List || raw.length > 100000) {
        throw const FormatException('Invalid backup collection');
      }
      return raw.map((e) {
        if (e is! Map) {
          throw const FormatException('Invalid record');
        }
        return parse(Map<String, Object?>.from(e));
      }).toList();
    }

    final entries = list('entries', (e) => Entry.fromMap(e..remove('id')));
    for (final entry in entries) {
      validateReceiptExpense(entry);
    }
    final receiptRefs = entries
        .map((e) => e.receiptRef)
        .whereType<String>()
        .toList();
    if (receiptRefs.toSet().length != receiptRefs.length) {
      throw const FormatException('Duplicate receipt references');
    }
    if (m['version'] == 1) {
      return LedgerSnapshot(
        entries: entries
            .map(
              (e) =>
                  Entry.fromMap({...e.toMap(), 'account_id': defaultAccount}),
            )
            .toList(),
        accounts: const [legacyAccount],
      );
    }
    final accounts = list('accounts', MoneyAccount.fromMap);
    final transfers = list('transfers', MoneyTransfer.fromMap);
    final budgets = list('budgets', SpendingBudget.fromMap);
    final goals = list('goals', SavingsGoal.fromMap);
    final rules = list('rules', RecurringRule.fromMap);
    final raw = m['custom'];
    if (raw is! List || raw.length > 1000) {
      throw const FormatException('Invalid categories');
    }
    final custom = raw.map((e) => checkedText(e, 40)).toList();
    void unique(Iterable<String> keys) {
      final l = keys.toList();
      if (l.toSet().length != l.length) {
        throw const FormatException('Duplicate record');
      }
    }

    unique(accounts.map((e) => e.id));
    unique(transfers.map((e) => e.id));
    unique(budgets.map((e) => '${e.month}/${e.category}'));
    unique(goals.map((e) => e.id));
    unique(rules.map((e) => e.id));
    unique(custom);
    final organiser = m['version'] == 3
        ? list('organiser', OrganiserItem.fromMap)
        : <OrganiserItem>[];
    unique(organiser.map((e) => e.id));
    final ids = accounts.map((e) => e.id).toSet();
    if (!ids.contains(defaultAccount) ||
        entries.any((e) => !ids.contains(e.accountId)) ||
        transfers.any((e) => !ids.contains(e.from) || !ids.contains(e.to)) ||
        rules.any((e) => !ids.contains(e.account))) {
      throw const FormatException('Missing account reference');
    }
    return LedgerSnapshot(
      entries: entries,
      accounts: accounts,
      transfers: transfers,
      budgets: budgets,
      goals: goals,
      rules: rules,
      custom: custom,
      organiser: organiser,
    );
  }
}

/// Freeze and validate the full payload before any database replacement.
LedgerSnapshot validatedLedgerRestore(LedgerSnapshot snapshot) =>
    LedgerSnapshot.decode(jsonEncode(snapshot.toMap()));
