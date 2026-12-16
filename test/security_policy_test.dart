import 'package:flutter_test/flutter_test.dart';
import 'package:vikneshrajd/security_policy.dart';

void main() {
  test('Base64 encoded lengths account for padding', () {
    expect(maxBase64Length(0), 0);
    expect(maxBase64Length(16), 24);
    expect(maxBase64Length(12), 16);
  });
  test('Non-string backup fields are rejected', () {
    expect(validBackupField(null, 16), isFalse);
    expect(validBackupField(12, 16), isFalse);
  });
  test('Oversized base64 fields rejected before decoding', () {
    expect(validBackupField('A' * 25, 16), isFalse);
    expect(validBackupField('A' * 24, 16), isTrue);
  });
  test('Fixed-size salt and nonce preflight', () {
    expect(validBackupField('A' * 16, 16, exactBytes: 16), isFalse);
    expect(validBackupField('A' * 16, 12, exactBytes: 12), isTrue);
  });
  test('Oversized envelopes rejected before parsing', () {
    expect(
      () => checkEncryptedEnvelope('A' * (backupEnvelopeLimit + 1)),
      throwsFormatException,
    );
  });
  test('Normal envelope size accepted', () {
    expect(() => checkEncryptedEnvelope('{}'), returnsNormally);
    expect(backupPlaintextLimit, 14 * 1024 * 1024);
  });
}
