import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/automation_settings.dart';

void main() {
  test('Automation defaults off', () {
    expect(const AutomationSettings().active, isFalse);
  });
  test('Due review activates scheduling', () {
    expect(const AutomationSettings(due: true).active, isTrue);
  });
  test('Monthly reminder activates scheduling', () {
    expect(const AutomationSettings(frequency: 'monthly').active, isTrue);
  });
  test('Settings round trip', () {
    final s = AutomationSettings.fromMap(
      const AutomationSettings(
        due: true,
        frequency: 'weekly',
        hour: 18,
      ).toMap(),
    );
    expect(s.toMap(), {'due': true, 'frequency': 'weekly', 'hour': 18});
  });
  test('Unknown native values safely default', () {
    final s = AutomationSettings.fromMap({
      'due': 1,
      'frequency': 'bad',
      'hour': 25,
    });
    expect(s.toMap(), const AutomationSettings().toMap());
  });
  test('Invalid config cannot be sent', () {
    expect(
      () => const AutomationSettings(hour: 24).toMap(),
      throwsFormatException,
    );
    expect(
      () => const AutomationSettings(frequency: 'yearly').toMap(),
      throwsFormatException,
    );
  });
  test('Timestamp zero and invalid values absent', () {
    expect(automationTimestamp(0), isNull);
    expect(automationTimestamp('bad'), isNull);
    expect(automationTimestamp(1000)?.millisecondsSinceEpoch, 1000);
  });
  test('Hour labels padded', () {
    expect(automationHour(0), '00:00');
    expect(automationHour(23), '23:00');
  });
}
