import 'receipt_model.dart';
import 'ledger_data.dart';

/// Keep extraction conservative. Nothing is posted to the ledger automatically.
String normalizeReceiptDigits(String text) => text.replaceAllMapped(
  RegExp(r'[௦-௯]'),
  (m) => (m[0]!.codeUnitAt(0) - 0x0BE6).toString(),
);

class InvoiceReview {
  final ReceiptSuggestion details;
  final String gstin, tax, items;
  const InvoiceReview(this.details, this.gstin, this.tax, this.items);
}

InvoiceReview inspectInvoice(String source) {
  final text = normalizeReceiptDigits(source);
  final original = extractReceipt(text);
  final lines = text
      .split(RegExp(r'\r?\n'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  var merchant = original.merchant;
  if (merchant.isEmpty) {
    for (final line in lines.take(4)) {
      if (RegExp(r'[\u0B80-\u0BFF]{2,}').hasMatch(line) &&
          !RegExp(r'மொத்தம்|தேதி|வரி|ரசீது|விலைப்பட்டியல்').hasMatch(line)) {
        merchant = line.length > 120 ? line.substring(0, 120) : line;
        break;
      }
    }
  }
  final totals = <String>{};
  final taxes = <String>{};
  final itemLines = <String>[];
  String? lastAmount(String line) {
    final m = RegExp(r'\d[\d,]*(?:\.\d{1,2})?\s*$').firstMatch(line);
    if (m == null) return null;
    final n = parsePaise(m[0]!.trim().replaceAll(',', ''));
    return n == null ? null : (n / 100).toStringAsFixed(2);
  }

  for (final line in lines) {
    final total = RegExp(
      r'மொத்தம்|செலுத்த வேண்டிய தொகை|grand\s+total|net\s+payable|amount\s+due|total\s+payable|amount\s+paid|\btotal\b',
      caseSensitive: false,
    ).hasMatch(line);
    final excluded = RegExp(
      r'sub\s*total|subtotal|\btax\b|\bgst\b|\bcgst\b|\bsgst\b|\bigst\b|discount|savings|items|துணை|வரி|தள்ளுபடி',
      caseSensitive: false,
    ).hasMatch(line);
    final value = lastAmount(line);
    if (total && !excluded && value != null) totals.add(value);
    if (RegExp(
          r'\b(?:total\s+(?:gst|tax)|tax\s+total)\b|மொத்த\s*வரி',
          caseSensitive: false,
        ).hasMatch(line) &&
        value != null &&
        !line.contains('%')) {
      taxes.add(value);
    }
    if (!total &&
        !excluded &&
        value != null &&
        line.contains('.') &&
        RegExp(r'[A-Za-z\u0B80-\u0BFF]').hasMatch(line) &&
        !RegExp(
          r'gstin|invoice|receipt|bill|date|phone|upi|cash|card|தேதி|ரசீது',
          caseSensitive: false,
        ).hasMatch(line) &&
        itemLines.length < 20) {
      if (line.length <= 100) itemLines.add(line);
    }
  }
  final gst = RegExp(r'\b[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]\b')
      .allMatches(text.toUpperCase())
      .map((m) => m[0]!)
      .toSet();
  var category = original.category;
  if (category == 'Other') {
    if (RegExp(r'உணவு|உணவகம்|தேநீர்|காபி').hasMatch(text)) {
      category = 'Food';
    } else if (RegExp(r'மருந்து|மருத்துவ').hasMatch(text)) {
      category = 'Health';
    } else if (RegExp(r'பெட்ரோல்|பேருந்து').hasMatch(text)) {
      category = 'Transport';
    }
  }
  // Conflicting total candidates must be resolved by the user.
  final allTotals = {
    ...totals,
    if (original.amount.isNotEmpty) original.amount,
  };
  final amount = allTotals.length == 1 ? allTotals.single : '';
  return InvoiceReview(
    ReceiptSuggestion(
      merchant,
      original.date,
      amount,
      original.number,
      original.payment,
      category,
    ),
    gst.length == 1 ? gst.single : '',
    taxes.length == 1 ? taxes.single : '',
    itemLines.join('\n'),
  );
}
