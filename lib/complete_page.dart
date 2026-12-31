import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'backup_crypto.dart';
import 'complete_backup.dart';
import 'app_security.dart';
import 'ledger_data.dart';
import 'ledger_export.dart';
import 'receipt_store.dart';
import 'sync_policy.dart';

class CompletePage extends StatefulWidget {
  final LedgerStore store;
  const CompletePage({super.key, required this.store});
  @override
  State<CompletePage> createState() => _CompletePageState();
}

class _CompletePageState extends State<CompletePage> {
  final repo = ReceiptRepository();
  static const reminders = MethodChannel('lifeledger/reminders');
  bool busy = false;
  String status = '';
  void notice(String value) {
    if (mounted) {
      setState(() => status = value);
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } on FormatException catch (e) {
      notice(e.message);
    } on PlatformException catch (e) {
      notice('Android operation failed: ${e.code}');
    } catch (e) {
      notice(
        'Operation stopped (${e.runtimeType}). Check the recovery instructions.',
      );
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<String?> password(bool create) => showDialog<String>(
    context: context,
    builder: (_) => _CompletePassword(create: create),
  );
  Future<bool> confirm(String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Restore complete backup?'),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Restore'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> export() async => run(() async {
    final pass = await password(true);
    if (pass == null || !mounted) return;
    final receiptRows = await repo.list();
    final bundle = CompleteBackup(
      ledger: widget.store.snapshot,
      receipts: await repo.archive(receiptRows),
      preferences: widget.store.personalisation,
      dark: widget.store.dark,
    );
    if (bundle.missingReferences.isNotEmpty) {
      throw const FormatException(
        'Some ledger receipt references have no local image. Recover the old receipts or use separate backups first.',
      );
    }
    final serialized = bundle.encode();
    await CompleteBackup.decode(serialized);
    final encrypted = await encryptBackup(serialized, pass);
    if (!mounted) return;
    final saved = await saveDocument(
      'LifeLedger-complete-${dateKey(DateTime.now())}.json',
      'application/json',
      Uint8List.fromList(utf8.encode(encrypted)),
    );
    if (saved) {
      notice(
        'Encrypted recovery bundle saved. Keep a second copy and remember your passphrase.',
      );
    }
  });
  Future<void> verify() async => run(() async {
    final raw = await readBackup();
    if (raw == null || !mounted) return;
    final pass = await password(false);
    if (pass == null || !mounted) return;
    final bundle = await CompleteBackup.decode(await decryptBackup(raw, pass));
    if (bundle.missingReferences.isNotEmpty) {
      throw const FormatException(
        'Backup contains missing receipt references.',
      );
    }
    validatedLedgerRestore(bundle.ledger);
    notice(
      'Backup verified: ${bundle.ledger.entries.length} entries, '
      '${bundle.receipts.length} receipt images. No data changed.',
    );
  });
  Future<void> restore() async => run(() async {
    final raw = await readBackup();
    if (raw == null || !mounted) return;
    final pass = await password(false);
    if (pass == null || !mounted) return;
    final bundle = await CompleteBackup.decode(await decryptBackup(raw, pass));
    if (bundle.missingReferences.isNotEmpty) {
      throw const FormatException(
        'Backup contains missing receipt references. No data changed.',
      );
    }
    validatedLedgerRestore(bundle.ledger);
    validateReceiptMerge(await repo.list(), bundle.receipts);
    final preview = syncCanonical(
      await widget.store.syncRead(readSyncSnapshot),
    );
    if (!mounted) return;
    final ok = await confirm(
      'Replace all current finance and organiser records with ${bundle.ledger.entries.length} entries; merge ${bundle.receipts.length} receipt images without deleting unrelated receipts; restore display preferences. Export your current data first. Legacy archives and device lock are unchanged. The two databases cannot be restored atomically.',
    );
    if (!ok || !mounted) {
      return;
    }
    if (widget.store.appLock) {
      final authorized = await authenticateDevice();
      if (!mounted) {
        return;
      }
      if (!authorized) {
        notice('Device authentication unsuccessful. No recovery changes made.');
        return;
      }
    }
    if (syncCanonical(await widget.store.syncRead(readSyncSnapshot)) !=
        preview) {
      throw const FormatException('Ledger changed. Review the backup again.');
    }
    if (!mounted) return;
    // Receipts first so ledger links do not point to missing images on success.
    await repo.merge(bundle.receipts);
    try {
      await widget.store.restoreSnapshot(
        bundle.ledger,
        restorePreferences: bundle.preferences,
        restoreDark: bundle.dark,
        beforeReplace: (tx) async {
          if (syncCanonical(await readSyncSnapshot(tx)) != preview) {
            throw const FormatException('Ledger changed during recovery.');
          }
        },
      );
    } catch (_) {
      notice(
        'Receipts may have been merged. Ledger or display recovery could not be confirmed. Keep the source and pre-restore copies. Reopen and verify records before retrying.',
      );
      return;
    }
    notice('Recovery complete. Verify balances, tasks and receipt links.');
  });
  Future<void> reminder(String method) async => run(() async {
    final result = await reminders.invokeMethod<String>(method);
    notice(result ?? 'No reminder status returned.');
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Life / Recovery & reminders')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Keep what matters.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'A single encrypted recovery bundle for finance, organiser, local receipts and display preferences.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: busy ? null : export,
            icon: const Icon(Icons.cloud_upload_outlined),
            label: const Text('Export complete backup'),
          ),
          OutlinedButton.icon(
            onPressed: busy ? null : verify,
            icon: const Icon(Icons.verified_outlined),
            label: const Text('Verify backup without restoring'),
          ),
          OutlinedButton.icon(
            onPressed: busy ? null : restore,
            icon: const Icon(Icons.restore),
            label: const Text('Restore complete backup'),
          ),
          const Text(
            'Choose a local folder or Google Drive in the Android file picker. Maximum receipt images: 8 MiB per bundle; total plaintext: 14 MiB. For larger collections use separate receipt exports. Legacy encrypted documents and private Accounts are not included. Export the encrypted Accounts backup separately.',
          ),
          const Divider(height: 32),
          Text('Daily review', style: Theme.of(context).textTheme.titleLarge),
          const Text(
            'A generic Android notification around 9 AM to review your tasks, bills and subscriptions. No financial details appear in the notification. Android may delay delivery.',
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Enable daily reminder'),
            enabled: !busy,
            onTap: busy ? null : () => reminder('enable'),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_off_outlined),
            title: const Text('Disable daily reminder'),
            enabled: !busy,
            onTap: busy ? null : () => reminder('disable'),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Reminder status'),
            enabled: !busy,
            onTap: busy ? null : () => reminder('status'),
          ),
          if (busy) const LinearProgressIndicator(),
          if (status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SelectableText(status),
            ),
          const Divider(height: 32),
          const Text(
            'Local databases and ordinary Excel exports are not separately encrypted. Keep verified encrypted recovery copies before updating or changing signing keys.',
          ),
        ],
      ),
    ),
  );
}

class _CompletePassword extends StatefulWidget {
  final bool create;
  const _CompletePassword({required this.create});
  @override
  State<_CompletePassword> createState() => _CompletePasswordState();
}

class _CompletePasswordState extends State<_CompletePassword> {
  final first = TextEditingController(), second = TextEditingController();
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    first.dispose();
    second.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.create ? 'Protect recovery bundle' : 'Unlock recovery bundle',
    ),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: first,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Passphrase'),
              validator: (v) =>
                  v == null || v.isEmpty || (widget.create && v.length < 12)
                  ? 'Use at least 12 characters for a new backup'
                  : null,
            ),
            if (widget.create)
              TextFormField(
                controller: second,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Repeat passphrase',
                ),
                validator: (v) =>
                    v != first.text ? 'Passphrases do not match' : null,
              ),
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
          if (form.currentState!.validate()) Navigator.pop(context, first.text);
        },
        child: const Text('Continue'),
      ),
    ],
  );
}
