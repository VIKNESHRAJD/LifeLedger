import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/ledger_export.dart';
import 'package:vikneshrajd/receipt_model.dart';
import 'package:vikneshrajd/vault_data.dart';

const ref = '0123456789abcdef0123456789abcdef';
const details = ReceiptDetails(
  merchant: 'City Cafe',
  date: '2026-12-15',
  paise: 12550,
  category: 'Food',
  number: 'AB123',
  payment: 'UPI',
);
const entry = Entry(
  title: 'City Cafe',
  category: 'Food',
  date: '2026-12-15',
  paise: 12550,
  income: false,
  receiptRef: ref,
);
void main() {
  test('Indian date, decimal total and receipt number extracted', () {
    final r = extractReceipt(
      'City Cafe\nInvoice No: AB123\n15/12/2026\nSubtotal 120.00\nGST 5.50\nGrand Total INR 125.50\nUPI',
    );
    expect(r.merchant, 'City Cafe');
    expect(r.date, '2026-12-15');
    expect(r.amount, '125.50');
    expect(r.number, 'AB123');
    expect(r.payment, 'UPI');
    expect(r.category, 'Food');
  });
  test('Conflicting totals and invalid dates left blank', () {
    final r = extractReceipt(
      'City Cafe\n31/02/2026\nTotal 120\nGrand Total 125',
    );
    expect(r.date, isEmpty);
    expect(r.amount, isEmpty);
  });
  test(
    'Possible duplicate uses merchant invoice or matching date and amount',
    () {
      expect(
        possibleReceiptDuplicate(
          details,
          const ReceiptDetails(
            merchant: 'CITY CAFE',
            date: '2026-12-15',
            paise: 12550,
            category: 'Food',
          ),
        ),
        true,
      );
      expect(
        possibleReceiptDuplicate(
          details,
          const ReceiptDetails(
            merchant: 'Other store',
            date: '2026-12-15',
            paise: 12550,
            category: 'Shopping',
          ),
        ),
        false,
      );
    },
  );
  test('Hash is deterministic and distinguishes different bytes', () async {
    expect(await receiptHash([1, 2, 3]), await receiptHash([1, 2, 3]));
    expect(await receiptHash([1, 2, 3]), isNot(await receiptHash([1, 2, 4])));
  });
  test(
    'Vault round trip retains reviewed metadata and original image bytes',
    () {
      final doc = VaultItem(
        id: ref,
        name: 'receipt.jpg',
        category: 'Receipt',
        expiry: '',
        bytes: Uint8List.fromList([255, 216, 1]),
        receipt: details,
      );
      final result = decodeVault(encodeVault([doc])).single;
      expect(result.receipt!.merchant, details.merchant);
      expect(result.receipt!.paise, 12550);
      expect(result.bytes, orderedEquals(doc.bytes));
    },
  );
  test(
    'Ledger backup preserves receipt references without transaction IDs',
    () {
      final snapshot = const LedgerSnapshot(
        entries: [entry],
        accounts: [legacyAccount],
      );
      final restored = LedgerSnapshot.decode(jsonEncode(snapshot.toMap()));
      expect(restored.entries.single.receiptRef, ref);
      expect(
        () => LedgerSnapshot.decode(
          jsonEncode(
            const LedgerSnapshot(
              entries: [entry, entry],
              accounts: [legacyAccount],
            ).toMap(),
          ),
        ),
        throwsFormatException,
      );
    },
  );
  test('Legacy entries have no reference and invalid references rejected', () {
    final m = entry.toMap()..remove('receipt_ref');
    expect(Entry.fromMap(m).receiptRef, isNull);
    expect(
      () => Entry.fromMap({...m, 'receipt_ref': 'invalid'}),
      throwsFormatException,
    );
  });
  test('Excel retains existing worksheets and receipt reference column', () {
    final book = Excel.decodeBytes(
      buildWorkbook(
        [entry],
        snapshot: const LedgerSnapshot(
          entries: [entry],
          accounts: [legacyAccount],
        ),
      ),
    );
    expect(book.tables.length, 9);
    expect(
      book['Transactions']
          .cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: 0))
          .value,
      TextCellValue('Receipt reference'),
    );
    expect(
      book['Transactions']
          .cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: 1))
          .value,
      TextCellValue(ref),
    );
  });
}
