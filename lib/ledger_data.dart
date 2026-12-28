import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'finance_models.dart';
import 'ledger_models.dart';
import 'ledger_snapshot.dart';
import 'organiser_models.dart';
import 'personalisation.dart';

export 'finance_models.dart';
export 'ledger_models.dart';
export 'ledger_snapshot.dart';
export 'organiser_models.dart';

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
