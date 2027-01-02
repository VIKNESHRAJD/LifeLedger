import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/harmony_ui.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/lumen_model.dart';
import 'package:vikneshrajd/lumen_navigation.dart';
import 'package:vikneshrajd/main.dart';
import 'package:vikneshrajd/nocturne_theme.dart';

void main() {
  test('width and scale retain adaptive layout decisions', () {
    expect(HarmonyLayout.gutter(320), 16);
    expect(HarmonyLayout.gutter(800), 24);
    expect(HarmonyLayout.dockHeight(1), 64);
    expect(HarmonyLayout.dockHeight(2), greaterThan(64));
    expect(HarmonyLayout.stackLedgerAmount(320, 1), isTrue);
    expect(HarmonyLayout.stackLedgerAmount(600, 2), isTrue);
    expect(HarmonyLayout.stackLedgerAmount(600, 1), isFalse);
  });

  for (final width in [320.0, 393.0, 800.0]) {
    testWidgets('menu rows align and wrap at width $width', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var taps = 0;
      const first = ValueKey('first');
      const second = ValueKey('second');
      await tester.pumpWidget(
        MaterialApp(
          theme: Nocturne.theme(width == 320, 'field'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Scaffold(
            body: HarmonyContent(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  HarmonySection(
                    title: 'Preferences',
                    rows: [
                      HarmonyMenuRow(
                        key: first,
                        title: 'Appearance',
                        subtitle: 'Light and dark modes',
                        icon: Icons.palette_outlined,
                        onTap: () => taps++,
                      ),
                      HarmonyMenuRow(
                        key: second,
                        title: 'Private data and recovery',
                        subtitle: 'Review encrypted backups before restoring any records',
                        icon: Icons.shield_outlined,
                        onTap: null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getTopLeft(find.text('Appearance')).dx,
        tester.getTopLeft(find.text('Private data and recovery')).dx,
      );
      expect(
        tester.getSize(find.byKey(first)).height,
        greaterThanOrEqualTo(64),
      );
      await tester.tap(find.byKey(first));
      await tester.tap(find.byKey(second));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('long transaction amount keeps edit actions at $width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const entry = Entry(
        title: 'Fictional very long transaction description with several words',
        category: 'Fictional category',
        date: '2027-01-01',
        paise: 99999999999,
        income: false,
      );
      var edits = 0;
      var deletes = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: Nocturne.theme(width == 320, 'field'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                EntryTile(
                  entry: entry,
                  onEdit: () => edits++,
                  onDelete: () => deletes++,
                ),
                const SummaryPanel(totals: Totals(99999999999, 99999999998)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('−${money(entry.paise)}'), findsOneWidget);
      await tester.tap(find.byTooltip('Entry actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(edits, 1);
      expect(deletes, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('wide feature tiles align their heights', (tester) async {
    final store = LedgerStore();
    addTearDown(store.dispose);
    await tester.binding.setSurfaceSize(const Size(800, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              LumenModuleGroup(
                store: store,
                ids: const [LumenId.scholar, LumenId.moments],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cards = find.byType(LumenModuleCard);
    expect(cards, findsNWidgets(2));
    expect(
      tester.getSize(cards.at(0)).height,
      tester.getSize(cards.at(1)).height,
    );
    expect(tester.takeException(), isNull);
  });
}
