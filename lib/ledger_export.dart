import 'dart:convert';

import 'package:excel/excel.dart';
import 'package:flutter/services.dart';

import 'ledger_data.dart';

const _documents = MethodChannel('lifeledger/documents');
Future<bool> saveDocument(String name, String mime, Uint8List data) async =>
    await _documents.invokeMethod<bool>('save', {
      'name': name,
      'mime': mime,
      'bytes': data,
    }) ??
    false;
Future<String?> readBackup() async {
  final bytes = await _documents.invokeMethod<Uint8List>('open');
  return bytes == null ? null : utf8.decode(bytes);
}

Uint8List buildWorkbook(
  List<Entry> entries, {
  LedgerSnapshot? snapshot,
  String period = 'All records',
  String? start,
  String? end,
}) {
  final book = Excel.createExcel();
  final summary = book['Dashboard'];
  final tx = book['Transactions'];
  final months = book['Monthly totals'];
  final cats = book['Categories'];
  book.delete('Sheet1');
  book.setDefaultSheet('Dashboard');
  final navy = ExcelColor.fromHexString('#10274A'),
      cream = ExcelColor.fromHexString('#F0F5FC'),
      teal = ExcelColor.fromHexString('#B9F3E7'),
      coral = ExcelColor.fromHexString('#FFD6BF'),
      purple = ExcelColor.fromHexString('#DCD6F6');
  void put(
    Sheet s,
    int r,
    int c,
    CellValue v, {
    ExcelColor? fill,
    bool bold = false,
    bool white = false,
  }) {
    final cell = s.cell(
      CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r),
    );
    cell.value = v;
    cell.cellStyle = CellStyle(
      bold: bold,
      backgroundColorHex: fill ?? cream,
      fontColorHex: white ? ExcelColor.white : navy,
    );
  }

  void header(Sheet s, int r, List<String> labels) {
    for (var i = 0; i < labels.length; i++) {
      put(
        s,
        r,
        i,
        TextCellValue(labels[i]),
        fill: navy,
        bold: true,
        white: true,
      );
      s.setColumnWidth(i, i == 0 ? 24 : 20);
    }
  }

  void row(Sheet s, int r, List<CellValue> cells, {ExcelColor? fill}) {
    for (var i = 0; i < cells.length; i++) {
      put(s, r, i, cells[i], fill: fill);
    }
  }

  final t = Totals.of(entries);
  final peak = t.income > t.expense ? t.income : t.expense;
  TextCellValue comparison(int amount) => TextCellValue(
    List.filled(peak == 0 ? 0 : (amount / peak * 20).round(), '■').join(),
  );
  header(summary, 0, [
    'LIFELEDGER / REPORT',
    'INR',
    'Period',
    'Comparison (20 blocks)',
  ]);
  row(summary, 1, [
    TextCellValue('Income'),
    DoubleCellValue(t.income / 100),
    TextCellValue(period),
    comparison(t.income),
  ], fill: teal);
  row(summary, 2, [
    TextCellValue('Expenses'),
    DoubleCellValue(t.expense / 100),
    TextCellValue(period),
    comparison(t.expense),
  ], fill: coral);
  row(summary, 3, [
    TextCellValue('Net cash flow'),
    DoubleCellValue(t.net / 100),
    TextCellValue(period),
  ], fill: purple);
  row(summary, 4, [
    TextCellValue('Transactions'),
    IntCellValue(entries.length),
    TextCellValue('Snapshot'),
  ]);
  header(summary, 6, [
    'Spending category',
    'INR',
    'Share',
    'Visual share (20 blocks)',
  ]);
  summary.setColumnWidth(3, 36);
  var ri = 7;
  final byCat = categoryTotals(entries);
  for (final e in byCat.entries) {
    final share = t.expense == 0 ? 0.0 : e.value / t.expense;
    final blocks = (share * 20).round();
    row(summary, ri++, [
      TextCellValue(e.key),
      DoubleCellValue(e.value / 100),
      TextCellValue('${(share * 100).toStringAsFixed(1)}%'),
      TextCellValue(List.filled(blocks, '■').join()),
    ], fill: ri.isEven ? purple : cream);
  }
  if (byCat.isEmpty) row(summary, ri, [TextCellValue('No expenses recorded')]);
  header(tx, 0, [
    'Date',
    'Description',
    'Category',
    'Type',
    'Amount (INR)',
    'Account',
    'Receipt reference',
    'Debit (INR)',
    'Credit (INR)',
  ]);
  tx.setColumnWidth(1, 38);
  for (var i = 0; i < entries.length; i++) {
    final e = entries[i];
    row(tx, i + 1, [
      TextCellValue(e.date),
      TextCellValue(e.title),
      TextCellValue(e.category),
      TextCellValue(e.income ? 'Income' : 'Expense'),
      DoubleCellValue(e.paise / 100),
      TextCellValue(
        snapshot == null
            ? e.accountId
            : snapshot.accounts.firstWhere((a) => a.id == e.accountId).name,
      ),
      TextCellValue(e.receiptRef ?? ''),
      if (e.income) TextCellValue('') else DoubleCellValue(e.paise / 100),
      if (e.income) DoubleCellValue(e.paise / 100) else TextCellValue(''),
    ], fill: e.income ? teal : coral);
  }
  header(months, 0, ['Month', 'Income (INR)', 'Expense (INR)', 'Net (INR)']);
  final keys = entries.map((e) => e.date.substring(0, 7)).toSet().toList()
    ..sort();
  for (var i = 0; i < keys.length; i++) {
    final m = Totals.of(entries.where((e) => e.date.startsWith(keys[i])));
    row(months, i + 1, [
      TextCellValue(keys[i]),
      DoubleCellValue(m.income / 100),
      DoubleCellValue(m.expense / 100),
      DoubleCellValue(m.net / 100),
    ]);
  }
  header(cats, 0, ['Category', 'Expense (INR)', 'Share']);
  ri = 1;
  for (final e in byCat.entries) {
    row(cats, ri++, [
      TextCellValue(e.key),
      DoubleCellValue(e.value / 100),
      TextCellValue('${(e.value / t.expense * 100).toStringAsFixed(1)}%'),
    ], fill: purple);
  }
  if (snapshot != null) {
    final accounts = book['Accounts'],
        transfers = book['Transfers'],
        budgets = book['Budgets'],
        goals = book['Goals'],
        rules = book['Recurring'];
    header(accounts, 0, [
      'Account',
      'Type',
      'Opening (INR)',
      'Balance (all-time)',
    ]);
    for (var i = 0; i < snapshot.accounts.length; i++) {
      final a = snapshot.accounts[i];
      row(accounts, i + 1, [
        TextCellValue(a.name),
        TextCellValue(a.kind),
        DoubleCellValue(a.opening / 100),
        DoubleCellValue(
          accountBalance(a, snapshot.entries, snapshot.transfers) / 100,
        ),
      ], fill: teal);
    }
    String name(String id) =>
        snapshot.accounts.firstWhere((a) => a.id == id).name;
    bool included(String d) =>
        (start == null || d.compareTo(start) >= 0) &&
        (end == null || d.compareTo(end) <= 0);
    header(transfers, 0, ['Date', 'From', 'To', 'Amount (INR)']);
    var i = 1;
    for (final t in snapshot.transfers.where((e) => included(e.date))) {
      row(transfers, i++, [
        TextCellValue(t.date),
        TextCellValue(name(t.from)),
        TextCellValue(name(t.to)),
        DoubleCellValue(t.paise / 100),
      ], fill: purple);
    }
    header(budgets, 0, [
      'Month',
      'Category',
      'Limit (INR)',
      'Spent (INR)',
      'Remaining (INR)',
    ]);
    i = 1;
    for (final b in snapshot.budgets) {
      if (start != null && b.month.compareTo(start.substring(0, 7)) < 0 ||
          end != null && b.month.compareTo(end.substring(0, 7)) > 0) {
        continue;
      }
      final spent = snapshot.entries
          .where(
            (e) =>
                !e.income &&
                e.date.startsWith(b.month) &&
                (b.category == 'All expenses' || e.category == b.category),
          )
          .fold(0, (n, e) => n + e.paise);
      row(budgets, i++, [
        TextCellValue(b.month),
        TextCellValue(b.category),
        DoubleCellValue(b.limit / 100),
        DoubleCellValue(spent / 100),
        DoubleCellValue((b.limit - spent) / 100),
      ], fill: spent > b.limit ? coral : teal);
    }
    header(goals, 0, ['Goal', 'Target (INR)', 'Recorded saved', 'Progress']);
    i = 1;
    for (final g in snapshot.goals) {
      row(goals, i++, [
        TextCellValue(g.name),
        DoubleCellValue(g.target / 100),
        DoubleCellValue(g.saved / 100),
        TextCellValue('${(g.saved / g.target * 100).toStringAsFixed(1)}%'),
      ], fill: purple);
    }
    header(rules, 0, [
      'Description',
      'Type',
      'Category',
      'Account',
      'Amount (INR)',
      'Next due',
    ]);
    i = 1;
    for (final r in snapshot.rules) {
      row(rules, i++, [
        TextCellValue(r.title),
        TextCellValue(r.income ? 'Income' : 'Expense'),
        TextCellValue(r.category),
        TextCellValue(name(r.account)),
        DoubleCellValue(r.paise / 100),
        TextCellValue(r.nextDate),
      ]);
    }
  }
  return Uint8List.fromList(
    book.save() ?? (throw StateError('Could not encode workbook')),
  );
}
