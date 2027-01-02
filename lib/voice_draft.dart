import 'ledger_models.dart';

/// Suggestions only. Never posts a transaction or guesses spoken number words.
class VoiceDraft {
  const VoiceDraft({
    required this.title,
    required this.amount,
    required this.income,
    required this.category,
  });

  final String title;
  final String amount;
  final bool? income;
  final String category;

  factory VoiceDraft.fromTranscript(String transcript) {
    var text = transcript.trim().replaceAll(RegExp(r'\s+'), ' ');
    // Tamil-script numerals are accepted, but ambiguous grouping is not.
    text = text.replaceAllMapped(
      RegExp('[௦-௯]'),
      (match) => (match[0]!.codeUnitAt(0) - 0x0be6).toString(),
    );
    final lower = text.toLowerCase();
    final matches = RegExp(
      r'(?:₹\s*([0-9][0-9.,]*)|([0-9][0-9.,]*)\s*(?:rupees?\b|rs\b|ரூபாய்|ரூ\s|ரூ$))',
      caseSensitive: false,
      unicode: true,
    ).allMatches(lower).toList();
    var amount = '';
    final numbers = RegExp(r'[0-9]+(?:[.,][0-9]+)*').allMatches(lower).toList();
    final signed = RegExp(r'[+−-]\s*(?:₹\s*)?[0-9]').hasMatch(lower);
    if (matches.length == 1 && numbers.length == 1 && !signed) {
      final raw = matches.single[1] ?? matches.single[2]!;
      if (parsePaise(raw) != null) amount = raw;
    }
    final expense = RegExp(
      r'\b(spent|paid|expense|cost|bought)\b|செலவு|கொடுத்தேன்|வாங்கினேன்',
    ).hasMatch(lower);
    final earned = RegExp(
      r'\b(income|earned|received|salary)\b|வரவு|சம்பளம்|பெற்றேன்',
    ).hasMatch(lower);
    final income = expense == earned ? null : earned;
    final transport = RegExp(
      r'\b(bus|train|petrol|diesel|fuel|fare|transport)\b|பேருந்து|ரயில்|பெட்ரோல்|டீசல்',
    ).hasMatch(lower);
    final category = income == true
        ? (lower.contains('salary') || lower.contains('சம்பளம்')
              ? 'Salary'
              : 'Other')
        : (income == false && transport ? 'Transport' : 'Other');
    // Existing ledger description limit is 120 UTF-16 units. Do not split surrogate pairs.
    final title = StringBuffer();
    for (final rune in text.runes) {
      final c = String.fromCharCode(rune);
      if (title.length + c.length > 120) break;
      title.write(c);
    }
    return VoiceDraft(
      title: title.toString(),
      amount: amount,
      income: income,
      category: category,
    );
  }
}
