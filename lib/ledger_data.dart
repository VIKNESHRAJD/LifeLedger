import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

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
  final String title, category, date;
  final int paise;
  final bool income;
  const Entry({
    this.id,
    required this.title,
    required this.category,
    required this.date,
    required this.paise,
    required this.income,
  });
  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId && id != null) 'id': id,
    'title': title,
    'category': category,
    'date': date,
    'paise': paise,
    'income': income ? 1 : 0,
  };
  factory Entry.fromMap(Map<String, Object?> m) {
    final title = m['title'],
        cat = m['category'],
        date = m['date'],
        amount = m['paise'],
        kind = m['income'];
    if (title is! String ||
        title.trim().isEmpty ||
        title.length > 120 ||
        cat is! String ||
        cat.isEmpty ||
        cat.length > 40 ||
        date is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
        DateTime.tryParse(date) == null ||
        dateKey(DateTime.parse(date)) != date ||
        amount is! int ||
        amount <= 0 ||
        amount > 99999999999 ||
        (kind != 0 && kind != 1)) {
      throw const FormatException('Invalid transaction record');
    }
    return Entry(
      id: m['id'] as int?,
      title: title,
      category: cat,
      date: date,
      paise: amount,
      income: kind == 1,
    );
  }
}

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
int? parsePaise(String s) {
  final value = s.trim();
  if (!RegExp(r'^\d{1,9}(\.\d{1,2})?$').hasMatch(value)) return null;
  final parts = value.split('.');
  final amount =
      int.parse(parts[0]) * 100 +
      (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
  return amount > 0 ? amount : null;
}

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

class LedgerStore extends ChangeNotifier {
  Database? _db;
  List<Entry> entries = [];
  bool dark = false;
  Future<void> open() async {
    _db ??= await openDatabase(
      p.join(await getDatabasesPath(), 'lifeledger_v1.db'),
      version: 1,
      onCreate: (db, v) async {
        await db.execute(
          'CREATE TABLE entries(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, category TEXT NOT NULL, date TEXT NOT NULL, paise INTEGER NOT NULL CHECK(paise > 0), income INTEGER NOT NULL CHECK(income IN (0,1)))',
        );
        await db.execute('CREATE INDEX entry_date ON entries(date)');
        await db.execute(
          'CREATE TABLE preferences(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
        );
      },
    );
    final settings = await _db!.query(
      'preferences',
      where: 'key = ?',
      whereArgs: ['dark'],
    );
    dark = settings.isNotEmpty && settings.first['value'] == '1';
    await reload();
  }

  Future<void> reload() async {
    entries = (await _db!.query(
      'entries',
      orderBy: 'date DESC, id DESC',
    )).map(Entry.fromMap).toList();
    notifyListeners();
  }

  Future<void> save(Entry e) async {
    if (e.id == null) {
      await _db!.insert('entries', e.toMap(includeId: false));
    } else {
      await _db!.update(
        'entries',
        e.toMap(includeId: false),
        where: 'id = ?',
        whereArgs: [e.id],
      );
    }
    await reload();
  }

  Future<void> remove(int id) async {
    await _db!.delete('entries', where: 'id = ?', whereArgs: [id]);
    await reload();
  }

  Future<void> setDark(bool value) async {
    await _db!.insert('preferences', {
      'key': 'dark',
      'value': value ? '1' : '0',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    dark = value;
    notifyListeners();
  }

  String backup() => jsonEncode({
    'format': 'LifeLedger',
    'version': 1,
    'createdAt': DateTime.now().toUtc().toIso8601String(),
    'entries': entries.map((e) => e.toMap(includeId: false)).toList(),
  });
  static List<Entry> decodeBackup(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map ||
        decoded['format'] != 'LifeLedger' ||
        decoded['version'] != 1 ||
        decoded['entries'] is! List) {
      throw const FormatException('Not a supported LifeLedger backup');
    }
    final raw = decoded['entries'] as List;
    if (raw.length > 100000) throw const FormatException('Backup is too large');
    return raw.map((e) {
      if (e is! Map) throw const FormatException('Invalid record');
      return Entry.fromMap(Map<String, Object?>.from(e)..remove('id'));
    }).toList();
  }

  Future<void> replaceAll(List<Entry> records) async {
    await _db!.transaction((txn) async {
      await txn.delete('entries');
      final batch = txn.batch();
      for (final e in records) {
        batch.insert('entries', e.toMap(includeId: false));
      }
      await batch.commit(noResult: true);
    });
    await reload();
  }
}
