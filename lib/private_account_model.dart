import 'dart:convert';

/// Retains the 2.32.0 encrypted list format. No new database schema.
class PrivateAccount {
  static const types = ['Savings', 'Current', 'Joint', 'NRI', 'Demat', 'Other'];
  static const limit = 3;
  static const maxPaise = 99999999999;
  static const maxArchiveBytes = 64 * 1024;

  final String bank, type, notes, due;
  final int balance, debit, credit;

  const PrivateAccount({
    required this.bank,
    required this.type,
    required this.balance,
    required this.debit,
    required this.credit,
    this.notes = '',
    this.due = '',
  });

  static bool validDate(String value) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
    final date = DateTime.tryParse(value);
    return date != null && date.toIso8601String().substring(0, 10) == value;
  }

  factory PrivateAccount.fromMap(Object? value) {
    if (value is! Map ||
        value.length != 7 ||
        !value.keys.toSet().containsAll([
          'Bank',
          'Type',
          'Balance',
          'Dr',
          'Cr',
          'Notes',
          'Due',
        ])) {
      throw const FormatException('Invalid private account record');
    }
    String field(String key, int max, {bool required = false}) {
      final text = value[key];
      if (text is! String ||
          text.length > max ||
          (required && text.trim().isEmpty)) {
        throw const FormatException('Invalid private account text');
      }
      return text;
    }

    int amount(String key) {
      final amount = value[key];
      if (amount is! int || amount < 0 || amount > maxPaise) {
        throw const FormatException('Invalid private account amount');
      }
      return amount;
    }

    final bank = field('Bank', maxArchiveBytes, required: true);
    final type = field('Type', 60, required: true);
    final due = field('Due', 10);
    if (!types.contains(type) || (due.isNotEmpty && !validDate(due))) {
      throw const FormatException('Invalid private account type or due date');
    }
    return PrivateAccount(
      bank: bank,
      type: type,
      balance: amount('Balance'),
      debit: amount('Dr'),
      credit: amount('Cr'),
      notes: field('Notes', maxArchiveBytes),
      due: due,
    );
  }

  Map<String, Object> toMap() => {
    'Bank': bank,
    'Type': type,
    'Balance': balance,
    'Dr': debit,
    'Cr': credit,
    'Notes': notes,
    'Due': due,
  };

  static List<PrivateAccount> decode(String raw) {
    if (utf8.encode(raw).length > maxArchiveBytes) {
      throw const FormatException('Private account archive exceeds size limit');
    }
    final value = jsonDecode(raw);
    if (value is! List || value.length > limit) {
      throw const FormatException('Invalid private account archive');
    }
    return List.unmodifiable(value.map(PrivateAccount.fromMap));
  }

  static String encode(Iterable<PrivateAccount> rows) {
    final raw = jsonEncode(rows.map((row) => row.toMap()).toList());
    decode(raw);
    return raw;
  }

  static String decimal(int paise) =>
      '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';
}
