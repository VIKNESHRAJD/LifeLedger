import 'chronos_adaptive_model.dart';
import 'ledger_data.dart';

class ChronoInputs {
  final List<ChronoInterval> calendar, focus;
  final Set<String> untimed;
  final String note;
  final bool safe;
  const ChronoInputs(
    this.calendar,
    this.focus,
    this.untimed,
    this.note, {
    this.safe = true,
  });
}

int? chronoParseTime(String time) {
  final m = RegExp(r'^([0-9]{1,2}):([0-9]{2})$').firstMatch(time);
  if (m == null) {
    return null;
  }
  final h = int.parse(m[1]!), n = int.parse(m[2]!);
  return h < 24 && n < 60 ? h * 60 + n : null;
}

ChronoInputs chronoCalendar(LedgerStore store) {
  final calendar = <ChronoInterval>[], untimed = <String>{};
  for (final item in store.organiser.where((o) => o.scheduled && !o.done)) {
    final minute = chronoParseTime(item.time);
    if (minute == null) {
      untimed.add(item.date);
      continue;
    }
    final match = RegExp(r'RHYTHM duration: (\d+) min')
        .firstMatch(item.details);
    final duration = int.tryParse(match?[1] ?? '') ?? 60;
    final end = minute + duration.clamp(15, 1440).toInt();
    calendar.add(ChronoInterval(item.date, minute, end.clamp(0, 1440).toInt()));
    if (end > 1440) {
      try {
        calendar.add(
          ChronoInterval(
            chronoDay(chronoPlus(chronoDate(item.date), 1)),
            0,
            end - 1440,
          ),
        );
      } catch (_) {
        untimed.add(item.date);
      }
    }
  }
  return ChronoInputs(
    calendar,
    const [],
    untimed,
    'Unknown event lengths are estimated at 60 minutes. Untimed commitments block that day.',
  );
}
