import 'dart:convert';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/organiser_export.dart';

void main() {
  const task = OrganiserItem(
    id: 't',
    kind: 'Task',
    title: 'Read',
    date: '2026-12-15',
    time: '09:30',
  );
  const bill = OrganiserItem(
    id: 'b',
    kind: 'Bill',
    title: 'Internet',
    date: '2026-12-15',
    amount: 79900,
  );
  const sub = OrganiserItem(
    id: 's',
    kind: 'Subscription',
    title: 'Music',
    date: '2026-01-31',
    anchor: 31,
    amount: 9900,
  );
  const habit = OrganiserItem(
    id: 'h',
    kind: 'Habit',
    title: 'Study',
    date: '2026-12-10',
  );
  const snapshot = LedgerSnapshot(
    entries: [],
    accounts: [legacyAccount],
    organiser: [task, bill, sub, habit],
  );
  test('V3 backup retains organiser and finance collections', () {
    final restored = LedgerSnapshot.decode(jsonEncode(snapshot.toMap()));
    expect(restored.organiser.map((i) => i.id), ['t', 'b', 's', 'h']);
    expect(restored.organiser.first.time, '09:30');
    expect(restored.accounts.single.id, defaultAccount);
  });
  test('V2 backup still restores with an empty organiser', () {
    final old = snapshot.toMap();
    old['version'] = 2;
    old.remove('organiser');
    final restored = LedgerSnapshot.decode(jsonEncode(old));
    expect(restored.organiser, isEmpty);
    expect(restored.accounts.single.id, defaultAccount);
  });
  test('Duplicate planner IDs and malformed times are rejected', () {
    final invalid = snapshot.toMap();
    invalid['organiser'] = [task.toMap(), task.toMap()];
    expect(
      () => LedgerSnapshot.decode(jsonEncode(invalid)),
      throwsFormatException,
    );
    expect(
      () => OrganiserItem.fromMap({...task.toMap(), 'time': '24:00'}),
      throwsFormatException,
    );
  });
  test('Completed items are excluded from due counts', () {
    expect(task.dueBy('2026-12-14'), false);
    expect(task.dueBy('2026-12-15'), true);
    expect(task.change(done: true).dueBy('2026-12-16'), false);
    expect(habit.dueBy('2026-12-15'), false);
  });
  test('Monthly renewals preserve original anchor after February', () {
    final feb = sub.renew('2026-01-31');
    expect(feb.date, '2026-02-28');
    expect(feb.renew('2026-02-28').date, '2026-03-31');
    expect(() => sub.renew('2026-01-30'), throwsFormatException);
  });
  test('Habit completion is unique and undoable; future dates rejected', () {
    final checked = habit.toggleHabit('2026-12-15', '2026-12-15');
    expect(checked.marks, ['2026-12-15']);
    expect(checked.toggleHabit('2026-12-15', '2026-12-15').marks, isEmpty);
    expect(
      () => habit.toggleHabit('2026-12-16', '2026-12-15'),
      throwsFormatException,
    );
    expect(
      () => habit.toggleHabit('2026-12-09', '2026-12-15'),
      throwsFormatException,
    );
  });
  test('Streak and planned bill totals are independent of cash flow', () {
    final checked = habit.change(marks: ['2026-12-13', '2026-12-14']);
    expect(habitStreak(checked, '2026-12-15'), 2);
    expect(habitStreak(checked, '2026-12-16'), 0);
    expect(plannedBills([bill, task, sub], '2026-12'), 79900);
    expect(plannedBills([bill.change(done: true)], '2026-12'), 0);
    expect(Totals.of(snapshot.entries).net, 0);
  });
  test('Planner workbook includes numeric amounts and habit dates', () {
    final book = Excel.decodeBytes(
      buildOrganiserWorkbook([
        bill,
        habit.change(marks: ['2026-12-15']),
      ], '2026-12-15'),
    );
    expect(book.tables.keys, containsAll(['Overview', 'Planner', 'Habit log']));
    expect(
      book['Planner'].cell(CellIndex.indexByString('E2')).value,
      anyOf(const IntCellValue(799), const DoubleCellValue(799.0)),
    );
    expect(
      book['Habit log'].cell(CellIndex.indexByString('B2')).value,
      TextCellValue('2026-12-15'),
    );
  });
}
