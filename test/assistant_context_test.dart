import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/assistant_context.dart';
import 'package:vikneshrajd/assistant_memory.dart';
import 'package:vikneshrajd/ledger_data.dart';

final now = DateTime(2026, 12, 16);
Entry expense(String date, int paise, [String category = 'Food']) => Entry(
  title: 'Recorded expense',
  date: date,
  category: category,
  paise: paise,
  income: false,
);
AssistantTurn ask(
  String q, {
  String previous = '',
  List<Entry> entries = const [],
  List<SavingsGoal> goals = const [],
  List<OrganiserItem> organiser = const [],
}) => answerAssistant(
  AssistantRequest(
    LedgerSnapshot(
      entries: entries,
      accounts: const [legacyAccount],
      goals: goals,
      organiser: organiser,
    ),
    now,
    q,
    previous,
  ),
);

void main() {
  test('Period follow-up retains previous metric', () {
    expect(
      resolveAssistantCommand('And last month?', 'expenses this month'),
      'expenses last month',
    );
  });
  test('Category follow-up retains month', () {
    expect(
      resolveAssistantCommand('What about food?', 'expenses last month'),
      'spending on food last month',
    );
  });
  test('Follow-up without financial context cannot guess', () {
    expect(ask('And last month?', previous: 'priorities').command, isEmpty);
  });
  test('Follow-up recomputes using current records', () {
    final result = ask(
      'And last month?',
      previous: 'expenses this month',
      entries: [expense('2026-11-30', 12345), expense('2026-12-01', 99900)],
    );
    expect(result.answer, contains('₹123.45'));
    expect(result.command, 'expenses last month');
  });
  test('Comparison uses same calendar day and excludes future', () {
    final result = ask(
      'compare spending',
      entries: [
        expense('2026-11-16', 10000),
        expense('2026-11-17', 99900),
        expense('2026-12-16', 12000),
        expense('2026-12-17', 99900),
      ],
    );
    expect(result.answer, contains('₹20.00 more'));
    expect(result.answer, contains('2026-11-16'));
  });
  test('Previous shorter month clamps comparison', () {
    final result = answerAssistant(
      AssistantRequest(
        const LedgerSnapshot(entries: [], accounts: [legacyAccount]),
        DateTime(2026, 3, 31),
        'compare spending',
        '',
      ),
    );
    expect(result.answer, contains('2026-02-28'));
  });
  test('Savings goals use recorded amounts', () {
    expect(
      ask(
        'savings goals',
        goals: const [SavingsGoal('1', 'Laptop', 100000, 25000)],
      ).answer,
      contains('₹750.00 remaining'),
    );
  });
  test('Priority review excludes completed and future items', () {
    final result = ask(
      'priorities',
      organiser: const [
        OrganiserItem(
          id: '1',
          kind: 'Task',
          title: 'Due task',
          date: '2026-12-15',
        ),
        OrganiserItem(
          id: '2',
          kind: 'Bill',
          title: 'Due bill',
          date: '2026-12-15',
        ),
        OrganiserItem(
          id: '3',
          kind: 'Task',
          title: 'Finished',
          date: '2026-12-14',
          done: true,
        ),
        OrganiserItem(
          id: '4',
          kind: 'Task',
          title: 'Future',
          date: '2026-12-17',
        ),
      ],
    );
    expect(
      result.answer.indexOf('Due bill'),
      lessThan(result.answer.indexOf('Due task')),
    );
    expect(result.answer, isNot(contains('Finished')));
    expect(result.answer, isNot(contains('Future')));
  });
  test('Unknown category clears context', () {
    expect(ask('spending on unknown').command, isEmpty);
  });
  test('History is opt-in, bounded, round trips and can be deleted', () async {
    final dir = await Directory.systemTemp.createTemp('ll-history-');
    try {
      final memory = AssistantMemory(File('${dir.path}/history.json'));
      expect(await memory.enabled(), isFalse);
      expect(await memory.read(), isEmpty);
      await memory.write(
        List.generate(
          35,
          (i) => AssistantTurn('q$i', 'answer', 'expenses this month'),
        ),
      );
      expect(await memory.enabled(), isTrue);
      final saved = await memory.read();
      expect(saved.length, 30);
      expect(saved.first.question, 'q5');
      expect(saved.last.command, 'expenses this month');
      await memory.disable();
      expect(await memory.enabled(), isFalse);
    } finally {
      await dir.delete(recursive: true);
    }
  });
  test('Malformed history is rejected rather than interpreted', () {
    expect(
      () => AssistantTurn.fromJson({'q': 'test', 'a': 7, 'c': ''}),
      throwsFormatException,
    );
  });
}
