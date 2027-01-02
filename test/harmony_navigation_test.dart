import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/main.dart';
import 'package:vikneshrajd/nocturne_theme.dart';

void main() {
  testWidgets(
    'all five destinations and You groups remain reachable at large text',
    (tester) async {
      final store = LedgerStore();
      addTearDown(store.dispose);
      await tester.binding.setSurfaceSize(const Size(320, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: Nocturne.theme(true, 'field'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.5),
              highContrast: true,
            ),
            child: child!,
          ),
          home: LedgerShell(
            store: store,
            onSecurity: (_) async => false,
            onLockNow: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final index in [1, 2, 3, 4]) {
        await tester.tap(find.byType(NavigationDestination).at(index));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          index,
        );
        expect(tester.takeException(), isNull);
      }
      final scroll = find.byType(Scrollable).first;
      for (final id in [
        'settings-primary-profile',
        'settings-secondary-profile',
        'settings-appearance',
        'settings-personalisation',
        'settings-voice',
        'settings-selene',
        'settings-accounts',
        'settings-subscriptions',
        'settings-exports',
        'settings-receipts',
        'settings-device-lock',
        'settings-privacy',
        'settings-complete',
        'settings-drive',
        'settings-backup',
        'settings-restore',
        'settings-continuum',
        'settings-automation',
        'settings-about',
      ]) {
        final row = find.byKey(ValueKey(id));
        await tester.scrollUntilVisible(
          row,
          180,
          scrollable: scroll,
          maxScrolls: 100,
        );
        await tester.pumpAndSettle();
        expect(row, findsOneWidget, reason: id);
        expect(tester.takeException(), isNull, reason: id);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      expect(store.entries, isEmpty);
    },
  );

  testWidgets(
    'exports submenu retains three distinct options and no implicit writes',
    (tester) async {
      final store = LedgerStore();
      addTearDown(store.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: Nocturne.theme(false, 'field'),
          home: LedgerShell(
            store: store,
            onSecurity: (_) async => false,
            onLockNow: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(NavigationDestination).at(4));
      await tester.pumpAndSettle();
      final exports = find.byKey(const ValueKey('settings-exports'));
      await tester.scrollUntilVisible(
        exports,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings-exports')),
      );
      await tester.pumpAndSettle();
      await tester.tap(exports);
      await tester.pumpAndSettle();
      expect(find.text('CSV statement — debit and credit'), findsOneWidget);
      expect(find.text('PDF & Excel analytics'), findsOneWidget);
      expect(find.text('Full ledger Excel'), findsOneWidget);
      expect(store.entries, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'device lock switch still delegates security and respects denial',
    (tester) async {
      final store = LedgerStore();
      addTearDown(store.dispose);
      var requests = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: LedgerShell(
            store: store,
            onSecurity: (value) async {
              expect(value, isTrue);
              requests++;
              return false;
            },
            onLockNow: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(NavigationDestination).at(4));
      await tester.pumpAndSettle();
      final lock = find.byKey(const ValueKey('settings-device-lock'));
      await tester.scrollUntilVisible(
        lock,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(
        find.descendant(of: lock, matching: find.byType(Switch)),
      );
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(store.appLock, isFalse);
      expect(
        find.text(
          'Authentication cancelled or unavailable. Configure an Android screen lock first.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
