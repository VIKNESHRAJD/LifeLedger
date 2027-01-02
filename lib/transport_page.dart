import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'ledger_data.dart';
import 'ledger_export.dart';
import 'transport_model.dart';
import 'transport_editor.dart';
import 'transport_appearance.dart';

const _icons = {
  'Bus': Icons.directions_bus_outlined,
  'Train': Icons.train_outlined,
  'My vehicle': Icons.directions_car_outlined,
  'Fuel': Icons.local_gas_station_outlined,
  'Maintenance': Icons.build_outlined,
  'Reminder': Icons.notifications_outlined,
};

class TransportPage extends StatefulWidget {
  const TransportPage({super.key, required this.store});
  final LedgerStore store;
  @override
  State<TransportPage> createState() => _TransportPageState();
}

class _TransportPageState extends State<TransportPage> {
  TransportAppearance mode = TransportAppearance.system;
  bool changing = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final preference = await TransportAppearanceStore.open();
      final saved = await preference.read();
      if (mounted) setState(() => mode = saved);
    } catch (_) {
      // Appearance must not prevent users from opening existing records.
    } finally {
      if (mounted) setState(() => changing = false);
    }
  }

  Future<void> select(TransportAppearance next) async {
    if (changing || next == mode) return;
    setState(() => changing = true);
    try {
      final preference = await TransportAppearanceStore.open();
      await preference.save(next);
      if (mounted) setState(() => mode = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save transport appearance.')),
        );
      }
    } finally {
      if (mounted) setState(() => changing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: TransportTheme.resolve(Theme.of(context), mode),
    child: _TransportDashboard(
      store: widget.store,
      mode: mode,
      changing: changing,
      onSelected: select,
    ),
  );
}

class _TransportDashboard extends StatefulWidget {
  const _TransportDashboard({
    required this.store,
    required this.mode,
    required this.changing,
    required this.onSelected,
  });
  final LedgerStore store;
  final TransportAppearance mode;
  final bool changing;
  final ValueChanged<TransportAppearance> onSelected;

  @override
  State<_TransportDashboard> createState() => _TransportDashboardState();
}

class _TransportDashboardState extends State<_TransportDashboard> {
  DateTime day = DateTime.now();
  String filter = 'All';
  bool selectedDate = false, busy = false;

