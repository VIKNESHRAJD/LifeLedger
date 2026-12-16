/// Bounds for the existing version-1 encrypted backup format. The format and
/// key derivation remain compatible with earlier LifeLedger archives.
const backupPlaintextLimit = 14 * 1024 * 1024;
const backupEnvelopeLimit = 20 * 1024 * 1024;

int maxBase64Length(int bytes) => ((bytes + 2) ~/ 3) * 4;

bool validBackupField(Object? value, int maxBytes, {int? exactBytes}) {
  if (value is! String || value.length > maxBase64Length(maxBytes)) {
    return false;
  }
  if (exactBytes != null && value.length != maxBase64Length(exactBytes)) {
    return false;
  }
  return true;
}

void checkEncryptedEnvelope(String source) {
  if (source.length > backupEnvelopeLimit) {
    throw const FormatException('Encrypted backup exceeds supported size');
  }
}
