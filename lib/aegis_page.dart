import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'aegis_model.dart';
import 'aegis_store.dart';
import 'app_security.dart';
import 'atlas_appearance.dart';
import 'ledger_export.dart';

class AegisPage extends StatefulWidget {
  const AegisPage({super.key});
  @override
  State<AegisPage> createState() => _AegisPageState();
}

class _AegisPageState extends State<AegisPage> {
  AegisPolicyStore? repository;
  AegisPolicy? policy;
  Map<String, Object?>? status;
  bool busy = false;
  String? message;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final repo = await AegisPolicyStore.open();
      final next = await repo.read();
      if (mounted) {
        setState(() {
          repository = repo;
          policy = next;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Privacy policy unavailable. Existing settings were not changed.',
        );
      }
    }
    try {
      final s = await const MethodChannel('lifeledger/privacy')
          .invokeMapMethod<String, Object?>('status');
      if (mounted) {
        setState(() => status = s);
      }
    } catch (_) {
      if (mounted) {
        setState(() => status = null);
      }
    }
  }

  void notice(String value) {
    if (mounted) {
      setState(() => message = value);
    }
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (!await authenticateDevice() || !mounted) {
        notice('Device authentication required.');
        return;
      }
      await work();
    } catch (_) {
      notice(
        'Operation did not complete. Check the archive, recovery key and available storage.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<String?> password(bool creating) => showDialog<String>(
    context: context,
    builder: (_) => _AegisPassword(creating: creating),
  );
  Future<bool> confirm(String title, String text) async =>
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
              child: const Text('Continue'),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> setLock(String name, bool value) => run(() async {
    final repo = repository;
    if (repo == null) {
      return;
    }
    final old = await repo.read();
    final next = old.change(name, value);
    if (!mounted) {
      return;
    }
    await repo.save(next);
    if (mounted) {
      setState(() => policy = next);
    }
    notice('Entry authentication updated.');
  });
  String filename(AegisKind kind, String label) =>
      'LifeLedger-AEGIS-${kind.name}-$label-${DateTime.now().toUtc().toIso8601String().replaceAll(':', '-')}.json';
  Future<bool> saveArchive(AegisKind kind, String label, String raw) =>
      saveDocument(
        filename(kind, label),
        'application/json',
        Uint8List.fromList(utf8.encode(raw)),
      );

  Future<void> export(AegisKind kind) => run(() async {
    if (!mounted) {
      return;
    }
    final pw = await password(true);
    if (pw == null || !mounted) {
      return;
    }
    final archive = await AegisRecovery.snapshot(kind);
    final raw = await AegisRecovery.seal(archive, pw);
    if (!mounted) {
      return;
    }
    final saved = await saveArchive(kind, 'backup', raw);
    notice(
      saved
          ? 'Encrypted archive written. Use Verify to check the saved copy.'
          : 'Export cancelled.',
    );
  });

  Future<void> inspect({required bool replace}) => run(() async {
    final raw = await readBackup();
    if (raw == null || !mounted) {
      return;
    }
    final pw = await password(false);
    if (pw == null || !mounted) {
      return;
    }
    final archive = await AegisRecovery.open(raw, pw);
    final count = archive.validate();
    if (!mounted) {
      return;
    }
    if (!replace) {
      notice(
        'Verified ${archive.kind.name}: $count records · ${archive.created.toLocal().toString().substring(0, 16)}. No data changed.',
      );
      return;
    }
    if (!await confirm(
          'Restore ${archive.kind.name}?',
          'The verified archive contains $count records. '
              'Restoring replaces that module, not other data. First save an encrypted copy of its current contents using this archive password.',
        ) ||
        !mounted) {
      return;
    }
    final before = await AegisRecovery.snapshot(archive.kind);
    final rollback = await AegisRecovery.seal(before, pw);
    if (!mounted) {
      return;
    }
    if (!await saveArchive(archive.kind, 'rollback', rollback) || !mounted) {
      notice('Restore cancelled; no records replaced.');
      return;
    }
    // Authentication is repeated after returning from the external file picker.
    if (!await authenticateDevice() || !mounted) {
      notice('Restore cancelled; authentication required.');
      return;
    }
    final latest = await AegisRecovery.snapshot(archive.kind);
    if (latest.payload != before.payload) {
      notice('Current records changed; restore stopped.');
      return;
    }
    if (!mounted) {
      return;
    }
    if (!await confirm(
          'Replace current records?',
          'Your rollback archive is saved. The incoming data will be stored using local device protection.',
        ) ||
        !mounted) {
      return;
    }
    await AegisRecovery.restore(archive);
    notice('Recovery completed. Open the module to verify your records.');
  });

  Widget panel(String title, List<Widget> contents) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AtlasGlass(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          ...contents,
        ],
      ),
    ),
  );
  Widget check(String title, String key) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      status?[key] == true ? Icons.check_circle_outline : Icons.info_outline,
    ),
    title: Text(title),
    trailing: Text(
      status?[key] == true
          ? 'Enabled'
          : status?[key] == false
          ? 'Off'
          : 'Unknown',
    ),
  );
  @override
  Widget build(BuildContext context) {
    final p = policy;
    return Scaffold(
      appBar: AppBar(
        title: const Text('A E G I S'),
        actions: [
          IconButton(
            tooltip: 'Refresh privacy checks',
            onPressed: busy ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (busy) const LinearProgressIndicator(),
            if (message != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(message!),
              ),
            panel('Privacy status', [
              check('Device screen lock', 'deviceSecure'),
              check('Secure window', 'secureWindow'),
              check('OS backup disabled', 'backupDisabled'),
              check('Cleartext blocked', 'cleartextBlocked'),
            ]),
            panel('Entry authentication', [
              if (p == null)
                const Text('Privacy settings unavailable.')
              else ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Moments journal'),
                  value: p.journal,
                  onChanged: busy ? null : (v) => setLock('moments', v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Scholar notebook'),
                  value: p.notebook,
                  onChanged: busy ? null : (v) => setLock('scholar', v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Selene'),
                  value: p.cycle,
                  onChanged: busy ? null : (v) => setLock('selene', v),
                ),
              ],
              const Text(
                'Applies to entry through the module launcher. Existing global lock and storage protections are separate.',
              ),
            ]),
            panel('Encrypted recovery', [
              const Text(
                'Create a portable archive using a passphrase or generated recovery key. Choose local storage or Drive if available in the Android file picker.',
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: busy ? null : () => export(AegisKind.journal),
                icon: const Icon(Icons.book_outlined),
                label: const Text('Back up journal'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: busy ? null : () => export(AegisKind.notebook),
                icon: const Icon(Icons.school_outlined),
                label: const Text('Back up notebook'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: busy ? null : () => inspect(replace: false),
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('Verify archive'),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : () => inspect(replace: true),
                icon: const Icon(Icons.restore),
                label: const Text('Restore archive'),
              ),
              const Text(
                'Keep the recovery key separately. AEGIS cannot recover a forgotten key. Maximum 12 MiB before encryption.',
              ),
            ]),
            panel('Coverage', [
              const Text(
                'Academia: use its own Security tab. Finance: use Data backups. Selene is not included in AEGIS archives. No automatic cloud upload or notification changes.',
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _AegisPassword extends StatefulWidget {
  final bool creating;
  const _AegisPassword({required this.creating});
  @override
  State<_AegisPassword> createState() => _AegisPasswordState();
}

class _AegisPasswordState extends State<_AegisPassword> {
  final pw = TextEditingController(), repeat = TextEditingController();
  String? error;
  bool generated = false;
  @override
  void dispose() {
    pw.dispose();
    repeat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.creating ? 'Recovery passphrase' : 'Open encrypted archive',
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Use at least 12 characters. Keep the key somewhere safe, separately from the archive.',
          ),
          if (widget.creating)
            OutlinedButton(
              onPressed: () {
                setState(() {
                  pw.text = aegisRecoveryKey();
                  repeat.clear();
                  generated = true;
                });
              },
              child: const Text('Generate recovery key'),
            ),
          TextField(
            controller: pw,
            obscureText: !generated,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Passphrase / key',
              errorText: error,
            ),
          ),
          if (generated)
            const Text(
              'Write down this key privately, then re-enter it below.',
            ),
          if (widget.creating)
            TextField(
              controller: repeat,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Confirm passphrase',
              ),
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
          if (pw.text.length < 12 ||
              (widget.creating && repeat.text != pw.text)) {
            setState(
              () => error = 'Use 12+ characters and matching confirmation',
            );
            return;
          }
          Navigator.pop(context, pw.text);
        },
        child: const Text('Continue'),
      ),
    ],
  );
}
