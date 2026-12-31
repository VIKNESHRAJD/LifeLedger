import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:vikneshrajd/ledger_export.dart';
import 'package:excel/excel.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/report_engine.dart';
import 'package:vikneshrajd/report_export.dart';

Entry e(
  String date,
  int paise, {
  bool income = false,
  String category = 'Food',
  String? ref,
}) => Entry(
  title: 'Sample',
  category: category,
  date: date,
  paise: paise,
  income: income,
  receiptRef: ref,
);
void main() {
  test('Month boundaries exclude adjacent dates', () {
    final r = AnalyticsReport.build([
      e('2026-11-30', 500),
      e('2026-12-01', 1000),
      e('2026-12-31', 2000),
      e('2027-01-01', 900),
    ], const ReportPeriod(2026, 12));
    expect(r.expense, 3000);
    expect(r.rows.length, 2);
    expect(r.buckets.first.expense, 1000);
    expect(r.buckets.last.expense, 2000);
  });
  test('Annual report groups twelve months', () {
    final r = AnalyticsReport.build([
      e('2026-01-01', 100),
      e('2026-12-31', 900),
    ], const ReportPeriod(2026));
    expect(r.buckets.length, 12);
    expect(r.buckets.first.expense, 100);
    expect(r.buckets.last.expense, 900);
  });
  test('Income and expense separated, negative net preserved', () {
    final r = AnalyticsReport.build([
      e('2026-12-01', 200, income: true),
      e('2026-12-01', 500),
    ], const ReportPeriod(2026, 12));
    expect(r.income, 200);
    expect(r.net, -300);
    expect(r.activeDays, 1);
    expect(r.buckets.first.count, 2);
  });
  test('Leap February and month rollover', () {
    expect(
      AnalyticsReport.build([], const ReportPeriod(2024, 2)).buckets.length,
      29,
    );
    expect(const ReportPeriod(2026, 12).shift(1).label, '2027-01');
    expect(const ReportPeriod(2026, 1).shift(-1).label, '2025-12');
  });
  test('Category drilldown excludes income and sorts amounts', () {
    final r = AnalyticsReport.build([
      e('2026-12-01', 200, income: true),
      e('2026-12-01', 100),
      e('2026-12-02', 900, category: 'Bills'),
    ], const ReportPeriod(2026, 12));
    expect(r.categories.keys.toList(), ['Bills', 'Food']);
    expect(r.expenseRows['Food']!.length, 1);
  });
  test('Empty periods provide zero buckets without division errors', () {
    final r = AnalyticsReport.build([], const ReportPeriod(2026, 2));
    expect(r.net, 0);
    expect(r.categories, isEmpty);
    expect(r.buckets.length, 28);
    expect(r.buckets.every((b) => b.count == 0), isTrue);
  });
  test('Analytics workbook has four sheets and numeric values', () {
    final r = AnalyticsReport.build([
      e('2026-12-01', 12550),
    ], const ReportPeriod(2026, 12));
    final book = Excel.decodeBytes(buildAnalyticsWorkbook(r));
    expect(
      book.tables.keys,
      containsAll(['Overview', 'Cash flow', 'Categories', 'Entries']),
    );
    expect(
      book['Overview'].cell(CellIndex.indexByString('B3')).value,
      const DoubleCellValue(125.5),
    );
  });
  test('Analytics workbook preserves receipt references', () {
    final ref = List.filled(32, 'a').join();
    final r = AnalyticsReport.build([
      e('2026-12-01', 200, ref: ref),
    ], const ReportPeriod(2026, 12));
    final book = Excel.decodeBytes(buildAnalyticsWorkbook(r));
    expect(
      book['Entries'].cell(CellIndex.indexByString('G2')).value,
      TextCellValue(ref),
    );
  });
  test('Both workbooks retain amount and append numeric debit and credit', () {
    final rows = [e('2026-12-01', 1255), e('2026-12-02', 9001, income: true)];
    final r = AnalyticsReport.build(rows, const ReportPeriod(2026, 12));
    for (final sheet in [
      Excel.decodeBytes(buildWorkbook(rows))['Transactions'],
      Excel.decodeBytes(buildAnalyticsWorkbook(r))['Entries'],
    ]) {
      CellValue? at(String key) =>
          sheet.cell(CellIndex.indexByString(key)).value;
      expect(at('H1'), TextCellValue('Debit (INR)'));
      expect(at('I1'), TextCellValue('Credit (INR)'));
      for (var i = 2; i <= 3; i++) {
        final income = at('D$i') == TextCellValue('Income');
        final amount = income ? 90.01 : 12.55;
        expect(at('E$i'), DoubleCellValue(amount));
        expect(at('${income ? 'I' : 'H'}$i'), DoubleCellValue(amount));
        expect(at('${income ? 'H' : 'I'}$i'), isNot(isA<DoubleCellValue>()));
      }
    }
  });
  testWidgets(
    'PDF bridge passes integer amounts and separate comparison series',
    (tester) async {
      const channel = MethodChannel('lifeledger/report_pdf');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'generate');
        final data = call.arguments as Map;
        expect(data['income'], 9001);
        expect(data['expense'], 1255);
        expect(data['net'], 7746);
        expect((data['buckets'] as List).first['expense'], 1255);
        expect((data['categories'] as List).single['value'], 1255);
        return Uint8List.fromList([37, 80, 68, 70]);
      });
      try {
        final data = AnalyticsReport.build([
          e('2026-12-01', 1255),
          e('2026-12-02', 9001, income: true),
        ], const ReportPeriod(2026, 12));
        expect(await buildAnalyticsPdf(data), [37, 80, 68, 70]);
      } finally {
        messenger.setMockMethodCallHandler(channel, null);
      }
    },
  );
}
