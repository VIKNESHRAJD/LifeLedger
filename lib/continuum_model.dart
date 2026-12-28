import 'dart:convert';

import 'ledger_data.dart';
import 'sync_policy.dart';

const continuumFormat = 'LifeLedgerContinuumDelta';
const continuumLimit = 12 * 1024 * 1024;

Map<String, List<String>> continuumRows(LedgerSnapshot snapshot) {
  final raw = jsonDecode(syncCanonical(snapshot)) as Map<String, dynamic>;
  return {
    for (final key in syncCollections) key: List<String>.from(raw[key] as List),
  };
}

Map<String, int> _counts(List<String> rows) {
  final result = <String, int>{};
  for (final row in rows) {
    result.update(row, (v) => v + 1, ifAbsent: () => 1);
  }
  return result;
}

List<String> _difference(List<String> a, List<String> b) {
  final remaining = _counts(b);
  final result = <String>[];
  for (final row in a) {
    final n = remaining[row] ?? 0;
    if (n > 0) {
      remaining[row] = n - 1;
    } else {
      result.add(row);
    }
  }
  return result;
}

LedgerSnapshot _snapshot(Map<String, List<String>> rows) =>
    LedgerSnapshot.decode(
      jsonEncode({
        'format': 'LifeLedger',
        'version': 3,
        for (final key in syncCollections)
          key: rows[key]!.map(jsonDecode).toList(),
      }),
    );

class ContinuumDelta {
  final String parent, digest;
  final Map<String, List<String>> added, removed;
  const ContinuumDelta._(this.parent, this.digest, this.added, this.removed);
  int get additions => added.values.fold(0, (n, rows) => n + rows.length);
  int get removals => removed.values.fold(0, (n, rows) => n + rows.length);
  String get marker => '$parent:$digest';
  static Future<ContinuumDelta> create(
    LedgerSnapshot base,
    LedgerSnapshot target,
  ) async {
    final a = continuumRows(base), b = continuumRows(target);
    return ContinuumDelta._(
      await syncDigest(base),
      await syncDigest(target),
      {for (final key in syncCollections) key: _difference(b[key]!, a[key]!)},
      {for (final key in syncCollections) key: _difference(a[key]!, b[key]!)},
    );
  }

  String encode() {
    final raw = jsonEncode({
      'format': continuumFormat,
      'version': 1,
      'parent': parent,
      'digest': digest,
      'added': added,
      'removed': removed,
    });
    if (utf8.encode(raw).length > continuumLimit) {
      throw const FormatException(
        'Delta is too large. Use a full checkpoint instead.',
      );
    }
    return raw;
  }

  static ContinuumDelta decode(String raw) {
    if (utf8.encode(raw).length > continuumLimit) {
      throw const FormatException('Delta exceeds supported size.');
    }
    final m = jsonDecode(raw);
    if (m is! Map ||
        m['format'] != continuumFormat ||
        m['version'] != 1 ||
        !validSyncDigest(m['parent']) ||
        !validSyncDigest(m['digest'])) {
      throw const FormatException('Invalid Continuum delta.');
    }
    Map<String, List<String>> read(Object? value) {
      if (value is! Map || value.length != syncCollections.length) {
        throw const FormatException('Invalid delta collections.');
      }
      final result = <String, List<String>>{};
      for (final key in syncCollections) {
        final rows = value[key];
        if (rows is! List ||
            rows.length > 100000 ||
            rows.any((r) => r is! String)) {
          throw const FormatException('Invalid delta records.');
        }
        result[key] = List<String>.from(rows);
      }
      return result;
    }

    return ContinuumDelta._(
      m['parent'] as String,
      m['digest'] as String,
      read(m['added']),
      read(m['removed']),
    );
  }

  Future<LedgerSnapshot> apply(LedgerSnapshot base) async {
    if (await syncDigest(base) != parent) {
      throw const FormatException('Missing exact shared checkpoint.');
    }
    final rows = continuumRows(base);
    for (final key in syncCollections) {
      final original = rows[key]!;
      final deleted = removed[key]!;
      if (_difference(deleted, original).isNotEmpty) {
        throw const FormatException(
          'Delta removes records that are not present.',
        );
      }
      final next = [..._difference(original, deleted), ...added[key]!];
      if (next.length > 100000) {
        throw const FormatException('Delta exceeds record limit.');
      }
      rows[key] = next;
    }
    final result = _snapshot(rows);
    if (await syncDigest(result) != digest) {
      throw const FormatException('Delta target fingerprint mismatch.');
    }
    return result;
  }
}

class ContinuumMerge {
  final LedgerSnapshot? snapshot;
  final List<String> conflicts;
  const ContinuumMerge(this.snapshot, this.conflicts);
}

/// Merge one collection only when at most one side diverged, or both are identical.
/// Never guess at individual transaction identity or combine two divergent collections.
ContinuumMerge continuumMerge(
  LedgerSnapshot base,
  LedgerSnapshot local,
  LedgerSnapshot remote,
) {
  final a = continuumRows(base),
      b = continuumRows(local),
      c = continuumRows(remote);
  final rows = <String, List<String>>{}, conflicts = <String>[];
  for (final key in syncCollections) {
    final before = jsonEncode(a[key]),
        left = jsonEncode(b[key]),
        right = jsonEncode(c[key]);
    if (left == right || right == before) {
      rows[key] = b[key]!;
    } else if (left == before) {
      rows[key] = c[key]!;
    } else {
      conflicts.add(key);
    }
  }
  if (conflicts.isNotEmpty) {
    return ContinuumMerge(null, conflicts);
  }
  try {
    return ContinuumMerge(_snapshot(rows), const []);
  } catch (_) {
    return const ContinuumMerge(null, ['Cross-collection references']);
  }
}
