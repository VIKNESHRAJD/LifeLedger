import 'dart:convert';
import 'dart:math' as math;

String chronoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime chronoDate(String s) {
  final d = DateTime.tryParse(s);
  if (d == null || chronoDay(d) != s || d.year < 2000 || d.year > 2100) {
    throw const FormatException('Invalid planning date');
  }
  return DateTime(d.year, d.month, d.day);
}

DateTime chronoAt(String day, int minute) {
  final d = chronoDate(day);
  return DateTime(d.year, d.month, d.day, 0, minute);
}

DateTime chronoPlus(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);
String chronoTime(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
const chronoKinds = ['Study', 'Exam', 'Assignment', 'Personal', 'Work'];
const chronoStates = ['Planned', 'Completed', 'Postponed', 'Cancelled'];
String _text(Object? v, int max) {
  if (v is! String || v.isEmpty || v.length > max) {
    throw const FormatException('Invalid planning text');
  }
  return v;
}

int _number(Object? v, int min, int max) {
  if (v is! int || v < min || v > max) {
    throw const FormatException('Invalid planning number');
  }
  return v;
}

class ChronoWork {
  final String id, title, kind, due;
  final int estimate;
  const ChronoWork(this.id, this.title, this.kind, this.due, this.estimate);
  // Exam day is reserved; preparation must finish before it.
  String get lastDay =>
      kind == 'Exam' ? chronoDay(chronoPlus(chronoDate(due), -1)) : due;
  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'kind': kind,
    'due': due,
    'estimate': estimate,
  };
  factory ChronoWork.fromJson(Map<String, dynamic> j) {
    final w = ChronoWork(
      _text(j['id'], 100),
      _text(j['title'], 160),
      _text(j['kind'], 20),
      _text(j['due'], 10),
      _number(j['estimate'], 15, 1440),
    );
    chronoDate(w.due);
    if (!chronoKinds.contains(w.kind) ||
        w.title.trim().isEmpty ||
        w.estimate % 15 != 0) {
      throw const FormatException('Invalid work');
    }
    return w;
  }
}

class ChronoSlot {
  final String id, workId, day, state;
  final int minute, duration, actualStart, actualMinutes;
  const ChronoSlot(
    this.id,
    this.workId,
    this.day,
    this.minute,
    this.duration, {
    this.state = 'Planned',
    this.actualStart = 0,
    this.actualMinutes = 0,
  });
  Map<String, Object> toJson() => {
    'id': id,
    'workId': workId,
    'day': day,
    'minute': minute,
    'duration': duration,
    'state': state,
    'actualStart': actualStart,
    'actualMinutes': actualMinutes,
  };
  factory ChronoSlot.fromJson(Map<String, dynamic> j) {
    final s = ChronoSlot(
      _text(j['id'], 32),
      _text(j['workId'], 100),
      _text(j['day'], 10),
      _number(j['minute'], 0, 1439),
      _number(j['duration'], 15, 120),
      state: _text(j['state'], 20),
      actualStart: _number(j['actualStart'], 0, 4133980800000),
      actualMinutes: _number(j['actualMinutes'], 0, 360),
    );
    chronoDate(s.day);
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(s.id) ||
        !chronoStates.contains(s.state) ||
        s.minute + s.duration > 1440 ||
        (s.state == 'Completed'
            ? (s.actualStart == 0 || s.actualMinutes == 0)
            : (s.actualStart != 0 || s.actualMinutes != 0))) {
      throw const FormatException('Invalid session');
    }
    return s;
  }
  ChronoSlot finish(String next, {int start = 0, int minutes = 0}) =>
      ChronoSlot(
        id,
        workId,
        day,
        minute,
        duration,
        state: next,
        actualStart: start,
        actualMinutes: minutes,
      );
  DateTime get start => chronoAt(day, minute);
}

