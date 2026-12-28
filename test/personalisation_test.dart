import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/personalisation.dart';
import 'package:vikneshrajd/personalisation_page.dart';

void main() {
  test('default preferences preserve English and dashboard', () {
    final p = Personalisation.decode(null);
    expect(p.language, 'en');
    expect(p.palette, 'field');
    expect(p.showMix && p.showRecent && p.showReminders, isTrue);
  });
  test('all selected preferences round trip', () {
    const p = Personalisation(
      name: 'Vikki',
      language: 'ta',
      palette: 'ocean',
      dateStyle: 'iso',
      textScale: 1.2,
      showMix: false,
      showRecent: false,
      showReminders: false,
    );
    expect(Personalisation.decode(p.encode()).toMap(), p.toMap());
  });
  test('invalid JSON safely defaults', () {
    expect(
      Personalisation.decode('{broken').toMap(),
      const Personalisation().toMap(),
    );
  });
  test('unknown fields cannot introduce unsupported values', () {
    final p = Personalisation.decode(
      '{"language":"fr","palette":"invalid","dateStyle":"unknown","textScale":8,"name":123}',
    );
    expect(p.toMap(), const Personalisation().toMap());
  });
  test('Tamil main labels and English fallback', () {
    const p = Personalisation(language: 'ta');
    expect(p.t('Home'), 'முகப்பு');
    expect(p.t('Custom user label'), 'Custom user label');
    expect(const Personalisation().t('Home'), 'Home');
  });
  test('copy preserves unmodified settings', () {
    const p = Personalisation(name: 'Vikki', palette: 'plum');
    final next = p.copyWith(showMix: false);
    expect(next.name, 'Vikki');
    expect(next.palette, 'plum');
    expect(next.showMix, isFalse);
    expect(p.showMix, isTrue);
  });
  test('greeting follows local time and optional name', () {
    const p = Personalisation(name: 'Vikki');
    expect(p.greeting(DateTime(2026, 12, 16, 8)), 'Good morning, Vikki');
    expect(p.greeting(DateTime(2026, 12, 16, 14)), 'Good afternoon, Vikki');
    expect(p.greeting(DateTime(2026, 12, 16, 20)), 'Good evening, Vikki');
  });
  test('greeting changes at every local boundary and at midnight', () {
    const p = Personalisation();
    const examples = <(int, int, String)>[
      (0, 0, 'Good night'),
      (4, 59, 'Good night'),
      (5, 0, 'Good morning'),
      (11, 59, 'Good morning'),
      (12, 0, 'Good afternoon'),
      (16, 59, 'Good afternoon'),
      (17, 0, 'Good evening'),
      (20, 59, 'Good evening'),
      (21, 0, 'Good night'),
      (23, 59, 'Good night'),
    ];
    for (final (hour, minute, expected) in examples) {
      final local = DateTime(2026, 12, 16, hour, minute);
      expect(p.greeting(local), expected);
      expect(p.greeting(local.toUtc()), expected);
    }
    expect(
      const Personalisation(
        language: 'ta',
        name: 'Vikki',
      ).greeting(DateTime(2026, 12, 16, 23)),
      'இரவு வணக்கம், Vikki',
    );
  });
  testWidgets('date preference changes display only', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PersonalisationScope(
          preferences: const Personalisation(dateStyle: 'numeric'),
          child: Builder(
            builder: (context) => Text(displayDate(context, '2026-12-16')),
          ),
        ),
      ),
    );
    expect(find.text('16/12/2026'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: PersonalisationScope(
          preferences: const Personalisation(dateStyle: 'iso'),
          child: Builder(
            builder: (context) => Text(displayDate(context, '2026-12-16')),
          ),
        ),
      ),
    );
    expect(find.text('2026-12-16'), findsOneWidget);
  });
  testWidgets('language selector previews Tamil without saving', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: PersonalisationPage(
          initial: const Personalisation(),
          onSave: (_) async {
            calls++;
          },
        ),
      ),
    );
    await tester.tap(find.text('தமிழ்'));
    await tester.pumpAndSettle();
    expect(find.text('தனிப்பயனாக்கம்'), findsOneWidget);
    expect(calls, 0);
  });
  testWidgets('saved profile is passed to persistence callback', (
    tester,
  ) async {
    Personalisation? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PersonalisationPage(
                    initial: const Personalisation(),
                    onSave: (p) async {
                      result = p;
                    },
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Vikki');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Save preferences'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save preferences'));
    await tester.pumpAndSettle();
    expect(result?.name, 'Vikki');
  });
}
