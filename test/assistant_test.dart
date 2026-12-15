import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/assistant_engine.dart';
import 'package:vikneshrajd/ledger_data.dart';

final now = DateTime(2026, 12, 15, 12);
Entry expense(
  String date,
  int paise, {
  String category = 'Food',
  String title = 'Lunch',
}) => Entry(
  title: title,
  category: category,
  date: date,
  paise: paise,
  income: false,
);
AssistantReport report(
  List<Entry> entries, {
  List<MoneyTransfer> transfers = const [],
  List<SpendingBudget> budgets = const [],
  List<OrganiserItem> organiser = const [],
  List<MoneyAccount> accounts = const [legacyAccount],
}) => AssistantReport(
  LedgerSnapshot(
    entries: entries,
    accounts: accounts,
    transfers: transfers,
    budgets: budgets,
    organiser: organiser,
  ),
  now,
);

void main() {
  test('Expense command parses paise, category and yesterday', () {
    final d = parseExpenseCommand('Spent ₹250.50 on lunch yesterday', now)!;
    expect(d.paise, 25050);
    expect(d.title, 'lunch');
    expect(d.date, '2026-12-14');
    expect(d.category, 'Food');
  });
  test('Invalid or ambiguous amounts and dates are rejected', () {
    for (final input in [
      'Spent 0 on lunch',
      'Spent 1.999 on lunch',
      'Spent 100 on lunch and 200 on tea',
      'Spent 100 on lunch tomorrow',
      'Spent 100 on lunch 2026-02-31',
      'Spent 100 on lunch 2026-12-16',
    ]) {
      expect(parseExpenseCommand(input, now), isNull, reason: input);
    }
  });
  test('Draft requires explicit account and accepts corrected category', () {
    final d = parseExpenseCommand('Paid INR 300 for bus 2026-12-01', now)!;
    final e = d.entry('cash', 'Other');
    expect(e.accountId, 'cash');
    expect(e.category, 'Other');
    expect(e.income, false);
    expect(e.id, isNull);
  });
  test('Possible duplicate checks amount and date, excludes income', () {
    final d = parseExpenseCommand('Spent 250 on lunch yesterday', now)!;
    expect(possibleExpenseDuplicate(d, [expense('2026-12-14', 25000)]), true);
    expect(possibleExpenseDuplicate(d, [expense('2026-12-15', 25000)]), false);
    expect(
      possibleExpenseDuplicate(d, [
        const Entry(
          title: 'Salary',
          category: 'Salary',
          date: '2026-12-14',
          paise: 25000,
          income: true,
        ),
      ]),
      false,
    );
  });
  test('Current month excludes future entries; last month is complete', () {
    final r = report([
      expense('2026-11-30', 9000),
      expense('2026-12-01', 12550),
      expense('2026-12-16', 99900),
    ]);
    expect(r.totals.expense, 12550);
    expect(r.answer('Expenses last month'), contains('₹90.00'));
    expect(r.answer('Expenses this month'), contains('₹125.50'));
  });
  test('Account balances include transfers, expense totals do not', () {
    final r = report(
      [],
      accounts: const [
        legacyAccount,
        MoneyAccount('bank', 'Bank', 'Bank', 100000),
        MoneyAccount('cash', 'Cash', 'Cash', 0),
      ],
      transfers: const [
        MoneyTransfer('t', 'bank', 'cash', '2026-12-12', 20000),
      ],
    );
    expect(r.totals.expense, 0);
    expect(r.answer('account balances'), contains('Bank: ₹800.00'));
    expect(r.answer('account balances'), contains('Cash: ₹200.00'));
  });
  test('Budget calculations respect category and month', () {
    final r = report(
      [
        expense('2026-12-01', 12000),
        expense('2026-12-02', 9000, category: 'Bills'),
      ],
      budgets: const [
        SpendingBudget('2026-12', 'Food', 10000),
        SpendingBudget('2026-12', 'All expenses', 30000),
        SpendingBudget('2026-11', 'Food', 10000),
      ],
    );
    expect(r.currentBudgets.length, 2);
    expect(r.budgetUsed(r.currentBudgets.first), 12000);
    expect(r.budgetUsed(r.currentBudgets.last), 21000);
    expect(r.answer('budget status'), contains('₹20.00 over limit'));
  });
  test('Due and upcoming items ignore completed and unscheduled records', () {
    final r = report(
      [],
      organiser: const [
        OrganiserItem(
          id: '1',
          kind: 'Task',
          title: 'Due task',
          date: '2026-12-14',
        ),
        OrganiserItem(
          id: '2',
          kind: 'Bill',
          title: 'Internet',
          date: '2026-12-18',
          amount: 79900,
        ),
        OrganiserItem(
          id: '3',
          kind: 'Task',
          title: 'Done',
          date: '2026-12-15',
          done: true,
        ),
        OrganiserItem(id: '4', kind: 'Note', title: 'Note', date: '2026-12-15'),
      ],
    );
    expect(r.due.map((x) => x.id), ['1']);
    expect(r.answer('upcoming bills'), contains('Internet'));
    expect(r.answer('upcoming bills'), isNot(contains('Due task')));
    expect(r.totals.expense, 0);
  });
  test('Unusual expenses require five earlier category observations', () {
    final history = List.generate(5, (i) => expense('2026-12-0${i + 1}', 5000));
    final spike = expense('2026-12-10', 25000, title: 'Large lunch');
    expect(report([...history.take(4), spike]).alerts, isEmpty);
    final r = report([...history, spike]);
    expect(r.alerts.single.baseline, 5000);
    expect(r.alerts.single.entry.title, 'Large lunch');
  });
  test(
    'Unsupported questions and unknown categories do not invent answers',
    () {
      final r = report([]);
      expect(r.answer('Predict my stock returns'), contains('limited set'));
      expect(r.answer('Spending on Unknown'), contains('Unknown category'));
      expect(r.answer('Top categories'), contains('No recorded expenses'));
    },
  );
}
