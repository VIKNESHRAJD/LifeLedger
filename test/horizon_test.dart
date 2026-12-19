import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/horizon_store.dart';

void main() {
  test('goal milestones drive progress and can be undone', () {
    const g = HorizonGoal(
      id: 'g',
      title: 'Research',
      steps: [HorizonStep('Read'), HorizonStep('Write')],
    );
    expect(g.progress, 0);
    final half = g.toggle(0);
    expect(half.progress, 50);
    expect(half.toggle(1).progress, 100);
    expect(half.toggle(0).progress, 0);
    expect(g.progress, 0);
  });
  test('manual progress and leap dates', () {
    const g = HorizonGoal(id: 'g', title: 'Study', manual: 75);
    expect(g.progress, 75);
    expect(horizonDay(horizonDate('2024-02-29')), '2024-02-29');
    expect(() => horizonDate('2026-02-29'), throwsFormatException);
  });
  test('habit check-ins, boundary and streak', () {
    const h = HorizonHabit(id: 'h', title: 'Read', start: '2026-12-14');
    var value = h
        .toggle('2026-12-14', '2026-12-17')
        .toggle('2026-12-15', '2026-12-17')
        .toggle('2026-12-16', '2026-12-17');
    final now = DateTime(2026, 12, 17);
    expect(value.streak(now), 3);
    expect(value.toggle('2026-12-18', '2026-12-17').days.length, 3);
    expect(value.toggle('2026-12-13', '2026-12-17').days.length, 3);
    value = value.toggle('2026-12-17', '2026-12-17');
    expect(value.streak(now), 4);
    expect(value.toggle('2026-12-16', '2026-12-17').streak(now), 1);
    expect(value.week(now).length, 7);
    expect(value.week(now).first, '2026-12-11');
  });
  test('upsert keeps order and round trip', () {
    const a = HorizonGoal(id: 'a', title: 'A');
    const b = HorizonGoal(id: 'b', title: 'B');
    final d = const HorizonData()
        .goal(a)
        .goal(b)
        .goal(const HorizonGoal(id: 'a', title: 'Updated'))
        .vision(const HorizonVision(id: 'v', title: 'Travel', image: 'AQID'));
    expect(d.goals.map((g) => g.id), ['a', 'b']);
    expect(d.goals.first.title, 'Updated');
    expect(HorizonData.decode(d.encode()).encode(), d.encode());
    expect(d.remove('vision', 'v').visions, isEmpty);
    expect(() => HorizonData.decode('{"version":2}'), throwsFormatException);
  });
  test('local storage persists and read failure does not overwrite', () async {
    final dir = await Directory.systemTemp.createTemp('horizon-test-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/horizon.json');
    final store = HorizonStore(file);
    expect((await store.read()).goals, isEmpty);
    final data = const HorizonData().goal(
      const HorizonGoal(id: 'g', title: 'Study'),
    );
    await store.save(data);
    expect((await HorizonStore(file).read()).encode(), data.encode());
    await file.writeAsString('bad');
    await expectLater(store.read(), throwsFormatException);
    expect(await file.readAsString(), 'bad');
  });
}
