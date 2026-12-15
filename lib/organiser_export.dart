import 'dart:typed_data';

import 'package:excel/excel.dart';

import 'organiser_models.dart';

Uint8List buildOrganiserWorkbook(List<OrganiserItem> items, String today) {
  final book = Excel.createExcel();
  final dash = book['Overview'];
  final list = book['Planner'];
  final habits = book['Habit log'];
  book.delete('Sheet1');
  book.setDefaultSheet('Overview');
  final ink = ExcelColor.fromHexString('#202D3A');
  final mint = ExcelColor.fromHexString('#C8E8D8');
  final coral = ExcelColor.fromHexString('#F8D5C7');
  final lilac = ExcelColor.fromHexString('#DCD6F6');
  final paper = ExcelColor.fromHexString('#F6F2E9');
  void row(
    Sheet sheet,
    int r,
    List<CellValue> values,
    ExcelColor fill, {
    bool header = false,
  }) {
    for (var c = 0; c < values.length; c++) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r),
      );
      cell.value = values[c];
      cell.cellStyle = CellStyle(
        bold: header,
        backgroundColorHex: fill,
        fontColorHex: header ? ExcelColor.white : ink,
      );
      if (header) {
        sheet.setColumnWidth(c, c == 1 ? 32 : 23);
      }
    }
  }

  row(
    dash,
    0,
    [TextCellValue('LIFELEDGER / ORGANISER'), TextCellValue(today)],
    ink,
    header: true,
  );
  row(dash, 1, [
    TextCellValue('Due or overdue'),
    IntCellValue(items.where((i) => i.dueBy(today)).length),
  ], coral);
  row(dash, 2, [
    TextCellValue('Completed one-off items'),
    IntCellValue(items.where((i) => i.done).length),
  ], mint);
  row(dash, 3, [
    TextCellValue('Open bills this month (INR)'),
    DoubleCellValue(plannedBills(items, today.substring(0, 7)) / 100),
  ], lilac);
  row(dash, 4, [
    TextCellValue('Habits completed today'),
    IntCellValue(
      items.where((i) => i.kind == 'Habit' && i.marks.contains(today)).length,
    ),
  ], mint);
  row(dash, 5, [
    TextCellValue('Notes'),
    IntCellValue(items.where((i) => i.kind == 'Note').length),
  ], paper);
  row(
    list,
    0,
    [
      'Type',
      'Title',
      'Date / next due',
      'Time',
      'Planned INR',
      'Status',
      'Details',
    ].map(TextCellValue.new).toList(),
    ink,
    header: true,
  );
  list.setColumnWidth(6, 45);
  for (var i = 0; i < items.length; i++) {
    final e = items[i];
    row(
      list,
      i + 1,
      [
        TextCellValue(e.kind),
        TextCellValue(e.title),
        TextCellValue(e.date),
        TextCellValue(e.time),
        DoubleCellValue(e.amount / 100),
        TextCellValue(
          e.done
              ? 'Completed'
              : e.scheduled
              ? (e.dueBy(today) ? 'Due' : 'Upcoming')
              : 'Active',
        ),
        TextCellValue(e.details),
      ],
      e.done
          ? mint
          : e.dueBy(today)
          ? coral
          : paper,
    );
  }
  row(
    habits,
    0,
    ['Habit', 'Completed date'].map(TextCellValue.new).toList(),
    ink,
    header: true,
  );
  var r = 1;
  for (final e in items.where((i) => i.kind == 'Habit')) {
    for (final day in e.marks) {
      row(habits, r++, [TextCellValue(e.title), TextCellValue(day)], mint);
    }
  }
  return Uint8List.fromList(
    book.save() ?? (throw StateError('Could not encode organiser report')),
  );
}
