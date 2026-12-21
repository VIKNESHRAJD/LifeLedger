import 'package:flutter/services.dart';

import 'chronos_adaptive_calendar.dart';
import 'chronos_adaptive_model.dart';
import 'ledger_data.dart';
import 'rhythm_model.dart';
import 'scholar_store.dart';

bool get chronoNativeReminders => true;
Future<ChronoInputs> chronoInputs(LedgerStore store, DateTime now) async {
  final base = chronoCalendar(store),
      focus = <ChronoInterval>[],
      calendar = [...base.calendar];
  var note = base.note;
  try {
    final history = await (await RhythmStore.open()).read();
    for (final s in history.sessions) {
      if (rhythmAt(s.day, s.minute + s.duration).isAfter(now)) {
        continue;
      }
      focus.add(ChronoInterval(s.day, s.minute, s.minute + s.duration));
      if (s.minute + s.duration > 1440) {
        focus.add(
          ChronoInterval(
            chronoDay(chronoPlus(chronoDate(s.day), 1)),
            0,
            s.minute + s.duration - 1440,
          ),
        );
      }
    }
  } catch (_) {
    note = '$note Rhythm unavailable; using CHRONOS completion history only.';
  }
  try {
    final tasks = (await (await ScholarStore.open()).read()).tasks;
    for (final t in tasks.where((t) => !t.done && t.due > 0)) {
      final date = DateTime.fromMillisecondsSinceEpoch(t.due),
          m = date.hour * 60 + date.minute;
      calendar.add(
        ChronoInterval(
          chronoDay(date),
          (m - 15).clamp(0, 1440).toInt(),
          (m + 15).clamp(0, 1440).toInt(),
        ),
      );
      if (m < 15) {
        calendar.add(
          ChronoInterval(chronoDay(chronoPlus(date, -1)), 1440 + m - 15, 1440),
        );
      }
      if (m + 15 > 1440) {
        calendar.add(
          ChronoInterval(chronoDay(chronoPlus(date, 1)), 0, m + 15 - 1440),
        );
      }
    }
  } catch (_) {
    return ChronoInputs(
      calendar,
      focus,
      base.untimed,
      'Scholar could not be read. New approvals are paused.',
      safe: false,
    );
  }
  return ChronoInputs(calendar, focus, base.untimed, note);
}

Future<String> chronoReminder(ChronoSlot slot, {required bool cancel}) async {
  final due = slot.start.subtract(const Duration(minutes: 10));
  if (!cancel && !due.isAfter(DateTime.now())) {
    return 'Reminder time already passed; use the in-app schedule.';
  }
  try {
    final message = await const MethodChannel('lifeledger/scholar_reminders')
        .invokeMethod<String>('update', {
          'id': slot.id,
          'due': cancel ? 0 : due.millisecondsSinceEpoch,
          'done': cancel,
          'repeat': 'Never',
        });
    return message == null || message.isEmpty
        ? (cancel ? 'Reminder cleared.' : 'Reminder request sent.')
        : message;
  } catch (_) {
    return 'Android reminder could not be updated. Check notifications and retry.';
  }
}
