import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/elite_analysis.dart';
import 'package:vikneshrajd/luna_store.dart';

void main() {
  test('Median forecast limits influence of a single long interval', () {
    const data = LunaData(
      periods: [
        LunaPeriod(start: '2026-01-01', end: '2026-01-05'),
        LunaPeriod(start: '2026-01-29', end: '2026-02-02'),
        LunaPeriod(start: '2026-02-26', end: '2026-03-02'),
        LunaPeriod(start: '2026-05-01', end: '2026-05-05'),
      ],
    );
    final f = EliteForecast.from(data, today: DateTime(2026, 5, 6));
    expect(f.lengths, [28, 28, 64]);
    expect(f.estimatedLength, 28);
    expect(f.variation, 36);
    expect(f.historicalError, 36);
    expect(f.errorSamples, 1);
    expect(lunaDay(f.center!), '2026-05-29');
    expect(lunaDay(f.reminderDate(DateTime(2026, 5, 6))!), '2026-05-27');
    expect(f.reminderDate(DateTime(2026, 5, 28)), isNull);
  });
  test(
    'No forecast from fewer than two completed intervals or future starts',
    () {
      const data = LunaData(
        periods: [
          LunaPeriod(start: '2026-08-01', end: '2026-08-05'),
          LunaPeriod(start: '2026-08-29', end: '2026-09-02'),
          LunaPeriod(start: '2026-09-26'),
        ],
      );
      expect(
        EliteForecast.from(data, today: DateTime(2026, 9, 1)).center,
        isNull,
      );
    },
  );
  test('Monthly report counts overlapping period days and missing values separately', () {
    const data = LunaData(
      periods: [LunaPeriod(start: '2024-01-30', end: '2024-02-04')],
      logs: [
        LunaLog(
          day: '2024-02-01',
          flow: 'Heavy',
          pain: 4,
          symptoms: ['Cramps', 'Cramps'],
        ),
        LunaLog(day: '2024-02-02', pain: 0),
        LunaLog(day: '2024-02-29', flow: 'Light'),
      ],
    );
    final report = EliteMonth.from(
      data,
      DateTime(2024, 2),
      DateTime(2024, 2, 10),
    );
    expect(report.elapsedDays, 10);
    expect(report.loggedDays, 2);
    expect(report.recordedPeriodDays, 4);
    expect(report.periodStarts, 0);
    expect(report.symptoms['Cramps'], 1);
    expect(report.flowDays, 1);
    expect(report.heavyDays, 1);
    expect(report.painDays, 2);
    expect(report.painAverage, 2);
    expect(report.energyDays, 0);
  });
  test('Additional themes round trip without changing records', () {
    const data = LunaData(
      enabled: true,
      periods: [LunaPeriod(start: '2026-10-01', end: '2026-10-05')],
    );
    final newData = LunaData.decode(data.withAppearance('Ruby glass').encode());
    expect(newData.appearance, 'Ruby glass');
    expect(newData.periods.single.start, '2026-10-01');
  });
}
