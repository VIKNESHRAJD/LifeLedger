import 'aether_vault.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

String scholarId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

class ScholarNote {
  final String id, title, body, folder, paper, image;
  final int created, modified;
  final bool pinned, trashed, encrypted;
  final List<List<double>> strokes;
  const ScholarNote({
    required this.id,
    required this.created,
    required this.modified,
    this.title = '',
    this.body = '',
    this.folder = '',
    this.paper = 'Auto',
    this.image = '',
    this.encrypted = false,
    this.pinned = false,
    this.trashed = false,
    this.strokes = const [],
  });
  factory ScholarNote.fresh() {
    final t = DateTime.now().millisecondsSinceEpoch;
    return ScholarNote(id: scholarId(), created: t, modified: t);
  }
  static const papers = [
    'Auto',
    'Sand',
    'Sage',
    'Sky',
    'Lavender',
    'Ocean',
    'Butter',
    'Apricot',
    'Mint',
    'Lagoon',
    'Rose',
    'Lilac',
    'Plum',
    'Midnight',
  ];
  ScholarNote copyWith({
    String? title,
    String? body,
    String? folder,
    String? paper,
    String? image,
    bool? encrypted,
    bool? pinned,
    bool? trashed,
    List<List<double>>? strokes,
  }) => ScholarNote(
    id: id,
    created: created,
    modified: DateTime.now().millisecondsSinceEpoch,
    title: title ?? this.title,
    body: body ?? this.body,
    folder: folder ?? this.folder,
    paper: paper ?? this.paper,
    image: image ?? this.image,
    encrypted: encrypted ?? this.encrypted,
    pinned: pinned ?? this.pinned,
    trashed: trashed ?? this.trashed,
    strokes: strokes ?? this.strokes,
  );
  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'folder': folder,
    'paper': paper,
    'image': image,
    'created': created,
    'modified': modified,
    'encrypted': encrypted,
    'pinned': pinned,
    'trashed': trashed,
    'strokes': strokes,
  };
  factory ScholarNote.fromJson(Map<String, dynamic> j) {
    final paper = j['paper'] as String;
    if (!papers.contains(paper)) {
      throw const FormatException('Unknown paper');
    }
    return ScholarNote(
      id: j['id'] as String,
      title: j['title'] as String,
      body: j['body'] as String,
      folder: j['folder'] as String,
      paper: paper,
      image: j['image'] as String,
      created: j['created'] as int,
      modified: j['modified'] as int,
      encrypted: j['encrypted'] == true,
      pinned: j['pinned'] as bool,
      trashed: j['trashed'] as bool,
      strokes: (j['strokes'] as List)
          .map((s) => (s as List).map((p) => (p as num).toDouble()).toList())
          .toList(),
    );
  }
}

class ScholarTask {
  final String id, title, repeat;
  final int due;
  final bool done;
  const ScholarTask({
    required this.id,
    required this.title,
    this.due = 0,
    this.done = false,
    this.repeat = 'Never',
  });
  ScholarTask copyWith({String? title, int? due, bool? done, String? repeat}) =>
      ScholarTask(
        id: id,
        title: title ?? this.title,
        due: due ?? this.due,
        done: done ?? this.done,
        repeat: repeat ?? this.repeat,
      );
  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'due': due,
    'done': done,
    'repeat': repeat,
  };
  factory ScholarTask.fromJson(Map<String, dynamic> j) => ScholarTask(
    id: j['id'] as String,
    title: j['title'] as String,
    due: j['due'] as int,
    done: j['done'] as bool,
    repeat: j['repeat'] as String,
  );
}