class ChronoPrefs {
  final int cap, earliest, latest, block, rest;
  final bool adaptive;
  const ChronoPrefs({
    this.cap = 120,
    this.earliest = 480,
    this.latest = 1320,
    this.block = 30,
    this.rest = 15,
    this.adaptive = true,
  });
  Map<String, Object> toJson() => {
    'cap': cap,
    'earliest': earliest,
    'latest': latest,
    'block': block,
    'rest': rest,
    'adaptive': adaptive,
  };
  factory ChronoPrefs.fromJson(Map<String, dynamic> j) {
    final p = ChronoPrefs(
      cap: _number(j['cap'], 30, 360),
      earliest: _number(j['earliest'], 0, 1439),
      latest: _number(j['latest'], 1, 1440),
      block: _number(j['block'], 15, 120),
      rest: _number(j['rest'], 0, 60),
      adaptive: j['adaptive'] as bool,
    );
    if (p.earliest >= p.latest ||
        p.cap % 15 != 0 ||
        p.block % 15 != 0 ||
        p.block > p.cap) {
      throw const FormatException('Invalid preferences');
    }
    return p;
  }
}

class ChronoData {
  final List<ChronoWork> work;
  final List<ChronoSlot> slots;
  final ChronoPrefs prefs;
  const ChronoData({
    this.work = const [],
    this.slots = const [],
    this.prefs = const ChronoPrefs(),
  });
  String encode() => jsonEncode({
    'format': 'LifeLedgerChronos',
    'version': 1,
    'work': work.map((w) => w.toJson()).toList(),
    'slots': slots.map((s) => s.toJson()).toList(),
    'prefs': prefs.toJson(),
  });
  factory ChronoData.decode(String raw) {
    if (utf8.encode(raw).length > 4 * 1024 * 1024) {
      throw const FormatException('Planner archive too large');
    }
    final j = jsonDecode(raw) as Map<String, dynamic>;
    if (j['format'] != 'LifeLedgerChronos' || j['version'] != 1) {
      throw const FormatException('Unsupported planner archive');
    }
    final a = j['work'] as List, b = j['slots'] as List;
    if (a.length > 1000 || b.length > 10000) {
      throw const FormatException('Planner limit reached');
    }
    final work = a
        .map((v) => ChronoWork.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList();
    final slots = b
        .map((v) => ChronoSlot.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList();
    final ids = work.map((w) => w.id).toSet();
    if (ids.length != work.length ||
        slots.map((s) => s.id).toSet().length != slots.length ||
        slots.any((s) => !ids.contains(s.workId))) {
      throw const FormatException('Invalid planner references');
    }
    return ChronoData(
      work: work,
      slots: slots,
      prefs: ChronoPrefs.fromJson(Map<String, dynamic>.from(j['prefs'] as Map)),
    );
  }
  ChronoData copy({
    List<ChronoWork>? work,
    List<ChronoSlot>? slots,
    ChronoPrefs? prefs,
  }) => ChronoData(
    work: work ?? this.work,
    slots: slots ?? this.slots,
    prefs: prefs ?? this.prefs,
  );
  ChronoData put(ChronoWork w) =>
      copy(work: [...work.where((v) => v.id != w.id), w]);
  ChronoData putSlot(ChronoSlot s) =>
      copy(slots: [...slots.where((v) => v.id != s.id), s]);
  int completed(String id) => slots
      .where((s) => s.workId == id && s.state == 'Completed')
      .fold(0, (n, s) => n + s.actualMinutes);
  int reserved(String id) => slots
      .where((s) => s.workId == id && s.state == 'Planned')
      .fold(0, (n, s) => n + s.duration);
  int remaining(ChronoWork w) =>
      math.max(0, w.estimate - completed(w.id) - reserved(w.id));
  int delays(String id) =>
      slots.where((s) => s.workId == id && s.state == 'Postponed').length;
}

class ChronoInterval {
  final String day;
  final int start, end;
  const ChronoInterval(this.day, this.start, this.end);
  bool overlaps(int a, int b) => start < b && end > a;
}

List<ChronoInterval> chronoUnion(Iterable<ChronoInterval> rows) {
  final days = <String, List<ChronoInterval>>{};
  for (final r in rows) {
    final a = r.start.clamp(0, 1440).toInt(), b = r.end.clamp(0, 1440).toInt();
    if (b > a) {
      days.putIfAbsent(r.day, () => []).add(ChronoInterval(r.day, a, b));
    }
  }
  final result = <ChronoInterval>[];
  for (final group in days.values) {
    group.sort((a, b) => a.start.compareTo(b.start));
    var current = group.first;
    for (final next in group.skip(1)) {
      if (next.start <= current.end) {
        current = ChronoInterval(
          current.day,
          current.start,
          math.max(current.end, next.end),
        );
      } else {
        result.add(current);
        current = next;
      }
    }
    result.add(current);
  }
  return result;
}

List<ChronoInterval> chronoActual(ChronoData data, DateTime now) {
  final rows = <ChronoInterval>[];
  for (final s in data.slots.where((s) => s.state == 'Completed')) {
    final start = DateTime.fromMillisecondsSinceEpoch(s.actualStart),
        end = start.add(Duration(minutes: s.actualMinutes));
    if (end.isAfter(now)) {
      continue;
    }
    // Split at local calendar midnight (including multi-day records).
    var cursor = start;
    while (cursor.isBefore(end)) {
      final midnight = DateTime(cursor.year, cursor.month, cursor.day + 1);
      final stop = end.isBefore(midnight) ? end : midnight;
      final a = cursor.hour * 60 + cursor.minute,
          b = stop == midnight ? 1440 : stop.hour * 60 + stop.minute;
      if (b > a) {
        rows.add(ChronoInterval(chronoDay(cursor), a, b));
      }
      cursor = stop;
    }
  }
  return rows;
}

class ChronoRoutine {
  final int days, budget;
  final List<int> hours, weekdays;
  const ChronoRoutine(this.days, this.budget, this.hours, this.weekdays);
  int? get bestHour {
    if (days < 3) {
      return null;
    }
    var best = 0;
    for (var h = 1; h < 24; h++) {
      if (hours[h] > hours[best]) {
        best = h;
      }
    }
    return hours[best] > 0 ? best : null;
  }

  factory ChronoRoutine.analyse(
    Iterable<ChronoInterval> history,
    ChronoPrefs p,
    DateTime now,
  ) {
    final today = chronoDay(now), first = chronoDay(chronoPlus(now, -28));
    final list = chronoUnion(
      history.where(
        (r) => r.day.compareTo(first) >= 0 && r.day.compareTo(today) < 0,
      ),
    );
    final totals = <String, int>{};
    final hours = List<int>.filled(24, 0), weekdays = List<int>.filled(7, 0);
    for (final r in list) {
      totals.update(
        r.day,
        (v) => v + r.end - r.start,
        ifAbsent: () => r.end - r.start,
      );
      weekdays[chronoDate(r.day).weekday - 1] += r.end - r.start;
      for (var h = 0; h < 24; h++) {
        hours[h] += math.max(
          0,
          math.min(r.end, (h + 1) * 60) - math.max(r.start, h * 60),
        );
      }
    }
    final values = totals.values.toList()..sort();
    var budget = p.cap;
    if (p.adaptive && values.length >= 5) {
      final m = values.length ~/ 2;
      final median = values.length.isOdd
          ? values[m]
          : ((values[m - 1] + values[m]) / 2).round();
      budget = math.min(p.cap, math.max(15, (median ~/ 15) * 15));
    }
    return ChronoRoutine(totals.length, budget, hours, weekdays);
  }
}

class ChronoSuggestion {
  final String workId, day;
  final int minute, duration;
  const ChronoSuggestion(this.workId, this.day, this.minute, this.duration);
  String get key => '$workId|$day|$minute|$duration';
}

class ChronoPlan {
  final ChronoRoutine routine;
  final List<ChronoSuggestion> suggestions;
  final Map<String, int> unplaced;
  final int overdue, missed;
  const ChronoPlan(
    this.routine,
    this.suggestions,
    this.unplaced,
    this.overdue,
    this.missed,
  );
  bool contains(ChronoSuggestion s) => suggestions.any((v) => v.key == s.key);
  factory ChronoPlan.build({
    required ChronoData data,
    required DateTime now,
    required Iterable<ChronoInterval> calendar,
    required Iterable<ChronoInterval> focus,
    Set<String> untimed = const {},
  }) {
    final p = data.prefs, today = chronoDay(now);
    final history = chronoUnion([...focus, ...chronoActual(data, now)]);
    final routine = ChronoRoutine.analyse(history, p, now);
    final pending = data.work.where((w) => data.remaining(w) > 0).toList()
      ..sort((a, b) {
        final byDate = a.lastDay.compareTo(b.lastDay);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    final remain = {for (final w in pending) w.id: data.remaining(w)};
    final suggestions = <ChronoSuggestion>[];
    for (var i = 0; i < 7; i++) {
      final d = chronoPlus(now, i), key = chronoDay(d);
      if (untimed.contains(key)) {
        continue;
      }
      final scheduled = data.slots
          .where((s) => s.day == key && s.state == 'Planned')
          .toList();
      final recorded = history
          .where((r) => r.day == key)
          .fold<int>(0, (n, r) => n + r.end - r.start);
      var budget = math.max(
        0,
        routine.budget -
            recorded -
            scheduled.fold<int>(0, (n, s) => n + s.duration),
      );
      final blocked = <ChronoInterval>[
        ...calendar.where((r) => r.day == key),
        ...history.where((r) => r.day == key),
        ...scheduled.map(
          (s) => ChronoInterval(key, s.minute, s.minute + s.duration),
        ),
      ];
      final start = i == 0
          ? math.max(
              p.earliest,
              ((now.hour * 60 + now.minute + 1 + 14) ~/ 15) * 15,
            )
          : p.earliest;
      for (final w in pending) {
        if (w.lastDay.compareTo(key) < 0 || budget < 15) {
          continue;
        }
        final eligible =
            [for (var j = i; j < 7; j++) chronoDay(chronoPlus(now, j))]
                .where(
                  (day) =>
                      day.compareTo(w.lastDay) <= 0 && !untimed.contains(day),
                )
                .length;
        final remaining = remain[w.id]!;
        if (remaining <= 0 || eligible == 0) {
          continue;
        }
        // Spread work across eligible dates; later dates get any unused capacity.
        // Last fragment is a 15 minute unit; never exceed remaining effort.
        var target = math.min(
          remaining,
          ((remaining / eligible / 15).ceil() * 15),
        );
        while (target >= 15 && budget >= 15 && remain[w.id]! >= 15) {
          final length = math.min(
            p.block,
            math.min(
              target,
              math.min((budget ~/ 15) * 15, (remain[w.id]! ~/ 15) * 15),
            ),
          );
          final candidates = <int>[];
          for (
            var m = ((start + 14) ~/ 15) * 15;
            m + length <= p.latest;
            m += 15
          ) {
            if (blocked.every(
              (r) => !r.overlaps(m - p.rest, m + length + p.rest),
            )) {
              candidates.add(m);
            }
          }
          if (candidates.isEmpty) {
            break;
          }
          // Prefer observed completed-focus hours only after sufficient evidence.
          if (routine.bestHour != null) {
            candidates.sort((a, b) {
              final score = routine.hours[b ~/ 60].compareTo(
                routine.hours[a ~/ 60],
              );
              return score != 0 ? score : a.compareTo(b);
            });
          }
          final m = candidates.first;
          suggestions.add(ChronoSuggestion(w.id, key, m, length));
          blocked.add(ChronoInterval(key, m, m + length));
          remain[w.id] = remain[w.id]! - length;
          target -= length;
          budget -= length;
        }
      }
    }
    suggestions.sort(
      (a, b) => a.day == b.day
          ? a.minute.compareTo(b.minute)
          : a.day.compareTo(b.day),
    );
    return ChronoPlan(
      routine,
      suggestions,
      remain,
      pending.where((w) => w.lastDay.compareTo(today) < 0).length,
      data.slots
          .where(
            (s) =>
                s.state == 'Planned' &&
                s.start.add(Duration(minutes: s.duration)).isBefore(now),
          )
          .length,
    );
  }
}
