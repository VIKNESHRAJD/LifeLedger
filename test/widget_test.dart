import 'package:vikneshrajd/about_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/main.dart';
import 'package:vikneshrajd/app_release.dart';
import 'package:flutter/services.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/ledger_export.dart';
import 'package:excel/excel.dart';

class MemoryLedger extends LedgerStore {
  @override
  Future<void> open() async {
    entries = [];
  }
}

void main() {
  const income = Entry(
    title: 'Salary',
    category: 'Salary',
    date: '2026-12-01',
    paise: 300000,
    income: true,
  );
  const expense = Entry(
    title: 'Lunch',
    category: 'Food',
    date: '2026-12-02',
    paise: 12550,
    income: false,
  );
  test('Exact paise validation', () {
    expect(parsePaise('125.50'), 12550);
    expect(parsePaise('0'), isNull);
    expect(parsePaise('-2'), isNull);
    expect(parsePaise('2.005'), isNull);
    expect(parsePaise('1.1'), 110);
  });
  test('Month, category and totals', () {
    final rows = [income, expense];
    expect(Totals.of(rows).net, 287450);
    expect(categoryTotals(rows), {'Food': 12550});
    expect(forMonth(rows, DateTime(2026, 11)), isEmpty);
  });
  test('Invalid backup rejected and valid records round-trip', () {
    final store = LedgerStore()..entries = [income, expense];
    final restored = LedgerStore.decodeBackup(store.backup());
    expect(restored.length, 2);
    expect(restored.last.paise, 12550);
    expect(() => LedgerStore.decodeBackup('{}'), throwsFormatException);
    expect(
      () => Entry.fromMap({...expense.toMap(), 'date': '2026-02-31'}),
      throwsFormatException,
    );
  });
  test('Excel export contains actual numeric amounts and four sheets', () {
    final book = Excel.decodeBytes(buildWorkbook([income, expense]));
    expect(
      book.tables.keys,
      containsAll([
        'Dashboard',
        'Transactions',
        'Monthly totals',
        'Categories',
      ]),
    );
    expect(
      book['Transactions'].cell(CellIndex.indexByString('E3')).value,
      const DoubleCellValue(125.5),
    );
  });
  testWidgets('Application opens to honest empty ledger', (tester) async {
    final store = MemoryLedger();
    await tester.pumpWidget(LifeLedgerApp(store: store));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Academia'), findsOneWidget);
    expect(find.text('Add entry'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Money'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Find an entry'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Academia'), findsOneWidget);
  });
  testWidgets('About is reached from You and version is shown only there', (
    tester,
  ) async {
    final store = MemoryLedger();
    final manifest = (await tester.runAsync(
      () => rootBundle.loadString('pubspec.yaml'),
    ))!;
    final release = AppRelease.fromPubspec(manifest);

    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _ReleaseTestBundle(manifest),
        child: LifeLedgerApp(store: store),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-version')), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('You'),
      ),
    );
    await tester.pumpAndSettle();

    final about = find.byKey(const ValueKey('settings-about'));

    await tester.scrollUntilVisible(
      about,
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text(release.displayVersion), findsNothing);

    await tester.ensureVisible(about);
    await tester.pumpAndSettle();
    expect(about.hitTestable(), findsOneWidget);

    await tester.tap(about);
    await tester.pumpAndSettle();

    expect(find.byType(AboutPage), findsOneWidget);
    expect(find.byKey(const ValueKey('app-version')), findsOneWidget);
    expect(find.text(release.displayVersion), findsOneWidget);
    expect(find.text(release.note), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-version')), findsNothing);
  });

  testWidgets('Summary shows actual amounts', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SummaryPanel(totals: Totals.of([income, expense])),
        ),
      ),
    );
    expect(find.text(money(287450)), findsOneWidget);
  });
}

class _ReleaseTestBundle extends PlatformAssetBundle {
  final String manifest;
  _ReleaseTestBundle(this.manifest);

  @override
  Future<String> loadString(String key, {bool cache = true}) {
    if (key == 'pubspec.yaml') {
      return Future<String>.value(manifest);
    }
    return super.loadString(key, cache: cache);
  }
}
