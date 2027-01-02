import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'harmony_ui.dart';

import 'app_security.dart';
import 'ledger_data.dart' show dateKey, parseNonnegative;
import 'ledger_export.dart';
import 'private_account_model.dart';
import 'private_account_store.dart';

enum _ArchiveAction { verify, restore }

class AccountBook extends StatefulWidget {
  const AccountBook({super.key});
  @override
  State<AccountBook> createState() => _AccountBookState();
}

class _AccountBookState extends State<AccountBook> with WidgetsBindingObserver {
  final password = TextEditingController(), repeat = TextEditingController();
  final form = GlobalKey<FormState>();
  List<PrivateAccount>? rows;
  String? keyText, raw, pending;
  _ArchiveAction? archiveAction;
  PrivateAccountStore? repo;
  int generation = 0;
  bool busy = false, obscured = false;
  int? editing;
  bool? exists;
  String message = '';
  final draft = <String, Object>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    inspect();
  }

  Future<void> inspect() async {
    try {
      final store = await PrivateAccountStore.open();
      final data = await store.read();
      if (mounted) setState(() => exists = data != null);
    } catch (_) {
      if (mounted) {
        setState(() {
          exists = true;
          message =
              'Account storage could not be read. Existing data was preserved.';
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    generation++;
    password.dispose();
    repeat.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed) {
      setState(() => obscured = false);
    } else if (state == AppLifecycleState.inactive) {
      setState(() => obscured = true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // Android document pickers and genuine background transitions relock
      // the book. A biometric prompt alone normally reports inactive.
      lock();
    }
  }

  void lock() {
    generation++;
    password.clear();
    repeat.clear();
    setState(() {
      rows = null;
      editing = null;
      keyText = null;
      raw = null;
      pending = null;
      archiveAction = null;
      repo = null;
      obscured = true;
      draft.clear();
      message = '';
    });
    // A manual lock is issued while the application is foregrounded.
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      setState(() => obscured = false);
    }
  }

  bool active(int token) => mounted && token == generation;
  void notice(String value) {
    if (mounted) setState(() => message = value);
  }

  Future<void> guard(Future<void> Function(int) fn) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await fn(generation);
    } on FormatException catch (e) {
      notice(e.message);
    } catch (_) {
      notice(
        'Operation could not complete. Check your authentication or backup and try again.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> unlock(int token) async {
    final selected = pending;
    final action = archiveAction;
    final secret = password.text;
    final repeated = repeat.text;
    final store = await PrivateAccountStore.open();
    final previous = action == _ArchiveAction.verify
        ? null
        : await store.read();
    final creating = action == null && previous == null;
    if (!active(token)) return;
    if (secret.length < 12 || (creating && secret != repeated)) {
      notice(
        'Use a passphrase of at least 12 characters and repeat it when creating a book.',
      );
      return;
    }
    password.clear();
    repeat.clear();
    if (!await authenticateDevice(biometricOnly: true)) {
      notice('Biometric authentication is required. No data changed.');
      return;
    }
    if (!active(token)) return;
    final data = selected != null
        ? await store.decrypt(selected, secret)
        : previous == null
        ? <PrivateAccount>[]
        : await store.decrypt(previous, secret);
    if (!active(token)) return;
    if (action == _ArchiveAction.verify) {
      setState(() {
        pending = null;
        archiveAction = null;
        message =
            'Verified ${data.length} private account records. No data changed.';
      });
      return;
    }
    String? saved = previous;
    if (action == _ArchiveAction.restore) {
      final accepted = await confirm(
        'Restore private accounts?',
        'Replace the current private account book with ${data.length} verified records? Export your current book first if needed. The ordinary ledger is unchanged.',
        'Replace book',
      );
      if (!accepted || !active(token)) return;
      await store.replace(
        selected!,
        expected: previous,
        active: () => active(token),
      );
      saved = selected;
    } else if (creating) {
      saved = await store.seal(data, secret);
      if (!active(token)) return;
      await store.replace(saved, expected: null, active: () => active(token));
    }
    if (!active(token)) return;
    setState(() {
      repo = store;
      raw = saved;
      keyText = secret;
      rows = data;
      pending = null;
      archiveAction = null;
      exists = true;
      message = action == _ArchiveAction.restore
          ? 'Account book restored.'
          : '';
    });
  }

  Future<void> selectArchive(_ArchiveAction action) async {
    // The Android picker may pause the activity, which clears unlocked data.
    // Only encrypted bytes are retained when it returns.
    final selected = await readBackup();
    if (!mounted || selected == null) return;
    PrivateAccountStore.validateEnvelope(selected);
    lock();
    if (!mounted) return;
    setState(() {
      pending = selected;
      archiveAction = action;
      message =
          'Backup selected. Enter its passphrase and authenticate to continue.';
    });
  }

  Future<void> export(int token) async {
    final archive = raw;
    if (archive == null || !active(token)) return;
    final same = await repo!.read() == archive;
    if (!same || !active(token)) {
      notice('Account book changed. Reopen it before exporting.');
      return;
    }
    final verified = await repo!.decrypt(archive, keyText!);
    if (!active(token)) return;
    final saved = await saveDocument(
      'LifeLedger-accounts-${dateKey(DateTime.now())}.json',
      'application/json',
      Uint8List.fromList(utf8.encode(archive)),
    );
    if (saved) {
      notice(
        'Encrypted backup of ${verified.length} records saved. Keep the passphrase separately.',
      );
    }
  }

  Future<void> persist(List<PrivateAccount> next, int token) async {
    final store = repo!;
    final encrypted = await store.seal(next, keyText!);
    if (!active(token)) return;
    await store.replace(encrypted, expected: raw, active: () => active(token));
    if (!active(token)) return;
    setState(() {
      rows = next;
      raw = encrypted;
      editing = null;
      draft.clear();
      message = 'Private account book saved.';
    });
  }

  Future<void> save(int token) async {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    final next = [...rows!];
    final record = PrivateAccount.fromMap(draft);
    if (editing == next.length) {
      next.add(record);
    } else {
      next[editing!] = record;
    }
    await persist(next, token);
  }

  Future<void> remove(int i, int token) async {
    if (!await confirm(
          'Remove account snapshot?',
          'This deletes the selected private snapshot. It does not remove ordinary ledger records.',
          'Remove',
        ) ||
        !active(token)) {
      return;
    }
    await persist([...rows!]..removeAt(i), token);
  }

  String amount(int paise) => PrivateAccount.decimal(paise);
  void edit(int i) => setState(() {
    editing = i;
    draft.clear();
    if (i < rows!.length) draft.addAll(rows![i].toMap());
  });

  Widget textField(String label) {
    final money = ['Balance', 'Dr', 'Cr'].contains(label);
    return TextFormField(
      initialValue: money
          ? amount(draft[label] as int? ?? 0)
          : draft[label] as String? ?? '',
      keyboardType: money
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      maxLength: label == 'Notes' ? 300 : 80,
      decoration: InputDecoration(
        labelText: switch (label) {
          'Bank' => 'Bank name',
          'Dr' => 'Debit (Dr) · ₹',
          'Cr' => 'Credit (Cr) · ₹',
          'Balance' => 'Recorded balance · ₹',
          'Notes' => 'Money owed / notes',
          _ => label,
        },
      ),
      validator: (v) {
        final value = v!.trim();
        if (money && parseNonnegative(value) == null) {
          return 'Use a non-negative amount with at most two decimals';
        }
        if (label == 'Bank' && value.isEmpty) return 'Enter bank name';
        return null;
      },
      onSaved: (v) => draft[label] = money ? parseNonnegative(v!)! : v!.trim(),
    );
  }

  Future<void> chooseDue() async {
    final now = DateTime.now();
    final current = draft['Due'] as String? ?? '';
    final initial = DateTime.tryParse(current) ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(initial.year < 1900 ? initial.year : 1900),
      lastDate: DateTime(initial.year > 2100 ? initial.year : 2100, 12, 31),
    );
    if (mounted && rows != null && editing != null && date != null) {
      setState(() => draft['Due'] = dateKey(date));
    }
  }

  Widget accountTile(int index, PrivateAccount row) {
    final color = Theme.of(context).colorScheme;
    final due = row.due.isEmpty ? 'No due date' : row.due;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.primaryContainer,
                  child: const Icon(Icons.account_balance),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.bank,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(row.type),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit account',
                  onPressed: busy ? null : () => edit(index),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Remove account',
                  onPressed: busy
                      ? null
                      : () => guard((token) => remove(index, token)),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text('Recorded balance'),
            Text(
              '₹${amount(row.balance)}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                Text('Dr ₹${amount(row.debit)}'),
                Text('Cr ₹${amount(row.credit)}'),
              ],
            ),
            if (row.notes.isNotEmpty) Text(row.notes),
            if (row.due.isNotEmpty)
              Chip(
                avatar: const Icon(Icons.calendar_today, size: 16),
                label: Text('Due $due'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Accounts'),
      actions: [
        if (rows != null)
          IconButton(
            tooltip: 'Lock accounts',
            onPressed: lock,
            icon: const Icon(Icons.lock),
          ),
      ],
    ),
    body: SafeArea(
      child: obscured
          ? const Center(child: Icon(Icons.lock_outline, size: 48))
          : HarmonyContent(
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  if (busy) const LinearProgressIndicator(),
                  if (message.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(message),
                    ),
                  if (rows == null) ...[
                    const Icon(Icons.fingerprint, size: 54),
                    Text(
                      archiveAction == _ArchiveAction.verify
                          ? 'Verify encrypted account backup'
                          : archiveAction == _ArchiveAction.restore
                          ? 'Restore private accounts'
                          : 'Private account book',
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Device biometrics and a separate passphrase are compulsory. Android may use another enrolled biometric. Keep a verified backup and never store PINs or card credentials.',
                    ),
                    TextField(
                      controller: password,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: const InputDecoration(
                        labelText: 'Passphrase · 12+ characters',
                      ),
                    ),
                    if (exists == false && pending == null)
                      TextField(
                        controller: repeat,
                        obscureText: true,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: const InputDecoration(
                          labelText: 'Repeat passphrase',
                        ),
                      ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: busy || (exists == null && pending == null)
                          ? null
                          : () => guard(unlock),
                      icon: const Icon(Icons.fingerprint),
                      label: Text(
                        pending == null
                            ? 'Authenticate'
                            : 'Authenticate backup',
                      ),
                    ),
                    if (pending != null)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () {
                                lock();
                                inspect();
                              },
                        child: const Text('Cancel backup'),
                      ),
                    if (pending == null) ...[
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () => guard(
                                (_) => selectArchive(_ArchiveAction.verify),
                              ),
                        icon: const Icon(Icons.verified_outlined),
                        label: const Text('Verify account backup'),
                      ),
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () => guard(
                                (_) => selectArchive(_ArchiveAction.restore),
                              ),
                        icon: const Icon(Icons.restore),
                        label: const Text('Restore account backup'),
                      ),
                    ],
                  ] else if (editing == null) ...[
                    Text(
                      '${rows!.length} of ${PrivateAccount.limit} accounts',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Text(
                      'Manual snapshots. These amounts are separate from the LifeLedger ledger.',
                    ),
                    for (final (index, row) in rows!.indexed)
                      accountTile(index, row),
                    if (rows!.length < PrivateAccount.limit)
                      FilledButton.icon(
                        onPressed: busy ? null : () => edit(rows!.length),
                        icon: const Icon(Icons.add),
                        label: const Text('Add account'),
                      ),
                    OutlinedButton.icon(
                      onPressed: busy ? null : () => guard(export),
                      icon: const Icon(Icons.file_download_outlined),
                      label: const Text('Export encrypted account backup'),
                    ),
                    const Text(
                      'Keep this separate backup and passphrase. Complete ledger backups do not contain these account records.',
                    ),
                  ] else
                    Form(
                      key: form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            editing == rows!.length
                                ? 'Add account'
                                : 'Edit account',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          DropdownButtonFormField<String>(
                            initialValue:
                                draft['Type'] as String? ??
                                PrivateAccount.types.first,
                            decoration: const InputDecoration(
                              labelText: 'Account type',
                            ),
                            items: [
                              for (final type in PrivateAccount.types)
                                DropdownMenuItem(
                                  value: type,
                                  child: Text(type),
                                ),
                            ],
                            onChanged: busy ? null : (_) {},
                            onSaved: (v) => draft['Type'] = v!,
                          ),
                          for (final label in [
                            'Bank',
                            'Balance',
                            'Dr',
                            'Cr',
                            'Notes',
                          ])
                            textField(label),
                          ListTile(
                            leading: const Icon(Icons.event),
                            title: const Text('Due date (optional)'),
                            subtitle: Text(
                              (draft['Due'] as String? ?? '').isEmpty
                                  ? 'None'
                                  : draft['Due'] as String,
                            ),
                            onTap: busy ? null : chooseDue,
                            trailing: IconButton(
                              tooltip: 'Clear due date',
                              onPressed: busy
                                  ? null
                                  : () => setState(() => draft['Due'] = ''),
                              icon: const Icon(Icons.clear),
                            ),
                          ),
                          FilledButton(
                            onPressed: busy
                                ? null
                                : () => guard((token) async {
                                    draft.putIfAbsent('Due', () => '');
                                    await save(token);
                                  }),
                            child: const Text('Save account'),
                          ),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    draft.clear();
                                    editing = null;
                                  }),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    ),
  );
}
