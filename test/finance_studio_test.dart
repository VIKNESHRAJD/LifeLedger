import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/finance_studio_model.dart';
import 'package:vikneshrajd/ledger_models.dart';

void main() {
  test('financial year begins in April', () {
    expect(
      dateKey(StudioRange.preset('Financial year', DateTime(2026, 2, 1)).start),
      '2025-04-01',
    );
    expect(
      dateKey(StudioRange.preset('Financial year', DateTime(2026, 4, 1)).start),
      '2026-04-01',
    );
  });
  test('statement filters by inclusive dates, account and search', () {
    const rows = [
      Entry(
        title: 'Books',
        category: 'Education',
        date: '2026-10-01',
        paise: 25000,
        income: false,
        accountId: 'a',
      ),
      Entry(
        title: 'Books',
        category: 'Education',
        date: '2026-12-18',
        paise: 10000,
        income: false,
        accountId: 'a',
      ),
      Entry(
        title: 'Books',
        category: 'Education',
        date: '2026-12-19',
        paise: 10000,
        income: false,
        accountId: 'a',
      ),
      Entry(
        title: 'Books',
        category: 'Education',
        date: '2026-11-01',
        paise: 10000,
        income: false,
        accountId: 'b',
      ),
    ];
    final filtered = StudioRange.preset(
      'Last 3 months',
      DateTime(2026, 12, 18),
    ).select(rows, account: 'a', search: 'BOOKS');
    expect(filtered.length, 2);
    expect(Totals.of(filtered).expense, 35000);
  });
  test('CSV exact decimals and spreadsheet injection defense', () {
    expect(studioDecimal(-105), '-1.05');
    expect(studioCsvCell('=1+1'), '"\'=1+1"');
    expect(studioCsvCell('a"b'), '"a""b"');
    expect(studioCsvCell('  +1'), '"\'  +1"');
  });
  test('CSV debit and credit remain distinct with CRLF records', () {
    const entries = [
      Entry(
        title: 'A,"B"',
        category: 'Food',
        date: '2026-12-01',
        paise: 1255,
        income: false,
      ),
      Entry(
        title: '=salary',
        category: 'Salary',
        date: '2026-12-02',
        paise: 9001,
        income: true,
      ),
    ];
    final csv = studioCsv(entries, {'legacy': 'Cash'});
    final lines = csv.split('\r\n');
    expect(lines, [
      'Date,Type,Title,Category,Account,Amount INR,Debit INR,Credit INR',
      '"2026-12-01",Expense,"A,""B""","Food","Cash",12.55,12.55,',
      '"2026-12-02",Income,"\'=salary","Salary","Cash",90.01,,90.01',
      '',
    ]);
    expect(studioCsv([], {}).split('\r\n').length, 2);
  });
}
