import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/complete_backup.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/personalisation.dart';
import 'package:vikneshrajd/receipt_model.dart';
import 'package:vikneshrajd/receipt_store.dart';

const id = '0123456789abcdef0123456789abcdef';
const other = '1123456789abcdef0123456789abcdef';
const details = ReceiptDetails(
  merchant: 'Cafe',
  date: '2026-12-15',
  paise: 10000,
  category: 'Food',
);
Future<ReceiptArchiveItem> sample({String ref = id, int marker = 1}) async {
  final bytes = Uint8List.fromList([255, 216, marker, 2, 255, 217]);
  return ReceiptArchiveItem(
    StoredReceipt(
      id: ref,
      hash: await receiptHash(bytes),
      extension: 'jpg',
      details: details,
    ),
    bytes,
  );
}

CompleteBackup bundle(List<ReceiptArchiveItem> rows, {String? ref}) =>
    CompleteBackup(
      ledger: LedgerSnapshot(
        entries: [
          Entry(
            title: 'Lunch',
            category: 'Food',
            date: '2026-12-15',
            paise: 10000,
            income: false,
            receiptRef: ref,
          ),
        ],
        accounts: const [legacyAccount],
      ),
      receipts: rows,
      preferences: const Personalisation(name: 'Vikki', language: 'ta'),
      dark: true,
    );
void main() {
  test(
    'complete archive preserves references, image and preferences',
    () async {
      final a = await sample();
      final b = await CompleteBackup.decode(bundle([a], ref: id).encode());
      expect(b.ledger.entries.single.receiptRef, id);
      expect(b.receipts.single.bytes, orderedEquals(a.bytes));
      expect(b.preferences.name, 'Vikki');
      expect(b.preferences.language, 'ta');
      expect(b.dark, isTrue);
      expect(b.missingReferences, isEmpty);
    },
  );
  test('missing reference is detected', () {
    expect(bundle([], ref: id).missingReferences, {id});
  });
  test('unlinked receipt does not require expense', () async {
    expect(bundle([await sample()]).missingReferences, isEmpty);
  });
  test('wrong envelope is rejected', () async {
    await expectLater(
      CompleteBackup.decode('{"format":"LifeLedger"}'),
      throwsFormatException,
    );
  });
  test('tampered receipt bytes are rejected', () async {
    final a = await sample();
    final m = jsonDecode(bundle([a]).encode()) as Map;
    ((m['receipts'] as Map)['receipts'] as List).first['image'] = base64Encode([
      255,
      216,
      3,
      4,
      255,
      217,
    ]);
    await expectLater(
      CompleteBackup.decode(jsonEncode(m)),
      throwsFormatException,
    );
  });
  test('same image with same ID is accepted', () async {
    final a = await sample();
    expect(() => validateReceiptMerge([a.record], [a]), returnsNormally);
  });
  test('same image with different ID is rejected', () async {
    final a = await sample();
    final b = await sample(ref: other);
    expect(() => validateReceiptMerge([a.record], [b]), throwsFormatException);
  });
  test('same ID with different image is rejected', () async {
    final a = await sample();
    final b = await sample(marker: 9);
    expect(() => validateReceiptMerge([a.record], [b]), throwsFormatException);
  });
}
