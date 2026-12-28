import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/local_time_builder.dart';
import 'package:vikneshrajd/personalisation.dart';

void main() {
  testWidgets('open dashboard updates evening, night, midnight and morning', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 19, 20, 59, 55);
    await tester.pumpWidget(
      MaterialApp(
        home: LocalTimeBuilder(
          clock: () => now,
          builder: (_, local) =>
              Text('${const Personalisation().greeting(local)} / ${local.day}'),
        ),
      ),
    );
    expect(find.text('Good evening / 19'), findsOneWidget);
    now = DateTime(2026, 12, 19, 21);
    await tester.pump(const Duration(seconds: 15));
    expect(find.text('Good night / 19'), findsOneWidget);
    now = DateTime(2026, 12, 20);
    await tester.pump(const Duration(seconds: 15));
    expect(find.text('Good night / 20'), findsOneWidget);
    now = DateTime(2026, 12, 20, 5);
    await tester.pump(const Duration(seconds: 15));
    expect(find.text('Good morning / 20'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('resuming immediately updates the displayed time', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 19, 11);
    await tester.pumpWidget(
      MaterialApp(
        home: LocalTimeBuilder(
          clock: () => now,
          builder: (_, local) => Text(const Personalisation().greeting(local)),
        ),
      ),
    );
    expect(find.text('Good morning'), findsOneWidget);
    final observer =
        tester.state(find.byType(LocalTimeBuilder)) as WidgetsBindingObserver;
    observer.didChangeAppLifecycleState(AppLifecycleState.paused);
    now = DateTime(2026, 12, 19, 22);
    observer.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Good night'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
