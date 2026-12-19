import 'dart:convert';

import 'package:flutter/services.dart';

String lunaDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime lunaDate(String value) {
  final date = DateTime.tryParse(value);
  if (date == null || lunaDay(date) != value) {
    throw const FormatException('Invalid date');
  }
  return DateTime.utc(date.year, date.month, date.day);
}

DateTime lunaAdd(DateTime date, int days) =>
    DateTime.utc(date.year, date.month, date.day + days);

class LunaPeriod {
  final String start;
  final String? end;
  const LunaPeriod({required this.start, this.end});
  int? get duration => end == null
      ? null
      : lunaDate(end!).difference(lunaDate(start)).inDays + 1;
  Map<String, Object?> toJson() => {'start': start, 'end': end};
  factory LunaPeriod.fromJson(Map<String, dynamic> j) {
    final p = LunaPeriod(start: j['start'] as String, end: j['end'] as String?);
    lunaDate(p.start);
    if (p.end != null && lunaDate(p.end!).isBefore(lunaDate(p.start))) {
      throw const FormatException('End must not come before start');
    }
    return p;
  }
}

const lunaFlows = [
  'Not recorded',
  'None',
  'Spotting',
  'Light',
  'Moderate',
  'Heavy',
];
const lunaSymptoms = [
  'Cramps',
  'Headache',
  'Fatigue',
  'Bloating',
  'Acne',
  'Tenderness',
  'Mood changes',
  'Back pain',
  'Nausea',
  'Cravings',
  'Dizziness',
  'Constipation',
  'Diarrhoea',
  'Sleep changes',
  'Breast tenderness',
  'Lower abdominal pain',
  'Joint pain',
  'Hot flashes',
];

const lunaMoods = [
  'Not recorded',
  'Calm',
  'Happy',
  'Low',
  'Anxious',
  'Irritable',
  'Overwhelmed',
];
const lunaEnergy = ['Not recorded', 'Low', 'Medium', 'High'];
const lunaSleep = ['Not recorded', 'Poor', 'Fair', 'Good'];
const lunaDischarge = [
  'Not recorded',
  'None',
  'Dry',
  'Sticky',
  'Creamy',
  'Watery',
  'Stretchy',
];
const lunaAppearances = [
  'Dark rose',
  'Light rose',
  'System',
  'Barbie glass',
  'Ruby glass',
];

class LunaLog {
  final String day, flow, notes, mood, energy, sleep, stress, discharge;
  final int? pain;
  final List<String> symptoms;
  const LunaLog({
    required this.day,
    this.flow = 'Not recorded',
    this.notes = '',
    this.symptoms = const [],
    this.mood = 'Not recorded',
    this.energy = 'Not recorded',
    this.sleep = 'Not recorded',
    this.stress = 'Not recorded',
    this.discharge = 'Not recorded',
    this.pain,
  });
  bool get hasContent =>
      flow != 'Not recorded' ||
      notes.trim().isNotEmpty ||
      symptoms.isNotEmpty ||
      [
        mood,
        energy,
        sleep,
        stress,
        discharge,
      ].any((v) => v != 'Not recorded') ||
      pain != null;
  Map<String, Object?> toJson() => {
    'day': day,
    'flow': flow,
    'notes': notes,
    'symptoms': symptoms,
    'mood': mood,
    'energy': energy,
    'sleep': sleep,
    'stress': stress,
    'discharge': discharge,
    'pain': pain,
  };
  factory LunaLog.fromJson(Map<String, dynamic> j) {
    final entry = LunaLog(
      day: j['day'] as String,
      flow: j['flow'] as String,
      notes: j['notes'] as String,
      mood: j['mood'] as String? ?? 'Not recorded',
      energy: j['energy'] as String? ?? 'Not recorded',
      sleep: j['sleep'] as String? ?? 'Not recorded',
      stress: j['stress'] as String? ?? 'Not recorded',
      discharge: j['discharge'] as String? ?? 'Not recorded',
      pain: j['pain'] as int?,
      symptoms: (j['symptoms'] as List<dynamic>).cast<String>(),
    );
    lunaDate(entry.day);
    if (!lunaFlows.contains(entry.flow) ||
        !lunaMoods.contains(entry.mood) ||
        !lunaEnergy.contains(entry.energy) ||
        !lunaSleep.contains(entry.sleep) ||
        !lunaEnergy.contains(entry.stress) ||
        !lunaDischarge.contains(entry.discharge) ||
        (entry.pain != null && (entry.pain! < 0 || entry.pain! > 10)) ||
        entry.symptoms.any((s) => !lunaSymptoms.contains(s))) {
      throw const FormatException('Unknown log value');
    }
    return entry;
  }
}

class LunaEstimate {
  final DateTime center, earliest, latest;
  final int median, intervals;
  const LunaEstimate(
    this.center,
    this.earliest,
    this.latest,
    this.median,
    this.intervals,
  );
}

