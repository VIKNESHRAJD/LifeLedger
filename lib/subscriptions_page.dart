import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'finance_studio_model.dart';
import 'ledger_data.dart';
import 'ledger_export.dart';
import 'subscription_cycle.dart';

const _types = {
  'Phone recharge': Icons.phone_android,
  'Fibre': Icons.wifi,
  'Streaming': Icons.live_tv,
};
const _providers = ['Jio', 'Airtel', 'BSNL', 'Vi', 'Other'];

String _kind(OrganiserItem row) => row.title.split(' · ').first;
String _name(OrganiserItem row) => row.title.split(' · ').skip(1).join(' · ');
Map<String, String> _details(String text) {
  final result = <String, String>{};
  for (final line in text.split('\n')) {
    final split = line.indexOf(': ');
    if (split > 0) result[line.substring(0, split)] = line.substring(split + 2);
  }
  return result;
}

class SubscriptionsPage extends StatefulWidget {
  final LedgerStore store;
  const SubscriptionsPage({super.key, required this.store});
  @override
  State<SubscriptionsPage> createState() => _SubscriptionsState();
}

class _SubscriptionsState extends State<SubscriptionsPage> {
  bool busy = false;
  String filter = 'All';
  String get today => dateKey(DateTime.now());
  List<OrganiserItem> get records =>
      widget.store.organiser
          .where(
            (r) =>
                r.id.startsWith('plan-') &&
                ['Subscription', 'Bill'].contains(r.kind),
          )
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } on FormatException catch (e) {
      notice(e.message);
    } catch (_) {
      notice(
        'Could not complete. Reopen Subscriptions and check the saved records.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(String title, String text, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> edit(String kind, [OrganiserItem? existing]) async {
    final item = await Navigator.push<OrganiserItem>(
      context,
      MaterialPageRoute(
        builder: (_) => SubscriptionEditor(kind: kind, existing: existing),
      ),
    );
    if (item == null || !mounted) return;
    await run(() async {
      await widget.store.saveOrganiser(item);
      if (mounted) setState(() => filter = 'All');
    });
  }

  Future<void> renew(OrganiserItem item) async => run(() async {
    final updated = item.renew(today);
    if (!await confirm(
          'Confirm renewal?',
          'Change the next due date from ${item.date} to ${updated.date}? No expense or payment is recorded.',
          'Renew',
        ) ||
        !mounted) {
      return;
    }
    final current = records.where((r) => r.id == item.id);
    if (current.isEmpty ||
        current.first.date != item.date ||
        current.first.details != item.details) {
      throw const FormatException('The subscription changed. Review it again.');
    }
    await widget.store.saveOrganiser(updated);
    notice('Next renewal: ${updated.date}');
  });

  Future<void> remove(OrganiserItem item) async => run(() async {
    if (!await confirm(
          'Remove subscription?',
          'This removes only the planned renewal. It does not cancel a provider service or delete transactions.',
          'Remove',
        ) ||
        !mounted) {
      return;
    }
    await widget.store.removeOrganiser(item.id);
  });

  Future<void> export() async => run(() async {
    if (!await confirm(
          'Export subscription CSV?',
          'The exported file is unencrypted. Choose a trusted destination.',
          'Export',
        ) ||
        !mounted) {
      return;
    }
    final out = StringBuffer(
      'Type,Name,Provider,Amount INR,Next due,Cycle,State\r\n',
    );
    for (final row in records) {
      final details = _details(row.details);
      final cycle = SubscriptionCycle.fromDetails(row.details);
      out.write(
        [
          _kind(row),
          _name(row),
          details['Provider'] ?? '',
          studioDecimal(row.amount),
          row.date,
          cycle?.label ?? details['Duration'] ?? '',
          row.done
              ? 'Completed'
              : row.kind == 'Bill'
              ? 'One-time bill'
              : row.dueBy(today)
              ? 'Due'
              : 'Upcoming',
        ].map(studioCsvCell).join(','),
      );
      out.write('\r\n');
    }
    final saved = await saveDocument(
      'LifeLedger-subscriptions-$today.csv',
      'text/csv',
      Uint8List.fromList(utf8.encode(out.toString())),
    );
    if (saved) notice('Subscription CSV saved.');
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Subscriptions'),
      actions: [
        IconButton(
          tooltip: 'Export subscriptions',
          onPressed: busy ? null : export,
          icon: const Icon(Icons.file_download_outlined),
        ),
      ],
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final list = records;
          final due = list.where((r) => r.dueBy(today)).toList();
          final shown = list.where(
            (r) => switch (filter) {
              'Due' => r.dueBy(today),
              'Upcoming' => !r.done && !r.dueBy(today),
              'Completed' => r.done,
              _ => true,
            },
          );
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (busy) const LinearProgressIndicator(),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: const LinearGradient(
                    colors: [Color(0xff253562), Color(0xff6946a1)],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Renewals due',
                      style: TextStyle(color: Colors.white70),
                    ),
                    Text(
                      '₹${studioDecimal(due.fold(0, (sum, r) => sum + r.amount))}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${due.length} due · ${list.length} saved plans',
                      style: const TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final kind in _types.keys)
                          FilledButton.tonalIcon(
                            onPressed: busy ? null : () => edit(kind),
                            icon: Icon(_types[kind]),
                            label: Text(kind),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Confirm renewals after payment to advance the scheduled date. No automatic payment is made. Upcoming items also appear in Organiser.',
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final option in ['All', 'Due', 'Upcoming', 'Completed'])
                    ChoiceChip(
                      label: Text(option),
                      selected: filter == option,
                      onSelected: (_) => setState(() => filter = option),
                    ),
                ],
              ),
              if (shown.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No subscriptions in this view.'),
                ),
              for (final row in shown) _tile(row),
            ],
          );
        },
      ),
    ),
  );

  Widget _tile(OrganiserItem row) {
    final cycle = SubscriptionCycle.fromDetails(row.details);
    final kind = _kind(row);
    final details = _details(row.details);
    final legacy = row.kind != 'Subscription' || cycle == null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  child: Icon(_types[kind] ?? Icons.subscriptions_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _name(row).isEmpty ? row.title : _name(row),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        [
                          kind,
                          if ((details['Provider'] ?? '').isNotEmpty)
                            details['Provider']!,
                        ].join(' · '),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  enabled: !busy,
                  onSelected: (value) {
                    if (value == 'edit') {
                      edit(_types.containsKey(kind) ? kind : 'Streaming', row);
                    }
                    if (value == 'remove') remove(row);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'remove', child: Text('Remove')),
                  ],
                ),
              ],
            ),
            Text(
              '₹${studioDecimal(row.amount)}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              'Next due: ${row.date}${row.time.isEmpty ? '' : ' · ${row.time}'}',
            ),
            if (row.done) const Text('Completed'),
            if (legacy)
              Text(
                'Previous one-time bill · ${details['Duration'] ?? 'Set cycle'}',
              ),
            if (!legacy) Text('Every ${cycle.label}'),
            if ((details['Notes'] ?? '').isNotEmpty) Text(details['Notes']!),
            if (legacy)
              TextButton(
                onPressed: busy
                    ? null
                    : () => edit(
                        _types.containsKey(kind) ? kind : 'Streaming',
                        row,
                      ),
                child: const Text('Set renewal cycle'),
              ),
            if (!legacy)
              FilledButton.tonalIcon(
                onPressed: busy || !row.dueBy(today) ? null : () => renew(row),
                icon: const Icon(Icons.autorenew),
                label: const Text('Confirm renewal'),
              ),
          ],
        ),
      ),
    );
  }
}

