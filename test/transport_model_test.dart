import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/organiser_models.dart';
import 'package:vikneshrajd/transport_model.dart';

const oldBus = OrganiserItem(
  id: 'ride-old',
  kind: 'Event',
  title: 'Bus · Route 3',
  date: '2027-01-05',
  time: '08:15',
  done: true,
  details: 'From: A\nTo: B\nFare: 12.25\nCustom field: keep\nImported note',
);

OrganiserItem sample(
  String kind,
  Map<String, String> fields, {
  String date = '2027-01-06',
}) => transportRecord(
  kind: kind,
  name: 'Example',
  date: date,
  time: '',
  fields: fields,
);

void main() {
  test(
    'legacy fare, unknown fields and identity survive editing and roundtrip',
    () {
      expect(transportCost(oldBus), 1225);
      final edited = transportRecord(
        kind: 'Bus',
        name: 'Route 3',
        date: oldBus.date,
        time: oldBus.time,
        fields: {'Fare': '0'},
        previous: oldBus,
      );
      expect(edited.id, oldBus.id);
      expect(edited.done, isTrue);
      expect(edited.amount, 0);
      expect(edited.details, contains('Custom field: keep'));
      expect(edited.details, contains('Imported note'));
      expect(edited.details, contains('Free'));
      expect(OrganiserItem.fromMap(edited.toMap()).toMap(), edited.toMap());
      expect(transportCost(edited), 0);
    },
  );

  test(
    'monthly costs include only transport, exact paise and selected month',
    () {
      final fuel = sample('Fuel', {
        'Cost': '200.10',
        'Km': '100',
        'Quantity': '4',
        'Unit': 'L',
        'Vehicle ID': 'ride-bike',
      });
      final repair = sample('Maintenance', {
        'Cost': '30.05',
        'Vehicle ID': 'ride-bike',
      });
      final future = sample('Train', {'Fare': '100'}, date: '2027-02-01');
      const unrelated = OrganiserItem(
        id: 'plan-bill',
        kind: 'Bill',
        title: 'Bus · Fake',
        date: '2027-01-01',
        details: 'Fare: 999',
        amount: 99900,
      );
      final rows = [oldBus, fuel, repair, future, unrelated];
      expect(transportMonthlyCosts(rows, '2027-01'), {
        'Bus': 1225,
        'Fuel': 20010,
        'Maintenance': 3005,
      });
      expect(transportVehicleCosts(rows, '2027-01'), {'ride-bike': 23015});
      expect(transportEfficiency(fuel), 25);
      expect(
        transportEfficiency(sample('Fuel', {'Quantity': '0', 'Km': '100'})),
        isNull,
      );
      expect(transportCost(unrelated), isNull);
    },
  );

  test('CSV escapes commas, quotes, line breaks and formula-like values', () {
    final e = transportRecord(
      kind: 'Bus',
      name: '=SUM(1,2)',
      date: '2027-01-01',
      time: '',
      fields: {'Fare': '1.01', 'Notes': 'a "quote", with comma'},
    );
    final csv = transportCsv([e]);
    expect(csv, contains('"\'=SUM(1,2)"'));
    expect(csv, contains('"1.01"'));
    expect(csv, contains('a ""quote"", with comma'));
    expect(csv, contains('Fare: 1.01\nNotes:'));
    expect(csv.endsWith('\r\n'), isTrue);
  });

  test('reuse generates a distinct ID and does not post money', () {
    final a = sample('Train', {'Fare': '20'});
    final b = sample('Train', transportFields(a));
    expect(a.id, isNot(b.id));
    expect(a.amount, 0);
    expect(b.amount, 0);
    expect(transportPositive('1.125'), 1.125);
    expect(transportPositive('0'), isNull);
    expect(transportPositive('NaN'), isNull);
  });
}
