import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/aether_vault.dart';
import 'package:vikneshrajd/category_plan.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/luna_store.dart';
import 'package:vikneshrajd/rose_touch.dart';
import 'package:vikneshrajd/scholar_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Spend is in paise and limited to this month and category', () {
    const rows = [
      Entry(
        title: 'Tea',
        category: 'Cafe',
        date: '2026-12-31',
        paise: 1050,
        income: false,
      ),
      Entry(
        title: 'Coffee',
        category: 'Cafe',
        date: '2027-01-01',
        paise: 4000,
        income: false,
      ),
      Entry(
        title: 'Pay',
        category: 'Cafe',
        date: '2026-12-31',
        paise: 90000,
        income: true,
      ),
    ];
    expect(spendingByCategory(rows, '2026-12'), {'Cafe': 1050});
    expect(spendingByCategory(rows, '2027-01'), {'Cafe': 4000});
    expect(
      SpendingBudget.fromMap(const {
        'month': '2026-12',
        'category': 'Cafe',
        'amount': 15000,
      }).toMap()['amount'],
      15000,
    );
  });
  test('Day one resets, including across leap day', () {
    const starts = [
      LunaPeriod(start: '2024-03-01'),
      LunaPeriod(start: '2024-02-02', end: '2024-02-06'),
    ];
    expect(recordedCycleDay(starts, '2024-02-01'), isNull);
    expect(recordedCycleDay(starts, '2024-02-29'), 28);
    expect(recordedCycleDay(starts, '2024-03-01'), 1);
  });
  test(
    'Protected note round trip and wrong identity rejection with mock channel',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final blobs = <String, String>{};
      messenger.setMockMethodCallHandler(AetherVault.channel, (call) async {
        final domain = ((call.arguments as Map)['domain'] as String);
        if (call.method == 'seal') {
          blobs[domain] = ((call.arguments as Map)['value'] as String);
          return 'mock';
        }
        if (!blobs.containsKey(domain)) {
          throw PlatformException(code: 'VAULT');
        }
        return blobs[domain];
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(AetherVault.channel, null),
      );
      final note = ScholarNote.fresh()
          .copyWith(encrypted: true, title: 'Confidential', paper: 'Plum')
          .copyWith(trashed: true);
      final raw = ScholarData(
        notes: [
          note,
          ScholarNote.fresh().copyWith(title: 'Visible'),
        ],
      ).encode();
      final saved = await AetherVault.notes(raw, writing: true);
      expect(saved, isNot(contains('Confidential')));
      expect(saved, contains('Visible'));
      final opened = ScholarData.decode(
        await AetherVault.notes(saved, writing: false),
      );
      expect(opened.notes.first.title, 'Confidential');
      expect(opened.notes.first.encrypted, isTrue);
      final changed = jsonDecode(saved) as Map<String, dynamic>;
      changed['notes'][0]['id'] = 'different';
      await expectLater(
        AetherVault.notes(jsonEncode(changed), writing: false),
        throwsA(isA<PlatformException>()),
      );
    },
  );
  test('Inaccessible journal fails closed', () async {
    await expectLater(
      AetherVault.unseal('LLG1.invalid'),
      throwsA(isA<MissingPluginException>()),
    );
  });
}
