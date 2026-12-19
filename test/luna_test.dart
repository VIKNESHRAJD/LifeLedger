import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/luna_store.dart';

void main() {
  test('Calendar days use UTC arithmetic, including month boundaries', () {
    expect(lunaDay(lunaAdd(lunaDate('2024-02-28'), 2)), '2024-03-01');
    expect(() => lunaDate('2026-02-31'), throwsFormatException);
  });
  test('Opt-in is explicit and no estimate is fabricated', () {
    const initial = LunaData();
    expect(initial.enabled, isFalse);
    expect(initial.estimate(), isNull);
    expect(initial.activate().enabled, isTrue);
  });
  test('Period length includes first and last days', () {
    expect(
      const LunaPeriod(start: '2026-12-01', end: '2026-12-05').duration,
      5,
    );
    expect(const LunaPeriod(start: '2026-12-01').duration, isNull);
  });
  test('Periods cannot overlap or follow an ongoing period', () {
    final d = const LunaData(enabled: true)
        .setPeriod(const LunaPeriod(start: '2026-12-01'));
    expect(
      () => d.setPeriod(const LunaPeriod(start: '2026-12-10')),
      throwsFormatException,
    );
    final ended = d.setPeriod(
      const LunaPeriod(start: '2026-12-01', end: '2026-12-05'),
      replace: '2026-12-01',
    );
    expect(
      () => ended.setPeriod(const LunaPeriod(start: '2026-12-04')),
      throwsFormatException,
    );
    expect(
      ended.setPeriod(const LunaPeriod(start: '2026-12-20')).periods.length,
      2,
    );
  });
  test('The recorded period never includes future days', () {
    const d = LunaData(periods: [LunaPeriod(start: '2026-12-15')]);
    expect(d.recorded('2026-12-17', '2026-12-17'), isTrue);
    expect(d.recorded('2026-12-18', '2026-12-17'), isFalse);
  });
  test('Estimate needs at least three distinct starts', () {
    const d = LunaData(
      periods: [
        LunaPeriod(start: '2026-10-01', end: '2026-10-05'),
        LunaPeriod(start: '2026-10-29', end: '2026-11-02'),
      ],
    );
    expect(d.estimate(), isNull);
  });
  test('Estimate is historical median and observed interval range', () {
    const d = LunaData(
      periods: [
        LunaPeriod(start: '2026-09-01', end: '2026-09-05'),
        LunaPeriod(start: '2026-09-29', end: '2026-10-02'),
        LunaPeriod(start: '2026-10-29', end: '2026-11-03'),
      ],
    );
    final e = d.estimate()!;
    expect(e.median, 29);
    expect(lunaDay(e.center), '2026-11-27');
    expect(lunaDay(e.earliest), '2026-11-26');
    expect(lunaDay(e.latest), '2026-11-28');
  });
  test('One daily log per date, clearing removes it', () {
    final d = const LunaData(enabled: true).setLog(
      const LunaLog(day: '2026-12-17', flow: 'Light', symptoms: ['Cramps']),
    );
    final next = d.setLog(
      const LunaLog(
        day: '2026-12-17',
        flow: 'Moderate',
        notes: 'Personal note',
      ),
    );
    expect(next.logs.length, 1);
    expect(next.log('2026-12-17')!.flow, 'Moderate');
    expect(next.setLog(const LunaLog(day: '2026-12-17')).logs, isEmpty);
  });
  test('Data round trip and rejection of unknown version', () {
    const d = LunaData(
      enabled: true,
      periods: [LunaPeriod(start: '2026-12-01', end: '2026-12-04')],
      logs: [
        LunaLog(
          day: '2026-12-01',
          flow: 'Heavy',
          symptoms: ['Fatigue'],
          notes: 'A note',
        ),
      ],
    );
    expect(LunaData.decode(d.encode()).encode(), d.encode());
    expect(() => LunaData.decode('{"version":2}'), throwsFormatException);
  });
}
