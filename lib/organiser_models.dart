import 'finance_models.dart';
import 'subscription_cycle.dart';

const organiserKinds = [
  'Task',
  'Event',
  'Bill',
  'Subscription',
  'Note',
  'Habit',
];

class OrganiserItem {
  final String id, kind, title, details, date, time;
  final int amount, anchor;
  final bool done;
  final List<String> marks;
  const OrganiserItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.date,
    this.details = '',
    this.time = '',
    this.amount = 0,
    this.anchor = 1,
    this.done = false,
    this.marks = const [],
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'kind': kind,
    'title': title,
    'details': details,
    'date': date,
    'time': time,
    'amount': amount,
    'anchor': anchor,
    'done': done ? 1 : 0,
    'marks': marks,
  };

  factory OrganiserItem.fromMap(Map<String, Object?> m) {
    final kind = checkedChoice(m['kind'], organiserKinds);
    final details = m['details'];
    final time = m['time'];
    final raw = m['marks'];
    final date = checkedDate(m['date']);
    if (details is! String ||
        details.length > 4000 ||
        time is! String ||
        (time.isNotEmpty &&
            !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(time)) ||
        raw is! List ||
        raw.length > 36600) {
      throw const FormatException('Invalid organiser record');
    }
    final marks = raw.map(checkedDate).toList()..sort();
    if (marks.toSet().length != marks.length ||
        marks.any((d) => d.compareTo(date) < 0) ||
        (kind != 'Habit' && marks.isNotEmpty)) {
      throw const FormatException('Invalid habit history');
    }
    final amount = checkedInt(m['amount']);
    if (amount != 0 && kind != 'Bill' && kind != 'Subscription') {
      throw const FormatException('Invalid planned amount');
    }
    final done = checkedInt(m['done'], max: 1) == 1;
    if (done && ['Note', 'Habit', 'Subscription'].contains(kind)) {
      throw const FormatException('Invalid completion state');
    }
    return OrganiserItem(
      id: checkedText(m['id'], 80),
      kind: kind,
      title: checkedText(m['title'], 120),
      date: date,
      details: details,
      time: time,
      amount: amount,
      anchor: checkedInt(m['anchor'], min: 1, max: 31),
      done: done,
      marks: List.unmodifiable(marks),
    );
  }

  OrganiserItem change({String? date, bool? done, List<String>? marks}) =>
      OrganiserItem(
        id: id,
        kind: kind,
        title: title,
        date: date ?? this.date,
        details: details,
        time: time,
        amount: amount,
        anchor: anchor,
        done: done ?? this.done,
        marks: marks ?? this.marks,
      );

  bool get scheduled => kind != 'Note' && kind != 'Habit';
  bool dueBy(String day) => scheduled && !done && date.compareTo(day) <= 0;
  OrganiserItem toggleHabit(String day, String today) {
    checkedDate(day);
    checkedDate(today);
    if (kind != 'Habit' ||
        day.compareTo(date) < 0 ||
        day.compareTo(today) > 0) {
      throw const FormatException(
        'Choose a day from the habit start date through today',
      );
    }
    final values = marks.toSet();
    if (!values.remove(day)) {
      values.add(day);
    }
    return change(marks: values.toList()..sort());
  }

  OrganiserItem renew(String today) {
    if (kind != 'Subscription' || !dueBy(today)) {
      throw const FormatException('Renewal is not due yet');
    }
    final cycle = id.startsWith('plan-')
        ? SubscriptionCycle.fromDetails(details)
        : SubscriptionCycle(1, months: true);
    if (cycle == null) {
      throw const FormatException(
        'Set a valid renewal cycle in Subscriptions first.',
      );
    }
    return change(date: cycle.advance(date, anchor));
  }
}

int plannedBills(Iterable<OrganiserItem> items, String month) => items
    .where(
      (i) =>
          (i.kind == 'Bill' || i.kind == 'Subscription') &&
          !i.done &&
          i.date.startsWith(month),
    )
    .fold(0, (sum, i) => sum + i.amount);

int habitStreak(OrganiserItem habit, String today) {
  if (habit.kind != 'Habit') {
    return 0;
  }
  final marks = habit.marks.toSet();
  var day = DateTime.parse(today);
  // A habit is not overdue until the current day ends.
  if (!marks.contains(today)) {
    day = DateTime(day.year, day.month, day.day - 1);
  }
  var count = 0;
  while (marks.contains(day.toIso8601String().substring(0, 10))) {
    count++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return count;
}