  void notice(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        notice(
          'Could not complete the action. Check your records before retrying.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit(String kind, {OrganiserItem? item, bool reuse = false}) =>
      run(() async {
        final result = await Navigator.push<OrganiserItem>(
          context,
          MaterialPageRoute(
            builder: (_) => TransportEditor(
              kind: kind,
              appearance: widget.mode,
              day: day,
              existing: item,
              reuse: reuse,
              vehicles: widget.store.organiser
                  .where(
                    (e) => isTransport(e) && transportKind(e) == 'My vehicle',
                  )
                  .toList(),
            ),
          ),
        );
        if (result == null || !mounted) return;
        await widget.store.saveOrganiser(result);
        if (mounted) {
          setState(() {
            day = DateTime.parse(result.date);
            filter = kind;
            selectedDate = false;
          });
        }
      });

  Future<void> remove(OrganiserItem item) => run(() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete transport record?'),
        content: const Text(
          'This removes this agenda record only. Related logs remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true) await widget.store.removeOrganiser(item.id);
  });

  Future<void> export(List<OrganiserItem> records) => run(() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Export transport CSV?'),
        content: const Text(
          'The file is unencrypted and may include travel routes, vehicle numbers and notes. Only share with trusted recipients. Exports the current view.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Export'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final saved = await saveDocument(
      'LifeLedger-transport-${dateKey(day)}.csv',
      'text/csv',
      Uint8List.fromList(utf8.encode(transportCsv(records))),
    );
    if (mounted) notice(saved ? 'CSV saved.' : 'Export cancelled.');
  });

  Future<void> calendar() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (mounted && picked != null) {
      setState(() {
        day = picked;
        selectedDate = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Transport'),
      actions: [
        PopupMenuButton<TransportAppearance>(
          tooltip: 'Transport appearance',
          icon: const Icon(Icons.palette_outlined),
          enabled: !widget.changing,
          initialValue: widget.mode,
          onSelected: widget.onSelected,
          itemBuilder: (_) => [
            for (final mode in TransportAppearance.values)
              PopupMenuItem(value: mode, child: Text(mode.label)),
          ],
        ),
      ],
    ),
    body: TransportBackdrop(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: widget.store,
          builder: (context, _) {
            final records = widget.store.organiser.where(isTransport).toList()
              ..sort(
                (a, b) => '${b.date}${b.time}'.compareTo('${a.date}${a.time}'),
              );
            final visible = records
                .where(
                  (e) =>
                      (filter == 'All' || transportKind(e) == filter) &&
                      (!selectedDate || e.date == dateKey(day)),
                )
                .toList();
            final month = dateKey(day).substring(0, 7);
            final totals = transportMonthlyCosts(records, month);
            final perVehicle = transportVehicleCosts(records, month);
            final names = {
              for (final e in records.where(
                (e) => transportKind(e) == 'My vehicle',
              ))
                e.id: transportName(e),
            };
            for (final e in records) {
              final fields = transportFields(e);
              final id = fields['Vehicle ID'];
              final name = fields['Vehicle name'];
              if (id != null && name != null && name.isNotEmpty) {
                names.putIfAbsent(id, () => '$name (removed)');
              }
            }
            final theme = Theme.of(context);
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 840),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    TransportGlass(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Transport costs · $month',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '₹${transportMoney(totals.values.fold(0, (a, b) => a + b))}',
                              style: theme.textTheme.headlineMedium,
                            ),
                            const Text(
                              'Recorded and planned costs only. Not posted to your ledger.',
                            ),
                            for (final e in totals.entries)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  '${e.key}: ₹${transportMoney(e.value)}',
                                ),
                              ),
                            if (perVehicle.isNotEmpty) const Divider(),
                            for (final e in perVehicle.entries)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  '${names[e.key] ?? 'Removed vehicle'}: ₹${transportMoney(e.value)}',
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('Add a record', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, box) {
                        final scale =
                            MediaQuery.textScalerOf(context).scale(14) / 14;
                        final effectiveWidth =
                            box.maxWidth / (scale < 1 ? 1 : scale);
                        final columns = effectiveWidth >= 640
                            ? 3
                            : effectiveWidth >= 340
                            ? 2
                            : 1;
                        final kinds = transportKinds.toList();
                        return Column(
                          children: [
                            for (var i = 0; i < kinds.length; i += columns) ...[
                              if (i > 0) const SizedBox(height: 12),
                              IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (var j = i; j < i + columns; j++) ...[
                                      if (j > i) const SizedBox(width: 12),
                                      Expanded(
                                        child: j >= kinds.length
                                            ? const SizedBox.shrink()
                                            : OutlinedButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => edit(kinds[j]),
                                                style: OutlinedButton.styleFrom(
                                                  minimumSize: const Size(
                                                    0,
                                                    64,
                                                  ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 12,
                                                      ),
                                                ),
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Icon(_icons[kinds[j]]),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      kinds[j],
                                                      textAlign:
                                                          TextAlign.center,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Calendar & records',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    if (records.any(
                      (e) =>
                          !e.done &&
                          e.date.compareTo(dateKey(DateTime.now())) >= 0,
                    ))
                      TransportGlass(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Upcoming agenda'),
                              for (final e
                                  in records.reversed
                                      .where(
                                        (e) =>
                                            !e.done &&
                                            e.date.compareTo(
                                                  dateKey(DateTime.now()),
                                                ) >=
                                                0,
                                      )
                                      .take(3))
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text('${e.date}  ${e.title}'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: busy ? null : calendar,
                      icon: const Icon(Icons.calendar_month),
                      label: Text(
                        selectedDate ? dateKey(day) : 'Choose calendar date',
                      ),
                    ),
                    if (selectedDate)
                      TextButton(
                        onPressed: () => setState(() => selectedDate = false),
                        child: const Text('Show all dates'),
                      ),
                    DropdownButtonFormField<String>(
                      key: ValueKey(filter),
                      initialValue: filter,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Record type',
                      ),
                      items: [
                        for (final kind in ['All', ...transportKinds])
                          DropdownMenuItem(value: kind, child: Text(kind)),
                      ],
                      onChanged: (value) =>
                          setState(() => filter = value ?? 'All'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: busy || visible.isEmpty
                          ? null
                          : () => export(visible),
                      icon: const Icon(Icons.file_download_outlined),
                      label: const Text('Export current view CSV'),
                    ),
                    const SizedBox(height: 12),
                    if (visible.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No transport records in this view.'),
                      ),
                    for (final item in visible)
                      TransportGlass(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    _icons[transportKind(item)] ?? Icons.event,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text('${item.date} ${item.time}'),
                              if (item.details.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    item.details
                                        .split('\n')
                                        .where(
                                          (line) =>
                                              !line.startsWith('Vehicle ID: '),
                                        )
                                        .join('\n'),
                                  ),
                                ),
                              if (transportCost(item) case final cost?)
                                Text('Cost: ₹${transportMoney(cost)}'),
                              if (transportEfficiency(item)
                                  case final efficiency?)
                                Text(
                                  'Efficiency: ${efficiency.toStringAsFixed(2)} km/${transportFields(item)['Unit'] ?? 'unit'}',
                                ),
                              if (item.done) const Text('Completed'),
                              Wrap(
                                spacing: 8,
                                children: [
                                  if (transportKinds.contains(
                                    transportKind(item),
                                  ))
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => edit(
                                              transportKind(item),
                                              item: item,
                                            ),
                                      child: const Text('Edit'),
                                    ),
                                  if ([
                                    'Bus',
                                    'Train',
                                  ].contains(transportKind(item)))
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => edit(
                                              transportKind(item),
                                              item: item,
                                              reuse: true,
                                            ),
                                      child: const Text('Reuse route'),
                                    ),
                                  if (item.scheduled)
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => run(
                                              () => widget.store.saveOrganiser(
                                                item.change(done: !item.done),
                                              ),
                                            ),
                                      child: Text(
                                        item.done ? 'Reopen' : 'Complete',
                                      ),
                                    ),
                                  TextButton(
                                    onPressed: busy ? null : () => remove(item),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
