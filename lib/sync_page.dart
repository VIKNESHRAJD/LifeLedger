import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'backup_crypto.dart';
import 'continuum_documents.dart';
import 'continuum_model.dart';
import 'continuum_surface.dart';
import 'ledger_data.dart';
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
  String status = 'Ready for offline exchange.';
  LedgerStore get s => widget.store;
  Future<void> run(Future<void> Function() operation) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      status = 'Working…';
    });
    try {
      await operation();
    } on FormatException catch (e) {
      status = e.message;
    } catch (_) {
      status = 'Operation interrupted. Check the saved files and local records before retrying.';
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<String?> passphrase({bool creating = false}) => showDialog<String>(
    context: context,
    builder: (_) => _ContinuumPassword(creating: creating),
  );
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

  Future<String?> pickEncrypted() async {
    final raw = await readBackup();
    if (raw != null && utf8.encode(raw).length > 20 * 1024 * 1024) {
      throw const FormatException('Encrypted revision is too large.');
    }
    return raw;
  }

  Future<SyncRevision?> pickCheckpoint(String pass) async {
    final raw = await pickEncrypted();
    if (raw == null) {
      return null;
    }
    return SyncRevision.decode(await decryptBackup(raw, pass));
  }

  Future<void> checkCurrent(String digest) async {
    if (await syncDigest(await s.syncRead(readSyncSnapshot)) != digest) {
      throw const FormatException(
        'Ledger changed. No import applied; start again.',
      );
    }
  }

  Future<void> verifyState(
    DatabaseExecutor db,
    String digest,
    String? marker,
  ) async {
    if (await syncDigest(await readSyncSnapshot(db)) != digest) {
      throw const FormatException('Ledger changed after review.');
    }
    final rows = await db.query(
      'preferences',
      where: 'key = ?',
      whereArgs: ['relay_revision_v1'],
    );
    final actual = rows.isEmpty ? null : rows.first['value'];
    if (actual != marker) {
      throw const FormatException('Local baseline changed after review.');
    }
  }

  Future<bool> authorized() async =>
      widget.authorize == null || await widget.authorize!();

  Future<void> publish({required bool incremental}) => run(() async {
    final snapshot = await s.syncRead(readSyncSnapshot);
    final current = await syncDigest(snapshot);
    final marker = await s.syncMarker();
    if (!mounted) {
      return;
    }
    final pass = await passphrase(creating: !incremental);
    if (pass == null || !mounted) {
      status = 'Export cancelled.';
      return;
    }
    String clear;
    String newMarker;
    String detail;
    if (incremental) {
      if (!await confirm(
        'Select shared checkpoint',
        'Choose the full encrypted revision already shared by both devices. Use the same passphrase.',
      )) {
        status = 'Export cancelled.';
        return;
      }
      if (!mounted) {
        return;
      }
      final base = await pickCheckpoint(pass);
      if (base == null || !mounted) {
        status = 'Export cancelled.';
        return;
      }
      final parts = marker?.split(':');
      if (parts == null ||
          parts.length != 2 ||
          !(parts[1] == base.digest ||
              (parts[0] == base.digest && parts[1] == current))) {
        throw const FormatException(
          'The selected checkpoint is not the local shared revision. Export or import a full checkpoint first.',
        );
      }
      final delta = await ContinuumDelta.create(base.snapshot, snapshot);
      if (delta.additions == 0 && delta.removals == 0) {
        status = 'No changes since this checkpoint.';
        return;
      }
      clear = delta.encode();
      // Round-trip the generated delta before exporting.
      await ContinuumDelta.decode(clear).apply(base.snapshot);
      newMarker = delta.marker;
      detail =
          '${delta.additions} added · ${delta.removals} removed record versions. Edits count as a removal and an addition.';
    } else {
      final revision = await SyncRevision.create(snapshot, marker);
      clear = revision.encode();
      newMarker = revision.marker;
      detail = summary(snapshot);
    }
    if (!mounted) {
      return;
    }
    if (!await confirm(
      incremental ? 'Export changes?' : 'Export full checkpoint?',
      '$detail\n\nKeep the full checkpoint and every change file until the other device confirms import.',
    )) {
      status = 'Export cancelled.';
      return;
    }
    if (!mounted || !await authorized() || !mounted) {
      status = 'Authentication cancelled.';
      return;
    }
    final encrypted = await encryptBackup(clear, pass);
    if (!mounted) {
      return;
    }
    await checkCurrent(current);
    if (!await write(incremental ? 'continuum-delta' : 'sync', encrypted)) {
      status = 'No revision saved.';
      return;
    }
    try {
      await s.syncSetMarker(
        newMarker,
        verify: (db) async {
          await verifyState(db, current, marker);
        },
      );
    } catch (_) {
      status = 'File saved, but baseline not recorded. Do not publish again until you review both devices.';
      return;
    }
    status = incremental
        ? 'Changes exported. Import them before editing the other device.'
        : 'Full checkpoint exported.';
  });

  Future<void> receive() => run(() async {
    final raw = await pickEncrypted();
    if (raw == null || !mounted) {
      status = 'Import cancelled.';
      return;
    }
    final pass = await passphrase();
    if (pass == null || !mounted) {
      status = 'Import cancelled.';
      return;
    }
    final clear = await decryptBackup(raw, pass);
    final decoded = jsonDecode(clear);
    if (decoded is! Map) {
      throw const FormatException('Unsupported revision.');
    }
    final local = await s.syncRead(readSyncSnapshot);
    final initial = await syncDigest(local);
    final marker = await s.syncMarker();
    final bool incremental = decoded['format'] == continuumFormat;
    late String incomingMarker;
    late LedgerSnapshot target;
    bool merged = false;
    if (incremental) {
      final delta = ContinuumDelta.decode(clear);
      if (initial == delta.digest) {
        // No mutation or baseline adjustment for a duplicate delta.
        status = 'Already applied. No records or baseline changed.';
        return;
      }
      if (initial == delta.parent) {
        target = await delta.apply(local);
      } else {
        // Only attempt a merge when local history actually shares the selected parent.
        final parts = marker?.split(':');
        if (parts == null ||
            parts.length != 2 ||
            !(parts[1] == delta.parent ||
                (parts[0] == delta.parent && parts[1] == initial))) {
          throw const FormatException(
            'Conflict: local history does not match the incoming shared checkpoint. No records changed.',
          );
        }
        if (!mounted) {
          return;
        }
        if (!await confirm(
          'Both devices changed',
          'Select the original shared full checkpoint. Continuum combines only independent collections; overlapping changes will be blocked.',
        )) {
          status = 'Conflict review cancelled.';
          return;
        }
        if (!mounted) {
          return;
        }
        final base = await pickCheckpoint(pass);
        if (base == null || !mounted) {
          status = 'Conflict review cancelled.';
          return;
        }
        final remote = await delta.apply(base.snapshot);
        final merge = continuumMerge(base.snapshot, local, remote);
        if (merge.snapshot == null) {
          throw FormatException(
            'Conflict in ${merge.conflicts.join(', ')}. Both copies retained; reconcile manually.',
          );
        }
        target = merge.snapshot!;
        merged = true;
      }
      incomingMarker = delta.marker;
      if (!widget.desktop) {
        final refs = local.entries
            .map((e) => e.receiptRef)
            .whereType<String>()
            .toSet();
        if (target.entries.any(
          (e) => e.receiptRef != null && !refs.contains(e.receiptRef),
        )) {
          throw const FormatException(
            'Unknown receipt references. Transfer receipt images separately; no records changed.',
          );
        }
      }
    } else {
      final incoming = await SyncRevision.decode(clear);
      incomingMarker = incoming.marker;
      target = incoming.snapshot;
      final decision = await syncDecision(
        local,
        incoming,
        desktop: widget.desktop,
        paired: marker != null,
      );
      if (decision == SyncDecision.conflict) {
        throw const FormatException(
          'Full checkpoint conflict. Keep both devices; use a shared checkpoint and change-only files for conflict review.',
        );
      }
      if (decision == SyncDecision.missingReceipt) {
        throw const FormatException(
          'Unknown receipt references. No records changed.',
        );
      }
    }
    final targetDigest = await syncDigest(target);
    final same = initial == targetDigest;
    if (!mounted) {
      return;
    }
    if (!await confirm(
      merged
          ? 'Review independent changes'
          : same
          ? 'Confirm matching revision'
          : 'Review incoming records',
      'Current:\n${summary(local)}\n\nResult:\n${summary(target)}\n\n${same ? 'Only the baseline will be recorded.' : 'An encrypted safety backup is required before replacement.'}${merged ? '\nAfter importing, export a full checkpoint and import it on the device that sent the changes.' : ''}',
    )) {
      status = 'Import cancelled.';
      return;
    }
    if (!mounted || !await authorized() || !mounted) {
      status = 'Authentication cancelled.';
      return;
    }
    if (!same) {
      final safety = await encryptBackup(jsonEncode(local.toMap()), pass);
      if (!mounted) {
        return;
      }
      if (!await write('pre-sync-backup', safety)) {
        status = 'Safety backup not saved. No records changed.';
        return;
      }
      if (!mounted || !await authorized() || !mounted) {
        status = 'Authentication cancelled. No records changed.';
        return;
      }
    }
    if (!mounted) {
      return;
    }
    // On a merge the incoming fingerprint is deliberately kept as the baseline.
    // The next full checkpoint will therefore be a child of the remote revision.
    if (same) {
      await s.syncSetMarker(
        incomingMarker,
        verify: (db) async {
          await verifyState(db, initial, marker);
        },
      );
    } else {
      await s.restoreSnapshot(
        target,
        syncRevision: incomingMarker,
        beforeReplace: (db) async {
          await verifyState(db, initial, marker);
        },
      );
    }
    status = merged
        ? 'Independent changes combined. Export a full checkpoint next.'
        : same
        ? 'Matching revision confirmed.'
        : 'Revision imported. Safety backup retained.';
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('C O N T I N U U M')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ContinuumSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.sync,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Device exchange',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(status),
                  if (busy) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: busy ? null : () => publish(incremental: false),
              icon: const Icon(Icons.upload_file),
              label: const Text('Export full checkpoint'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: busy ? null : () => publish(incremental: true),
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Export changes only'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: busy ? null : receive,
              icon: const Icon(Icons.file_download_outlined),
              label: const Text('Import or review'),
            ),
            const SizedBox(height: 20),
            const ContinuumSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Exchange files',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Start with a full checkpoint. Share encrypted files through your own Drive folder, USB or local file sharing. Keep the common checkpoint.',
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Finance and organiser records only. Receipt images, settings, journals and study data are separate.',
                  ),
                  SizedBox(height: 8),
                  Text(
                    'No automatic upload or background pairing. Same-collection conflicts require manual review.',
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

class _ContinuumPassword extends StatefulWidget {
  final bool creating;
  const _ContinuumPassword({required this.creating});
  @override
  State<_ContinuumPassword> createState() => _ContinuumPasswordState();
}

class _ContinuumPasswordState extends State<_ContinuumPassword> {
  final controller = TextEditingController(), repeat = TextEditingController();
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    controller.dispose();
    repeat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Exchange passphrase'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: controller,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: 'At least 12 characters',
                helperText: 'Use the same key for both files.',
              ),
              validator: (v) => v == null || v.length < 12
                  ? 'Enter at least 12 characters.'
                  : null,
            ),
            if (widget.creating)
              TextFormField(
                controller: repeat,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Confirm passphrase',
                ),
                validator: (v) =>
                    v != controller.text ? 'Passphrases do not match.' : null,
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
          if (form.currentState!.validate()) {
            Navigator.pop(context, controller.text);
          }
        },
        child: const Text('Continue'),
      ),
    ],
  );
}
