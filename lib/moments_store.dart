import 'aether_vault.dart';

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

String momentDay(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

const momentMoods = ['Difficult', 'Low', 'Okay', 'Good', 'Wonderful'];

class MomentEntry {
  final String day, title, journal, highlight, gratitude, image;
  final int mood;
  final bool favorite;
  final List<String> tags;
  const MomentEntry({
    required this.day,
    this.title = '',
    this.journal = '',
    this.highlight = '',
    this.gratitude = '',
    this.image = '',
    this.mood = -1,
    this.favorite = false,
    this.tags = const [],
  });

  bool get hasContent =>
      title.trim().isNotEmpty ||
      journal.trim().isNotEmpty ||
      highlight.trim().isNotEmpty ||
      gratitude.trim().isNotEmpty ||
      image.isNotEmpty ||
      mood >= 0 ||
      tags.isNotEmpty;

  Map<String, Object> toJson() => {
    'day': day,
    'title': title,
    'journal': journal,
    'highlight': highlight,
    'gratitude': gratitude,
    'image': image,
    'mood': mood,
    'favorite': favorite,
    'tags': tags,
  };

  factory MomentEntry.fromJson(Map<String, dynamic> j) {
    final day = j['day'] as String;
    final date = DateTime.tryParse(day);
    if (date == null || momentDay(date) != day) {
      throw const FormatException('Invalid journal date');
    }
    final mood = j['mood'] as int;
    if (mood < -1 || mood >= momentMoods.length) {
      throw const FormatException('Invalid mood');
    }
    final image = j['image'] as String;
    if (image.isNotEmpty) {
      base64Decode(image);
    }
    return MomentEntry(
      day: day,
      title: j['title'] as String,
      journal: j['journal'] as String,
      highlight: j['highlight'] as String,
      gratitude: j['gratitude'] as String,
      mood: mood,
      image: image,
      favorite: j['favorite'] as bool,
      tags: (j['tags'] as List<dynamic>).cast<String>(),
    );
  }

  MomentEntry withFavorite(bool value) => MomentEntry(
    day: day,
    title: title,
    journal: journal,
    highlight: highlight,
    gratitude: gratitude,
    image: image,
    mood: mood,
    favorite: value,
    tags: tags,
  );
}

class MomentsData {
  final List<MomentEntry> entries;
  const MomentsData({this.entries = const []});

  MomentEntry? onDay(String day) {
    for (final entry in entries) {
      if (entry.day == day) {
        return entry;
      }
    }
    return null;
  }

  MomentsData upsert(MomentEntry entry) => MomentsData(
    entries: [
      for (final item in entries)
        if (item.day != entry.day) item,
      entry,
    ],
  );

  MomentsData remove(String day) =>
      MomentsData(entries: entries.where((e) => e.day != day).toList());

  List<MomentEntry> visible({
    String query = '',
    String month = '',
    bool favorites = false,
  }) {
    final term = query.trim().toLowerCase();
    final list = entries
        .where(
          (e) =>
              (!favorites || e.favorite) &&
              (month.isEmpty || e.day.startsWith(month)) &&
              (term.isEmpty ||
                  [
                    e.day,
                    e.title,
                    e.journal,
                    e.highlight,
                    e.gratitude,
                    ...e.tags,
                  ].join(' ').toLowerCase().contains(term)),
        )
        .toList();
    list.sort((a, b) => b.day.compareTo(a.day));
    return list;
  }

  List<int> recentMoods(DateTime now) => List.generate(7, (index) {
    final d = DateTime(now.year, now.month, now.day - (6 - index));
    return onDay(momentDay(d))?.mood ?? -1;
  });

  int streak(DateTime now) {
    var date = DateTime(now.year, now.month, now.day);
    final recorded = entries
        .where((e) => e.hasContent)
        .map((e) => e.day)
        .toSet();
    if (!recorded.contains(momentDay(date))) {
      date = DateTime(date.year, date.month, date.day - 1);
    }
    var total = 0;
    while (recorded.contains(momentDay(date))) {
      total++;
      date = DateTime(date.year, date.month, date.day - 1);
    }
    return total;
  }

  String encode() => jsonEncode({
    'version': 1,
    'entries': entries.map((e) => e.toJson()).toList(),
  });
  factory MomentsData.decode(String raw) {
    final value = jsonDecode(raw);
    if (value is! Map<String, dynamic> ||
        value['version'] != 1 ||
        value['entries'] is! List) {
      throw const FormatException('Unsupported journal');
    }
    final entries = (value['entries'] as List<dynamic>)
        .map((e) => MomentEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    if (entries.map((e) => e.day).toSet().length != entries.length) {
      throw const FormatException('Duplicate day');
    }
    return MomentsData(entries: entries);
  }
}

class MomentsStore {
  final File file;
  MomentsStore(this.file);
  static const limit = 32 * 1024 * 1024;
  static Future<MomentsStore> open() async {
    final directory = await getApplicationSupportDirectory();
    return MomentsStore(File('${directory.path}/moments-v1.json'));
  }

  Future<MomentsData> read() async {
    if (!await file.exists()) {
      return const MomentsData();
    }
    if (await file.length() > limit * 2) {
      throw const FormatException('Journal exceeds 32 MiB');
    }
    final raw = await file.readAsString();
    final data = MomentsData.decode(await AetherVault.unseal(raw));
    if (Platform.isAndroid && !raw.startsWith(AetherVault.prefix)) {
      await save(data);
    }
    return data;
  }

  Future<void> save(MomentsData data) async {
    if (utf8.encode(data.encode()).length > limit) {
      throw const FormatException('Storage limit exceeded');
    }
    final bytes = utf8.encode(await AetherVault.journal(data.encode()));
    if (bytes.length > limit * 2) {
      throw const FormatException(
        'Journal exceeds 32 MiB; remove large attachments',
      );
    }
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  }
}
