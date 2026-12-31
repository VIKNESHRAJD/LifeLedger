import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/organiser_models.dart';
import 'package:vikneshrajd/transport_editor.dart';

void main() {
  for (final kind in ['Bus', 'Train', 'My vehicle', 'Fuel', 'Maintenance']) {
    for (final width in [320.0, 393.0, 800.0]) {
      testWidgets('$kind fits width $width and large text', (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 680));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: width == 320 ? Brightness.dark : Brightness.light,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
            home: TransportEditor(kind: kind, day: DateTime(2027, 1, 1)),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text('Save to agenda'),
          220,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 40,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Save to agenda'), findsOneWidget);
      });
    }
  }

  testWidgets('empty offscreen route fields are validated', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: TransportEditor(kind: 'Bus', day: DateTime(2027, 1, 1)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save to agenda'));
    await tester.tap(find.text('Save to agenda'));
    await tester.pumpAndSettle();
    expect(find.text('Required'), findsAtLeastNWidgets(3));
    expect(find.text('Add Bus'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('free bus form saves a valid record', (tester) async {
    OrganiserItem? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                saved = await Navigator.push<OrganiserItem>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        TransportEditor(kind: 'Bus', day: DateTime(2027, 1, 1)),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final scroll = find.byType(Scrollable).first;
    for (final e in {'Name': 'Route 3', 'From': 'A', 'To': 'B'}.entries) {
      final field = find.byKey(ValueKey('transport-field-${e.key}'));
      await tester.scrollUntilVisible(field, 120, scrollable: scroll);
      await tester.enterText(field, e.value);
      await tester.pumpAndSettle();
    }
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.scrollUntilVisible(
      find.text('Save to agenda'),
      180,
      scrollable: scroll,
      maxScrolls: 40,
    );
    await tester.tap(find.text('Save to agenda'));
    await tester.pumpAndSettle();
    expect(saved?.title, 'Bus · Route 3');
    expect(saved?.details, contains('Fare: 0'));
    expect(saved?.details, contains('Free'));
    expect(saved?.amount, 0);
    expect(tester.takeException(), isNull);
  });
}
