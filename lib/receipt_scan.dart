import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'ledger_data.dart';
import 'receipt_model.dart';
import 'receipt_store.dart';

class ReceiptScan {
  final Uint8List bytes;
  final String extension, text;
  const ReceiptScan(this.bytes, this.extension, this.text);
}

Future<ReceiptScan?> scanImage(ImageSource? source) async {
  final picker = ImagePicker();
  XFile? file;
  if (source == null) {
    final recovered = await picker.retrieveLostData();
    if (recovered.exception != null) {
      throw const FormatException('Could not recover the previous capture');
    }
    final files = recovered.files;
    if (files == null || files.isEmpty) {
      return null;
    }
    file = files.first;
  } else {
    file = await picker.pickImage(
      source: source,
      maxWidth: 2200,
      maxHeight: 2200,
      imageQuality: 85,
    );
  }
  if (file == null) {
    return null;
  }
  final picked = file;
  try {
    if (await picked.length() > receiptFileLimit) {
      throw const FormatException('Choose a receipt image under 4 MiB');
    }
    final bytes = await picked.readAsBytes();
    final jpg = bytes.length > 3 && bytes[0] == 255 && bytes[1] == 216;
    final png =
        bytes.length > 8 &&
        bytes[0] == 137 &&
        bytes[1] == 80 &&
        bytes[2] == 78 &&
        bytes[3] == 71;
    if (!jpg && !png) {
      throw const FormatException('Choose a JPEG or PNG image');
    }
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final text = await recognizer.processImage(
        InputImage.fromFilePath(picked.path),
      );
      return ReceiptScan(bytes, jpg ? 'jpg' : 'png', text.text);
    } on PlatformException {
      return ReceiptScan(bytes, jpg ? 'jpg' : 'png', '');
    } on MissingPluginException {
      return ReceiptScan(bytes, jpg ? 'jpg' : 'png', '');
    } finally {
      try {
        await recognizer.close();
      } on PlatformException {
        /* Manual review remains available. */
      } on MissingPluginException {
        /* Plugin unavailable. */
      }
    }
  } finally {
    // Delete only files inside our own cache. Gallery originals are never removed.
    try {
      final cache = await (await getTemporaryDirectory())
          .resolveSymbolicLinks();
      final f = File(picked.path);
      final canonical = await f.resolveSymbolicLinks();
      if (p.isWithin(cache, canonical)) {
        await f.delete();
      }
    } catch (_) {
      /* Cache may already be cleaned. */
    }
  }
}

class ReceiptReview extends StatefulWidget {
  final ReceiptScan scan;
  final List<String> custom;
  const ReceiptReview({super.key, required this.scan, required this.custom});
  @override
  State<ReceiptReview> createState() => _ReceiptReviewState();
}

class _ReceiptReviewState extends State<ReceiptReview> {
  final form = GlobalKey<FormState>();
  late final TextEditingController merchant, date, amount, number, payment;
  late String category;
  @override
  void initState() {
    super.initState();
    final s = extractReceipt(widget.scan.text);
    merchant = TextEditingController(text: s.merchant);
    date = TextEditingController(text: s.date);
    amount = TextEditingController(text: s.amount);
    number = TextEditingController(text: s.number);
    payment = TextEditingController(text: s.payment);
    category = s.category;
  }

  @override
  void dispose() {
    for (final c in [merchant, date, amount, number, payment]) {
      c.dispose();
    }
    super.dispose();
  }

  String? validDate(String? v) {
    try {
      checkedDate(v);
      return null;
    } catch (_) {
      return 'Enter YYYY-MM-DD';
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Receipt / Review')),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Check the details.',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
            ),
            const Text(
              'OCR is a suggestion, not a verified transaction. Fill in any missing fields. INR receipts only.',
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                widget.scan.bytes,
                height: 210,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: merchant,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Merchant'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter merchant' : null,
            ),
            TextFormField(
              controller: date,
              decoration: const InputDecoration(labelText: 'Date (YYYY-MM-DD)'),
              validator: validDate,
            ),
            TextFormField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Total (INR)',
                prefixText: '₹ ',
              ),
              validator: (v) =>
                  parsePaise(v ?? '') == null ? 'Enter a positive total' : null,
            ),
            DropdownButtonFormField<String>(
              initialValue: {...categories, ...widget.custom}.contains(category)
                  ? category
                  : 'Other',
              decoration: const InputDecoration(labelText: 'Category'),
              items: {
                ...categories,
                ...widget.custom,
              }.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: (v) => setState(() => category = v!),
            ),
            TextFormField(
              controller: number,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Invoice number (optional)',
              ),
            ),
            TextFormField(
              controller: payment,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Payment method (optional)',
              ),
            ),
            ExpansionTile(
              title: const Text('Recognised text'),
              children: [
                SelectableText(
                  widget.scan.text.isEmpty
                      ? 'No text recognised. Enter details manually.'
                      : widget.scan.text,
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(
                    context,
                    ReceiptDetails(
                      merchant: merchant.text.trim(),
                      date: date.text.trim(),
                      paise: parsePaise(amount.text)!,
                      category: category,
                      number: number.text.trim(),
                      payment: payment.text.trim(),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.lock_outline),
              label: const Text('Save receipt'),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<Entry?> chooseReceiptExpense(
  BuildContext context,
  LedgerStore store,
  StoredReceipt item,
) async {
  final r = item.details;
  final matches = store.entries
      .where(
        (e) =>
            !e.income &&
            e.receiptRef == null &&
            e.date == r.date &&
            e.paise == r.paise &&
            e.id != null,
      )
      .toList();
  var account = store.accounts.first.id;
  return showDialog<Entry>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Link to ledger'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${r.merchant} • ${r.date} • ₹${(r.paise / 100).toStringAsFixed(2)}',
              ),
              const SizedBox(height: 12),
              if (matches.isNotEmpty) ...[
                const Text(
                  'Possible existing expenses. Attach instead of creating a duplicate.',
                ),
                for (final e in matches)
                  ListTile(
                    title: Text(e.title),
                    subtitle: Text(e.date),
                    onTap: () => Navigator.pop(
                      context,
                      Entry(
                        id: e.id,
                        title: e.title,
                        category: e.category,
                        date: e.date,
                        paise: e.paise,
                        income: false,
                        accountId: e.accountId,
                        receiptRef: item.id,
                      ),
                    ),
                  ),
              ],
              const Divider(),
              const Text('Or explicitly create a new expense:'),
              DropdownButtonFormField<String>(
                initialValue: account,
                isExpanded: true,
                items: store.accounts
                    .map(
                      (a) => DropdownMenuItem(
                        value: a.id,
                        child: Text(a.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => account = v!),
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
            onPressed: () => Navigator.pop(
              context,
              Entry(
                title: r.merchant,
                category: r.category,
                date: r.date,
                paise: r.paise,
                income: false,
                accountId: account,
                receiptRef: item.id,
              ),
            ),
            child: const Text('Create new expense'),
          ),
        ],
      ),
    ),
  );
}
