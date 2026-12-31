import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';

import 'backup_crypto.dart';
import 'ledger_data.dart';

class AccountBook extends StatefulWidget {
  const AccountBook({super.key});
  @override
  State<AccountBook> createState() => _AccountBookState();
}

class _AccountBookState extends State<AccountBook> with WidgetsBindingObserver {
  static const types = ['Savings', 'Current', 'Joint', 'NRI', 'Demat', 'Other'];
  final password = TextEditingController(), repeat = TextEditingController();
  final form = GlobalKey<FormState>();
  List<Map<String, dynamic>>? rows;
  String? keyText, raw;
  File? file;
  int generation = 0;
  bool busy = false;
  int? editing;
  String message = '';
  final draft = <String, dynamic>{};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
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
      file = null;
      draft.clear();
      message = '';
    });
  }

  Future<void> guard(Future<void> Function(int) fn) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await fn(generation);
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Could not open or save. Check authentication and reopen Accounts.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> unlock(int token) async {
    final f = File(
      '${(await getApplicationSupportDirectory()).path}/private-accounts-v1.enc',
    );
    final previous = await f.exists() ? await f.readAsString() : null;
    if (!mounted || token != generation) return;
    final secret = password.text;
    if (secret.length < 12 || (previous == null && secret != repeat.text)) {
      setState(
        () => message =
            'Use 12+ characters and repeat the passphrase for a new book.',
      );
      return;
    }
    password.clear();
    repeat.clear();
    final auth = LocalAuthentication();
    if (!await auth.authenticate(
      localizedReason: 'Open private accounts',
      biometricOnly: true,
    )) {
      throw StateError('Locked');
    }
    if (!mounted || token != generation) return;
    final data = previous == null
        ? <Map<String, dynamic>>[]
        : (jsonDecode(await decryptBackup(previous, secret)) as List)
              .cast<Map<String, dynamic>>()
              .toList();
    if (!mounted || token != generation) return;
    if (data.length > 3) throw const FormatException();
    setState(() {
      file = f;
      raw = previous;
      keyText = secret;
      rows = data;
    });
  }

  Future<void> save(int token) async {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    final next = [...rows!];
    final record = Map<String, dynamic>.of(draft);
    if (editing == next.length) {
      next.add(record);
    } else {
      next[editing!] = record;
    }
    if (next.length > 3) throw const FormatException();
    final f = file!;
    final sealed = await encryptBackup(jsonEncode(next), keyText!);
    if (!mounted || token != generation) return;
    if ((await f.exists() ? await f.readAsString() : null) != raw) {
      throw StateError('File changed');
    }
    final temp = File('${f.path}.tmp');
    await temp.writeAsString(sealed, flush: true);
    if (!mounted || token != generation) return;
    await temp.rename(f.path);
    if (!mounted || token != generation) return;
    setState(() {
      rows = next;
      raw = sealed;
      editing = null;
      draft.clear();
    });
  }

  String amount(int p) => '${p ~/ 100}.${(p % 100).toString().padLeft(2, "0")}';
  void edit(int i) => setState(() {
    editing = i;
    draft.clear();
    if (i < rows!.length) draft.addAll(rows![i]);
  });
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
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (busy) const LinearProgressIndicator(),
          if (message.isNotEmpty) Text(message),
          if (rows == null) ...[
            const Icon(Icons.fingerprint, size: 54),
            const Text(
              'Test data only. Requires device biometrics and a separate passphrase. Other enrolled biometrics may be accepted. No recovery or backup for this book. Never enter PINs or card credentials.',
            ),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Passphrase · 12+ characters',
              ),
            ),
            TextField(
              controller: repeat,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Repeat for first use',
              ),
            ),
            FilledButton(
              onPressed: busy ? null : () => guard(unlock),
              child: const Text('Authenticate'),
            ),
          ] else if (editing == null) ...[
            const Text('Manual snapshots · Separate from ledger totals'),
            for (final (i, r) in rows!.indexed)
              Card(
                child: ListTile(
                  onTap: () => edit(i),
                  leading: const Icon(Icons.account_balance),
                  title: Text('${r["Bank"]} · ${r["Type"]}'),
                  subtitle: Text(
                    'Balance ₹${amount(r["Balance"])}\nDr ₹${amount(r["Dr"])}   Cr ₹${amount(r["Cr"])}\n${r["Due"]} ${r["Notes"]}',
                  ),
                ),
              ),
            if (rows!.length < 3)
              FilledButton(
                onPressed: () => edit(rows!.length),
                child: const Text('Add account'),
              ),
          ] else
            Form(
              key: form,
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: draft['Type'] ?? types.first,
                    items: [
                      for (final type in types)
                        DropdownMenuItem(value: type, child: Text(type)),
                    ],
                    onChanged: (_) {},
                    onSaved: (v) => draft['Type'] = v,
                  ),
                  for (final label in [
                    'Bank',
                    'Balance',
                    'Dr',
                    'Cr',
                    'Notes',
                    'Due',
                  ])
                    Builder(
                      builder: (_) {
                        final money = ['Balance', 'Dr', 'Cr'].contains(label);
                        return TextFormField(
                          initialValue: money
                              ? amount(draft[label] ?? 0)
                              : draft[label] ?? '',
                          maxLength: label == 'Notes' ? 300 : 80,
                          decoration: InputDecoration(
                            labelText: label == 'Due'
                                ? 'Due date (YYYY-MM-DD)'
                                : label,
                          ),
                          validator: (v) {
                            final value = v!.trim();
                            if (money && parseNonnegative(value) == null) {
                              return 'Use a non-negative amount with at most two decimals';
                            }
                            if (label == 'Bank' && value.isEmpty) {
                              return 'Enter bank name';
                            }
                            if (label == 'Due' && value.isNotEmpty) {
                              final date = DateTime.tryParse(value);
                              if (date == null || dateKey(date) != value) {
                                return 'Invalid date';
                              }
                            }
                            return null;
                          },
                          onSaved: (v) => draft[label] = money
                              ? parseNonnegative(v!)
                              : v!.trim(),
                        );
                      },
                    ),
                  FilledButton(
                    onPressed: busy ? null : () => guard(save),
                    child: const Text('Save snapshot'),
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
  );
}
