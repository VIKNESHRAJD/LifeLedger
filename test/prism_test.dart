import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/prism_style.dart';

void main() {
  test('Dashboard customisation persists order and all style controls', () {
    final p = const PrismStyle()
        .move(0, 4)
        .copyWith(
          hidden: {'agenda'},
          layout: 'Compact',
          material: 'Crystal',
          font: 'Serif',
          icons: 'Rounded',
          textScale: 1.2,
          motion: false,
          haptics: false,
        );
    final restored = PrismStyle.decode(p.encode());
    expect(restored.order, ['agenda', 'progress', 'tools', 'actions']);
    expect(restored.visible(reminders: true), ['progress', 'tools', 'actions']);
    expect(restored.layout, 'Compact');
    expect(restored.material, 'Crystal');
    expect(restored.font, 'Serif');
    expect(restored.icons, 'Rounded');
    expect(restored.textScale, 1.2);
    expect(restored.motion, isFalse);
    expect(restored.haptics, isFalse);
  });
  test('Adjusted reorder destination works in both directions', () {
    const original = PrismStyle();
    final moved = original.moveItem(0, 3);
    expect(moved.order, ['agenda', 'progress', 'tools', 'actions']);
    expect(moved.moveItem(3, 0).order, original.order);
    expect(original.moveItem(1, 1).order, original.order);
    expect(original.moveItem(0, 1).order, [
      'agenda',
      'actions',
      'progress',
      'tools',
    ]);
  });

  test('Legacy reminder preference still controls agenda visibility', () {
    expect(const PrismStyle().visible(reminders: false), [
      'actions',
      'progress',
      'tools',
    ]);
  });
  test('Invalid or newer card identifiers are normalised safely', () {
    final p = PrismStyle.decode(
      jsonEncode({
        'version': 1,
        'order': ['progress', 'unknown', 'progress'],
        'hidden': ['unknown'],
        'layout': 'unknown',
        'textScale': 9,
      }),
    );
    expect(p.order, ['progress', 'actions', 'agenda', 'tools']);
    expect(p.hidden, isEmpty);
    expect(p.layout, 'Adaptive');
    expect(p.textScale, 1.2);
    expect(() => PrismStyle.decode('{"version":9}'), throwsFormatException);
  });
  testWidgets('Reduced motion preference produces no transition duration', (
    tester,
  ) async {
    final old = PrismAppearance.style.value;
    addTearDown(() => PrismAppearance.style.value = old);
    PrismAppearance.style.value = const PrismStyle(motion: false);
    late Duration duration;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            duration = PrismAppearance.duration(c, 180);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(duration, Duration.zero);
  });
}
