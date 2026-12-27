import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'finance_models.dart';
import 'personalisation.dart';
export 'finance_models.dart';
import 'organiser_models.dart';
export 'organiser_models.dart';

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

/// Freeze and validate the full payload before any database replacement.
LedgerSnapshot validatedLedgerRestore(LedgerSnapshot snapshot) =>
    LedgerSnapshot.decode(jsonEncode(snapshot.toMap()));

class LedgerStore extends ChangeNotifier {
  LedgerStore({this.databasePath});

  // A separate path allows regression tests to use disposable databases.
  final String? databasePath;
  Database? _db;
  List<Entry> entries = [];
  List<MoneyAccount> accounts = [legacyAccount];
  List<MoneyTransfer> transfers = [];
  List<SpendingBudget> budgets = [];
  List<SavingsGoal> goals = [];
  List<RecurringRule> rules = [];
  List<String> custom = [];
  List<OrganiserItem> organiser = [];
  bool dark = false;
  bool appLock = false;
  Personalisation personalisation = const Personalisation();
  LedgerSnapshot get snapshot => LedgerSnapshot(
    entries: entries,
    accounts: accounts,
    transfers: transfers,
    budgets: budgets,
    goals: goals,
    rules: rules,
    custom: custom,
    organiser: organiser,
  );
  static Future<void> createV2(Database db) async {
    await db.execute(
      'CREATE TABLE accounts(id TEXT PRIMARY KEY, name TEXT NOT NULL, kind TEXT NOT NULL, opening INTEGER NOT NULL)',
    );
    await db.insert('accounts', legacyAccount.toMap());
    await db.execute(
      'CREATE TABLE transfers(id TEXT PRIMARY KEY, source TEXT NOT NULL REFERENCES accounts(id), destination TEXT NOT NULL REFERENCES accounts(id), date TEXT NOT NULL, paise INTEGER NOT NULL CHECK(paise>0), CHECK(source<>destination))',
    );
    await db.execute(
      'CREATE TABLE budgets(month TEXT NOT NULL, category TEXT NOT NULL, amount INTEGER NOT NULL CHECK(amount>0), PRIMARY KEY(month,category))',
    );
    await db.execute(
      'CREATE TABLE goals(id TEXT PRIMARY KEY,name TEXT NOT NULL,target INTEGER NOT NULL CHECK(target>0),saved INTEGER NOT NULL CHECK(saved>=0))',
    );
    await db.execute(
      'CREATE TABLE rules(id TEXT PRIMARY KEY,title TEXT NOT NULL,category TEXT NOT NULL,account_id TEXT NOT NULL REFERENCES accounts(id),next_date TEXT NOT NULL,paise INTEGER NOT NULL CHECK(paise>0),income INTEGER NOT NULL CHECK(income IN(0,1)))',
    );
    await db.execute('CREATE TABLE custom_categories(name TEXT PRIMARY KEY)');
  }

  static Future<void> createV3(Database db) async {
    await db.execute(
      'CREATE TABLE organiser(id TEXT PRIMARY KEY, payload TEXT NOT NULL)',
    );
  }

  static Future<void> createV4(Database db) async {
    await db.execute('ALTER TABLE entries ADD COLUMN receipt_ref TEXT');
    await db.execute(
      'CREATE UNIQUE INDEX entry_receipt_ref ON entries(receipt_ref) WHERE receipt_ref IS NOT NULL',
    );
  }

  Future<void> open() async {
    _db ??= await openDatabase(
      databasePath ?? p.join(await getDatabasesPath(), 'lifeledger_v1.db'),
      version: 4,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys=ON'),
      onCreate: (db, v) async {
        await createV2(db);
        await createV3(db);
        await db.execute(
          "CREATE TABLE entries(id INTEGER PRIMARY KEY AUTOINCREMENT,title TEXT NOT NULL,category TEXT NOT NULL,date TEXT NOT NULL,paise INTEGER NOT NULL CHECK(paise>0),income INTEGER NOT NULL CHECK(income IN(0,1)),account_id TEXT NOT NULL DEFAULT 'legacy' REFERENCES accounts(id))",
        );
        await db.execute('CREATE INDEX entry_date ON entries(date)');
        await createV4(db);
        await db.execute(
          'CREATE TABLE preferences(key TEXT PRIMARY KEY,value TEXT NOT NULL)',
        );
      },
      onUpgrade: (db, old, v) async {
        if (old < 2) {
          await createV2(db);
          await db.execute(
            "ALTER TABLE entries ADD COLUMN account_id TEXT NOT NULL DEFAULT 'legacy'",
          );
        }
        if (old < 3) {
          await createV3(db);
        }
        if (old < 4) {
          await createV4(db);
        }
      },
    );
    final settings = await _db!.query(
      'preferences',
      where: 'key = ?',
      whereArgs: ['dark'],
    );
    dark = settings.isNotEmpty && settings.first['value'] == '1';
    final lock = await _db!.query(
      'preferences',
      where: 'key = ?',
      whereArgs: ['appLock'],
    );
    appLock = lock.isNotEmpty && lock.first['value'] == '1';
    final personalRows = await _db!.query(
      'preferences',
      where: 'key = ?',
      whereArgs: ['personalisation'],
    );
    personalisation = Personalisation.decode(
      personalRows.isEmpty ? null : personalRows.first['value'] as String?,
    );
    await reload();
  }

