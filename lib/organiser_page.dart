import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'ledger_data.dart';
import 'ledger_export.dart';
import 'organiser_export.dart';
import 'nocturne_theme.dart';
import 'subscriptions_page.dart';

const _mint = Color(0xFFC8E8D8),
    _coral = Color(0xFFF8D5C7),
    _ink = Color(0xFF252B48),
    _lilac = Color(0xFFDCD6F6),
    _ochre = Color(0xFFF0D48C);
String _money(int paise) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
).format(paise / 100);
String _date(String day) =>
    DateFormat('EEE, d MMM yyyy').format(DateTime.parse(day));
IconData _icon(String kind) => switch (kind) {
  'Task' => Icons.check_circle_outline,
  'Event' => Icons.calendar_today_outlined,
  'Bill' => Icons.receipt_long_outlined,
  'Subscription' => Icons.autorenew,
  'Note' => Icons.edit_note,
  _ => Icons.grass,
};
Color _colour(String kind) => switch (kind) {
  'Task' || 'Habit' => _mint,
  'Bill' => _coral,
  'Subscription' => _ochre,
  _ => _lilac,
};

class OrganiserPage extends StatefulWidget {
  final LedgerStore store;
  const OrganiserPage({super.key, required this.store});
  @override
  State<OrganiserPage> createState() => _OrganiserPageState();
}

class _OrganiserPageState extends State<OrganiserPage> {
  DateTime day = DateTime.now();
  String view = 'Agenda';
  bool busy = false;
  String get today => dateKey(DateTime.now());
  String get selected => dateKey(day);
  List<OrganiserItem> get items => widget.store.organiser;
  @override
  void initState() {
    super.initState();
    widget.store.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.store.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _guard(Future<void> Function() action) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      _notice(
        e is FormatException
            ? e.message
            : 'Could not complete the action. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> _edit([OrganiserItem? old]) async {
    if (busy) {
      return;
    }
    if (old != null &&
        old.id.startsWith('plan-') &&
        ['Bill', 'Subscription'].contains(old.kind)) {
      final value = await Navigator.push<OrganiserItem>(
        context,
        MaterialPageRoute(builder: (_) => SubscriptionEditor.fromRecord(old)),
      );
      if (value != null && mounted) {
        await _guard(() => widget.store.saveOrganiser(value));
      }
      return;
    }
    final value = await showModalBottomSheet<OrganiserItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _OrganiserEditor(
        old: old,
        initialDay: day,
        initialKind: switch (view) {
          'Notes' => 'Note',
          'Habits' => 'Habit',
          'Bills' => 'Bill',
          _ => 'Task',
        },
      ),
    );
    if (value != null && mounted) {
      await _guard(() => widget.store.saveOrganiser(value));
    }
  }

  Future<bool> _confirm(String title, String detail) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> _remove(OrganiserItem item) async {
    if (await _confirm(
      'Delete ${item.kind.toLowerCase()}?',
      'This removes the record and any habit history.',
    )) {
      if (mounted) {
        await _guard(() => widget.store.removeOrganiser(item.id));
      }
    }
  }

  Future<void> _complete(OrganiserItem item) async {
    if (item.kind == 'Subscription') {
      if (!await _confirm(
        'Confirm renewal?',
        item.id.startsWith('plan-')
            ? 'This advances the due date by the saved subscription cycle. It does not create a financial transaction.'
            : 'This advances the next due date by one month. It does not create a financial transaction.',
      )) {
        return;
      }
      if (!mounted) {
        return;
      }
      await _guard(() => widget.store.saveOrganiser(item.renew(today)));
    } else if (item.kind == 'Habit') {
      await _guard(
        () => widget.store.saveOrganiser(item.toggleHabit(selected, today)),
      );
    } else {
      await _guard(
        () => widget.store.saveOrganiser(item.change(done: !item.done)),
      );
    }
  }

