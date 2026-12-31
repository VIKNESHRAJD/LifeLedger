import 'package:material_ui/material_ui.dart';

import 'ledger_data.dart';
import 'transport_page.dart';

const planTypes = {
  'Bus': Icons.directions_bus_outlined,
  'Train': Icons.train_outlined,
  'My vehicle': Icons.directions_car_outlined,
  'Reminder': Icons.notifications_outlined,
  'Phone recharge': Icons.phone_android,
  'Fibre': Icons.wifi,
  'Streaming': Icons.live_tv,
};

class PlansPage extends StatefulWidget {
  final LedgerStore store;
  final bool travel;
  const PlansPage({super.key, required this.store, required this.travel});
  @override
  State<PlansPage> createState() => _PlansState();
}

class _PlansState extends State<PlansPage> {
  DateTime day = DateTime.now();
  bool all = true;
  String get prefix => widget.travel ? 'ride-' : 'plan-';
  Future<void> add(String kind, [OrganiserItem? copy]) async {
    final result = await Navigator.push<OrganiserItem>(
      context,
      MaterialPageRoute(builder: (_) => _PlanEditor(kind, day, prefix, copy)),
    );
    if (result == null || !mounted) return;
    try {
      await widget.store.saveOrganiser(result);
      if (mounted) {
        setState(() {
          day = DateTime.parse(result.date);
          all = false;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save. Check the organiser before retrying.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.travel) return TransportPage(store: widget.store);
    final travel = widget.travel;
    final kinds = travel ? planTypes.keys.take(4) : planTypes.keys.skip(4);
    final theme = Theme.of(context);
    return Theme(
      data: travel
          ? theme.copyWith(
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xff1478ed),
                brightness: theme.brightness,
              ),
            )
          : theme,
      child: Scaffold(
        appBar: AppBar(title: Text(travel ? 'Transport' : 'Subscriptions')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: widget.store,
            builder: (context, _) {
              final records =
                  widget.store.organiser
                      .where((e) => e.id.startsWith(prefix))
                      .toList()
                    ..sort(
                      (a, b) =>
                          '${a.date}${a.time}'.compareTo('${b.date}${b.time}'),
                    );
              final marks = records.map((e) => e.date).toSet();
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: LinearGradient(
                        colors: travel
                            ? const [Color(0xff061a48), Color(0xff095ac3)]
                            : const [Color(0xff362455), Color(0xff704192)],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          travel ? 'Journeys & service' : 'Upcoming renewals',
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final kind in kinds)
                              FilledButton.tonalIcon(
                                onPressed: () => add(kind),
                                icon: Icon(planTypes[kind]),
                                label: Text(kind),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Saved in Organiser. Dates appear in your agenda. No automatic payments or charges.',
                  ),
                  if (travel)
                    Card(
                      child: CalendarDatePicker(
                        key: ValueKey(dateKey(day)),
                        initialDate: day,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(2100, 12, 31),
                        onDateChanged: (d) => setState(() {
                          day = d;
                          all = false;
                        }),
                      ),
                    ),
                  Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('All dates'),
                        selected: all,
                        onSelected: (_) => setState(() => all = true),
                      ),
                      for (final m in marks)
                        ChoiceChip(
                          label: Text(m),
                          selected: !all && m == dateKey(day),
                          onSelected: (_) => setState(() {
                            day = DateTime.parse(m);
                            all = false;
                          }),
                        ),
                    ],
                  ),
                  if (!records.any((e) => all || e.date == dateKey(day)))
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('No plans for this view.'),
                    ),
                  for (final item in records.where(
                    (e) => all || e.date == dateKey(day),
                  ))
                    Card(
                      child: ListTile(
                        leading: Icon(
                          planTypes[item.title.split(' · ').first] ??
                              Icons.event,
                        ),
                        title: Text(item.title),
                        subtitle: Text(
                          '${item.date} ${item.time}\n${item.details}${travel ? "" : "\n₹${item.amount ~/ 100}.${(item.amount % 100).toString().padLeft(2, "0")}"}',
                        ),
                        trailing:
                            [
                              'Bus',
                              'Train',
                            ].contains(item.title.split(' · ').first)
                            ? IconButton(
                                tooltip: 'Reuse route',
                                icon: const Icon(Icons.repeat),
                                onPressed: () =>
                                    add(item.title.split(' · ').first, item),
                              )
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PlanEditor extends StatefulWidget {
  final String kind, prefix;
  final DateTime day;
  final OrganiserItem? copy;
  const _PlanEditor(this.kind, this.day, this.prefix, this.copy);
  @override
  State<_PlanEditor> createState() => _PlanForm();
}

class _PlanForm extends State<_PlanEditor> {
  final form = GlobalKey<FormState>();
  final fields = <String, String>{};
  late DateTime date = widget.day;
  String time = '';
  String get kind => widget.kind;
  bool get route => kind == 'Bus' || kind == 'Train';
  bool get sub => widget.prefix == 'plan-';
  @override
  void initState() {
    super.initState();
    final old = widget.copy;
    if (old != null) {
      fields['Name'] = old.title.split(' · ').skip(1).join(' · ');
      time = old.time;
      for (final line in old.details.split('\n')) {
        final pos = line.indexOf(': ');
        if (pos > 0) fields[line.substring(0, pos)] = line.substring(pos + 2);
      }
    }
  }

  Widget field(
    String key, {
    bool optional = false,
    String? label,
    String? initial,
  }) => TextFormField(
    initialValue: fields[key] ?? initial,
    maxLength: 90,
    decoration: InputDecoration(labelText: label ?? key, counterText: ''),
    onSaved: (v) => fields[key] = v!.trim(),
    validator: (v) {
      final value = v!.trim();
      if (value.isEmpty) return optional ? null : 'Required';
      if (key == 'Fare' || key == 'Amount') {
        return (route ? parseNonnegative(value) : parsePaise(value)) == null
            ? 'Enter rupees with up to two decimals'
            : null;
      }
      if (key == 'Km' || key == 'Mileage') {
        return RegExp(r'^\d{1,6}(\.\d{1,2})?$').hasMatch(value)
            ? null
            : 'Enter a positive distance';
      }
      if (key.endsWith('date')) {
        final d = DateTime.tryParse(value);
        if (d == null || dateKey(d) != value) return 'Use YYYY-MM-DD';
      }
      return null;
    },
  );
  Widget choice(String key, List<String> options) =>
      DropdownButtonFormField<String>(
        initialValue: options.first,
        decoration: InputDecoration(labelText: key),
        items: [
          for (final s in options) DropdownMenuItem(value: s, child: Text(s)),
        ],
        onChanged: (_) {},
        onSaved: (v) => fields[key] = v!,
      );
  void submit() {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    final amount = sub ? parsePaise(fields['Amount']!)! : 0;
    final details = [
      for (final e in fields.entries)
        if (e.key != 'Name' && e.key != 'Amount' && e.value.isNotEmpty)
          '${e.key}: ${e.value}',
      if (route && parseNonnegative(fields['Fare']!) == 0) 'Free',
    ].join('\n');
    Navigator.pop(
      context,
      OrganiserItem(
        id: widget.prefix + newId(),
        kind: sub ? 'Bill' : 'Event',
        title: '$kind · ${fields["Name"]}',
        details: details,
        date: dateKey(date),
        time: time,
        amount: amount,
        anchor: date.day,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(kind)),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (kind == 'Phone recharge' || kind == 'Fibre')
              choice('Provider', ['Jio', 'Airtel', 'BSNL', 'Vi', 'Other']),
            field(
              'Name',
              label: switch (kind) {
                'Train' => 'Train name',
                'Bus' => 'Bus name or local route',
                'Streaming' => 'OTT platform',
                'My vehicle' => 'Vehicle name',
                _ => 'Name',
              },
            ),
            if (sub) ...[
              field('Amount', label: 'Amount (₹)'),
              field('Duration', label: 'Duration (e.g. 28 days)'),
            ],
            if (route) ...[
              if (kind == 'Train') field('Train number'),
              field('From'),
              field('To'),
              field('Stages', optional: true),
              field('Km', optional: true),
              field('Fare', initial: '0', label: 'Fare (₹) · 0 is free'),
            ],
            if (kind == 'My vehicle') ...[
              choice('Vehicle', ['Bike', 'Car', 'Other']),
              choice('Power', ['Petrol', 'Diesel', 'EV', 'CNG', 'Hybrid']),
              field('Vehicle number'),
              field('Mileage', optional: true),
              field('Last service date', optional: true),
              field('Oil change date', optional: true),
            ],
            field('Notes', optional: true),
            ListTile(
              leading: const Icon(Icons.calendar_month),
              title: Text(
                sub
                    ? 'Renewal date'
                    : kind == 'My vehicle'
                    ? 'Next service date'
                    : 'Date',
              ),
              subtitle: Text(dateKey(date)),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2100, 12, 31),
                );
                if (mounted && d != null) setState(() => date = d);
              },
            ),
            ListTile(
              leading: const Icon(Icons.schedule),
              title: Text(time.isEmpty ? 'Choose time' : time),
              onTap: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.now(),
                );
                if (mounted && t != null) {
                  setState(
                    () => time =
                        '${t.hour.toString().padLeft(2, "0")}:${t.minute.toString().padLeft(2, "0")}',
                  );
                }
              },
            ),
            FilledButton(
              onPressed: submit,
              child: const Text('Save to agenda'),
            ),
          ],
        ),
      ),
    ),
  );
}
