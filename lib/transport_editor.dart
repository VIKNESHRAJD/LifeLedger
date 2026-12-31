import 'package:material_ui/material_ui.dart';

import 'ledger_models.dart';
import 'organiser_models.dart';
import 'transport_model.dart';
import 'transport_appearance.dart';

class TransportEditor extends StatefulWidget {
  const TransportEditor({
    super.key,
    required this.kind,
    required this.day,
    this.appearance = TransportAppearance.system,
    this.existing,
    this.reuse = false,
    this.vehicles = const [],
  });
  final TransportAppearance appearance;
  final String kind;
  final DateTime day;
  final OrganiserItem? existing;
  final bool reuse;
  final List<OrganiserItem> vehicles;
  @override
  State<TransportEditor> createState() => _TransportEditorState();
}

class _TransportEditorState extends State<TransportEditor> {
  final form = GlobalKey<FormState>();
  final values = <String, String>{};
  late DateTime date;
  String time = '', arrival = '';
  String get kind => widget.kind;
  bool get route => kind == 'Bus' || kind == 'Train';
  String? get standardUnit => switch (values['Fuel type'] ?? 'Petrol') {
    'Petrol' || 'Diesel' => 'L',
    'CNG' => 'kg',
    'EV' => 'kWh',
    _ => null,
  };
  @override
  void initState() {
    super.initState();
    date = widget.day;
    final old = widget.existing;
    if (old != null) {
      values.addAll(transportFields(old));
      values['Name'] = transportName(old);
      time = old.time;
      arrival = values['Arrival'] ?? '';
      if (!widget.reuse) date = DateTime.parse(old.date);
    }
  }

