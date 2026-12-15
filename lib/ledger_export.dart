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

Uint8List buildWorkbook(List<Entry> entries) {
  final book = Excel.createExcel();
  final summary = book['Dashboard'];
  final tx = book['Transactions'];
  final months = book['Monthly totals'];
  final cats = book['Categories'];
  book.delete('Sheet1');
  book.setDefaultSheet('Dashboard');
  final navy = ExcelColor.fromHexString('#202D3A'),
      cream = ExcelColor.fromHexString('#F4F0E7'),
      teal = ExcelColor.fromHexString('#C8E8D8'),
      coral = ExcelColor.fromHexString('#F8D5C7'),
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
  header(summary, 0, ['LIFELEDGER / REPORT', 'INR', 'Period']);
  row(summary, 1, [
    TextCellValue('Income'),
    DoubleCellValue(t.income / 100),
    TextCellValue('All records'),
  ], fill: teal);
  row(summary, 2, [
    TextCellValue('Expenses'),
    DoubleCellValue(t.expense / 100),
    TextCellValue('All records'),
  ], fill: coral);
  row(summary, 3, [
    TextCellValue('Net cash flow'),
    DoubleCellValue(t.net / 100),
    TextCellValue('All records'),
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
    ], fill: purple);
  }
  if (byCat.isEmpty) row(summary, ri, [TextCellValue('No expenses recorded')]);
  header(tx, 0, ['Date', 'Description', 'Category', 'Type', 'Amount (INR)']);
  tx.setColumnWidth(1, 38);
  for (var i = 0; i < entries.length; i++) {
    final e = entries[i];
    row(tx, i + 1, [
      TextCellValue(e.date),
      TextCellValue(e.title),
      TextCellValue(e.category),
      TextCellValue(e.income ? 'Income' : 'Expense'),
      DoubleCellValue(e.paise / 100),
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
  return Uint8List.fromList(
    book.save() ?? (throw StateError('Could not encode workbook')),
  );
}
