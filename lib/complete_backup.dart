import 'dart:convert';

import 'ledger_data.dart';
import 'personalisation.dart';
import 'receipt_store.dart';

class CompleteBackup {
  final LedgerSnapshot ledger;
  final List<ReceiptArchiveItem> receipts;
  final Personalisation preferences;
  final bool dark;
  const CompleteBackup({
    required this.ledger,
    required this.receipts,
    required this.preferences,
    required this.dark,
  });
  Set<String> get missingReferences {
    final ids = receipts.map((r) => r.record.id).toSet();
    return ledger.entries
        .map((e) => e.receiptRef)
        .whereType<String>()
        .where((id) => !ids.contains(id))
        .toSet();
  }

  String encode() => jsonEncode({
    'format': 'LifeLedgerComplete',
    'version': 1,
    'ledger': ledger.toMap(),
    'receipts': jsonDecode(encodeReceipts(receipts)),
    'preferences': preferences.toMap(),
    'dark': dark,
  });
  static Future<CompleteBackup> decode(String raw) async {
    final m = jsonDecode(raw);
    if (m is! Map ||
        m['format'] != 'LifeLedgerComplete' ||
        m['version'] != 1 ||
        m['ledger'] is! Map ||
        m['receipts'] is! Map ||
        m['preferences'] is! Map ||
        m['dark'] is! bool) {
      throw const FormatException('Not a supported complete backup');
    }
    return CompleteBackup(
      ledger: LedgerSnapshot.decode(jsonEncode(m['ledger'])),
      receipts: await decodeReceipts(jsonEncode(m['receipts'])),
      preferences: Personalisation.decode(jsonEncode(m['preferences'])),
      dark: m['dark'] as bool,
    );
  }
}

/// Reject ambiguous identity collisions rather than silently breaking ledger links.
void validateReceiptMerge(
  List<StoredReceipt> existing,
  List<ReceiptArchiveItem> incoming,
) {
  final ids = {for (final r in existing) r.id: r.hash};
  final hashes = {for (final r in existing) r.hash: r.id};
  for (final item in incoming) {
    final r = item.record;
    if ((ids.containsKey(r.id) && ids[r.id] != r.hash) ||
        (hashes.containsKey(r.hash) && hashes[r.hash] != r.id)) {
      throw const FormatException(
        'Receipt identity conflict. Restore separate archives after reviewing the existing receipts.',
      );
    }
    ids[r.id] = r.hash;
    hashes[r.hash] = r.id;
  }
}
