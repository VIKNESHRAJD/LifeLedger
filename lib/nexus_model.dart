import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import 'ledger_data.dart';
import 'scholar_store.dart';
import 'moments_store.dart';
import 'horizon_store.dart';

String nexusId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

String nexusDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime? nexusBirthday(String s, int year) {
  final birth = DateTime.tryParse(s);
  if (birth == null || nexusDate(birth) != s || year < birth.year) {
    return null;
  }
  final date = DateTime(year, birth.month, birth.day);
  return date.month == birth.month ? date : DateTime(year, 2, 28);
}

class NexusRecord {
  final String id, kind, title, detail, contact, birthday;
  final List<String> tags;
  final bool favorite;
  const NexusRecord({
    required this.id,
    required this.kind,
    required this.title,
    this.detail = '',
    this.contact = '',
    this.birthday = '',
    this.tags = const [],
    this.favorite = false,
  });
  String get key => 'nexus:$id';
  Map<String, Object> toJson() => {
    'id': id,
    'kind': kind,
    'title': title,
    'detail': detail,
    'contact': contact,
    'birthday': birthday,
    'tags': tags,
    'favorite': favorite,
  };
  factory NexusRecord.fromJson(Map<String, dynamic> j) {
    final r = NexusRecord(
      id: j['id'] as String,
      kind: j['kind'] as String,
      title: j['title'] as String,
      detail: j['detail'] as String,
      contact: j['contact'] as String,
      birthday: j['birthday'] as String,
      tags: (j['tags'] as List<dynamic>).cast<String>(),
      favorite: j['favorite'] as bool,
    );
    if (r.id.isEmpty ||
        !['Person', 'Project'].contains(r.kind) ||
        r.title.trim().isEmpty ||
        r.title.length > 120 ||
        r.detail.length > 4000 ||
        r.contact.length > 240 ||
        r.tags.length > 20 ||
        r.tags.any((t) => t.length > 40) ||
        (r.birthday.isNotEmpty &&
            (r.kind != 'Person' || nexusBirthday(r.birthday, 2200) == null))) {
      throw const FormatException('Invalid Nexus record');
    }
    return r;
  }
}

class NexusLink {
  final String a, b, label;
  const NexusLink({required this.a, required this.b, this.label = 'Related'});
  String get key => a.compareTo(b) < 0 ? '$a\n$b' : '$b\n$a';
  String other(String id) => a == id ? b : a;
  Map<String, Object> toJson() => {'a': a, 'b': b, 'label': label};
  factory NexusLink.fromJson(Map<String, dynamic> j) {
    final e = NexusLink(
      a: j['a'] as String,
      b: j['b'] as String,
      label: j['label'] as String,
    );
    if (e.a.isEmpty ||
        e.b.isEmpty ||
        e.a == e.b ||
        e.a.contains('\n') ||
        e.b.contains('\n') ||
        e.label.trim().isEmpty ||
        e.label.length > 60) {
      throw const FormatException('Invalid link');
    }
    return e;
  }
}

class NexusData {
  final List<NexusRecord> records;
  final List<NexusLink> links;
  const NexusData({this.records = const [], this.links = const []});
  NexusData upsert(NexusRecord r) => NexusData(
    records: [...records.where((x) => x.id != r.id), r],
    links: links,
  );
  NexusData remove(NexusRecord r) => NexusData(
    records: records.where((x) => x.id != r.id).toList(),
    links: links.where((x) => x.a != r.key && x.b != r.key).toList(),
  );
  NexusData connect(NexusLink link) => NexusData(
    records: records,
    links: [...links.where((x) => x.key != link.key), link],
  );
  NexusData disconnect(String key) => NexusData(
    records: records,
    links: links.where((x) => x.key != key).toList(),
  );
  String encode() => jsonEncode({
    'version': 1,
    'records': records.map((x) => x.toJson()).toList(),
    'links': links.map((x) => x.toJson()).toList(),
  });
  factory NexusData.decode(String raw) {
    final j = jsonDecode(raw);
    if (j is! Map<String, dynamic> || j['version'] != 1) {
      throw const FormatException('Unsupported Nexus data');
    }
    final r = (j['records'] as List<dynamic>)
        .map((v) => NexusRecord.fromJson(v as Map<String, dynamic>))
        .toList();
    final l = (j['links'] as List<dynamic>)
        .map((v) => NexusLink.fromJson(v as Map<String, dynamic>))
        .toList();
    if (r.map((x) => x.id).toSet().length != r.length ||
        l.map((x) => x.key).toSet().length != l.length) {
      throw const FormatException('Duplicate Nexus records');
    }
    return NexusData(records: r, links: l);
  }
}

