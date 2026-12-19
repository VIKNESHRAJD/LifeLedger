import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:sqflite/sqflite.dart';

import 'ledger_data.dart';

const syncCollections = [
  'entries',
  'accounts',
  'transfers',
  'budgets',
  'goals',
  'rules',
  'custom',
  'organiser',
];
const syncFormat = 'LifeLedgerSyncRevision';
final _digestPattern = RegExp(r'^[0-9a-f]{64}$');
bool validSyncDigest(Object? v) => v is String && _digestPattern.hasMatch(v);

Object? _canonical(Object? value) {
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return {for (final k in keys) k: _canonical(value[k])};
  }
  if (value is List) return value.map(_canonical).toList();
  return value;
}

/// Ignore device-local row IDs, ordering and export timestamps. Preserve duplicates.
String syncCanonical(LedgerSnapshot snapshot) {
  final m = snapshot.toMap();
  final result = <String, Object?>{};
  for (final key in syncCollections) {
    final values =
        (m[key] as List).map((v) => jsonEncode(_canonical(v))).toList()..sort();
    result[key] = values;
  }
  return jsonEncode(result);
}

Future<String> syncDigest(LedgerSnapshot snapshot) async {
  final hash = await Sha256().hash(utf8.encode(syncCanonical(snapshot)));
  return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

bool syncEmpty(LedgerSnapshot s) =>
    s.entries.isEmpty &&
    s.accounts.length == 1 &&
    s.accounts.first.id == legacyAccount.id &&
    s.accounts.first.name == legacyAccount.name &&
    s.accounts.first.kind == legacyAccount.kind &&
    s.accounts.first.opening == legacyAccount.opening &&
    s.transfers.isEmpty &&
    s.budgets.isEmpty &&
    s.goals.isEmpty &&
    s.rules.isEmpty &&
    s.custom.isEmpty &&
    s.organiser.isEmpty;

class SyncRevision {
  final String? parent;
  final String digest;
  final LedgerSnapshot snapshot;
  const SyncRevision(this.parent, this.digest, this.snapshot);
  String get marker => '${parent ?? '-'}:$digest';
  String encode() => jsonEncode({
    'format': syncFormat,
    'version': 1,
    'parent': parent,
    'digest': digest,
    'ledger': snapshot.toMap(),
  });
  static Future<SyncRevision> decode(String raw) async {
    final m = jsonDecode(raw);
    if (m is! Map ||
        m['format'] != syncFormat ||
        m['version'] != 1 ||
        !validSyncDigest(m['digest']) ||
        (m['parent'] != null && !validSyncDigest(m['parent']))) {
      throw const FormatException('Not a supported LifeLedger sync revision.');
    }
    final snapshot = LedgerSnapshot.decode(jsonEncode(m['ledger']));
    if (await syncDigest(snapshot) != m['digest']) {
      throw const FormatException(
        'Revision fingerprint does not match its records.',
      );
    }
    return SyncRevision(
      m['parent'] as String?,
      m['digest'] as String,
      snapshot,
    );
  }

  static Future<SyncRevision> create(LedgerSnapshot s, String? marker) async {
    final digest = await syncDigest(s);
    if (marker == null) return SyncRevision(null, digest, s);
    final parts = marker.split(':');
    if (parts.length != 2 ||
        !validSyncDigest(parts[1]) ||
        (parts[0] != '-' && !validSyncDigest(parts[0]))) {
      throw const FormatException(
        'Invalid local sync baseline. Do not overwrite records.',
      );
    }
    // Re-exporting an unchanged revision retains its original parent.
    final parent = parts[1] == digest
        ? (parts[0] == '-' ? null : parts[0])
        : parts[1];
    return SyncRevision(parent, digest, s);
  }
}

enum SyncDecision { identical, initial, update, conflict, missingReceipt }

Future<SyncDecision> syncDecision(
  LedgerSnapshot local,
  SyncRevision incoming, {
  required bool desktop,
  bool paired = false,
}) async {
  final current = await syncDigest(local);
  if (current == incoming.digest) return SyncDecision.identical;
  if (incoming.parent == null
      ? (paired || !syncEmpty(local))
      : current != incoming.parent) {
    return SyncDecision.conflict;
  }
  // Desktop can keep receipt references as metadata, but cannot create images.
  // Do not introduce unknown references into the Android receipt library.
  if (!desktop) {
    final refs = local.entries
        .map((e) => e.receiptRef)
        .whereType<String>()
        .toSet();
    if (incoming.snapshot.entries.any(
      (e) => e.receiptRef != null && !refs.contains(e.receiptRef),
    )) {
      return SyncDecision.missingReceipt;
    }
  }
  return incoming.parent == null ? SyncDecision.initial : SyncDecision.update;
}

/// Called within the existing restore transaction to detect stale previews,
/// including edits made by another process before the write lock was acquired.
Future<LedgerSnapshot> readSyncSnapshot(DatabaseExecutor db) async {
  final map = <String, Object?>{'format': 'LifeLedger', 'version': 3};
  for (final table in [
    'entries',
    'accounts',
    'transfers',
    'budgets',
    'goals',
    'rules',
  ]) {
    map[table] = await db.query(table);
  }
  map['custom'] = (await db.query('custom_categories'))
      .map((r) => r['name'])
      .toList();
  map['organiser'] = (await db.query('organiser'))
      .map((r) => jsonDecode(r['payload'] as String))
      .toList();
  return LedgerSnapshot.decode(jsonEncode(map));
}