class LunaData {
  final bool enabled;
  final String appearance;
  final List<LunaPeriod> periods;
  final List<LunaLog> logs;
  const LunaData({
    this.enabled = false,
    this.periods = const [],
    this.logs = const [],
    this.appearance = 'Dark rose',
  });
  List<LunaPeriod> get ordered =>
      [...periods]..sort((a, b) => a.start.compareTo(b.start));
  LunaData activate() => LunaData(
    enabled: true,
    appearance: appearance,
    periods: periods,
    logs: logs,
  );
  LunaData withAppearance(String value) {
    if (!lunaAppearances.contains(value)) {
      throw const FormatException('Unknown appearance');
    }
    return LunaData(
      enabled: enabled,
      periods: periods,
      logs: logs,
      appearance: value,
    );
  }

  LunaLog? log(String day) {
    for (final item in logs) {
      if (item.day == day) {
        return item;
      }
    }
    return null;
  }

  LunaData setLog(LunaLog item) => LunaData(
    enabled: enabled,
    appearance: appearance,
    periods: periods,
    logs: [
      for (final existing in logs)
        if (existing.day != item.day) existing,
      if (item.hasContent) item,
    ],
  );
  LunaData setPeriod(LunaPeriod item, {String? replace}) {
    final result = LunaData(
      enabled: enabled,
      appearance: appearance,
      logs: logs,
      periods: [
        for (final p in periods)
          if (p.start != replace) p,
        item,
      ],
    );
    result.validate();
    return result;
  }

  LunaData removePeriod(String start) => LunaData(
    enabled: enabled,
    appearance: appearance,
    logs: logs,
    periods: periods.where((p) => p.start != start).toList(),
  );
  void validate() {
    if (!lunaAppearances.contains(appearance)) {
      throw const FormatException('Unknown appearance');
    }
    for (final entry in logs) {
      LunaLog.fromJson(entry.toJson());
    }
    final sorted = ordered;
    for (var i = 0; i < sorted.length; i++) {
      final p = sorted[i];
      final start = lunaDate(p.start);
      if (p.end != null && lunaDate(p.end!).isBefore(start)) {
        throw const FormatException('End must be on or after start');
      }
      if (i > 0) {
        final previous = sorted[i - 1];
        if (previous.end == null || !lunaDate(previous.end!).isBefore(start)) {
          throw const FormatException(
            'Periods overlap. End the previous period or edit its dates.',
          );
        }
      }
    }
    if (logs.map((l) => l.day).toSet().length != logs.length) {
      throw const FormatException('Duplicate daily log');
    }
  }

  bool recorded(String day, String today) {
    if (day.compareTo(today) > 0) {
      return false;
    }
    return periods.any(
      (p) => day.compareTo(p.start) >= 0 && day.compareTo(p.end ?? today) <= 0,
    );
  }

  List<int> get intervals {
    final sorted = ordered;
    return [
      for (var i = 1; i < sorted.length; i++)
        lunaDate(sorted[i].start)
            .difference(lunaDate(sorted[i - 1].start))
            .inDays,
    ];
  }

  LunaEstimate? estimate() {
    final lengths = intervals;
    if (lengths.length < 2) {
      return null;
    }
    final recent = lengths.reversed.take(6).toList()..sort();
    final n = recent.length;
    final median = n.isOdd
        ? recent[n ~/ 2]
        : ((recent[n ~/ 2 - 1] + recent[n ~/ 2]) / 2).round();
    final last = lunaDate(ordered.last.start);
    return LunaEstimate(
      lunaAdd(last, median),
      lunaAdd(last, recent.first),
      lunaAdd(last, recent.last),
      median,
      n,
    );
  }

  String encode() => jsonEncode({
    'version': 1,
    'enabled': enabled,
    'appearance': appearance,
    'periods': periods.map((p) => p.toJson()).toList(),
    'logs': logs.map((l) => l.toJson()).toList(),
  });
  factory LunaData.decode(String raw) {
    final j = jsonDecode(raw);
    if (j is! Map<String, dynamic> || j['version'] != 1) {
      throw const FormatException('Unsupported Luna data');
    }
    final data = LunaData(
      enabled: j['enabled'] as bool,
      appearance: j['appearance'] as String? ?? 'Dark rose',
      periods: (j['periods'] as List<dynamic>)
          .map((p) => LunaPeriod.fromJson(p as Map<String, dynamic>))
          .toList(),
      logs: (j['logs'] as List<dynamic>)
          .map((l) => LunaLog.fromJson(l as Map<String, dynamic>))
          .toList(),
    );
    data.validate();
    return data;
  }
}

class LunaStore {
  static const channel = MethodChannel('lifeledger/luna');
  Future<LunaData> read() async {
    final value = await channel.invokeMethod<String>('read');
    return value == null ? const LunaData() : LunaData.decode(value);
  }

  Future<void> save(LunaData data) async {
    data.validate();
    await channel.invokeMethod<void>('write', data.encode());
  }

  Future<void> clear() async {
    await channel.invokeMethod<void>('clear');
  }
}