  Widget section(String title, List<Widget> children) => TransportGlass(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Builder(
            builder: (context) =>
                Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: 16),
          for (final child in children)
            Padding(padding: const EdgeInsets.only(bottom: 14), child: child),
        ],
      ),
    ),
  );

  Widget field(
    String key, {
    String? label,
    bool optional = false,
    String? initial,
    String? type,
  }) => TextFormField(
    key: ValueKey('transport-field-$key'),
    initialValue: values[key] ?? initial,
    maxLength: key == 'Notes' ? 240 : 90,
    maxLines: key == 'Notes' ? 3 : 1,
    keyboardType: type == 'money' || type == 'positive'
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    decoration: InputDecoration(
      labelText: label ?? key,
      border: const OutlineInputBorder(),
      counterText: '',
    ),
    onSaved: (v) => values[key] = v!.trim().replaceAll(RegExp(r'[\r\n]+'), ' '),
    validator: (v) {
      final s = v!.trim();
      if (s.isEmpty) return optional ? null : 'Required';
      if (type == 'money' && parseNonnegative(s) == null) {
        return 'Enter a valid rupee amount';
      }
      if (type == 'positive' && transportPositive(s) == null) {
        return 'Enter a positive number';
      }
      if (type == 'date' &&
          (DateTime.tryParse(s) == null || dateKey(DateTime.parse(s)) != s)) {
        return 'Use YYYY-MM-DD';
      }
      return null;
    },
  );

  Widget choice(String key, List<String> options) {
    final old = values[key];
    final choices = [
      ...options,
      if (old != null && old.isNotEmpty && !options.contains(old)) old,
    ];
    return DropdownButtonFormField<String>(
      key: ValueKey('transport-choice-$key'),
      initialValue: choices.contains(old) ? old : choices.first,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: key,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final option in choices)
          DropdownMenuItem(
            value: option,
            child: Text(option, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() => values[key] = v!),
      onSaved: (v) => values[key] = v!,
    );
  }

  Widget vehicleChoice() {
    final old = values['Vehicle ID'] ?? '';
    final names = {for (final e in widget.vehicles) e.id: transportName(e)};
    return DropdownButtonFormField<String>(
      initialValue: old,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Linked vehicle',
        border: OutlineInputBorder(),
      ),
      items: [
        const DropdownMenuItem(value: '', child: Text('No vehicle')),
        for (final e in names.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
        if (old.isNotEmpty && !names.containsKey(old))
          DropdownMenuItem(
            value: old,
            child: const Text('Previously linked vehicle'),
          ),
      ],
      onChanged: (v) => setState(() => values['Vehicle ID'] = v ?? ''),
      onSaved: (v) {
        values['Vehicle ID'] = v ?? '';
        values['Vehicle name'] = (v == null || v.isEmpty)
            ? ''
            : names[v] ?? values['Vehicle name'] ?? '';
      },
    );
  }

  Future<void> pickTime(bool isArrival) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) => Theme(
        data: TransportTheme.resolve(Theme.of(this.context), widget.appearance),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final result =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (isArrival) {
        arrival = result;
      } else {
        time = result;
      }
    });
  }

  void submit() {
    final errors = form.currentState!.validateGranularly();
    if (errors.isNotEmpty) {
      FocusScope.of(context).unfocus();
      Scrollable.ensureVisible(
        errors.first.context,
        duration: const Duration(milliseconds: 250),
        alignment: 0.15,
      );
      return;
    }
    form.currentState!.save();
    final name = values.remove('Name')!;
    if (route) values['Arrival'] = arrival;
    if (kind == 'Fuel' && standardUnit != null) values['Unit'] = standardUnit!;
    try {
      Navigator.pop(
        context,
        transportRecord(
          kind: kind,
          name: name,
          date: dateKey(date),
          time: time,
          fields: values,
          previous: widget.reuse ? null : widget.existing,
        ),
      );
    } on FormatException catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid record. Please check the fields.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: TransportTheme.resolve(Theme.of(context), widget.appearance),
    child: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: Text(
            '${widget.existing == null || widget.reuse ? 'Add' : 'Edit'} $kind',
          ),
        ),
        body: TransportBackdrop(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Form(
                  key: form,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        section(route ? 'Route details' : 'Record details', [
                          field(
                            'Name',
                            label: switch (kind) {
                              'Bus' => 'Bus / route name',
                              'Train' => 'Train name',
                              'My vehicle' => 'Vehicle name',
                              'Fuel' => 'Fuel / charging entry',
                              'Maintenance' => 'Service or renewal name',
                              _ => 'Reminder name',
                            },
                          ),
                          if (route) ...[
                            field(
                              kind == 'Train' ? 'Train number' : 'Bus number',
                              optional: kind == 'Bus',
                            ),
                            field('From'),
                            field('To'),
                            field('Stages', optional: true),
                            if (kind == 'Train')
                              choice('Class', [
                                'Unspecified',
                                'General',
                                'Sleeper',
                                'AC 3 Tier',
                                'AC 2 Tier',
                                'AC First Class',
                                'Chair Car',
                                'Other',
                              ]),
                            choice('Journey type', ['One way', 'Round trip']),
                          ],
                          if (kind == 'My vehicle') ...[
                            choice('Vehicle', [
                              'Bike',
                              'Scooter',
                              'Car',
                              'EV',
                              'Other',
                            ]),
                            choice('Power', [
                              'Petrol',
                              'Diesel',
                              'EV',
                              'CNG',
                              'Hybrid',
                              'Other',
                            ]),
                            field('Vehicle number'),
                            field('Mileage', optional: true, type: 'positive'),
                            field(
                              'Last service date',
                              optional: true,
                              type: 'date',
                            ),
                            field(
                              'Oil change date',
                              optional: true,
                              type: 'date',
                            ),
                          ],
                          if (kind == 'Fuel' ||
                              kind == 'Maintenance' ||
                              kind == 'Reminder')
                            vehicleChoice(),
                          if (kind == 'Maintenance')
                            choice('Service type', [
                              'Service',
                              'Oil change',
                              'Insurance',
                              'Registration',
                              'Inspection',
                              'Other',
                            ]),
                        ]),
                        if (route || kind == 'Fuel' || kind == 'Maintenance')
                          section('Cost & distance', [
                            if (route) ...[
                              field(
                                'Fare',
                                label: 'Total fare (₹)',
                                initial: '0',
                                type: 'money',
                              ),
                              const Text('Enter 0 for free travel.'),
                            ],
                            if (kind == 'Fuel' || kind == 'Maintenance')
                              field(
                                'Cost',
                                label: 'Cost (₹)',
                                initial: '0',
                                type: 'money',
                              ),
                            if (route || kind == 'Fuel')
                              field(
                                'Km',
                                label: 'Distance (km)',
                                optional: true,
                                type: 'positive',
                              ),
                            if (kind == 'Fuel') ...[
                              choice('Fuel type', [
                                'Petrol',
                                'Diesel',
                                'CNG',
                                'EV',
                                'Other',
                              ]),
                              if (standardUnit == null)
                                choice('Unit', ['L', 'kg', 'kWh'])
                              else
                                Text('Fuel unit: $standardUnit'),
                              field(
                                'Quantity',
                                label: standardUnit == null
                                    ? 'Quantity'
                                    : 'Quantity ($standardUnit)',
                                type: 'positive',
                              ),
                            ],
                          ]),
                        section('Schedule', [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_month),
                            label: Text(
                              '${kind == 'My vehicle' ? 'Next service' : 'Date'}: ${dateKey(date)}',
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: date,
                                firstDate: DateTime(1900),
                                lastDate: DateTime(2100, 12, 31),
                              );
                              if (mounted && picked != null) {
                                setState(() => date = picked);
                              }
                            },
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.schedule),
                            label: Text(
                              time.isEmpty
                                  ? (route
                                        ? 'Departure time (optional)'
                                        : 'Choose time (optional)')
                                  : time,
                            ),
                            onPressed: () => pickTime(false),
                          ),
                          if (time.isNotEmpty)
                            TextButton(
                              onPressed: () => setState(() => time = ''),
                              child: const Text('Clear time'),
                            ),
                          if (route) ...[
                            OutlinedButton.icon(
                              icon: const Icon(Icons.schedule),
                              label: Text(
                                arrival.isEmpty
                                    ? 'Arrival time (optional)'
                                    : 'Arrival: $arrival',
                              ),
                              onPressed: () => pickTime(true),
                            ),
                            if (arrival.isNotEmpty)
                              TextButton(
                                onPressed: () => setState(() => arrival = ''),
                                child: const Text('Clear arrival'),
                              ),
                            const Text(
                              'Use total trip fare for round trips. Times are local; overnight arrivals are allowed.',
                            ),
                          ],
                          field('Notes', optional: true),
                        ]),
                        FilledButton(
                          onPressed: submit,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          child: const Text('Save to agenda'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
