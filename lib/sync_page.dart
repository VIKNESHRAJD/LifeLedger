import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'backup_crypto.dart';
import 'ledger_data.dart';
import 'ledger_export.dart';
import 'sync_policy.dart';

class SyncPage extends StatefulWidget {
  final LedgerStore store;
  final bool desktop;
  final Future<bool> Function()? authorize;
  const SyncPage({
    super.key,
    required this.store,
    required this.desktop,
    this.authorize,
  });
  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  bool busy = false;
  String status = 'Choose an encrypted revision to exchange.';
  LedgerStore get s => widget.store;
  Future<void> run(Future<void> Function() operation) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = 'Working…';
    });
    try {
      await operation();
    } on FormatException catch (e) {
      status = e.message;
    } catch (_) {
      status = 'Operation interrupted. Check your records and saved files before retrying.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String?> passphrase() async {
    final controller = TextEditingController();
    final form = GlobalKey<FormState>();
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sync passphrase'),
        content: Form(
          key: form,
          child: TextFormField(
            controller: controller,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'At least 12 characters',
              helperText: 'Use the same passphrase on both devices.',
            ),
            validator: (v) => v == null || v.length < 12
                ? 'Enter at least 12 characters.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(c, controller.text);
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 400), controller.dispose);
    return result;
  }

  Future<bool> confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(message)),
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
  String stamp() =>
      DateTime.now().toUtc().toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
  Future<bool> write(String prefix, String encrypted) => saveDocument(
    'LifeLedger-$prefix-${stamp()}.json',
    'application/json',
    Uint8List.fromList(utf8.encode(encrypted)),
  );
  String summary(LedgerSnapshot v) {
    final totals = Totals.of(v.entries);
    return '${v.entries.length} transactions · ${v.accounts.length} accounts · ${v.organiser.length} organiser items\nIncome ₹${(totals.income / 100).toStringAsFixed(2)} · expenses ₹${(totals.expense / 100).toStringAsFixed(2)}';
  }

  Future<void> publish() => run(() async {
    final snapshot = await s.syncRead(readSyncSnapshot);
    final revision = await SyncRevision.create(snapshot, await s.syncMarker());
    if (!mounted) return;
    if (!await confirm(
      'Export revision?',
      '${summary(snapshot)}\n\nKeep this file until the other device imports it. Do not publish another changed revision until it has been imported.',
    )) {
      status = 'Export cancelled.';
      return;
    }
    if (!mounted) return;
    final pass = await passphrase();
    if (pass == null || !mounted) {
      status = 'Export cancelled.';
      return;
    }
    final encrypted = await encryptBackup(revision.encode(), pass);
    if (!mounted) return;
    if (!await write('sync', encrypted)) {
      status = 'No revision saved.';
      return;
    }
    try {
      await s.syncSetMarker(revision.marker);
    } catch (_) {
      status = 'Revision file saved but local baseline could not be recorded. Import this same file on this device before making further edits.';
      return;
    }
    status = 'Encrypted revision exported. Import it on the other device before making more edits.';
  });
  Future<void> receive() => run(() async {
    final raw = await readBackup();
    if (raw == null || !mounted) {
      status = 'Import cancelled.';
      return;
    }
    if (!isEncryptedBackup(raw)) {
      throw const FormatException('Choose an encrypted sync revision file.');
    }
    final pass = await passphrase();
    if (pass == null || !mounted) {
      status = 'Import cancelled.';
      return;
    }
    final revision = await SyncRevision.decode(await decryptBackup(raw, pass));
    final local = await s.syncRead(readSyncSnapshot);
    final initialDigest = await syncDigest(local);
    final decision = await syncDecision(
      local,
      revision,
      desktop: widget.desktop,
      paired: await s.syncMarker() != null,
    );
    if (!mounted) return;
    if (decision == SyncDecision.conflict) {
      throw const FormatException(
        'Conflict: this ledger is not the expected baseline. No records changed. Keep both devices and export ordinary backups for manual reconciliation.',
      );
    }
    if (decision == SyncDecision.missingReceipt) {
      throw const FormatException(
        'Incoming revision includes unknown Android receipt references. No records changed. Receipt images must be transferred separately.',
      );
    }
    final same = decision == SyncDecision.identical;
    if (!await confirm(
      same ? 'Confirm matching revision' : 'Review incoming revision',
      'Current:\n${summary(local)}\n\nIncoming:\n${summary(revision.snapshot)}\n\n${same ? 'Records are identical; only the sync baseline will be recorded.' : 'The finance and organiser tables will be replaced as a single transaction. An encrypted safety backup must be saved first. Receipt images and settings are not replaced.'}',
    )) {
      status = 'Import cancelled.';
      return;
    }
    if (!mounted) return;
    if (widget.authorize != null) {
      if (!await widget.authorize!()) {
        status = 'Authentication cancelled.';
        return;
      }
    }
    if (!mounted) return;
    if (!same) {
      final safety = await encryptBackup(jsonEncode(local.toMap()), pass);
      if (!mounted) return;
      if (!await write('pre-sync-backup', safety)) {
        status = 'Safety backup not saved. No records changed.';
        return;
      }
    }
    if (!mounted) return;
    // Recheck actual SQLite contents inside the write transaction, not just the UI cache.
    if (same) {
      await s.syncSetMarker(
        revision.marker,
        verify: (db) async {
          if (await syncDigest(await readSyncSnapshot(db)) != initialDigest) {
            throw const FormatException(
              'Ledger changed after review. No import applied.',
            );
          }
        },
      );
    } else {
      await s.restoreSnapshot(
        revision.snapshot,
        syncRevision: revision.marker,
        beforeReplace: (db) async {
          if (await syncDigest(await readSyncSnapshot(db)) != initialDigest) {
            throw const FormatException(
              'Ledger changed after review. No import applied.',
            );
          }
        },
      );
    }
    status = same
        ? 'Matching revision confirmed.'
        : 'Revision imported. Your safety backup is separate.';
  });
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Life / Relay')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Your devices. In step.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text('Encrypted revision exchange · no server'),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.sync,
                    size: 34,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text('Relay', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(status),
                  if (busy) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: busy ? null : publish,
            icon: const Icon(Icons.upload_file),
            label: const Text('Export encrypted revision'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : receive,
            icon: const Icon(Icons.file_download_outlined),
            label: const Text('Import encrypted revision'),
          ),
          const SizedBox(height: 24),
          Text(
            'How to use Relay',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          const Text(
            '1. Start with one device containing your records and an empty or identical second ledger.\n\n2. Export on the device you edited. Transfer the encrypted JSON using USB, a local file-sharing tool or your own Drive folder.\n\n3. Import on the other device before editing there. Keep the revision file and use the same passphrase.\n\nIf both devices edit independently, Relay blocks replacement. It does not merge divergent records. Receipt images, app settings and chat history stay on their original devices. No background uploads or direct Wi-Fi pairing.',
          ),
        ],
      ),
    ),
  );
}
