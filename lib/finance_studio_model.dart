import 'ledger_data.dart';

class StudioRange {
  final DateTime start, end;
  const StudioRange(this.start, this.end);
  factory StudioRange.preset(String name, DateTime now) {
    final end = DateTime(now.year, now.month, now.day);
    switch (name) {
      case 'Financial year':
        return StudioRange(
          DateTime(now.month >= 4 ? now.year : now.year - 1, 4),
          end,
        );
      case 'Last 3 months':
        return StudioRange(DateTime(now.year, now.month - 2), end);
      case 'Last 6 months':
        return StudioRange(DateTime(now.year, now.month - 5), end);
      default:
        return StudioRange(DateTime(now.year, now.month), end);
    }
  }
  List<Entry> select(
    Iterable<Entry> entries, {
    String? account,
    String search = '',
  }) {
    final from = dateKey(start),
        to = dateKey(end),
        q = search.trim().toLowerCase();
    return entries
        .where(
          (e) =>
              e.date.compareTo(from) >= 0 &&
              e.date.compareTo(to) <= 0 &&
              (account == null || e.accountId == account) &&
              '${e.title} ${e.category}'.toLowerCase().contains(q),
        )
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }
}

String studioDecimal(int paise) {
  final v = paise.abs();
  return '${paise < 0 ? '-' : ''}${v ~/ 100}.${(v % 100).toString().padLeft(2, '0')}';
}

String studioCsvCell(String value) {
  final safe = RegExp(r'^[\s]*[=+@\-]|^[\t\r\n]').hasMatch(value)
      ? "'$value"
      : value;
  return '"${safe.replaceAll('"', '""')}"';
}

String studioCsv(Iterable<Entry> entries, Map<String, String> names) {
  final out = StringBuffer(
    'Date,Type,Title,Category,Account,Amount INR,Debit INR,Credit INR\r\n',
  );
  for (final e in entries) {
    out.writeln(
      [
        studioCsvCell(e.date),
        e.income ? 'Income' : 'Expense',
        studioCsvCell(e.title),
        studioCsvCell(e.category),
        studioCsvCell(names[e.accountId] ?? e.accountId),
        studioDecimal(e.paise),
        e.income ? '' : studioDecimal(e.paise),
        e.income ? studioDecimal(e.paise) : '',
      ].join(','),
    );
  }
  return out.toString();
}
