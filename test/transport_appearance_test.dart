import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/transport_appearance.dart';
import 'package:vikneshrajd/transport_editor.dart';

void main() {
  test('System follows LifeLedger, explicit modes override it', () {
    final light = ThemeData(brightness: Brightness.light);
    final dark = ThemeData(brightness: Brightness.dark);
    expect(
      TransportTheme.resolve(light, TransportAppearance.system).brightness,
      Brightness.light,
    );
    expect(
      TransportTheme.resolve(dark, TransportAppearance.system).brightness,
      Brightness.dark,
    );
    final night = TransportTheme.resolve(light, TransportAppearance.dark);
    final sky = TransportTheme.resolve(dark, TransportAppearance.light);
    expect(night.scaffoldBackgroundColor, const Color(0xFF050B1C));
    expect(sky.scaffoldBackgroundColor, const Color(0xFFE7F1FF));
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    for (final theme in [night, sky]) {
      final fg = theme.colorScheme.onSurface.computeLuminance();
      final bg = theme.colorScheme.surface.computeLuminance();
      final ratio = fg > bg ? (fg + .05) / (bg + .05) : (bg + .05) / (fg + .05);
      expect(ratio, greaterThan(4.5));
    }
  });

  test(
    'Appearance preference persists separately and handles invalid data',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'transport-appearance-',
      );
      try {
        final file = File('${dir.path}/transport-appearance-v1.txt');
        final repo = TransportAppearanceStore(file);
        expect(await repo.read(), TransportAppearance.system);
        await repo.save(TransportAppearance.dark);
        expect(
          await TransportAppearanceStore(file).read(),
          TransportAppearance.dark,
        );
        await repo.save(TransportAppearance.light);
        expect(await repo.read(), TransportAppearance.light);
        await file.writeAsString('unknown');
        expect(await repo.read(), TransportAppearance.system);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );

  for (final mode in [TransportAppearance.dark, TransportAppearance.light]) {
    testWidgets('${mode.label} applies to transport editor', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 690));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: mode == TransportAppearance.dark
                ? Brightness.light
                : Brightness.dark,
          ),
          home: TransportEditor(
            kind: 'Train',
            day: DateTime(2027, 1, 1),
            appearance: mode,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final formContext = tester.element(
        find.byKey(const ValueKey('transport-field-Name')),
      );
      expect(
        Theme.of(formContext).brightness,
        mode == TransportAppearance.dark ? Brightness.dark : Brightness.light,
      );
      expect(find.byType(TransportBackdrop), findsOneWidget);
      expect(find.byType(TransportGlass), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Save to agenda'),
        180,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 40,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
