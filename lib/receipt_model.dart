import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'ledger_data.dart';

class ReceiptDetails {
  final String merchant, date, category, number, payment, gstin, tax, items;
  final int paise;
  const ReceiptDetails({
    required this.merchant,
    required this.date,
    required this.paise,
    required this.category,
    this.number = '',
    this.payment = '',
    this.gstin = '',
    this.tax = '',
    this.items = '',
  });
  Map<String, Object> toMap() => {
    'merchant': merchant,
    'date': date,
    'paise': paise,
    'category': category,
    'number': number,
    'payment': payment,
    if (gstin.isNotEmpty) 'gstin': gstin,
    if (tax.isNotEmpty) 'tax': tax,
    if (items.isNotEmpty) 'items': items,
  };
  factory ReceiptDetails.fromMap(Map m) {
    String optional(String key, [int limit = 120]) {
      final v = m[key] ?? '';
      if (v is! String || v.length > limit) {
        throw const FormatException('Invalid receipt field');
      }
      return v;
    }

    return ReceiptDetails(
      merchant: checkedText(m['merchant'], 120),
      date: checkedDate(m['date']),
      paise: checkedInt(m['paise'], min: 1),
      category: checkedText(m['category'], 40),
      number: optional('number'),
      payment: optional('payment'),
      gstin: optional('gstin', 15),
      tax: optional('tax', 40),
      items: optional('items', 2000),
    );
  }
}

class ReceiptSuggestion {
  final String merchant, date, amount, number, payment, category;
  const ReceiptSuggestion(
    this.merchant,
    this.date,
    this.amount,
    this.number,
    this.payment,
    this.category,
  );
}

String normalReceipt(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0B80-\u0BFF]'), '');
Future<String> receiptHash(List<int> bytes) async =>
    base64UrlEncode((await Sha256().hash(bytes)).bytes);
bool possibleReceiptDuplicate(ReceiptDetails a, ReceiptDetails b) =>
    normalReceipt(a.merchant).isNotEmpty &&
    normalReceipt(a.merchant) == normalReceipt(b.merchant) &&
    ((a.number.isNotEmpty &&
            b.number.isNotEmpty &&
            normalReceipt(a.number) == normalReceipt(b.number)) ||
        (a.date == b.date && a.paise == b.paise));
String suggestReceiptCategory(String s) {
  final t = s.toLowerCase();
  for (final pair in <(String, String)>[
    ('restaurant|cafe|coffee|food|swiggy|zomato|bakery', 'Food'),
    ('fuel|petrol|diesel|uber|ola|parking|railway', 'Transport'),
    ('pharmacy|hospital|medical', 'Health'),
    ('electricity|broadband|recharge|internet', 'Bills'),
    ('school|college|bookstore', 'Education'),
    ('mart|store|supermarket|amazon|flipkart', 'Shopping'),
  ]) {
    if (RegExp(r'\b(?:' + pair.$1 + r')\b').hasMatch(t)) {
      return pair.$2;
    }
  }
  return 'Other';
}

ReceiptSuggestion extractReceipt(String text) {
  final lines = text
      .split(RegExp(r'\r?\n'))
      .map((x) => x.trim())
      .where((x) => x.isNotEmpty)
      .toList();
  String merchant = '', date = '', amount = '', number = '', payment = '';
  for (final line in lines.take(4)) {
    if (RegExp(r'[A-Za-z]{3}').hasMatch(line) &&
        !RegExp(
          r'invoice|receipt|gstin|tax|date|phone|total',
          caseSensitive: false,
        ).hasMatch(line)) {
      merchant = line.length > 120 ? line.substring(0, 120) : line;
      break;
    }
  }
  for (final m in RegExp(
    r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{4})\b',
  ).allMatches(text)) {
    try {
      date = checkedDate(
        '${m[3]}-${m[2]!.padLeft(2, '0')}-${m[1]!.padLeft(2, '0')}',
      );
      break;
    } catch (_) {
      continue;
    }
  }
  if (date.isEmpty) {
    for (final m in RegExp(r'\b\d{4}-\d{2}-\d{2}\b').allMatches(text)) {
      try {
        date = checkedDate(m[0]);
        break;
      } catch (_) {
        continue;
      }
    }
  }
  final candidates = <String>{};
  for (final line in lines) {
    if (!RegExp(
          r'\b(?:grand total|net payable|amount due|total payable|total|amount paid)\b',
          caseSensitive: false,
        ).hasMatch(line) ||
        RegExp(
          r'\b(?:sub\s*total|subtotal|tax|gst|discount|savings|items)\b',
          caseSensitive: false,
        ).hasMatch(line)) {
      continue;
    }
    final nums = RegExp(r'\d[\d,]*(?:\.\d{1,2})?').allMatches(line).toList();
    if (nums.isEmpty) {
      continue;
    }
    final v = nums.last[0]!.replaceAll(',', '');
    if (parsePaise(v) != null) {
      candidates.add((parsePaise(v)! / 100).toStringAsFixed(2));
    }
  }
  if (candidates.length == 1) {
    amount = candidates.single;
  }
  final inv = RegExp(
    r'(?:invoice|receipt|bill)\s*(?:no\.?|number|#)\s*[:#-]?\s*([A-Za-z0-9/-]+)',
    caseSensitive: false,
  ).firstMatch(text);
  if (inv != null) {
    number = inv[1]!;
    if (number.length > 120) {
      number = '';
    }
  }
  final methods = RegExp(
    r'\b(UPI|cash|credit card|debit card)\b',
    caseSensitive: false,
  ).allMatches(text).map((m) => m[0]!.toUpperCase()).toSet();
  if (methods.length == 1) {
    payment = methods.single;
  }
  return ReceiptSuggestion(
    merchant,
    date,
    amount,
    number,
    payment,
    suggestReceiptCategory(text),
  );
}
