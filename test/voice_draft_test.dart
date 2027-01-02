import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/voice_draft.dart';

void main() {
  test('Explicit positive English amount and category are suggestions', () {
    final draft = VoiceDraft.fromTranscript('Paid ₹24.75 for bus');
    expect(draft.amount, '24.75');
    expect(draft.income, false);
    expect(draft.category, 'Transport');
  });

  test('Tamil script and numerals preserve exact decimal amount', () {
    final draft = VoiceDraft.fromTranscript('பேருந்து செலவு ௨௫.௫௦ ரூபாய்');
    expect(draft.amount, '25.50');
    expect(draft.income, false);
    expect(draft.category, 'Transport');
  });

  test('Income and ambiguous direction', () {
    final salary = VoiceDraft.fromTranscript('Received 1000 rupees salary');
    expect(salary.amount, '1000');
    expect(salary.income, true);
    expect(salary.category, 'Salary');
    expect(VoiceDraft.fromTranscript('received and paid ₹10').income, isNull);
  });

  test('No guessed amount or unsafe financial prefill', () {
    for (final text in [
      'paid five hundred rupees',
      'paid ₹0',
      'paid ₹-500',
      'paid -500 rupees',
      'paid -₹500',
      'paid ₹500-600',
      'paid ₹500 and ₹40',
      'paid 2 fares ₹500',
      'paid ₹1,000',
      'paid ₹5.123',
      'paid ₹1000000000',
      'paid 500',
    ]) {
      expect(VoiceDraft.fromTranscript(text).amount, isEmpty, reason: text);
    }
  });

  test('Description is bounded without breaking surrogate pairs', () {
    final draft = VoiceDraft.fromTranscript(
      '${List.filled(119, 'a').join()}😀 bus',
    );
    expect(draft.title.length, 119);
    expect(draft.title, List.filled(119, 'a').join());
  });
}
