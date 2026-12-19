import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

String horizonDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime horizonDate(String value) {
  final d = DateTime.tryParse(value);
  if (d == null || horizonDay(d) != value) {
    throw const FormatException('Invalid date');
  }
  return DateTime.utc(d.year, d.month, d.day);
}

String horizonId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

const horizonCategories = [
  'Education',
  'Career',
  'Research',
  'Health',
  'Finance',
  'Relationships',
  'Personal',
  'Other',
];

class HorizonStep {
  final String title;
  final bool done;
  const HorizonStep(this.title, {this.done = false});
  Map<String, Object> toJson() => {'title': title, 'done': done};
  factory HorizonStep.fromJson(Map<String, dynamic> j) =>
      HorizonStep(j['title'] as String, done: j['done'] as bool);
}

class HorizonGoal {
  final String id, title, category, notes, deadline;
  final int manual;
  final List<HorizonStep> steps;
  const HorizonGoal({
    required this.id,
    required this.title,
    this.category = 'Personal',
    this.notes = '',
    this.deadline = '',
    this.manual = 0,
    this.steps = const [],
  });
  int get progress => steps.isEmpty
      ? manual
      : (100 * steps.where((s) => s.done).length / steps.length).round();
  HorizonGoal toggle(int index) => HorizonGoal(
    id: id,
    title: title,
    category: category,
    notes: notes,
    deadline: deadline,
    manual: manual,
    steps: [
      for (var i = 0; i < steps.length; i++)
        i == index
            ? HorizonStep(steps[i].title, done: !steps[i].done)
            : steps[i],
    ],
  );
  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'category': category,
    'notes': notes,
    'deadline': deadline,
    'manual': manual,
    'steps': steps.map((s) => s.toJson()).toList(),
  };
  factory HorizonGoal.fromJson(Map<String, dynamic> j) {
    final g = HorizonGoal(
      id: j['id'] as String,
      title: j['title'] as String,
      category: j['category'] as String,
      notes: j['notes'] as String,
      deadline: j['deadline'] as String,
      manual: j['manual'] as int,
      steps: (j['steps'] as List<dynamic>)
          .map((s) => HorizonStep.fromJson(s as Map<String, dynamic>))
          .toList(),
    );
    if (g.manual < 0 ||
        g.manual > 100 ||
        !horizonCategories.contains(g.category) ||
        g.title.trim().isEmpty) {
      throw const FormatException('Invalid goal');
    }
    if (g.deadline.isNotEmpty) {
      horizonDate(g.deadline);
    }
    return g;
  }
}

class HorizonHabit {
  final String id, title, start;
  final Set<String> days;
  const HorizonHabit({
    required this.id,
    required this.title,
    required this.start,
    this.days = const {},
  });
  HorizonHabit toggle(String day, String today) {
    horizonDate(day);
    if (day.compareTo(start) < 0 || day.compareTo(today) > 0) {
      return this;
    }
    final next = {...days};
    if (!next.add(day)) {
      next.remove(day);
    }
    return HorizonHabit(id: id, title: title, start: start, days: next);
  }

  int streak(DateTime now) {
    var d = horizonDate(horizonDay(now));
    if (!days.contains(horizonDay(d))) {
      d = d.subtract(const Duration(days: 1));
    }
    var count = 0;
    while (days.contains(horizonDay(d))) {
      count++;
      d = d.subtract(const Duration(days: 1));
    }
    return count;
  }

  List<String> week(DateTime now) {
    final day = horizonDate(horizonDay(now));
    return List.generate(
      7,
      (i) => horizonDay(day.subtract(Duration(days: 6 - i))),
    );
  }

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'start': start,
    'days': days.toList()..sort(),
  };
  factory HorizonHabit.fromJson(Map<String, dynamic> j) {
    final habit = HorizonHabit(
      id: j['id'] as String,
      title: j['title'] as String,
      start: j['start'] as String,
      days: (j['days'] as List<dynamic>).cast<String>().toSet(),
    );
    horizonDate(habit.start);
    for (final day in habit.days) {
      horizonDate(day);
      if (day.compareTo(habit.start) < 0) {
        throw const FormatException('Invalid habit date');
      }
    }
    if (habit.title.trim().isEmpty) {
      throw const FormatException('Invalid habit');
    }
    return habit;
  }
}

