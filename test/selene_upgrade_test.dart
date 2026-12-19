import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/luna_store.dart';
import 'package:vikneshrajd/selene_analysis.dart';

void main() {
  test(
    'legacy records migrate with no loss and persist appearance and wellness',
    () {
      final d = LunaData.decode(
        '{"version":1,"enabled":true,"periods":[{"start":"2026-10-01","end":"2026-10-05"}],"logs":[{"day":"2026-10-01","flow":"Light","notes":"old","symptoms":["Cramps"]}]}',
      );
      expect(d.appearance, 'Dark rose');
      expect(d.logs.single.mood, 'Not recorded');
      final changed = d
          .withAppearance('Light rose')
          .setLog(
            const LunaLog(
              day: '2026-10-02',
              pain: 0,
              energy: 'Low',
              sleep: 'Poor',
              mood: 'Calm',
              stress: 'High',
              discharge: 'Watery',
            ),
          );
      final decoded = LunaData.decode(changed.encode());
      expect(decoded.appearance, 'Light rose');
      expect(decoded.logs.length, 2);
      expect(decoded.log('2026-10-01')!.notes, 'old');
      expect(decoded.log('2026-10-02')!.pain, 0);
      expect(decoded.log('2026-10-02')!.discharge, 'Watery');
      expect(
        decoded.setPeriod(const LunaPeriod(start: '2026-10-29')).appearance,
        'Light rose',
      );
    },
  );
  test('recency weighted estimate with visible minimum uncertainty', () {
    const d = LunaData(
      periods: [
        LunaPeriod(start: '2026-08-01', end: '2026-08-05'),
        LunaPeriod(start: '2026-08-29', end: '2026-09-02'),
        LunaPeriod(start: '2026-10-02', end: '2026-10-06'),
        LunaPeriod(start: '2026-11-05', end: '2026-11-09'),
      ],
    );
    final a = SeleneAnalysis.from(d, today: DateTime(2026, 11, 12));
    expect(a.lengths, [28, 34, 34]);
    expect(a.estimatedLength, 33);
    expect(lunaDay(a.center!), '2026-12-08');
    expect(lunaDay(a.earliest!), '2026-12-03');
    expect(lunaDay(a.latest!), '2026-12-10');
    expect(a.averageBleeding, 5);
    expect(a.expired(DateTime(2026, 12, 11)), isTrue);
  });
  test('no estimate with insufficient or future records', () {
    const d = LunaData(
      periods: [
        LunaPeriod(start: '2026-10-01', end: '2026-10-05'),
        LunaPeriod(start: '2026-10-29', end: '2026-11-02'),
        LunaPeriod(start: '2026-11-27'),
      ],
    );
    expect(
      SeleneAnalysis.from(d, today: DateTime(2026, 11, 01)).center,
      isNull,
    );
  });
  test('symptoms count unique recorded days, not occurrences', () {
    const d = LunaData(
      logs: [
        LunaLog(day: '2026-10-01', symptoms: ['Cramps', 'Cramps']),
        LunaLog(day: '2026-10-02', symptoms: ['Cramps']),
        LunaLog(day: '2026-10-03', symptoms: ['Cramps']),
      ],
    );
    final a = SeleneAnalysis.from(d, today: DateTime(2026, 10, 2));
    expect(a.symptoms['Cramps'], 2);
    expect(a.loggedDays, 2);
  });
  test('invalid wellness data is rejected', () {
    expect(
      () =>
          const LunaData(logs: [LunaLog(day: '2026-10-01', pain: 11)])
              .validate(),
      throwsFormatException,
    );
  });
}
