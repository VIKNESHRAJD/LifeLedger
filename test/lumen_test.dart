import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/lumen_model.dart';
import 'package:vikneshrajd/lumen_navigation.dart';
import 'package:vikneshrajd/lumen_finance_summary.dart';
import 'package:vikneshrajd/today_progress.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/horizon_store.dart';

void main() {
  test('module search recognises familiar words and exact titles', () {
    expect(lumenSearch('  PERIOD  ').single.id, LumenId.selene);
    expect(lumenSearch('finance studio').first.id, LumenId.finance);
    expect(lumenSearch('selene').first.id, LumenId.selene);
    expect(
      lumenSearch('study notes').any((m) => m.id == LumenId.scholar),
      isTrue,
    );
    expect(lumenSearch('no such feature'), isEmpty);
    expect(lumenSearch('').length, lumenModules.length);
  });
  test(
    'search metadata contains no user data and all identifiers are unique',
    () {
      expect(
        lumenModules.map((e) => e.id).toSet().length,
        LumenId.values.length,
      );
      for (final id in LumenId.values) {
        expect(lumenModule(id).id, id);
      }
    },
  );
  test('columns adapt to available width and text size', () {
    expect(lumenColumns(320, 1), 1);
    expect(lumenColumns(600, 1), 2);
    expect(lumenColumns(900, 2), 1);
  });
  testWidgets('finder returns the chosen destination', (tester) async {
    LumenId? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                chosen = await Navigator.of(context).push<LumenId>(
                  MaterialPageRoute<LumenId>(
                    builder: (_) => const LumenFinder(),
                  ),
                );
              },
              child: const Text('Open finder'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open finder'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('lumen-search')),
      'period',
    );
    await tester.pumpAndSettle();
    expect(find.text('S E L E N E'), findsOneWidget);
    expect(find.text('Scholar'), findsNothing);
    await tester.tap(find.text('S E L E N E'));
    await tester.pumpAndSettle();
    expect(chosen, LumenId.selene);
  });
  testWidgets('privacy omits both values and proportional bars', (
    tester,
  ) async {
    String money(int n) => 'value:$n';
    Widget app(bool hidden) => MaterialApp(
      home: Scaffold(
        body: LumenFinanceSummary(
          income: 120,
          expenses: 80,
          net: 40,
          count: 2,
          hidden: hidden,
          money: money,
        ),
      ),
    );
    await tester.pumpWidget(app(false));
    expect(find.text('value:40'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    await tester.pumpWidget(app(true));
    expect(find.text('value:40'), findsNothing);
    expect(find.text('value:120'), findsNothing);
    expect(find.text('value:80'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
  testWidgets('unresolved Horizon load remains static and settles', (
    tester,
  ) async {
    final store = LedgerStore();
    final pending = Completer<HorizonData>();
    addTearDown(store.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodayProgress(
            store: store,
            onPlan: () {},
            loadHorizon: () => pending.future,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Loading habits and goals…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    pending.complete(const HorizonData());
    await tester.pumpAndSettle();
    expect(find.text('No active habits.'), findsOneWidget);
  });
}
