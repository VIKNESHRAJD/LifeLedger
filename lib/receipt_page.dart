import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'backup_crypto.dart';
import 'ledger_data.dart';
import 'ledger_export.dart';
import 'receipt_model.dart';
import 'receipt_scan.dart';
import 'receipt_store.dart';
import 'vault_data.dart' show VaultRepository, unsealVault;
import 'nocturne_theme.dart';

class ReceiptPage extends StatefulWidget {
  final LedgerStore store;
  const ReceiptPage({super.key, required this.store});
  @override
  State<ReceiptPage> createState() => _ReceiptPageState();
}

class _ReceiptPageState extends State<ReceiptPage> {
  final repo = ReceiptRepository();
  List<StoredReceipt> rows = [];
  bool busy = false, loaded = false, legacy = false;
  String search = '', status = '';
  bool tamil = false;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async => run(() async {
    await reload();
  });
  Future<void> reload() async {
    final all = await repo.list();
    // An old encrypted archive is never altered or deleted by this screen.
    var old = false;
    try {
      old = await VaultRepository().read() != null;
    } catch (_) {
      /* Receipts work even if old storage is unreadable. */
    }
    if (mounted) {
      setState(() {
        rows = all;
        legacy = old;
        loaded = true;
      });
    }
  }

  void notice(String message) {
    if (mounted) {
      setState(() => status = message);
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy || !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await action();
    } on FormatException catch (e) {
      notice(e.message);
    } on PlatformException catch (e) {
      notice(
        'Android error (${e.code}): ${e.message ?? 'Try again or choose Gallery.'}',
      );
    } catch (e) {
      notice('Could not complete operation (${e.runtimeType}). Try again.');
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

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
  Future<void> scan(ImageSource? source) async => run(() async {
    final result = await scanImage(source, tamil: tamil);
    if (!mounted) {
      return;
    }
    if (result == null) {
      notice('No image selected.');
      return;
    }
    final hash = await receiptHash(result.bytes);
    if (!mounted) {
      return;
    }
    if (rows.any((e) => e.hash == hash)) {
      notice('This image is already in Receipts.');
      return;
    }
    final details = await Navigator.of(context).push<ReceiptDetails>(
      MaterialPageRoute(
        builder: (_) =>
            ReceiptReview(scan: result, custom: widget.store.custom),
      ),
    );
    if (details == null || !mounted) {
      return;
    }
    if (rows.any((e) => possibleReceiptDuplicate(e.details, details))) {
      if (!await confirm(
            'Possible duplicate',
            'A similar receipt exists. Save a separate copy?',
          ) ||
          !mounted) {
        return;
      }
    }
    await repo.add(
      ReceiptArchiveItem(
        StoredReceipt(
          id: newId(),
          hash: hash,
          extension: imageExtension(result.bytes),
          details: details,
        ),
        result.bytes,
      ),
    );
    await reload();
    notice('Receipt saved locally. Link to an expense when ready.');
  });
  Future<void> link(StoredReceipt row) async => run(() async {
    if (widget.store.entries.any((e) => e.receiptRef == row.id)) {
      notice('Already linked.');
      return;
    }
    final expense = await chooseReceiptExpense(context, widget.store, row);
    if (expense == null || !mounted) {
      return;
    }
    await widget.store.linkReceipt(expense);
    notice('Receipt linked to the ledger.');
  });
  Future<void> view(StoredReceipt row) async => run(() async {
    final bytes = await repo.image(row.id);
    if (!mounted) {
      return;
    }
    final d = row.details;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(d.merchant),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.memory(
                bytes,
                errorBuilder: (_, _, _) =>
                    const Text('Image could not be displayed.'),
              ),
              const SizedBox(height: 12),
              Text('${d.date} • ₹${(d.paise / 100).toStringAsFixed(2)}'),
              Text('${d.category} • ${d.payment}'),
              if (d.number.isNotEmpty) Text('Invoice: ${d.number}'),
              if (d.gstin.isNotEmpty) Text('GSTIN: ${d.gstin}'),
              if (d.tax.isNotEmpty) Text('Tax: ₹${d.tax}'),
              if (d.items.isNotEmpty) SelectableText(d.items),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  });
  Future<void> remove(StoredReceipt row) async => run(() async {
    if (widget.store.entries.any((e) => e.receiptRef == row.id)) {
      notice(
        'Linked receipts cannot be removed while the linked expense exists.',
      );
      return;
    }
    if (!await confirm(
          'Delete receipt?',
          'Remove the local receipt image and metadata. Exported copies are unchanged.',
        ) ||
        !mounted) {
      return;
    }
    await repo.remove(row.id);
    await reload();
    notice('Receipt removed.');
  });
  Future<String?> password(bool creating) => showDialog<String>(
    context: context,
    builder: (_) => _ReceiptPassword(creating: creating),
  );
  Future<void> backup([StoredReceipt? row]) async => run(() async {
    final archive = await repo.archive(row == null ? rows : [row]);
    if (!mounted) {
      return;
    }
    final pass = await password(true);
    if (pass == null || !mounted) {
      return;
    }
    final encrypted = await encryptBackup(encodeReceipts(archive), pass);
    if (!mounted) {
      return;
    }
    final ok = await saveDocument(
      'LifeLedger-receipts-${row?.id ?? dateKey(DateTime.now())}.json',
      'application/json',
      Uint8List.fromList(utf8.encode(encrypted)),
    );
    if (ok) {
      notice('Encrypted receipt archive exported.');
    }
  });
  Future<void> restore() async => run(() async {
    final raw = await readBackup();
    if (raw == null || !mounted) {
      return;
    }
    final pass = await password(false);
    if (pass == null || !mounted) {
      return;
    }
    final archive = await decodeReceipts(await decryptBackup(raw, pass));
    if (!mounted) {
      return;
    }
    if (!await confirm(
          'Import receipt archive?',
          'Merge ${archive.length} receipts. Existing IDs and identical images will be skipped; no existing receipts or expenses will be replaced.',
        ) ||
        !mounted) {
      return;
    }
    final count = await repo.merge(archive);
    await reload();
    notice('$count receipt(s) imported; ${archive.length - count} skipped.');
  });
  Future<void> recoverLegacy() async => run(() async {
    final raw = await VaultRepository().read();
    if (raw == null || !mounted) {
      return;
    }
    final pass = await password(false);
    if (pass == null || !mounted) {
      return;
    }
    final docs = await unsealVault(raw, pass);
    if (!mounted) {
      return;
    }
    final items = <ReceiptArchiveItem>[];
    var unsupported = 0;
    for (final doc in docs.where((e) => e.receipt != null)) {
      try {
        items.add(
          ReceiptArchiveItem(
            StoredReceipt(
              id: doc.id,
              hash: await receiptHash(doc.bytes),
              extension: imageExtension(doc.bytes),
              details: doc.receipt!,
            ),
            doc.bytes,
          ),
        );
      } on FormatException {
        unsupported++;
      }
    }
    if (!mounted) {
      return;
    }
    if (!await confirm(
          'Recover previous receipts?',
          'Copy ${items.length} receipts to ordinary app-private storage without a vault passphrase. Existing ledger references are retained where IDs are imported. The original encrypted archive is unchanged; other documents remain encrypted. Duplicates are skipped.',
        ) ||
        !mounted) {
      return;
    }
    final count = await repo.merge(items);
    await reload();
    notice(
      '$count recovered, ${items.length - count} duplicates skipped, $unsupported unsupported. Old archive retained.',
    );
  });
  Future<void> exportLegacy() async => run(() async {
    final raw = await VaultRepository().read();
    if (raw == null || !mounted) {
      return;
    }
    final ok = await saveDocument(
      'LifeLedger-legacy-documents.json',
      'application/json',
      Uint8List.fromList(utf8.encode(raw)),
    );
    if (ok) {
      notice('Old encrypted archive exported. Retain its original passphrase.');
    }
  });
  @override
  Widget build(BuildContext context) {
    final visible = rows.where(
      (e) =>
          '${e.details.merchant} ${e.details.date} ${e.details.category} ${e.details.number}'
              .toLowerCase()
              .contains(search),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Receipts')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Receipt library',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 8),
            const Text('Scan privately. Review the details. Save when ready.'),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${rows.length} receipts',
                    style: TextStyle(
                      color: Nocturne.foreground(context, 'receipt'),
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Local collection · Offline OCR',
                    style: TextStyle(
                      color: Nocturne.foreground(context, 'receipt'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tamil + English'),
                    subtitle: Text(
                      tamil ? 'Offline bilingual OCR' : 'Fast English OCR',
                    ),
                    value: tamil,
                    onChanged: busy ? null : (v) => setState(() => tamil = v),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: busy || !loaded
                            ? null
                            : () => scan(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Camera'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Nocturne.foreground(
                            context,
                            'receipt',
                          ),
                        ),
                        onPressed: busy || !loaded
                            ? null
                            : () => scan(ImageSource.gallery),
                        icon: const Icon(Icons.image_outlined),
                        label: const Text('Gallery'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: busy || !loaded ? null : () => scan(null),
              child: const Text('Recover interrupted capture'),
            ),
            if (busy) const LinearProgressIndicator(),
            if (status.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(status),
              ),
            if (!loaded && !busy)
              TextButton(
                onPressed: refresh,
                child: const Text('Retry loading receipts'),
              ),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Search receipts',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) =>
                  setState(() => search = value.toLowerCase()),
            ),
            const SizedBox(height: 12),
            if (loaded && visible.isEmpty)
              const Text(
                'No matching receipts. Capture or import an image to get started.',
              ),
            for (final row in visible) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(row.details.merchant),
                subtitle: Text(
                  '${row.details.date} • ₹${(row.details.paise / 100).toStringAsFixed(2)} • ${row.details.category}',
                ),
                onTap: busy ? null : () => view(row),
                trailing: PopupMenuButton<String>(
                  enabled: !busy,
                  onSelected: (action) {
                    if (action == 'link') {
                      link(row);
                    } else if (action == 'backup') {
                      backup(row);
                    } else {
                      remove(row);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'link',
                      enabled: !widget.store.entries.any(
                        (e) => e.receiptRef == row.id,
                      ),
                      child: Text(
                        widget.store.entries.any((e) => e.receiptRef == row.id)
                            ? 'Already linked'
                            : 'Link to ledger',
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'backup',
                      child: Text('Export encrypted receipt'),
                    ),
                    const PopupMenuItem(value: 'remove', child: Text('Delete')),
                  ],
                ),
              ),
              const Divider(),
            ],
            const SizedBox(height: 20),
            const Text(
              'Receipt backups',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const Text(
              'Optional encrypted export to device or Google Drive. Standard finance backups contain references, not receipt images. Export individually if the collection exceeds 8 MiB.',
            ),
            ListTile(
              leading: const Icon(Icons.cloud_upload_outlined),
              title: const Text('Export encrypted receipt archive'),
              onTap: busy || rows.isEmpty ? null : () => backup(),
            ),
            ListTile(
              leading: const Icon(Icons.restore),
              title: const Text('Import receipt archive'),
              onTap: busy || !loaded ? null : restore,
            ),
            if (legacy) ...[
              const Divider(),
              const Text(
                'Previous version recovery',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const Text(
                'Your old encrypted documents have not been deleted. Recover receipts once with the old passphrase, or keep an encrypted copy for later recovery.',
              ),
              ListTile(
                title: const Text('Recover old receipts'),
                onTap: busy ? null : recoverLegacy,
              ),
              ListTile(
                title: const Text('Export old encrypted archive'),
                onTap: busy ? null : exportLegacy,
              ),
            ],
            const SizedBox(height: 20),
            const Text(
              'Receipt images and details are stored in the app’s private database, not separately encrypted. Optional device lock and encrypted exports are available.',
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptPassword extends StatefulWidget {
  final bool creating;
  const _ReceiptPassword({required this.creating});
  @override
  State<_ReceiptPassword> createState() => _ReceiptPasswordState();
}

class _ReceiptPasswordState extends State<_ReceiptPassword> {
  final form = GlobalKey<FormState>();
  final first = TextEditingController(), second = TextEditingController();
  @override
  void dispose() {
    first.dispose();
    second.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.creating ? 'Encrypt export' : 'Archive passphrase'),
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
                  v == null || v.isEmpty || (widget.creating && v.length < 12)
                  ? 'Enter a valid passphrase (12+ for new export)'
                  : null,
            ),
            if (widget.creating)
              TextFormField(
                controller: second,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Confirm passphrase',
                ),
                validator: (v) => v != first.text ? 'Passphrases differ' : null,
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
            Navigator.pop(context, first.text);
          }
        },
        child: const Text('Continue'),
      ),
    ],
  );
}