class ScholarPrefs {
  final String font, layout, sort;
  final double size;
  final bool glitter;
  const ScholarPrefs({
    this.font = 'System',
    this.layout = 'Grid',
    this.sort = 'Modified',
    this.size = 17,
    this.glitter = true,
  });
  static const fonts = ['System', 'Serif', 'Monospace', 'Handwritten'];
  static const layouts = ['Grid', 'List'];
  static const sorts = ['Modified', 'Created', 'Title'];
  ScholarPrefs copyWith({
    String? font,
    String? layout,
    String? sort,
    double? size,
    bool? glitter,
  }) => ScholarPrefs(
    font: font ?? this.font,
    layout: layout ?? this.layout,
    sort: sort ?? this.sort,
    size: size ?? this.size,
    glitter: glitter ?? this.glitter,
  );
  Map<String, Object> toJson() => {
    'font': font,
    'layout': layout,
    'sort': sort,
    'size': size,
    'glitter': glitter,
  };
  factory ScholarPrefs.fromJson(Map<String, dynamic> j) => ScholarPrefs(
    font: fonts.contains(j['font']) ? j['font'] as String : 'System',
    layout: layouts.contains(j['layout']) ? j['layout'] as String : 'Grid',
    sort: sorts.contains(j['sort']) ? j['sort'] as String : 'Modified',
    size: (j['size'] as num).toDouble().clamp(13.0, 25.0).toDouble(),
    glitter: j['glitter'] == true,
  );
}

class ScholarData {
  final List<ScholarNote> notes;
  final List<ScholarTask> tasks;
  final ScholarPrefs prefs;
  const ScholarData({
    this.notes = const [],
    this.tasks = const [],
    this.prefs = const ScholarPrefs(),
  });
  ScholarData copyWith({
    List<ScholarNote>? notes,
    List<ScholarTask>? tasks,
    ScholarPrefs? prefs,
  }) => ScholarData(
    notes: notes ?? this.notes,
    tasks: tasks ?? this.tasks,
    prefs: prefs ?? this.prefs,
  );
  String encode() => jsonEncode({
    'version': 1,
    'notes': notes.map((n) => n.toJson()).toList(),
    'tasks': tasks.map((t) => t.toJson()).toList(),
    'prefs': prefs.toJson(),
  });
  factory ScholarData.decode(String value) {
    final j = jsonDecode(value) as Map<String, dynamic>;
    if (j['version'] != 1) {
      throw const FormatException('Unsupported Scholar data');
    }
    return ScholarData(
      notes: (j['notes'] as List)
          .map((n) => ScholarNote.fromJson(Map<String, dynamic>.from(n as Map)))
          .toList(),
      tasks: (j['tasks'] as List)
          .map((t) => ScholarTask.fromJson(Map<String, dynamic>.from(t as Map)))
          .toList(),
      prefs: ScholarPrefs.fromJson(
        Map<String, dynamic>.from(j['prefs'] as Map),
      ),
    );
  }
  List<ScholarNote> visible({
    String query = '',
    String folder = '',
    bool trash = false,
  }) {
    final q = query.trim().toLowerCase();
    final rows = notes
        .where(
          (n) =>
              n.trashed == trash &&
              (folder.isEmpty || folder == n.folder) &&
              (q.isEmpty ||
                  '${n.title} ${n.body} ${n.folder}'.toLowerCase().contains(q)),
        )
        .toList();
    rows.sort((a, b) {
      if (a.pinned != b.pinned) {
        return a.pinned ? -1 : 1;
      }
      final result = switch (prefs.sort) {
        'Created' => b.created.compareTo(a.created),
        'Title' => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        _ => b.modified.compareTo(a.modified),
      };
      return result == 0 ? a.id.compareTo(b.id) : result;
    });
    return rows;
  }
}

class ScholarStore {
  final File file;
  ScholarStore(this.file);
  static const int limit = 32 * 1024 * 1024;
  static Future<ScholarStore> open() async {
    final dir = await getApplicationSupportDirectory();
    return ScholarStore(File('${dir.path}/scholar-v1.json'));
  }

  Future<ScholarData> read() async {
    if (!await file.exists()) {
      return const ScholarData();
    }
    if (await file.length() > limit * 2) {
      throw const FormatException('Scholar notebook is too large');
    }
    return ScholarData.decode(
      await AetherVault.notes(await file.readAsString(), writing: false),
    );
  }

  Future<void> save(ScholarData data) async {
    if (utf8.encode(data.encode()).length > limit) {
      throw const FormatException('Storage limit exceeded');
    }
    final bytes = utf8.encode(
      await AetherVault.notes(data.encode(), writing: true),
    );
    if (bytes.length > limit * 2) {
      throw const FormatException(
        'Notebook exceeds 32 MiB; remove large attachments',
      );
    }
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  }
}