  Future<void> reload() async {
    final db = _db!;
    // Read a single database snapshot. Do not publish partially loaded lists
    // if any query or decoder fails.
    final loaded = await db.transaction((t) async {
      final entries = (await t.query(
        'entries',
        orderBy: 'date DESC,id DESC',
      )).map(Entry.fromMap).toList();
      final accounts = (await t.query(
        'accounts',
        orderBy: 'name',
      )).map(MoneyAccount.fromMap).toList();
      final transfers = (await t.query(
        'transfers',
        orderBy: 'date DESC',
      )).map(MoneyTransfer.fromMap).toList();
      final budgets = (await t.query(
        'budgets',
        orderBy: 'month DESC,category',
      )).map(SpendingBudget.fromMap).toList();
      final goals = (await t.query(
        'goals',
        orderBy: 'name',
      )).map(SavingsGoal.fromMap).toList();
      final rules = (await t.query(
        'rules',
        orderBy: 'next_date',
      )).map(RecurringRule.fromMap).toList();
      final custom = (await t.query(
        'custom_categories',
        orderBy: 'name',
      )).map((e) => e['name'] as String).toList();
      final organiser = (await t.query('organiser'))
          .map(
            (row) => OrganiserItem.fromMap(
              Map<String, Object?>.from(
                jsonDecode(row['payload'] as String) as Map,
              ),
            ),
          )
          .toList();
      organiser.sort((a, b) => a.date.compareTo(b.date));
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
    });
    entries = loaded.entries;
    accounts = loaded.accounts;
    transfers = loaded.transfers;
    budgets = loaded.budgets;
    goals = loaded.goals;
    rules = loaded.rules;
    custom = loaded.custom;
    organiser = loaded.organiser;
    notifyListeners();
  }

  /// Close a disposable store after outstanding operations have finished.
  Future<void> close() async {
    final db = _db;
    _db = null;
    if (db != null) {
      await db.close();
    }
  }

  void requireAccount(String id) {
    if (!accounts.any((e) => e.id == id)) {
      throw const FormatException('Account not found');
    }
  }

  Future<void> _requireStoredAccount(DatabaseExecutor db, String id) async {
    final rows = await db.query('accounts', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) {
      throw const FormatException('Account not found');
    }
  }

  Future<void> save(Entry e) async {
    Entry.fromMap(e.toMap());
    validateReceiptExpense(e);
    await _db!.transaction((t) async {
      await _requireStoredAccount(t, e.accountId);
      if (e.id == null) {
        if (e.receiptRef != null) {
          throw const FormatException('Use receipt linking to add a receipt');
        }
        await t.insert('entries', e.toMap(includeId: false));
      } else {
        final rows = await t.query(
          'entries',
          where: 'id = ?',
          whereArgs: [e.id],
        );
        if (rows.length != 1) {
          throw const FormatException(
            'Expense or income record no longer exists',
          );
        }
        final values = ledgerEntryUpdate(e, Entry.fromMap(rows.single));
        final changed = await t.update(
          'entries',
          values,
          where: 'id = ?',
          whereArgs: [e.id],
        );
        if (changed != 1) {
          throw const FormatException('Entry changed before it could be saved');
        }
      }
    });
    await reload();
  }

  Future<void> linkReceipt(Entry entry) async {
    final ref = checkedReceiptRef(entry.receiptRef);
    if (ref == null || entry.income) {
      throw const FormatException('Invalid receipt expense');
    }
    Entry.fromMap(entry.toMap());
    await _db!.transaction((t) async {
      await _requireStoredAccount(t, entry.accountId);
      if ((await t.query(
        'entries',
        where: 'receipt_ref = ?',
        whereArgs: [ref],
      )).isNotEmpty) {
        throw const FormatException('Receipt already linked');
      }
      if (entry.id == null) {
        await t.insert('entries', entry.toMap(includeId: false));
      } else {
        final changed = await t.update(
          'entries',
          {'receipt_ref': ref},
          where: 'id = ? AND receipt_ref IS NULL AND income = 0 AND date = ? AND paise = ? AND account_id = ? AND title = ? AND category = ?',
          whereArgs: [
            entry.id,
            entry.date,
            entry.paise,
            entry.accountId,
            entry.title,
            entry.category,
          ],
        );
        if (changed != 1) {
          throw const FormatException('Expense changed or already linked');
        }
      }
    });
    await reload();
  }