class SubscriptionEditor extends StatefulWidget {
  final String kind;
  final OrganiserItem? existing;
  const SubscriptionEditor({super.key, required this.kind, this.existing});
  factory SubscriptionEditor.fromRecord(OrganiserItem record) =>
      SubscriptionEditor(
        kind: _types.containsKey(_kind(record)) ? _kind(record) : 'Streaming',
        existing: record,
      );
  @override
  State<SubscriptionEditor> createState() => _SubscriptionForm();
}

class _SubscriptionForm extends State<SubscriptionEditor> {
  final form = GlobalKey<FormState>();
  late final TextEditingController name, other, amount, duration, notes;
  late DateTime due;
  late String time, provider;
  late bool months;
  bool get network => widget.kind != 'Streaming';
  @override
  void initState() {
    super.initState();
    final old = widget.existing;
    final details = _details(old?.details ?? '');
    final cycle =
        SubscriptionCycle.fromDetails(old?.details ?? '') ??
        SubscriptionCycle.tryParse(details['Duration'] ?? '');
    name = TextEditingController(text: old == null ? '' : _name(old));
    final previous = details['Provider'] ?? _providers.first;
    provider = _providers.contains(previous) ? previous : 'Other';
    other = TextEditingController(
      text: provider == 'Other' && previous != 'Other' ? previous : '',
    );
    amount = TextEditingController(
      text: old == null ? '' : studioDecimal(old.amount),
    );
    duration = TextEditingController(text: cycle?.count.toString() ?? '');
    months = cycle?.months ?? true;
    notes = TextEditingController(text: details['Notes'] ?? '');
    due = DateTime.tryParse(old?.date ?? '') ?? DateTime.now();
    time = old?.time ?? '';
  }