class NexusStore {
  final File file;
  NexusStore(this.file);
  static const limit = 8 * 1024 * 1024;
  static Future<NexusStore> open() async {
    final dir = await getApplicationSupportDirectory();
    return NexusStore(File('${dir.path}/nexus-v1.json'));
  }

  Future<NexusData> read() async {
    if (!await file.exists()) {
      return const NexusData();
    }
    if (await file.length() > limit) {
      throw const FormatException('Nexus file exceeds size limit');
    }
    return NexusData.decode(await file.readAsString());
  }

  Future<void> save(NexusData data) async {
    final bytes = utf8.encode(data.encode());
    if (bytes.length > limit) {
      throw const FormatException('Nexus storage limit reached');
    }
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  }
}

class NexusItem {
  final String key, source, kind, title, detail;
  final List<String> tags;
  final bool favorite;
  const NexusItem({
    required this.key,
    required this.source,
    required this.kind,
    required this.title,
    this.detail = '',
    this.tags = const [],
    this.favorite = false,
  });
}

List<NexusItem> nexusItems({
  required NexusData data,
  required ScholarData scholar,
  required MomentsData moments,
  required HorizonData horizon,
  required Iterable<OrganiserItem> organiser,
  required bool includeJournal,
}) => [
  for (final r in data.records)
    NexusItem(
      key: r.key,
      source: 'Nexus',
      kind: r.kind,
      title: r.title,
      detail: [
        if (r.contact.isNotEmpty) r.contact,
        if (r.birthday.isNotEmpty) 'Birthday: ${r.birthday}',
        r.detail,
      ].join('\n'),
      tags: r.tags,
      favorite: r.favorite,
    ),
  for (final n in scholar.notes)
    if (!n.trashed)
      NexusItem(
        key: 'note:${n.id}',
        source: 'Scholar',
        kind: 'Note',
        title: n.title.trim().isEmpty ? 'Untitled note' : n.title,
        detail: n.body,
        tags: [if (n.folder.isNotEmpty) n.folder],
        favorite: n.pinned,
      ),
  for (final t in scholar.tasks)
    NexusItem(
      key: 'task:${t.id}',
      source: 'Scholar',
      kind: 'Task',
      title: t.title,
      detail: t.done ? 'Completed' : 'Pending',
    ),
  for (final g in horizon.goals)
    NexusItem(
      key: 'goal:${g.id}',
      source: 'Horizon',
      kind: 'Goal',
      title: g.title,
      detail: g.notes,
      tags: [g.category],
    ),
  for (final h in horizon.habits)
    NexusItem(
      key: 'habit:${h.id}',
      source: 'Horizon',
      kind: 'Habit',
      title: h.title,
    ),
  for (final v in horizon.visions)
    NexusItem(
      key: 'vision:${v.id}',
      source: 'Horizon',
      kind: 'Vision',
      title: v.title,
      detail: v.note,
    ),
  if (includeJournal)
    for (final m in moments.entries)
      if (m.hasContent)
        NexusItem(
          key: 'moment:${m.day}',
          source: 'Moments',
          kind: 'Memory',
          title: m.title.trim().isEmpty ? 'Journal · ${m.day}' : m.title,
          detail: [m.day, m.journal, m.highlight, m.gratitude].join('\n'),
          tags: m.tags,
          favorite: m.favorite,
        ),
  for (final o in organiser)
    NexusItem(
      key: 'organiser:${o.id}',
      source: 'Organiser',
      kind: o.kind,
      title: o.title,
      detail: [o.date, o.details].join('\n'),
    ),
];
List<NexusItem> nexusSearch(
  Iterable<NexusItem> items,
  String query, {
  String source = 'All',
  bool favorites = false,
}) {
  final tokens = query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .toList();
  final result = items.where((item) {
    if (source != 'All' && item.source != source ||
        favorites && !item.favorite) {
      return false;
    }
    final text = [
      item.title,
      item.source,
      item.kind,
      item.detail,
      ...item.tags,
    ].join(' ').toLowerCase();
    return tokens.every(text.contains);
  }).toList();
  result.sort((a, b) {
    if (a.favorite != b.favorite) {
      return a.favorite ? -1 : 1;
    }
    final rank = a.title.toLowerCase().compareTo(b.title.toLowerCase());
    return rank != 0 ? rank : a.key.compareTo(b.key);
  });
  return result;
}
