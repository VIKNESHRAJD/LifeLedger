import 'package:excel/excel.dart';
import 'package:flutter/services.dart';

import 'report_engine.dart';

/// Independent analytical workbook. Existing full ledger Excel export stays intact.
Uint8List buildAnalyticsWorkbook(AnalyticsReport r) {
  final book = Excel.createExcel();
  final dashboard = book['Overview'];
  final flow = book['Cash flow'];
  final cats = book['Categories'];
  final tx = book['Entries'];
  book.delete('Sheet1');
  book.setDefaultSheet('Overview');
  final ink = ExcelColor.fromHexString('#10274A'),
      paper = ExcelColor.fromHexString('#F6F2E9'),
      mint = ExcelColor.fromHexString('#B9F3E7'),
      coral = ExcelColor.fromHexString('#FFD6BF'),
      lilac = ExcelColor.fromHexString('#DCD6F6');
  void row(
    Sheet s,
    int index,
    List<CellValue> values, {
    bool header = false,
    ExcelColor? fill,
  }) {
    for (var i = 0; i < values.length; i++) {
      final c = s.cell(
        CellIndex.indexByColumnRow(columnIndex: i, rowIndex: index),
      );
      c.value = values[i];
      c.cellStyle = CellStyle(
        bold: header,
        backgroundColorHex: header ? ink : fill ?? paper,
        fontColorHex: header ? ExcelColor.white : ink,
      );
      if (header) {
        s.setColumnWidth(i, i == 0 ? 28 : 22);
      }
    }
  }

  TextCellValue text(String x) => TextCellValue(x);
  DoubleCellValue amount(int x) => DoubleCellValue(x / 100);
  final peak = r.income > r.expense ? r.income : r.expense;
  TextCellValue comparison(int value) => text(
    List.filled(peak == 0 ? 0 : (value / peak * 20).round(), '■').join(),
  );
  row(dashboard, 0, [
    text('LIFELEDGER / ANALYTICS'),
    text(r.period.label),
    text('Comparison (20 blocks)'),
  ], header: true);
  dashboard.setColumnWidth(2, 36);
  row(dashboard, 1, [
    text('Income (INR)'),
    amount(r.income),
    comparison(r.income),
  ], fill: mint);
  row(dashboard, 2, [
    text('Expenses (INR)'),
    amount(r.expense),
    comparison(r.expense),
  ], fill: coral);
  row(dashboard, 3, [text('Net cash flow (INR)'), amount(r.net)], fill: lilac);
  row(dashboard, 4, [text('Recorded entries'), IntCellValue(r.rows.length)]);
  row(dashboard, 5, [text('Days with entries'), IntCellValue(r.activeDays)]);
  row(dashboard, 7, [
    text('Recorded dates only; internal transfers excluded.'),
  ]);
  dashboard.setColumnWidth(0, 55);
  row(flow, 0, [
    text('Period'),
    text('Income (INR)'),
    text('Expenses (INR)'),
    text('Net (INR)'),
    text('Entries'),
  ], header: true);
  for (var i = 0; i < r.buckets.length; i++) {
    final b = r.buckets[i];
    row(flow, i + 1, [
      text(b.key),
      amount(b.income),
      amount(b.expense),
      amount(b.net),
      IntCellValue(b.count),
    ], fill: b.net < 0 ? coral : mint);
  }
  row(cats, 0, [
    text('Category'),
    text('Expenses (INR)'),
    text('Share (%)'),
    text('Visual share'),
  ], header: true);
  cats.setColumnWidth(3, 32);
  var index = 1;
  for (final e in r.categories.entries) {
    final share = r.expense == 0 ? 0.0 : e.value / r.expense;
    row(cats, index++, [
      text(e.key),
      amount(e.value),
      DoubleCellValue(share * 100),
      text(List.filled((share * 20).round(), '■').join()),
    ], fill: index.isEven ? lilac : paper);
  }
  row(tx, 0, [
    text('Date'),
    text('Description'),
    text('Category'),
    text('Type'),
    text('INR'),
    text('Account ID'),
    text('Receipt reference'),
    text('Debit (INR)'),
    text('Credit (INR)'),
  ], header: true);
  tx.setColumnWidth(1, 38);
  for (var i = 0; i < r.rows.length; i++) {
    final e = r.rows[i];
    row(tx, i + 1, [
      text(e.date),
      text(e.title),
      text(e.category),
      text(e.income ? 'Income' : 'Expense'),
      amount(e.paise),
      text(e.accountId),
      text(e.receiptRef ?? ''),
      if (e.income) text('') else amount(e.paise),
      if (e.income) amount(e.paise) else text(''),
    ], fill: e.income ? mint : coral);
  }
  return Uint8List.fromList(
    book.save() ?? (throw StateError('Could not encode report')),
  );
}

const _pdfChannel = MethodChannel('lifeledger/report_pdf');
Future<Uint8List> buildAnalyticsPdf(AnalyticsReport r) async {
  final bytes = await _pdfChannel.invokeMethod<Uint8List>('generate', {
    'period': r.period.label,
    'income': r.income,
    'expense': r.expense,
    'net': r.net,
    'count': r.rows.length,
    'activeDays': r.activeDays,
    'buckets': r.buckets
        .map(
          (b) => {
            'key': b.key,
            'income': b.income,
            'expense': b.expense,
            'net': b.net,
            'count': b.count,
          },
        )
        .toList(),
    'categories': r.categories.entries
        .map((e) => {'name': e.key, 'value': e.value})
        .toList(),
  });
  if (bytes == null) {
    throw StateError('PDF could not be generated');
  }
  return bytes;
}
