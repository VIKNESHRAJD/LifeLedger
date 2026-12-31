import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/finance_studio_model.dart';
import 'package:vikneshrajd/personalisation.dart';

void main() {
  test('Name stays local and follows the time of day', () {
    const p = Personalisation(name: 'Vikki');
    expect(p.greeting(DateTime(2026, 12, 31, 18)), 'Good evening, Vikki');
  });
  test('Zero fare is distinct from a zero ledger transaction', () {
    expect(parseNonnegative('0.00'), 0);
    expect(parsePaise('0.00'), isNull);
    expect(parseNonnegative('1.001'), isNull);
  });
  test('Transport and subscription entries round trip in Organiser', () {
    for (final item in [
      const OrganiserItem(
        id: 'ride-test',
        kind: 'Event',
        title: 'Bus · Route 3',
        date: '2027-01-02',
        time: '08:30',
        details: 'Fare: 0\nFree',
      ),
      const OrganiserItem(
        id: 'plan-test',
        kind: 'Bill',
        title: 'Streaming · Fictional',
        date: '2027-01-02',
        amount: 49950,
      ),
    ]) {
      expect(OrganiserItem.fromMap(item.toMap()).toMap(), item.toMap());
    }
  });
  test('CSV separates debits and credits without rounding', () {
    final lines = studioCsv([
      for (final income in [false, true])
        Entry(
          title: 'Example',
          category: 'Other',
          date: '2027-01-02',
          paise: 101,
          income: income,
        ),
    ], {}).trim().split('\n');
    expect(lines[1].trim(), endsWith(',1.01,1.01,'));
    expect(lines[2].trim(), endsWith(',1.01,,1.01'));
  });
}
