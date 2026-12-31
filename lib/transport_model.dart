import 'ledger_models.dart';
import 'organiser_models.dart';

const transportKinds = [
  'Bus',
  'Train',
  'My vehicle',
  'Fuel',
  'Maintenance',
  'Reminder',
];

bool isTransport(OrganiserItem item) => item.id.startsWith('ride-');
String transportKind(OrganiserItem item) => item.title.split(' · ').first;
String transportName(OrganiserItem item) =>
    item.title.split(' · ').skip(1).join(' · ');

Map<String, String> transportFields(OrganiserItem item) {
  final fields = <String, String>{};
  for (final line in item.details.split('\n')) {
    final pos = line.indexOf(': ');
    if (pos > 0) fields[line.substring(0, pos)] = line.substring(pos + 2);
  }
  return fields;
}

String transportMoney(int paise) =>
    '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';

int? transportCost(OrganiserItem item) {
  if (!isTransport(item)) return null;
  final fields = transportFields(item);
  return switch (transportKind(item)) {
    'Bus' || 'Train' => parseNonnegative(fields['Fare'] ?? ''),
    'Fuel' || 'Maintenance' => parseNonnegative(fields['Cost'] ?? ''),
    _ => null,
  };
}

double? transportPositive(String value) {
  if (!RegExp(r'^\d{1,6}(\.\d{1,3})?$').hasMatch(value.trim())) return null;
  final n = double.tryParse(value);
  return n != null && n > 0 ? n : null;
}

double? transportEfficiency(OrganiserItem item) {
  if (transportKind(item) != 'Fuel') return null;
  final fields = transportFields(item);
  final km = transportPositive(fields['Km'] ?? '');
  final quantity = transportPositive(fields['Quantity'] ?? '');
  return km == null || quantity == null ? null : km / quantity;
}

Map<String, int> transportMonthlyCosts(
  Iterable<OrganiserItem> items,
  String month,
) {
  final totals = <String, int>{};
  for (final item in items) {
    if (!item.date.startsWith('$month-')) continue;
    final cost = transportCost(item);
    if (cost == null) continue;
    final kind = transportKind(item);
    totals[kind] = (totals[kind] ?? 0) + cost;
  }
  return totals;
}

Map<String, int> transportVehicleCosts(
  Iterable<OrganiserItem> items,
  String month,
) {
  final totals = <String, int>{};
  for (final item in items) {
    if (!item.date.startsWith('$month-')) continue;
    final cost = transportCost(item);
    if (cost == null) continue;
    final id = transportFields(item)['Vehicle ID'];
    if (id == null || id.isEmpty) continue;
    totals[id] = (totals[id] ?? 0) + cost;
  }
  return totals;
}

String _cell(String value) {
  final safe = RegExp(r'^\s*[=+@\-]|^[\t\r\n]').hasMatch(value)
      ? "'$value"
      : value;
  return '"${safe.replaceAll('"', '""')}"';
}

String transportCsv(Iterable<OrganiserItem> items) {
  final out = StringBuffer(
    'ID,Type,Name,Date,Departure time,Cost INR,Vehicle ID,Distance km,Quantity,Unit,Efficiency,Details\r\n',
  );
  for (final item in items.where(isTransport)) {
    final fields = transportFields(item);
    final cost = transportCost(item);
    out.write(
      [
        item.id,
        transportKind(item),
        transportName(item),
        item.date,
        item.time,
        cost == null ? '' : transportMoney(cost),
        fields['Vehicle ID'] ?? '',
        fields['Km'] ?? '',
        fields['Quantity'] ?? '',
        fields['Unit'] ?? '',
        transportEfficiency(item)?.toStringAsFixed(2) ?? '',
        item.details,
      ].map(_cell).join(','),
    );
    out.write('\r\n');
  }
  return out.toString();
}

/// Keep legacy records in the same Organiser schema, with no ledger posting.
OrganiserItem transportRecord({
  required String kind,
  required String name,
  required String date,
  required String time,
  required Map<String, String> fields,
  OrganiserItem? previous,
}) {
  final data = <String, String>{
    if (previous != null) ...transportFields(previous),
    ...fields,
  };
  final extra =
      previous?.details
          .split('\n')
          .where(
            (line) => line.isNotEmpty && !line.contains(': ') && line != 'Free',
          ) ??
      [];
  final details = [
    for (final entry in data.entries)
      if (entry.value.isNotEmpty) '${entry.key}: ${entry.value}',
    ...extra,
    if (['Bus', 'Train'].contains(kind) &&
        parseNonnegative(data['Fare'] ?? '') == 0)
      'Free',
  ].join('\n');
  final item = OrganiserItem(
    id: previous?.id ?? 'ride-${newId()}',
    kind: previous?.kind ?? 'Event',
    title: '$kind · $name',
    date: date,
    time: time,
    details: details,
    amount: previous?.amount ?? 0,
    anchor: DateTime.parse(date).day,
    done: previous?.done ?? false,
    marks: previous?.marks ?? const [],
  );
  return OrganiserItem.fromMap(item.toMap());
}
