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
import 'receipt_intelligence.dart';

class ReceiptScan {
  final Uint8List bytes;
  final String extension, text, message;
  const ReceiptScan(this.bytes, this.extension, this.text, [this.message = '']);
}

Future<ReceiptScan?> scanImage(
  ImageSource? source, {
  bool tamil = false,
}) async {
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
    if (tamil) {
      try {
        final text =
            await const MethodChannel('lifeledger/receipt_ocr')
                .invokeMethod<String>('recognize', bytes) ??
            '';
        return ReceiptScan(
          bytes,
          jpg ? 'jpg' : 'png',
          text,
          text.trim().isEmpty
              ? 'No text recognised. Enter details manually.'
              : 'Tamil + English OCR. Review every field.',
        );
      } on PlatformException catch (e) {
        return ReceiptScan(
          bytes,
          jpg ? 'jpg' : 'png',
          '',
          e.message ?? 'Tamil OCR failed. Enter details manually.',
        );
      } on MissingPluginException {
        return ReceiptScan(
          bytes,
          jpg ? 'jpg' : 'png',
          '',
          'Tamil OCR unavailable. Enter details manually.',
        );
      }
    }
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final text = await recognizer.processImage(
        InputImage.fromFilePath(picked.path),
      );
      return ReceiptScan(bytes, jpg ? 'jpg' : 'png', text.text);
    } on PlatformException {
      return ReceiptScan(
        bytes,
        jpg ? 'jpg' : 'png',
        '',
        'English OCR unavailable. Enter details manually.',
      );
    } on MissingPluginException {
      return ReceiptScan(
        bytes,
        jpg ? 'jpg' : 'png',
        '',
        'English OCR unavailable. Enter details manually.',
      );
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
  final merchant = TextEditingController(),
      date = TextEditingController(),
      amount = TextEditingController(),
      number = TextEditingController(),
      payment = TextEditingController(),
      gstin = TextEditingController(),
      tax = TextEditingController(),
      items = TextEditingController(),
      raw = TextEditingController();
  String category = 'Other';
  @override
  void initState() {
    super.initState();
    raw.text = widget.scan.text;
    apply();
  }

  void apply() {
    final r = inspectInvoice(raw.text);
    final s = r.details;
    merchant.text = s.merchant;
    date.text = s.date;
    amount.text = s.amount;
    number.text = s.number;
    payment.text = s.payment;
    gstin.text = r.gstin;
    tax.text = r.tax;
    items.text = r.items.length > 2000 ? r.items.substring(0, 2000) : r.items;
    category = {...categories, ...widget.custom}.contains(s.category)
        ? s.category
        : 'Other';
  }

  @override
  void dispose() {
    for (final c in [
      merchant,
      date,
      amount,
      number,
      payment,
      gstin,
      tax,
      items,
      raw,
    ]) {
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
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Review receipt')),
      body: SafeArea(
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const Text(
                'Make it accurate.',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.scan.message.isEmpty
                    ? 'Check every suggestion before saving.'
                    : widget.scan.message,
                style: TextStyle(color: s.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  color: s.surfaceContainer,
                  borderRadius: BorderRadius.circular(24),
                ),
                padding: const EdgeInsets.all(12),
                child: Image.memory(
                  widget.scan.bytes,
                  height: 210,
                  fit: BoxFit.contain,
                  cacheWidth: 1000,
                  errorBuilder: (_, _, _) =>
                      const Text('Image preview unavailable'),
                ),
              ),
              const SizedBox(height: 20),
              ExpansionTile(
                title: const Text('Recognised text / OCR'),
                subtitle: const Text('Edit text and extract again if needed'),
                children: [
                  TextField(
                    controller: raw,
                    maxLines: 8,
                    maxLength: 24000,
                    decoration: const InputDecoration(
                      hintText: 'Recognised text',
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('Replace suggestions?'),
                          content: const Text(
                            'This will replace the current form values using the edited OCR text.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Extract'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true && mounted) {
                        setState(apply);
                      }
                    },
                    child: const Text('Extract again'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Transaction',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: merchant,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Merchant'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Enter merchant' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: date,
                decoration: const InputDecoration(
                  labelText: 'Date (YYYY-MM-DD)',
                ),
                validator: validDate,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Total (INR)',
                  prefixText: '₹ ',
                ),
                validator: (v) => parsePaise(v ?? '') == null
                    ? 'Enter a positive total'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey(category),
                initialValue: category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category'),
                items: {...categories, ...widget.custom}
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) => setState(() => category = v!),
              ),
              const SizedBox(height: 22),
              const Text(
                'Invoice details',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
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
              TextFormField(
                controller: gstin,
                maxLength: 15,
                decoration: const InputDecoration(
                  labelText: 'GSTIN (optional)',
                ),
                validator: (v) =>
                    v == null ||
                        v.trim().isEmpty ||
                        RegExp(
                          r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
                        ).hasMatch(v.trim().toUpperCase())
                    ? null
                    : 'Check GSTIN format',
              ),
              TextFormField(
                controller: tax,
                maxLength: 40,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Total tax (optional)',
                  prefixText: '₹ ',
                ),
                validator: (v) =>
                    v == null ||
                        v.trim().isEmpty ||
                        v.trim() == '0' ||
                        v.trim() == '0.00' ||
                        parsePaise(v.trim()) != null
                    ? null
                    : 'Check tax amount',
              ),
              TextFormField(
                controller: items,
                maxLength: 2000,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Candidate item lines (optional)',
                  helperText: 'Review or remove incorrect lines.',
                ),
              ),
              const SizedBox(height: 18),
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
                        gstin: gstin.text.trim().toUpperCase(),
                        tax: tax.text.trim(),
                        items: items.text.trim(),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.check),
                label: const Text('Save receipt'),
              ),
              const SizedBox(height: 10),
              Text(
                'Saving a receipt does not create a financial transaction.',
                style: TextStyle(color: s.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