  Future<void> remove(int id) async {
    await _db!.delete('entries', where: 'id = ?', whereArgs: [id]);
    await reload();
  }

  Future<void> savePersonalisation(Personalisation value) async {
    final clean = Personalisation.decode(value.encode());
    await _db!.insert('preferences', {
      'key': 'personalisation',
      'value': clean.encode(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    personalisation = clean;
    notifyListeners();
  }

  Future<void> setDark(bool v) async {
    await _db!.insert('preferences', {
      'key': 'dark',
      'value': v ? '1' : '0',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    dark = v;
    notifyListeners();
  }

  Future<int> readDriveInterval() async {
    final rows = await _db!.query(
      'preferences',
      where: 'key = ?',
      whereArgs: ['driveInterval'],
    );
    final days = rows.isEmpty
        ? 0
        : int.tryParse(rows.first['value'] as String) ?? 0;
    return [0, 1, 7].contains(days) ? days : 0;
  }

  Future<void> setDriveInterval(int days) async {
    if (![0, 1, 7].contains(days)) {
      throw const FormatException('Invalid backup interval');
    }
    await _db!.insert('preferences', {
      'key': 'driveInterval',
      'value': '$days',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> setAppLock(bool value) async {
    await _db!.insert('preferences', {
      'key': 'appLock',
      'value': value ? '1' : '0',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    appLock = value;
    notifyListeners();
  }

  Future<void> saveAccount(MoneyAccount a) async {
    MoneyAccount.fromMap(a.toMap());
    await _db!.transaction((t) async {
      if (await t.update(
            'accounts',
            a.toMap(),
            where: 'id = ?',
            whereArgs: [a.id],
          ) ==
          0) {
        await t.insert('accounts', a.toMap());
      }
    });
    await reload();
  }

  Future<void> saveTransfer(MoneyTransfer t) async {
    MoneyTransfer.fromMap(t.toMap());
    await _db!.transaction((db) async {
      await _requireStoredAccount(db, t.from);
      await _requireStoredAccount(db, t.to);
      await db.insert(
        'transfers',
        t.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    await reload();
  }

  Future<void> removeTransfer(String id) async {
    await _db!.delete('transfers', where: 'id = ?', whereArgs: [id]);
    await reload();
  }

  Future<void> saveBudget(SpendingBudget b) async {
    SpendingBudget.fromMap(b.toMap());
    await _db!.insert(
      'budgets',
      b.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await reload();
  }

  /// Unlike editing a budget, rollover must not replace an existing limit.
  Future<void> createBudget(
    SpendingBudget b, {
    Future<void> Function(Transaction)? verify,
  }) async {
    SpendingBudget.fromMap(b.toMap());
    await _db!.transaction((t) async {
      final rows = await t.query(
        'budgets',
        where: 'month = ? AND category = ?',
        whereArgs: [b.month, b.category],
      );
      if (rows.isNotEmpty) {
        throw const FormatException('Budget already exists');
      }
      if (verify != null) {
        await verify(t);
      }
      await t.insert('budgets', b.toMap());
    });
    await reload();
  }

  Future<void> removeBudget(SpendingBudget b) async {
    await _db!.delete(
      'budgets',
      where: 'month = ? AND category = ?',
      whereArgs: [b.month, b.category],
    );
    await reload();
  }

  Future<void> saveGoal(SavingsGoal g) async {
    SavingsGoal.fromMap(g.toMap());
    await _db!.insert(
      'goals',
      g.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await reload();
  }

  Future<void> removeGoal(String id) async {
    await _db!.delete('goals', where: 'id = ?', whereArgs: [id]);
    await reload();
  }

  Future<void> addCategory(String name) async {
    checkedText(name, 40);
    if ([
      'All expenses',
      ...categories,
      ...incomeCategories,
      ...custom,
    ].any((e) => e.toLowerCase() == name.toLowerCase())) {
      throw const FormatException('Category already exists');
    }
    await _db!.insert('custom_categories', {'name': name});
    await reload();
  }

  Future<void> saveRule(RecurringRule r) async {
    RecurringRule.fromMap(r.toMap());
    await _db!.transaction((t) async {
      await _requireStoredAccount(t, r.account);
      await t.insert(
        'rules',
        r.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    await reload();
  }

  Future<void> removeRule(String id) async {
    await _db!.delete('rules', where: 'id = ?', whereArgs: [id]);
    await reload();
  }

  Future<void> postRule(RecurringRule r) async {
    await _db!.transaction((t) async {
      final current = await t.query(
        'rules',
        where: 'id = ?',
        whereArgs: [r.id],
      );
      if (current.length != 1) {
        throw const FormatException('Occurrence is not due or already posted');
      }
      final stored = confirmedDueRule(
        r,
        RecurringRule.fromMap(current.single),
        DateTime.now(),
      );
      await _requireStoredAccount(t, stored.account);
      final next = checkedDate(nextMonthlyDate(stored.nextDate));
      await t.insert(
        'entries',
        Entry(
          title: stored.title,
          category: stored.category,
          date: stored.nextDate,
          paise: stored.paise,
          income: stored.income,
          accountId: stored.account,
        ).toMap(includeId: false),
      );
      final updated = await t.update(
        'rules',
        {'next_date': next},
        where: 'id = ? AND next_date = ?',
        whereArgs: [stored.id, stored.nextDate],
      );
      if (updated != 1) {
        throw const FormatException('Occurrence changed before posting');
      }
    });
    await reload();
  }

  Future<void> saveOrganiser(OrganiserItem item) async {
    final clean = OrganiserItem.fromMap(item.toMap());
    await _db!.insert('organiser', {
      'id': clean.id,
      'payload': jsonEncode(clean.toMap()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await reload();
  }

  Future<void> removeOrganiser(String id) async {
    await _db!.delete('organiser', where: 'id = ?', whereArgs: [id]);
    await reload();
  }

  String backup() => jsonEncode(snapshot.toMap());
  static List<Entry> decodeBackup(String s) => LedgerSnapshot.decode(s).entries;
  Future<T> syncRead<T>(Future<T> Function(Transaction) reader) =>
      _db!.transaction(reader);
  Future<String?> syncMarker() async {
    final rows = await _db!.query(
      'preferences',
      where: 'key = ?',
      whereArgs: ['relay_revision_v1'],
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> syncSetMarker(
    String revision, {
    Future<void> Function(Transaction)? verify,
  }) async {
    await _db!.transaction((t) async {
      if (verify != null) {
        await verify(t);
      }
      await t.insert('preferences', {
        'key': 'relay_revision_v1',
        'value': revision,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> restoreSnapshot(
    LedgerSnapshot s, {
    Future<void> Function(Transaction)? beforeReplace,
    String? syncRevision,
    Personalisation? restorePreferences,
    bool? restoreDark,
  }) async {
    final validated = validatedLedgerRestore(s);
    final cleanPreferences = restorePreferences == null
        ? null
        : Personalisation.decode(restorePreferences.encode());
    await _db!.transaction((t) async {
      if (beforeReplace != null) {
        await beforeReplace(t);
      }
      for (final table in [
        'entries',
        'transfers',
        'rules',
        'budgets',
        'goals',
        'custom_categories',
        'accounts',
        'organiser',
      ]) {
        await t.delete(table);
      }
      final batch = t.batch();
      for (final a in validated.accounts) {
        batch.insert('accounts', a.toMap());
      }
      for (final e in validated.entries) {
        batch.insert('entries', e.toMap(includeId: false));
      }
      for (final e in validated.transfers) {
        batch.insert('transfers', e.toMap());
      }
      for (final e in validated.budgets) {
        batch.insert('budgets', e.toMap());
      }
      for (final e in validated.goals) {
        batch.insert('goals', e.toMap());
      }
      for (final e in validated.rules) {
        batch.insert('rules', e.toMap());
      }
      for (final e in validated.custom) {
        batch.insert('custom_categories', {'name': e});
      }
      for (final e in validated.organiser) {
        batch.insert('organiser', {
          'id': e.id,
          'payload': jsonEncode(e.toMap()),
        });
      }
      await batch.commit(noResult: true);
      if (cleanPreferences != null) {
        await t.insert('preferences', {
          'key': 'personalisation',
          'value': cleanPreferences.encode(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (restoreDark != null) {
        await t.insert('preferences', {
          'key': 'dark',
          'value': restoreDark ? '1' : '0',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (syncRevision != null) {
        await t.insert('preferences', {
          'key': 'relay_revision_v1',
          'value': syncRevision,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    if (cleanPreferences != null) personalisation = cleanPreferences;
    if (restoreDark != null) dark = restoreDark;
    await reload();
  }
}
