import 'horizon_store.dart';
import 'ledger_data.dart';
import 'rhythm_model.dart';

DateTime aeonDate(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);
String aeonKey(DateTime date) => dateKey(date);

enum AeonRange { week, month, year }

class AeonWindow {
  final DateTime start, end;
  const AeonWindow(this.start, this.end);
  factory AeonWindow.of(AeonRange range, DateTime now) {
    final end = aeonDate(now);
    final start = switch (range) {
      AeonRange.week => end.subtract(const Duration(days: 6)),
      AeonRange.month => end.subtract(const Duration(days: 29)),
      AeonRange.year => DateTime.utc(end.year),
    };
    return AeonWindow(start, end);
  }
  int get length => end.difference(start).inDays + 1;
  List<DateTime> get dates =>
      List.generate(length, (i) => start.add(Duration(days: i)));
}

class AeonDay {
  final DateTime date;
  int income = 0,
      expense = 0,
      transactions = 0,
      minutes = 0,
      studyMinutes = 0,
      sessions = 0,
      habitChecks = 0;
  AeonDay(this.date);
  bool active({required bool money}) =>
      sessions > 0 || habitChecks > 0 || (money && transactions > 0);
}

class AeonTotal {
  final int income,
      expense,
      transactions,
      minutes,
      studyMinutes,
      sessions,
      habitChecks,
      focusDays;
  const AeonTotal({
    required this.income,
    required this.expense,
    required this.transactions,
    required this.minutes,
    required this.studyMinutes,
    required this.sessions,
    required this.habitChecks,
    required this.focusDays,
  });
  int get net => income - expense;
  factory AeonTotal.of(Iterable<AeonDay> rows) {
    var income = 0,
        expense = 0,
        transactions = 0,
        minutes = 0,
        study = 0,
        sessions = 0,
        checks = 0,
        focusDays = 0;
    for (final d in rows) {
      income += d.income;
      expense += d.expense;
      transactions += d.transactions;
      minutes += d.minutes;
      study += d.studyMinutes;
      sessions += d.sessions;
      checks += d.habitChecks;
      if (d.sessions > 0) {
        focusDays++;
      }
    }
    return AeonTotal(
      income: income,
      expense: expense,
      transactions: transactions,
      minutes: minutes,
      studyMinutes: study,
      sessions: sessions,
      habitChecks: checks,
      focusDays: focusDays,
    );
  }
}

class AeonReport {
  final AeonWindow window;
  final List<AeonDay> days;
  final bool focusAvailable, habitsAvailable;
  const AeonReport(
    this.window,
    this.days, {
    required this.focusAvailable,
    required this.habitsAvailable,
  });
  AeonTotal get total => AeonTotal.of(days);
  factory AeonReport.build({
    required AeonWindow window,
    required DateTime now,
    required Iterable<Entry> entries,
    RhythmData? focus,
    HorizonData? horizon,
  }) {
    final rows = {for (final d in window.dates) aeonKey(d): AeonDay(d)};
    for (final e in entries) {
      final row = rows[e.date];
      if (row == null || e.date.compareTo(aeonKey(now)) > 0) {
        continue;
      }
      if (e.income) {
        row.income += e.paise;
      } else {
        row.expense += e.paise;
      }
      row.transactions++;
    }
    if (focus != null) {
      for (final s in focus.sessions) {
        final row = rows[s.day];
        if (row == null ||
            rhythmAt(s.day, s.minute + s.duration).isAfter(now)) {
          continue;
        }
        row.sessions++;
        row.minutes += s.duration;
        if (s.category == 'Study') {
          row.studyMinutes += s.duration;
        }
      }
    }
    if (horizon != null) {
      for (final habit in horizon.habits) {
        for (final key in habit.days) {
          final row = rows[key];
          if (row != null &&
              key.compareTo(habit.start) >= 0 &&
              key.compareTo(aeonKey(now)) <= 0) {
            row.habitChecks++;
          }
        }
      }
    }
    return AeonReport(
      window,
      rows.values.toList(growable: false),
      focusAvailable: focus != null,
      habitsAvailable: horizon != null,
    );
  }
  List<List<AeonDay>> buckets(AeonRange range) {
    final result = <List<AeonDay>>[];
    for (final day in days) {
      if (result.isEmpty ||
          (switch (range) {
            AeonRange.week => true,
            AeonRange.month => result.last.length == 7,
            AeonRange.year => result.last.first.date.month != day.date.month,
          })) {
        result.add(<AeonDay>[]);
      }
      result.last.add(day);
    }
    return result;
  }

  // A CSV contains only numeric aggregates and dates, never titles or private text.
  // Unavailable sources are blank instead of misleading zeros.
  String csv({required bool includeMoney}) {
    final header = [
      'date',
      'focus_available',
      'habit_available',
      'focus_minutes',
      'study_minutes',
      'focus_sessions',
      'habit_checkins',
      if (includeMoney) ...[
        'income_inr',
        'expense_inr',
        'net_inr',
        'transactions',
      ],
    ];
    String rupees(int paise) => (paise / 100).toStringAsFixed(2);
    return [
      header.join(','),
      for (final d in days)
        [
          aeonKey(d.date),
          focusAvailable ? 'yes' : 'no',
          habitsAvailable ? 'yes' : 'no',
          focusAvailable ? d.minutes : '',
          focusAvailable ? d.studyMinutes : '',
          focusAvailable ? d.sessions : '',
          habitsAvailable ? d.habitChecks : '',
          if (includeMoney) ...[
            rupees(d.income),
            rupees(d.expense),
            rupees(d.income - d.expense),
            d.transactions,
          ],
        ].join(','),
    ].join('\r\n');
  }
}

class AeonPace {
  final int remaining, days;
  final double? stepsPerWeek;
  final bool overdue, complete, hasDeadline;
  const AeonPace({
    required this.remaining,
    required this.days,
    required this.stepsPerWeek,
    required this.overdue,
    required this.complete,
    required this.hasDeadline,
  });
  factory AeonPace.forGoal(HorizonGoal goal, DateTime now) {
    final remaining = goal.steps.where((s) => !s.done).length;
    final complete = goal.progress == 100;
    final deadline = DateTime.tryParse(goal.deadline);
    final days = deadline == null
        ? 0
        : aeonDate(deadline).difference(aeonDate(now)).inDays + 1;
    return AeonPace(
      remaining: remaining,
      days: days,
      stepsPerWeek: !complete && remaining > 0 && days > 0
          ? remaining * 7 / days
          : null,
      overdue: !complete && deadline != null && days <= 0,
      complete: complete,
      hasDeadline: deadline != null,
    );
  }
}
