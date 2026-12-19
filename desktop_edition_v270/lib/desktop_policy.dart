import 'ledger_data.dart';

List<Entry> desktopFilter(Iterable<Entry> rows, String query, String mode) {
  final q = query.trim().toLowerCase();
  return rows.where((e) {
    if (mode == 'Income' && !e.income || mode == 'Expenses' && e.income) {
      return false;
    }
    return q.isEmpty || '${e.title} ${e.category} ${e.date}'.toLowerCase().contains(q);
  }).toList();
}

// Import replaces all ledger tables. Permit it only in an untouched ledger.
bool desktopCanImport(LedgerSnapshot s) => s.entries.isEmpty &&
    s.accounts.length == 1 && s.accounts.first.id == legacyAccount.id &&
    s.accounts.first.opening == legacyAccount.opening &&
    s.accounts.first.name == legacyAccount.name &&
    s.accounts.first.kind == legacyAccount.kind && s.transfers.isEmpty &&
    s.budgets.isEmpty && s.goals.isEmpty && s.rules.isEmpty &&
    s.custom.isEmpty && s.organiser.isEmpty;
