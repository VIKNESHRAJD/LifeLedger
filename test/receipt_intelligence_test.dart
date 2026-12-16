import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/receipt_intelligence.dart';
import 'package:vikneshrajd/receipt_model.dart';
import 'package:vikneshrajd/nocturne_theme.dart';

void main() {
  test('Tamil digits are normalised', () {
    expect(normalizeReceiptDigits('௧௨௩.௪௫'), '123.45');
  });
  test('Tamil receipt with bilingual total', () {
    final r = inspectInvoice('அம்மா உணவகம்\n16/12/2026\nமொத்தம் ₹௧௫௦.௦௦');
    expect(r.details.merchant, 'அம்மா உணவகம்');
    expect(r.details.amount, '150.00');
    expect(r.details.date, '2026-12-16');
    expect(r.details.category, 'Food');
  });
  test('Conflicting total remains blank', () {
    expect(
      inspectInvoice('Shop\nTotal 120.00\nGrand Total 130.00').details.amount,
      '',
    );
  });
  test('Subtotal is not a final amount', () {
    expect(
      inspectInvoice('Shop\nSubtotal 120.00\nGST 5.00').details.amount,
      '',
    );
  });
  test('GSTIN, explicit tax total and item candidates', () {
    final r = inspectInvoice(
      'Shop\nGSTIN 33ABCDE1234F1Z5\nRice 120.00\nTotal GST 6.00\nGrand Total 126.00',
    );
    expect(r.gstin, '33ABCDE1234F1Z5');
    expect(r.tax, '6.00');
    expect(r.items, 'Rice 120.00');
    expect(r.details.amount, '126.00');
  });
  test('Multiple GSTINs are not guessed', () {
    expect(inspectInvoice('33ABCDE1234F1Z5\n33ABCDE1234F2Z6').gstin, '');
  });
  test('Legacy receipt metadata remains readable', () {
    final r = ReceiptDetails.fromMap({
      'merchant': 'Store',
      'date': '2026-12-16',
      'paise': 10000,
      'category': 'Other',
      'number': '',
      'payment': '',
    });
    expect(r.gstin, '');
    expect(r.items, '');
    expect(r.toMap().containsKey('gstin'), isFalse);
  });
  test('Optional reviewed metadata round trips', () {
    const r = ReceiptDetails(
      merchant: 'Store',
      date: '2026-12-16',
      paise: 10000,
      category: 'Other',
      gstin: '33ABCDE1234F1Z5',
      tax: '6.00',
      items: 'Rice 94.00',
    );
    final copy = ReceiptDetails.fromMap(r.toMap());
    expect(copy.gstin, r.gstin);
    expect(copy.tax, r.tax);
    expect(copy.items, r.items);
  });
  test('Tamil merchant duplicate detection', () {
    const a = ReceiptDetails(
      merchant: 'அம்மா உணவகம்',
      date: '2026-12-16',
      paise: 10000,
      category: 'Food',
    );
    expect(possibleReceiptDuplicate(a, a), isTrue);
  });
  test('True black dark canvas and distinct white light surface', () {
    expect(
      Nocturne.theme(true, 'field').scaffoldBackgroundColor,
      const Color(0xFF000000),
    );
    expect(Nocturne.theme(false, 'field').colorScheme.surface, Colors.white);
  });
}