class HorizonVision {
  final String id, title, note, image;
  const HorizonVision({
    required this.id,
    required this.title,
    this.note = '',
    this.image = '',
  });
  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'note': note,
    'image': image,
  };
  factory HorizonVision.fromJson(Map<String, dynamic> j) {
    final v = HorizonVision(
      id: j['id'] as String,
      title: j['title'] as String,
      note: j['note'] as String,
      image: j['image'] as String,
    );
    if (v.title.trim().isEmpty) {
      throw const FormatException('Invalid vision');
    }
    if (v.image.isNotEmpty) {
      base64Decode(v.image);
    }
    return v;
  }
}

class HorizonData {
  final List<HorizonGoal> goals;
  final List<HorizonHabit> habits;
  final List<HorizonVision> visions;
  const HorizonData({
    this.goals = const [],
    this.habits = const [],
    this.visions = const [],
  });
  HorizonData goal(HorizonGoal value) => HorizonData(
    goals: [
      for (final g in goals) g.id == value.id ? value : g,
      if (!goals.any((g) => g.id == value.id)) value,
    ],
    habits: habits,
    visions: visions,
  );
  HorizonData habit(HorizonHabit value) => HorizonData(
    goals: goals,
    habits: [
      for (final h in habits) h.id == value.id ? value : h,
      if (!habits.any((h) => h.id == value.id)) value,
    ],
    visions: visions,
  );
  HorizonData vision(HorizonVision value) => HorizonData(
    goals: goals,
    habits: habits,
    visions: [
      for (final v in visions) v.id == value.id ? value : v,
      if (!visions.any((v) => v.id == value.id)) value,
    ],
  );
  HorizonData remove(String type, String id) => HorizonData(
    goals: type == 'goal' ? goals.where((g) => g.id != id).toList() : goals,
    habits: type == 'habit' ? habits.where((h) => h.id != id).toList() : habits,
    visions: type == 'vision'
        ? visions.where((v) => v.id != id).toList()
        : visions,
  );
  String encode() => jsonEncode({
    'version': 1,
    'goals': goals.map((g) => g.toJson()).toList(),
    'habits': habits.map((h) => h.toJson()).toList(),
    'visions': visions.map((v) => v.toJson()).toList(),
  });
  factory HorizonData.decode(String raw) {
    final j = jsonDecode(raw);
    if (j is! Map<String, dynamic> || j['version'] != 1) {
      throw const FormatException('Unsupported Horizon data');
    }
    final result = HorizonData(
      goals: (j['goals'] as List<dynamic>)
          .map((g) => HorizonGoal.fromJson(g as Map<String, dynamic>))
          .toList(),
      habits: (j['habits'] as List<dynamic>)
          .map((h) => HorizonHabit.fromJson(h as Map<String, dynamic>))
          .toList(),
      visions: (j['visions'] as List<dynamic>)
          .map((v) => HorizonVision.fromJson(v as Map<String, dynamic>))
          .toList(),
    );
    if (result.goals.map((g) => g.id).toSet().length != result.goals.length ||
        result.habits.map((h) => h.id).toSet().length != result.habits.length ||
        result.visions.map((v) => v.id).toSet().length !=
            result.visions.length) {
      throw const FormatException('Duplicate records');
    }
    return result;
  }
}

class HorizonStore {
  final File file;
  HorizonStore(this.file);
  static const int limit = 32 * 1024 * 1024;
  static Future<HorizonStore> open() async {
    final dir = await getApplicationSupportDirectory();
    return HorizonStore(File('${dir.path}/horizon-v1.json'));
  }

  Future<HorizonData> read() async {
    if (!await file.exists()) {
      return const HorizonData();
    }
    if (await file.length() > limit) {
      throw const FormatException('Horizon file is too large');
    }
    return HorizonData.decode(await file.readAsString());
  }

  Future<void> save(HorizonData data) async {
    final bytes = utf8.encode(data.encode());
    if (bytes.length > limit) {
      throw const FormatException('Horizon exceeds 32 MiB; remove some images');
    }
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  }
}
