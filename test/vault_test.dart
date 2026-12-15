import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/vault_data.dart';
import 'package:vikneshrajd/app_security.dart';
import 'package:vikneshrajd/main.dart';
import 'package:vikneshrajd/ledger_data.dart';

class LockedMemoryLedger extends LedgerStore {
  @override
  Future<void> open() async {
    appLock = true;
    entries = [];
  }
}

void main() {
  final item = VaultItem(
    id: '0123456789abcdef0123456789abcdef',
    name: 'certificate.pdf',
    category: 'Certificate',
    expiry: '2027-01-01',
    bytes: Uint8List.fromList([1, 2, 3, 4]),
  );
  const password = 'sample-vault-password';
  test('Vault payload round trips exact bytes and metadata', () {
    final recovered = decodeVault(encodeVault([item])).single;
    expect(recovered.name, item.name);
    expect(recovered.expiry, item.expiry);
    expect(recovered.bytes, orderedEquals(item.bytes));
    expect(recovered.mime, 'application/pdf');
  });
  test('Malformed dates, unsafe names and duplicate IDs are rejected', () {
    expect(
      () => VaultItem.fromMap({...item.toMap(), 'expiry': '2026-02-30'}),
      throwsFormatException,
    );
    expect(
      () => VaultItem.fromMap({...item.toMap(), 'name': '../document.pdf'}),
      throwsFormatException,
    );
    expect(() => encodeVault([item, item]), throwsFormatException);
  });
  test('Vault rejects financial backup as a document archive', () {
    expect(
      () => decodeVault('{"format":"LifeLedger","version":3}'),
      throwsFormatException,
    );
  });
  test('Individual file size limit enforced', () {
    expect(
      () => encodeVault([
        VaultItem(
          id: item.id,
          name: item.name,
          category: item.category,
          expiry: '',
          bytes: Uint8List(vaultFileLimit + 1),
        ),
      ]),
      throwsFormatException,
    );
  });
  test('Whole archive uses authenticated encryption, hides metadata and rejects wrong password and tampering', () async {
    final sealed = await sealVault([item], password);
    expect(sealed, isNot(contains(item.name)));
    final recovered = await unsealVault(sealed, password);
    expect(recovered.single.bytes, orderedEquals(item.bytes));
    await expectLater(
      unsealVault(sealed, 'incorrect-password'),
      throwsFormatException,
    );
    final m = jsonDecode(sealed) as Map;
    final tag = base64Decode(m['tag'] as String);
    tag[0] ^= 1;
    m['tag'] = base64Encode(tag);
    await expectLater(
      unsealVault(jsonEncode(m), password),
      throwsFormatException,
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
  test('One-minute background relock threshold', () {
    final now = DateTime(2026, 12, 15, 10);
    expect(shouldRelock(null, now), false);
    expect(shouldRelock(now.subtract(const Duration(seconds: 59)), now), false);
    expect(shouldRelock(now.subtract(const Duration(seconds: 60)), now), true);
  });
  testWidgets('Enabled lock blocks ledger at launch', (tester) async {
    await tester.pumpWidget(LifeLedgerApp(store: LockedMemoryLedger()));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Unlock LifeLedger'), findsOneWidget);
    expect(find.text('Overview'), findsNothing);
  });
  testWidgets(
    'Locked screen offers authentication and shows failure without ledger',
    (tester) async {
      var called = false;
      await tester.pumpWidget(
        MaterialApp(
          home: LockedLedger(
            unlock: () => called = true,
            busy: false,
            error: 'Authentication unsuccessful.',
          ),
        ),
      );
      await tester.tap(find.text('Unlock LifeLedger'));
      expect(called, true);
      expect(find.text('Authentication unsuccessful.'), findsOneWidget);
    },
  );
}
