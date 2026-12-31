/// Structured renewal duration encoded as a line in the existing Organiser
/// details field. The SQLite schema and snapshot format remain unchanged.
class SubscriptionCycle {
  final int count;
  final bool months;
  const SubscriptionCycle._(this.count, this.months);

  factory SubscriptionCycle(int count, {required bool months}) {
    if (count < 1 || count > (months ? 120 : 3650)) {
      throw const FormatException('Invalid subscription duration');
    }
    return SubscriptionCycle._(count, months);
  }

  String get label =>
      '$count ${months ? (count == 1 ? 'month' : 'months') : (count == 1 ? 'day' : 'days')}';
  String get metadata => 'Cycle: $label';

  static SubscriptionCycle? tryParse(String value) {
    final match = RegExp(
      r'^(\d{1,4}) (day|days|month|months)$',
      caseSensitive: false,
    ).firstMatch(value.trim());
    if (match == null) return null;
    try {
      return SubscriptionCycle(
        int.parse(match[1]!),
        months: match[2]!.toLowerCase().startsWith('month'),
      );
    } on FormatException {
      return null;
    }
  }

  static SubscriptionCycle? fromDetails(String details) {
    final lines = details
        .split('\n')
        .where((line) => line.startsWith('Cycle: '))
        .toList();
    return lines.length == 1 ? tryParse(lines.single.substring(7)) : null;
  }

  /// Preserve month-end billing anchors (e.g. Jan 31 -> Feb 28 -> Mar 31).
  /// Day cycles use UTC calendar arithmetic to avoid daylight-saving shifts.
  String advance(String current, int anchor) {
    final date = DateTime.tryParse(current);
    if (date == null ||
        date.toIso8601String().substring(0, 10) != current ||
        anchor < 1 ||
        anchor > 31) {
      throw const FormatException('Invalid subscription date');
    }
    final next = months
        ? DateTime.utc(
            date.year,
            date.month + count,
            (anchor < DateTime.utc(date.year, date.month + count + 1, 0).day
                ? anchor
                : DateTime.utc(date.year, date.month + count + 1, 0).day),
          )
        : DateTime.utc(date.year, date.month, date.day + count);
    if (next.year > 9999) {
      throw const FormatException('Renewal exceeds supported date');
    }
    return next.toIso8601String().substring(0, 10);
  }
}
