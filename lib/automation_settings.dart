const backupFrequencies = ['off', 'daily', 'weekly', 'monthly'];

class AutomationSettings {
  final bool due;
  final String frequency;
  final int hour;
  const AutomationSettings({
    this.due = false,
    this.frequency = 'off',
    this.hour = 9,
  });

  factory AutomationSettings.fromMap(Map<Object?, Object?> map) {
    final frequency = map['frequency'];
    final hour = map['hour'];
    return AutomationSettings(
      due: map['due'] == true,
      frequency: frequency is String && backupFrequencies.contains(frequency)
          ? frequency
          : 'off',
      hour: hour is int && hour >= 0 && hour <= 23 ? hour : 9,
    );
  }

  bool get active => due || frequency != 'off';
  Map<String, Object> toMap() {
    if (!backupFrequencies.contains(frequency) || hour < 0 || hour > 23) {
      throw const FormatException('Invalid automation schedule');
    }
    return {'due': due, 'frequency': frequency, 'hour': hour};
  }
}

DateTime? automationTimestamp(Object? value) =>
    value is int && value > 0 && value <= 8640000000000000
    ? DateTime.fromMillisecondsSinceEpoch(value)
    : null;

String automationHour(int hour) => '${hour.toString().padLeft(2, '0')}:00';
