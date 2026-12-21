import 'dart:convert';
import 'dart:math';

import 'moments_store.dart';
import 'scholar_store.dart';

enum AegisKind { journal, notebook }

const aegisPlainLimit = 12 * 1024 * 1024;
const aegisEnvelopeLimit = 20 * 1024 * 1024;

String aegisRecoveryKey() {
  final random = Random.secure();
  return base64UrlEncode(List.generate(24, (_) => random.nextInt(256)))
      .replaceAll('=', '');
}

class AegisArchive {
  final AegisKind kind;
  final String payload;
  final DateTime created;
  const AegisArchive(this.kind, this.payload, this.created);

  int validate() {
    if (utf8.encode(payload).length > aegisPlainLimit) {
      throw const FormatException('Recovery data exceeds 12 MiB');
    }
    return switch (kind) {
      AegisKind.journal => MomentsData.decode(payload).entries.length,
      AegisKind.notebook => _notebookCount(),
    };
  }

  int _notebookCount() {
    final book = ScholarData.decode(payload);
    if (book.notes.map((n) => n.id).toSet().length != book.notes.length ||
        book.tasks.map((t) => t.id).toSet().length != book.tasks.length) {
      throw const FormatException('Duplicate notebook records');
    }
    return book.notes.length + book.tasks.length;
  }

  String encode() {
    validate();
    final raw = jsonEncode({
      'format': 'LifeLedgerAegis',
      'version': 1,
      'kind': kind.name,
      'created': created.toUtc().toIso8601String(),
      'payload': payload,
    });
    if (utf8.encode(raw).length > aegisPlainLimit) {
      throw const FormatException('Recovery archive exceeds 12 MiB');
    }
    return raw;
  }

  factory AegisArchive.decode(String raw) {
    if (utf8.encode(raw).length > aegisPlainLimit) {
      throw const FormatException('Recovery archive too large');
    }
    final m = jsonDecode(raw);
    if (m is! Map ||
        m['format'] != 'LifeLedgerAegis' ||
        m['version'] != 1 ||
        m['payload'] is! String ||
        m['created'] is! String) {
      throw const FormatException('Not an AEGIS archive');
    }
    final kind = switch (m['kind']) {
      'journal' => AegisKind.journal,
      'notebook' => AegisKind.notebook,
      _ => throw const FormatException('Unknown backup kind'),
    };
    final date = DateTime.tryParse(m['created'] as String);
    if (date == null) {
      throw const FormatException('Invalid archive date');
    }
    final a = AegisArchive(kind, m['payload'] as String, date);
    a.validate();
    return a;
  }
}

class AegisPolicy {
  final bool journal, notebook, cycle;
  const AegisPolicy({
    this.journal = false,
    this.notebook = false,
    this.cycle = false,
  });
  bool requires(String name) => switch (name) {
    'moments' => journal,
    'scholar' => notebook,
    'selene' => cycle,
    _ => false,
  };
  AegisPolicy change(String name, bool value) => AegisPolicy(
    journal: name == 'moments' ? value : journal,
    notebook: name == 'scholar' ? value : notebook,
    cycle: name == 'selene' ? value : cycle,
  );
  String encode() => jsonEncode({
    'version': 1,
    'journal': journal,
    'notebook': notebook,
    'cycle': cycle,
  });
  factory AegisPolicy.decode(String raw) {
    final m = jsonDecode(raw);
    if (m is! Map ||
        m['version'] != 1 ||
        m['journal'] is! bool ||
        m['notebook'] is! bool ||
        m['cycle'] is! bool) {
      throw const FormatException('Invalid privacy policy');
    }
    return AegisPolicy(
      journal: m['journal'] as bool,
      notebook: m['notebook'] as bool,
      cycle: m['cycle'] as bool,
    );
  }
}
