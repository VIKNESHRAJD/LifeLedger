import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/private_account_model.dart';
import 'package:vikneshrajd/private_account_store.dart';
import 'package:vikneshrajd/subscription_cycle.dart';

const example = PrivateAccount(
  bank: 'UAT Bank',
  type: 'Savings',
  balance: 150010,
  debit: 10025,
  credit: 30050,
  notes: 'Fictional repayment',
  due: '2027-01-31',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('2.32 private account records round trip exactly', () {
    final raw = PrivateAccount.encode([example]);
    expect(jsonDecode(raw), [example.toMap()]);
    final decoded = PrivateAccount.decode(raw).single;
    expect(decoded.toMap(), example.toMap());
    expect(PrivateAccount.decimal(decoded.balance), '1500.10');
    expect(PrivateAccount.decode(PrivateAccount.encode([])), isEmpty);
  });

  test('private account limit and invalid input reject without coercion', () {
    expect(
      () => PrivateAccount.encode(List.filled(4, example)),
      throwsFormatException,
    );
    for (final invalid in [
      {...example.toMap(), 'Balance': 1.25},
      {...example.toMap(), 'Dr': -1},
      {...example.toMap(), 'Cr': 100000000000},
      {...example.toMap(), 'Due': '2027-02-31'},
      {...example.toMap(), 'Type': 'Unknown'},
      {...example.toMap(), 'Bank': ' '},
      {...example.toMap(), 'Pin': '1234'},
    ]) {
      expect(
        () => PrivateAccount.decode(jsonEncode([invalid])),
        throwsFormatException,
      );
    }
    expect(
      PrivateAccount.decode(PrivateAccount.encode(List.filled(3, example)))
          .length,
      3,
    );
  });

  test(
    'private archive encrypted recovery and stale write protection',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'lifeledger-account-test-',
      );
      try {
        final file = File('${dir.path}/private-accounts-v1.enc');
        final store = PrivateAccountStore(file);
        const password = 'fictional-test-passphrase';
        final archive = await store.seal([example], password);
        expect(archive.contains(example.bank), isFalse);
        await store.replace(archive, expected: null, active: () => false);
        expect(await store.read(), isNull);
        await store.replace(archive, expected: null, active: () => true);
        expect(
          (await store.decrypt((await store.read())!, password)).single.toMap(),
          example.toMap(),
        );
        await expectLater(
          store.decrypt(archive, 'different-test-password'),
          throwsFormatException,
        );
        await expectLater(
          store.replace(archive, expected: null, active: () => true),
          throwsFormatException,
        );
        expect(await store.read(), archive);
        final bad = await store.seal([], password);
        await store.replace(bad, expected: archive, active: () => false);
        expect(await store.read(), archive);
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );

  test('subscription cycle preserves anchors and adds calendar days', () {
    final month = SubscriptionCycle(1, months: true);
    final feb = month.advance('2027-01-31', 31);
    expect(feb, '2027-02-28');
    expect(month.advance(feb, 31), '2027-03-31');
    expect(
      SubscriptionCycle(12, months: true).advance('2028-02-29', 29),
      '2029-02-28',
    );
    final days = SubscriptionCycle(28, months: false);
    expect(days.advance('2027-01-31', 31), '2027-02-28');
    expect(
      SubscriptionCycle(84, months: false).advance('2027-01-01', 1),
      '2027-03-26',
    );
  });

  test('subscription duration validation and legacy one-time records', () {
    expect(SubscriptionCycle.tryParse('0 days'), isNull);
    expect(SubscriptionCycle.tryParse('121 months'), isNull);
    expect(
      SubscriptionCycle.fromDetails('Cycle: 28 days\nCycle: 2 months'),
      isNull,
    );
    expect(
      SubscriptionCycle.fromDetails('Provider: Jio\nCycle: 28 days')!.count,
      28,
    );
    const legacy = OrganiserItem(
      id: 'plan-old',
      kind: 'Bill',
      title: 'Streaming · UAT',
      date: '2027-01-01',
      details: 'Duration: 28 days',
      amount: 10010,
    );
    expect(OrganiserItem.fromMap(legacy.toMap()).toMap(), legacy.toMap());
    expect(() => legacy.renew('2027-01-01'), throwsFormatException);
  });

  test('renewal advances one cycle and never changes amount', () {
    const plan = OrganiserItem(
      id: 'plan-new',
      kind: 'Subscription',
      title: 'Phone recharge · UAT',
      date: '2027-01-01',
      details: 'Provider: Jio\nCycle: 28 days',
      amount: 29950,
    );
    final next = plan.renew('2027-01-01');
    expect(next.date, '2027-01-29');
    expect(next.amount, 29950);
    expect(next.id, plan.id);
    expect(next.done, isFalse);
    expect(() => next.renew('2027-01-01'), throwsFormatException);
    const broken = OrganiserItem(
      id: 'plan-broken',
      kind: 'Subscription',
      title: 'UAT',
      date: '2027-01-01',
    );
    expect(() => broken.renew('2027-01-01'), throwsFormatException);
  });
}
