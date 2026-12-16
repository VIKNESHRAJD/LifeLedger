import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/nocturne_theme.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

void main() {
  test('Dark canvas and layered surfaces are distinct', () {
    final t = Nocturne.theme(true, 'field');
    expect(t.scaffoldBackgroundColor, Nocturne.canvasDark);
    expect(t.colorScheme.surface, Nocturne.surfaceDark);
    expect(t.colorScheme.surfaceContainerHigh, Nocturne.raisedDark);
  });
  test('Body text contrast across light and dark surfaces', () {
    for (final dark in [false, true]) {
      final t = Nocturne.theme(dark, 'field');
      final s = t.colorScheme;
      for (final bg in [
        t.scaffoldBackgroundColor,
        s.surface,
        s.surfaceContainerHigh,
      ]) {
        expect(contrast(s.onSurface, bg), greaterThanOrEqualTo(4.5));
        expect(contrast(s.onSurfaceVariant, bg), greaterThanOrEqualTo(4.5));
      }
    }
  });
  test('Semantic card foreground contrast for each role', () {
    for (final dark in [false, true]) {
      for (final role in ['income', 'expense', 'plan', 'receipt', 'focus']) {
        expect(
          contrast(Nocturne.tone(dark, role), Nocturne.tint(dark, role)),
          greaterThanOrEqualTo(4.5),
          reason: '$dark $role',
        );
      }
    }
  });
  test('All four stored palette IDs retain distinct accents', () {
    for (final dark in [false, true]) {
      final colors = [
        'field',
        'ocean',
        'plum',
        'terracotta',
      ].map((p) => Nocturne.theme(dark, p).colorScheme.primary).toSet();
      expect(colors.length, 4);
    }
  });
  test('Themes are cached and brightness is not mixed', () {
    expect(
      identical(Nocturne.theme(true, 'field'), Nocturne.theme(true, 'field')),
      isTrue,
    );
    expect(Nocturne.theme(false, 'field').brightness, Brightness.light);
    expect(Nocturne.theme(true, 'field').brightness, Brightness.dark);
  });
  test('Heatmap labels pick legible black or white', () {
    for (final dark in [false, true]) {
      for (var i = 0; i <= 100; i++) {
        final c = Color.lerp(
          Nocturne.tint(dark, 'focus'),
          Nocturne.tone(dark, 'expense'),
          i / 100,
        )!;
        expect(contrast(Nocturne.legibleText(c), c), greaterThanOrEqualTo(4.5));
      }
    }
  });
  testWidgets('Workspace link supports tapping in dark mode', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: Nocturne.theme(true, 'field'),
        home: Scaffold(
          body: NocturneLink(
            title: 'Reporting Studio',
            subtitle: 'Reports',
            role: 'focus',
            icon: Icons.bar_chart,
            onTap: () => calls++,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Reporting Studio'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Workspace link wraps on narrow layouts', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: Nocturne.theme(false, 'field'),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: NocturneLink(
                title: 'Life / Organiser',
                subtitle: 'Tasks, bills and reminders across the current month',
                role: 'plan',
                icon: Icons.calendar_today,
                onTap: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
