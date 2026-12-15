import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app_security.dart';
import 'ledger_data.dart' show newId, dateKey;
import 'ledger_export.dart';
import 'vault_data.dart';

class VaultPage extends StatefulWidget {
  const VaultPage({super.key});
  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> with WidgetsBindingObserver {
  final repo = VaultRepository();
  String? envelope, password, error;
  List<VaultItem> items = [];
  bool loaded = false, busy = false;
  DateTime? backgrounded;
  int session = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    password = null;
    items = [];
    session++;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      backgrounded ??= DateTime.now();
    }
    if (state == AppLifecycleState.resumed) {
      final relock = shouldRelock(backgrounded, DateTime.now());
      backgrounded = null;
      if (relock && mounted) {
        final route = ModalRoute.of(context);
        if (route != null && !route.isCurrent) {
          Navigator.of(context).popUntil((candidate) => candidate == route);
        }
        lock();
      }
    }
  }

  void lock() {
    setState(() {
      password = null;
      items = [];
      session++;
    });
  }

  Future<void> load() async {
    try {
      final value = await repo.read();
      if (mounted) {
        setState(() {
          envelope = value;
          loaded = true;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Unable to read vault storage.');
      }
    }
  }

  void notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> run(Future<void> Function(int token) action) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    final token = session;
    try {
      await action(token);
    } catch (e) {
      notice(
        e is FormatException
            ? e.message
            : 'Could not complete this vault operation.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  bool active(int token) => mounted && session == token;
  Future<String?> askPassword(bool creating) => showDialog<String>(
    context: context,
    builder: (_) => VaultPasswordDialog(creating: creating),
  );
  Future<bool> confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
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
  Future<void> openVault() async => run((token) async {
    final secret = await askPassword(envelope == null);
    if (secret == null || !active(token)) {
      return;
    }
    if (envelope == null) {
      final sealed = await sealVault([], secret);
      if (!active(token)) {
        return;
      }
      await repo.write(sealed);
      if (!mounted) {
        return;
      }
      setState(() => envelope = sealed);
      if (!active(token)) {
        return;
      }
      setState(() {
        password = secret;
        items = [];
      });
    } else {
      final docs = await unsealVault(envelope!, secret);
      if (active(token)) {
        setState(() {
          password = secret;
          items = docs;
        });
      }
    }
  });
  Future<void> persist(List<VaultItem> docs, int token) async {
    final secret = password;
    if (secret == null || !active(token)) {
      return;
    }
    final sealed = await sealVault(docs, secret);
    if (!active(token)) {
      return;
    }
    await repo.write(sealed);
    if (!mounted) {
      return;
    }
    setState(() => envelope = sealed);
    if (active(token)) {
      setState(() => items = docs);
    }
  }

  Future<void> importFile() async => run((token) async {
    final result = await const MethodChannel('lifeledger/documents')
        .invokeMapMethod<String, dynamic>('openVault');
    if (result == null || !mounted || !active(token)) {
      return;
    }
    final bytes = result['bytes'];
    if (bytes is! Uint8List || bytes.isEmpty || bytes.length > vaultFileLimit) {
      throw const FormatException('Choose a file no larger than 4 MiB');
    }
    final name = (result['name'] as String? ?? 'document.bin').replaceAll(
      RegExp(r'[/\\\x00-\x1f\x7f]'),
      '_',
    );
    final draft = VaultItem(
      id: newId(),
      name: name.length > 180 ? name.substring(0, 180) : name,
      category: 'Other',
      expiry: '',
      bytes: bytes,
    );
    final item = await showDialog<VaultItem>(
      context: context,
      builder: (_) => VaultEditor(item: draft),
    );
    if (item == null || !active(token)) {
      return;
    }
    await persist([...items, item], token);
    if (active(token)) {
      notice('Encrypted copy saved. The original file is unchanged.');
    }
  });
  Future<void> edit(VaultItem item) async => run((token) async {
    final updated = await showDialog<VaultItem>(
      context: context,
      builder: (_) => VaultEditor(item: item),
    );
    if (updated == null || !active(token)) {
      return;
    }
    await persist(
      items.map((e) => e.id == item.id ? updated : e).toList(),
      token,
    );
  });
  Future<void> remove(VaultItem item) async => run((token) async {
    if (await confirm(
          'Delete encrypted copy?',
          'This removes the document from this vault. Existing exports and backups are unchanged.',
        ) &&
        active(token)) {
      await persist(items.where((e) => e.id != item.id).toList(), token);
    }
  });
  Future<void> exportOriginal(VaultItem item) async => run((token) async {
    if (!await confirm(
          'Export unencrypted file?',
          'The selected destination will receive a normal, readable copy. LifeLedger cannot protect that copy.',
        ) ||
        !active(token)) {
      return;
    }
    final ok = await saveDocument(item.name, item.mime, item.bytes);
    if (ok && active(token)) {
      notice('Original file exported.');
    }
  });
  Future<void> backup() async => run((token) async {
    if (envelope == null) {
      return;
    }
    final ok = await saveDocument(
      'LifeLedger-vault-${dateKey(DateTime.now())}.json',
      'application/json',
      Uint8List.fromList(utf8.encode(envelope!)),
    );
    if (ok && active(token)) {
      notice('Encrypted vault archive saved. Keep the vault passphrase.');
    }
  });
  Future<void> restore() async => run((token) async {
    if (envelope != null && password == null) {
      throw const FormatException(
        'Unlock the current vault before replacing it',
      );
    }
    final raw = await readBackup();
    if (raw == null || !active(token)) {
      return;
    }
    final secret = await askPassword(false);
    if (secret == null || !active(token)) {
      return;
    }
    final docs = await unsealVault(raw, secret);
    if (!active(token)) {
      return;
    }
    if (!await confirm(
          'Replace this vault?',
          'Restore ${docs.length} documents. This replaces the entire existing vault and uses the archive’s passphrase. Back up the current vault first.',
        ) ||
        !active(token)) {
      return;
    }
    await repo.write(raw);
    if (!mounted) {
      return;
    }
    setState(() => envelope = raw);
    if (active(token)) {
      lock();
      notice('Vault restored. Unlock with the archive passphrase.');
    }
  });
  String documentSubtitle(VaultItem item, String today) {
    final basic = '${item.category} • ${(item.bytes.length / 1024).ceil()} KB';
    if (item.expiry.isEmpty) {
      return basic;
    }
    final status = item.expiry.compareTo(today) < 0 ? 'Expired' : 'Expires';
    return '$basic\n$status ${item.expiry}';
  }

  @override
  Widget build(BuildContext context) {
    final open = password != null;
    final used = items.fold<int>(0, (n, e) => n + e.bytes.length);
    final today = dateKey(DateTime.now());
    final upcoming = dateKey(DateTime.now().add(const Duration(days: 30)));
    final expiring = items
        .where((e) => e.expiry.isNotEmpty && e.expiry.compareTo(upcoming) <= 0)
        .length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Life / Vault'),
        actions: [
          if (open)
            IconButton(
              onPressed: busy ? null : lock,
              tooltip: 'Lock vault',
              icon: const Icon(Icons.lock_outline),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (busy) const LinearProgressIndicator(),
            const SizedBox(height: 12),
            const Text(
              'Keep it private.',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w700,
                letterSpacing: -1.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              open ? 'Your encrypted document collection.' : 'Document names and contents stay encrypted until you unlock.',
            ),
            const SizedBox(height: 20),
            if (!loaded) ...[
              if (error != null) ...[
                Text(error!),
                TextButton(onPressed: load, child: const Text('Try again')),
              ] else
                const Center(child: CircularProgressIndicator()),
            ] else ...[
              if (!open) ...[
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF202D3A),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.lock_person_outlined,
                        size: 42,
                        color: Color(0xFFC8E8D8),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        envelope == null
                            ? 'Create a private vault'
                            : 'Vault locked',
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFF6F2E9),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Use a unique passphrase of at least 12 characters. There is no password recovery.',
                        style: TextStyle(color: Color(0xFFF6F2E9)),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: busy ? null : openVault,
                        child: Text(
                          envelope == null ? 'Create vault' : 'Unlock vault',
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC8E8D8),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${items.length} documents • $expiring expired / due soon',
                        style: const TextStyle(
                          color: Color(0xFF202D3A),
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: used / vaultTotalLimit,
                        color: const Color(0xFF527D68),
                        backgroundColor: Colors.white54,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${(used / 1024 / 1024).toStringAsFixed(2)} / 8 MiB used',
                        style: const TextStyle(color: Color(0xFF202D3A)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: busy ? null : importFile,
                  icon: const Icon(Icons.add),
                  label: const Text('Import document'),
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Text(
                      'No documents yet. Import a small PDF, image or other file (up to 4 MiB).',
                    ),
                  ),
                for (final item in items) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined),
                    title: Text(item.name),
                    subtitle: Text(documentSubtitle(item, today)),
                    isThreeLine: item.expiry.isNotEmpty,
                    trailing: PopupMenuButton<String>(
                      enabled: !busy,
                      onSelected: (action) {
                        switch (action) {
                          case 'edit':
                            edit(item);
                          case 'export':
                            exportOriginal(item);
                          case 'delete':
                            remove(item);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit details'),
                        ),
                        PopupMenuItem(
                          value: 'export',
                          child: Text('Export original'),
                        ),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ),
                  const Divider(),
                ],
              ],
              const SizedBox(height: 20),
              const Text(
                'Vault archive',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const Text(
                'Separate from financial and organiser backups. Save both archives to protect all your data.',
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cloud_upload_outlined),
                title: const Text('Back up encrypted vault'),
                subtitle: const Text('Device storage or Google Drive'),
                onTap: busy || envelope == null ? null : backup,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.restore),
                title: const Text('Restore encrypted vault'),
                subtitle: Text(
                  envelope != null && !open
                      ? 'Unlock this vault before replacing it'
                      : 'Requires original vault passphrase',
                ),
                onTap: busy || (envelope != null && !open) ? null : restore,
              ),
              const Text(
                'Imported originals and exported files remain outside this vault. Lock when finished; the vault also relocks after one minute away.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class VaultEditor extends StatefulWidget {
  final VaultItem item;
  const VaultEditor({super.key, required this.item});
  @override
  State<VaultEditor> createState() => _VaultEditorState();
}

class _VaultEditorState extends State<VaultEditor> {
  late final TextEditingController name;
  late String category, expiry;
  String? error;
  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.item.name);
    category = widget.item.category;
    expiry = widget.item.expiry;
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Document details'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: name,
            maxLength: 180,
            decoration: InputDecoration(
              labelText: 'File name (include extension)',
              errorText: error,
            ),
          ),
          DropdownButton<String>(
            value: category,
            isExpanded: true,
            items: vaultCategories
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (v) => setState(() => category = v!),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(expiry.isEmpty ? 'No expiry date' : expiry),
            leading: const Icon(Icons.event),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: expiry.isEmpty
                    ? DateTime.now()
                    : DateTime.parse(expiry),
                firstDate: DateTime(1900),
                lastDate: DateTime(2100, 12, 31),
              );
              if (picked != null && mounted) {
                setState(() => expiry = dateKey(picked));
              }
            },
          ),
          if (expiry.isNotEmpty)
            TextButton(
              onPressed: () => setState(() => expiry = ''),
              child: const Text('Clear expiry'),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          try {
            final item = VaultItem.fromMap({
              ...widget.item.toMap(),
              'name': name.text.trim(),
              'category': category,
              'expiry': expiry,
            });
            Navigator.pop(context, item);
          } catch (_) {
            setState(() => error = 'Enter a valid file name');
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class VaultPasswordDialog extends StatefulWidget {
  final bool creating;
  const VaultPasswordDialog({super.key, required this.creating});
  @override
  State<VaultPasswordDialog> createState() => _VaultPasswordDialogState();
}

class _VaultPasswordDialogState extends State<VaultPasswordDialog> {
  final form = GlobalKey<FormState>();
  final one = TextEditingController(), two = TextEditingController();
  @override
  void dispose() {
    one.dispose();
    two.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.creating ? 'Create vault passphrase' : 'Unlock vault archive',
    ),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.creating
                  ? 'Choose a strong, unique passphrase (12+ characters). Write it down somewhere safe. No recovery is available.'
                  : 'Enter the passphrase used to encrypt these documents.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: one,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Passphrase'),
              validator: (v) =>
                  v == null || v.isEmpty || (widget.creating && v.length < 12)
                  ? 'Enter a valid passphrase'
                  : null,
            ),
            if (widget.creating) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: two,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Confirm passphrase',
                ),
                validator: (v) =>
                    v != one.text ? 'Passphrases do not match' : null,
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, one.text);
          }
        },
        child: Text(widget.creating ? 'Create vault' : 'Unlock'),
      ),
    ],
  );
}