  @override
  void dispose() {
    for (final c in [name, other, amount, duration, notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void save() {
    if (!form.currentState!.validate()) return;
    final cycle = SubscriptionCycle(
      int.parse(duration.text.trim()),
      months: months,
    );
    final old = widget.existing;
    final oldDetails = _details(old?.details ?? '');
    // Preserve unknown legacy details when upgrading a 2.32 one-time bill.
    final unknown = (old?.details ?? '')
        .split('\n')
        .where((line) {
          final i = line.indexOf(': ');
          return line.isNotEmpty &&
              (i < 0 ||
                  ![
                    'Provider',
                    'Duration',
                    'Cycle',
                    'Notes',
                  ].contains(line.substring(0, i)));
        })
        .join('\n');
    final data = [
      if (network)
        'Provider: ${provider == 'Other' ? other.text.trim() : provider}',
      cycle.metadata,
      if (notes.text.trim().isNotEmpty) 'Notes: ${notes.text.trim()}',
      if (oldDetails['Duration'] != null &&
          SubscriptionCycle.tryParse(oldDetails['Duration']!) == null)
        'Previous duration: ${oldDetails['Duration']}',
      if (unknown.isNotEmpty) unknown,
    ].join('\n');
    final value = OrganiserItem(
      id: old?.id ?? 'plan-${newId()}',
      kind: 'Subscription',
      title: '${widget.kind} · ${name.text.trim()}',
      details: data,
      date: dateKey(due),
      time: time,
      amount: parseNonnegative(amount.text)!,
      anchor:
          old != null && old.date == dateKey(due) && old.kind == 'Subscription'
          ? old.anchor
          : due.day,
    );
    try {
      Navigator.pop(context, OrganiserItem.fromMap(value.toMap()));
    } on FormatException catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.kind)),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (widget.existing?.done == true)
              const Text(
                'Saving reactivates this completed bill as a renewal plan.',
              ),
            if (network) ...[
              DropdownButtonFormField<String>(
                initialValue: provider,
                decoration: const InputDecoration(labelText: 'Provider'),
                items: [
                  for (final value in _providers)
                    DropdownMenuItem(value: value, child: Text(value)),
                ],
                onChanged: (v) => setState(() => provider = v!),
              ),
              if (provider == 'Other')
                TextFormField(
                  controller: other,
                  maxLength: 60,
                  decoration: const InputDecoration(labelText: 'Provider name'),
                  validator: (v) => v!.trim().isEmpty ? 'Enter provider' : null,
                ),
            ],
            TextFormField(
              controller: name,
              maxLength: 90,
              decoration: InputDecoration(
                labelText: network ? 'Plan / connection name' : 'OTT platform',
              ),
              validator: (v) => v!.trim().isEmpty ? 'Enter a name' : null,
            ),
            TextFormField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Amount (₹)'),
              validator: (v) => parseNonnegative(v ?? '') == null
                  ? 'Use up to two decimal places'
                  : null,
            ),
            const SizedBox(height: 12),
            const Text('Renewal duration'),
            Wrap(
              spacing: 8,
              children: [
                for (final (count, isMonth, label) in [
                  (28, false, '28 days'),
                  (84, false, '84 days'),
                  (1, true, 'Monthly'),
                  (3, true, '3 months'),
                  (12, true, 'Yearly'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected:
                        months == isMonth && duration.text == count.toString(),
                    onSelected: (_) => setState(() {
                      months = isMonth;
                      duration.text = count.toString();
                    }),
                  ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: duration,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Duration'),
                    onChanged: (_) => setState(() {}),
                    validator: (v) {
                      final parsed = int.tryParse(v ?? '');
                      if (parsed == null ||
                          parsed < 1 ||
                          parsed > (months ? 120 : 3650)) {
                        return 'Invalid duration';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<bool>(
                    key: ValueKey(months),
                    initialValue: months,
                    decoration: const InputDecoration(labelText: 'Unit'),
                    items: const [
                      DropdownMenuItem(value: false, child: Text('Days')),
                      DropdownMenuItem(value: true, child: Text('Months')),
                    ],
                    onChanged: (v) => setState(() => months = v!),
                  ),
                ),
              ],
            ),
            ListTile(
              leading: const Icon(Icons.calendar_month),
              title: const Text('Next renewal date'),
              subtitle: Text(dateKey(due)),
              onTap: () async {
                final selected = await showDatePicker(
                  context: context,
                  initialDate: due,
                  firstDate: DateTime(due.year < 1900 ? due.year : 1900),
                  lastDate: DateTime(due.year > 2100 ? due.year : 2100, 12, 31),
                );
                if (mounted && selected != null) setState(() => due = selected);
              },
            ),
            ListTile(
              leading: const Icon(Icons.schedule),
              title: Text(time.isEmpty ? 'Reminder time (optional)' : time),
              onTap: () async {
                final selected = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.now(),
                );
                if (mounted && selected != null) {
                  setState(
                    () => time =
                        '${selected.hour.toString().padLeft(2, '0')}:${selected.minute.toString().padLeft(2, '0')}',
                  );
                }
              },
              trailing: time.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear time',
                      onPressed: () => setState(() => time = ''),
                      icon: const Icon(Icons.clear),
                    ),
            ),
            TextFormField(
              controller: notes,
              maxLength: 300,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const Text(
              'The renewal is an agenda item. No payment or dedicated notification is scheduled.',
            ),
            FilledButton(
              onPressed: save,
              child: const Text('Save subscription'),
            ),
          ],
        ),
      ),
    ),
  );
}