  Future<void> _export() async {
    if (!await _confirm(
      'Export organiser?',
      'This unencrypted Excel report contains notes, tasks, bills and habit history. Choose a private destination.',
    )) {
      return;
    }
    if (!mounted) {
      return;
    }
    await _guard(() async {
      final saved = await saveDocument(
        'LifeLedger-Organiser-$today.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        buildOrganiserWorkbook(items, today),
      );
      if (saved) {
        _notice('Organiser report saved.');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final pending = items.where((i) => i.dueBy(today)).length;
    final todayTasks = items
        .where((i) => i.scheduled && i.date == today)
        .toList();
    final done = todayTasks.where((i) => i.done).length;
    final month = today.substring(0, 7);
    final agenda =
        items.where((i) => i.scheduled && i.date == selected).toList()
          ..sort((a, b) => a.time.compareTo(b.time));
    final overdue = items
        .where((i) => i.scheduled && !i.done && i.date.compareTo(today) < 0)
        .toList();
    final next = items
        .where((i) => i.scheduled && !i.done && i.date.compareTo(selected) > 0)
        .take(8)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Life / Organiser'),
        actions: [
          IconButton(
            tooltip: 'Export organiser',
            onPressed: busy ? null : _export,
            icon: const Icon(Icons.file_download_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: busy ? null : () => _edit(),

        icon: const Icon(Icons.add),
        label: const Text('New item'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          children: [
            if (busy) const LinearProgressIndicator(minHeight: 2),
            Text(
              DateFormat('EEEE · d MMMM').format(DateTime.now()).toUpperCase(),
              style: const TextStyle(
                fontSize: 11,
                letterSpacing: 1.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Text(
              'Make time.',
              style: TextStyle(
                fontSize: 36,
                letterSpacing: -1.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TODAY / AT A GLANCE',
                    style: TextStyle(
                      color: _mint,
                      fontSize: 11,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _metric('$pending', 'Due or overdue')),
                      Expanded(
                        child: _metric(
                          '$done/${todayTasks.length}',
                          'Today complete',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  LinearProgressIndicator(
                    value: todayTasks.isEmpty ? 0 : done / todayTasks.length,
                    backgroundColor: Colors.white24,
                    color: _mint,
                    minHeight: 6,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '${_money(plannedBills(items, month))} in planned bills this month',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 7,
              runSpacing: 6,
              children: [
                for (final s in ['Agenda', 'All', 'Bills', 'Notes', 'Habits'])
                  ChoiceChip(
                    label: Text(s),
                    selected: view == s,
                    onSelected: (_) => setState(() => view = s),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            if (view == 'Agenda' || view == 'Habits') ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      DateFormat('MMMM yyyy').format(day),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => day = DateTime.now()),
                    child: const Text('Today'),
                  ),
                  IconButton(
                    tooltip: 'Choose date',
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: day,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(2100, 12, 31),
                      );
                      if (d != null && mounted) {
                        setState(() => day = d);
                      }
                    },
                    icon: const Icon(Icons.calendar_month_outlined),
                  ),
                ],
              ),
              Row(
                children: List.generate(7, (index) {
                  final d = DateTime(
                    day.year,
                    day.month,
                    day.day - day.weekday + 1 + index,
                  );
                  final active = dateKey(d) == selected;
                  final count = items
                      .where(
                        (i) => i.scheduled && !i.done && i.date == dateKey(d),
                      )
                      .length;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => day = d),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: active
                                ? Nocturne.background(context, 'focus')
                                : null,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            children: [
                              Text(
                                DateFormat('E').format(d),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: active
                                      ? Nocturne.foreground(context, 'focus')
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${d.day}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: active
                                      ? Nocturne.foreground(context, 'focus')
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Icon(
                                Icons.circle,
                                size: 5,
                                color: count > 0
                                    ? (active
                                          ? Nocturne.foreground(
                                              context,
                                              'focus',
                                            )
                                          : Theme.of(context)
                                                .colorScheme
                                                .primary)
                                    : Colors.transparent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 18),
            ],
            if (view == 'Agenda') ...[
              if (selected == today && overdue.isNotEmpty) ...[
                _heading('Needs attention', '${overdue.length} overdue'),
                ...overdue.map(_tile),
                const SizedBox(height: 16),
              ],
              _heading('On this day', _date(selected)),
              if (agenda.isEmpty)
                _empty('Nothing scheduled. A little breathing room.')
              else
                ...agenda.map(_tile),
              const SizedBox(height: 18),
              _heading('Coming up', 'Next eight open items'),
              if (next.isEmpty)
                _empty('No upcoming items.')
              else
                ...next.map(_tile),
            ] else if (view == 'All') ...[
              _heading('All scheduled items', 'Open and completed'),
              if (items.where((i) => i.scheduled).isEmpty)
                _empty('No scheduled items.')
              else
                ...items.where((i) => i.scheduled).map(_tile),
            ] else if (view == 'Bills') ...[
              _heading(
                'Bills & subscriptions',
                'Reminders only · not ledger expenses',
              ),
              if (items
                  .where((i) => i.kind == 'Bill' || i.kind == 'Subscription')
                  .isEmpty)
                _empty('Add a bill or monthly subscription.')
              else
                ...items
                    .where((i) => i.kind == 'Bill' || i.kind == 'Subscription')
                    .map(_tile),
            ] else if (view == 'Notes') ...[
              _heading('Notebook', 'Private to your local records'),
              if (items.where((i) => i.kind == 'Note').isEmpty)
                _empty('A blank page for your thoughts.')
              else
                ...items.where((i) => i.kind == 'Note').map(_tile),
            ] else ...[
              _heading('Daily habits', _date(selected)),
              if (items.where((i) => i.kind == 'Habit').isEmpty)
                _empty('Start with a small daily habit.')
              else
                ...items.where((i) => i.kind == 'Habit').map(_tile),
            ],
            const SizedBox(height: 18),
            const Text(
              'Reminders appear here when you open LifeLedger. System notifications are not enabled in this version.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String number, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        number,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w700,
        ),
      ),
      Text(label, style: const TextStyle(color: _mint, fontSize: 12)),
    ],
  );
  Widget _heading(String title, String sub) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
        ),
        Text(sub, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Text(text),
  );
  Widget _tile(OrganiserItem i) {
    final habit = i.kind == 'Habit';
    final note = i.kind == 'Note';
    final subscription = i.kind == 'Subscription';
    final checked = habit ? i.marks.contains(selected) : i.done;
    final canCheck = habit
        ? selected.compareTo(i.date) >= 0 && selected.compareTo(today) <= 0
        : !note && (!subscription || i.dueBy(today));
    final sub = habit
        ? '${habitStreak(i, today)} day streak · ${i.marks.length} completions'
        : note
        ? i.details
        : '${_date(i.date)}${i.time.isEmpty ? '' : ' · ${i.time}'}${i.amount > 0 ? ' · ${_money(i.amount)}' : ''}${i.done ? ' · Completed' : ''}';
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: busy ? null : () => _edit(i),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Nocturne.legacyBackground(context, _colour(i.kind)),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              _icon(i.kind),
              color: Nocturne.legacyForeground(context, _colour(i.kind)),
            ),
          ),
          title: Text(
            i.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              decoration: i.done ? TextDecoration.lineThrough : null,
            ),
          ),
          subtitle: Text(
            sub.isEmpty ? 'No additional notes' : sub,
            maxLines: note ? 3 : 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!note)
                IconButton(
                  tooltip: subscription
                      ? 'Confirm renewal'
                      : checked
                      ? 'Undo completion'
                      : 'Mark complete',
                  onPressed: busy || !canCheck ? null : () => _complete(i),
                  icon: Icon(
                    subscription
                        ? Icons.autorenew
                        : checked
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                  ),
                ),
              PopupMenuButton<String>(
                enabled: !busy,
                onSelected: (v) {
                  if (v == 'edit') {
                    _edit(i);
                  } else {
                    _remove(i);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _OrganiserEditor extends StatefulWidget {
  final OrganiserItem? old;
  final DateTime initialDay;
  final String initialKind;
  const _OrganiserEditor({
    this.old,
    required this.initialDay,
    required this.initialKind,
  });
  @override
  State<_OrganiserEditor> createState() => _OrganiserEditorState();
}

class _OrganiserEditorState extends State<_OrganiserEditor> {
  final form = GlobalKey<FormState>();
  late final TextEditingController title, details, amount;
  late String kind, time;
  late DateTime date;
  @override
  void initState() {
    super.initState();
    final old = widget.old;
    kind = old?.kind ?? widget.initialKind;
    title = TextEditingController(text: old?.title ?? '');
    details = TextEditingController(text: old?.details ?? '');
    amount = TextEditingController(
      text: old == null || old.amount == 0
          ? ''
          : (old.amount / 100).toStringAsFixed(2),
    );
    date = old == null ? widget.initialDay : DateTime.parse(old.date);
    time = old?.time ?? '';
  }

  @override
  void dispose() {
    title.dispose();
    details.dispose();
    amount.dispose();
    super.dispose();
  }

  bool get bill => kind == 'Bill' || kind == 'Subscription';
  bool get scheduled => kind != 'Note' && kind != 'Habit';
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      16,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 24,
    ),
    child: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.old == null ? 'A new page' : 'Edit item',
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: kind,
              decoration: const InputDecoration(labelText: 'Type'),
              items: organiserKinds
                  .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                  .toList(),
              onChanged: widget.old != null
                  ? null
                  : (v) => setState(() => kind = v!),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: title,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: (s) =>
                  s == null || s.trim().isEmpty ? 'Enter a title' : null,
            ),
            TextFormField(
              controller: details,
              maxLength: 4000,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Details / notes'),
            ),
            const SizedBox(height: 10),
            if (bill) ...[
              TextFormField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Planned amount (optional)',
                  prefixText: '₹ ',
                ),
                validator: (v) =>
                    v != null &&
                        v.trim().isNotEmpty &&
                        parseNonnegative(v) == null
                    ? 'Enter an amount with up to two decimals'
                    : null,
              ),
              const SizedBox(height: 10),
            ],
            if (kind != 'Note')
              OutlinedButton.icon(
                onPressed: kind == 'Habit' && widget.old != null
                    ? null
                    : () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: date,
                          firstDate: DateTime(1900),
                          lastDate: DateTime(2100, 12, 31),
                        );
                        if (d != null && mounted) {
                          setState(() => date = d);
                        }
                      },
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  '${kind == 'Habit' ? 'Start' : 'Date'} · ${_date(dateKey(date))}',
                ),
              ),
            if (scheduled)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final v = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay.now(),
                        );
                        if (v != null && mounted) {
                          setState(
                            () => time =
                                '${v.hour.toString().padLeft(2, '0')}:${v.minute.toString().padLeft(2, '0')}',
                          );
                        }
                      },
                      icon: const Icon(Icons.schedule),
                      label: Text(time.isEmpty ? 'Add time (optional)' : time),
                    ),
                  ),
                  if (time.isNotEmpty)
                    IconButton(
                      tooltip: 'Clear time',
                      onPressed: () => setState(() => time = ''),
                      icon: const Icon(Icons.clear),
                    ),
                ],
              ),
            if (kind == 'Subscription')
              Text(
                widget.old?.id.startsWith('plan-') == true
                    ? 'Manage the duration in Subscriptions. Confirm each due occurrence to advance the date.'
                    : 'Monthly renewal. Confirm each due occurrence to advance the date; no automatic expense is created.',
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) {
                  return;
                }
                final old = widget.old;
                final d = dateKey(date);
                final item = OrganiserItem(
                  id: old?.id ?? newId(),
                  kind: kind,
                  title: title.text.trim(),
                  date: d,
                  details: details.text.trim(),
                  time: scheduled ? time : '',
                  amount: bill && amount.text.trim().isNotEmpty
                      ? parseNonnegative(amount.text)!
                      : 0,
                  anchor: old != null && old.date == d ? old.anchor : date.day,
                  done: old?.done ?? false,
                  marks: old?.marks ?? const [],
                );
                Navigator.pop(context, item);
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Save on device'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
