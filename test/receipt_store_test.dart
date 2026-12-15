import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/receipt_model.dart';
import 'package:vikneshrajd/receipt_store.dart';

const id = '0123456789abcdef0123456789abcdef';
const details = ReceiptDetails(
  merchant: 'City Cafe',
  date: '2026-12-15',
  paise: 12550,
  category: 'Food',
);
Future<ReceiptArchiveItem> sample() async {
  final bytes = Uint8List.fromList([255, 216, 1, 2, 255, 217]);
  return ReceiptArchiveItem(
    StoredReceipt(
      id: id,
      hash: await receiptHash(bytes),
      extension: 'jpg',
      details: details,
    ),
    bytes,
  );
}

void main() {
  test('Receipt archive retains ID, amount and image without vault', () async {
    final item = await sample();
    final copy = (await decodeReceipts(encodeReceipts([item]))).single;
    expect(copy.record.id, id);
    expect(copy.record.details.paise, 12550);
    expect(copy.bytes, orderedEquals(item.bytes));
  });
  test('Archive rejects changed image bytes', () async {
    final item = await sample();
    final raw = item.toMap()
      ..['image'] = base64Encode([255, 216, 8, 9, 255, 217]);
    await expectLater(ReceiptArchiveItem.fromMap(raw), throwsFormatException);
  });
  test('Archive rejects duplicate references or identical images', () async {
    final item = await sample();
    await expectLater(
      decodeReceipts(encodeReceipts([item, item])),
      throwsFormatException,
    );
  });
  test('Invalid and oversized images are rejected', () {
    expect(
      () => imageExtension(Uint8List.fromList([1, 2, 3, 4])),
      throwsFormatException,
    );
    expect(
      () => imageExtension(Uint8List(receiptFileLimit + 1)),
      throwsFormatException,
    );
  });
}
