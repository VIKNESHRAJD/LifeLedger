import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/personalisation.dart';
import 'package:vikneshrajd/open_accessibility.dart';

void main() {
  test('Tamil navigation and home labels have translations', () {
    const ta = Personalisation(language: 'ta');
    const en = Personalisation();
    for (final key in [
      'Today',
      'Money',
      'Library',
      'Plan',
      'You',
      'Personalise home',
      'Calendar',
      'Explore',
      'Finances',
      'Reports',
    ]) {
      expect(en.t(key), key);
      expect(ta.t(key), isNot(key));
    }
    expect(ta.t('User-authored text'), 'User-authored text');
  });
  test('Navigation switches to selected label at constrained widths', () {
    expect(compactNavigation(320, 1), isTrue);
    expect(compactNavigation(430, 2), isTrue);
    expect(compactNavigation(430, 1), isFalse);
    expect(compactNavigation(800, 2), isFalse);
  });
  test('Quick actions use single column at large text sizes', () {
    expect(stackQuickActions(320, 1, 'Adaptive', 1), isFalse);
    expect(stackQuickActions(250, 1, 'Adaptive', 1), isTrue);
    expect(stackQuickActions(430, 2, 'Adaptive', 1), isTrue);
    expect(stackQuickActions(430, 1, 'Stacked', 1), isTrue);
    expect(stackQuickActions(430, 1, 'Adaptive', 1.2), isTrue);
  });
  testWidgets('Heading is rendered without overflow at large text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: const Scaffold(
            body: SizedBox(width: 280, child: OpenHeading('Personal tools')),
          ),
        ),
      ),
    );
    expect(find.text('Personal tools'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
