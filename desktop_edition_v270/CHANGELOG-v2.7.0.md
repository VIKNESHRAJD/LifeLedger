# LifeLedger 2.7.0 — RELAY
- Manual encrypted, bidirectional revision exchange for Android and native desktop.
- Existing AES-256-GCM / PBKDF2 archive format reused; distinct authenticated sync payload format and SHA-256 canonical ledger fingerprint.
- Strict baseline matching; divergent edits refused rather than merged, initial import only into an empty/unpaired or identical ledger.
- Incoming summary, optional Android device reauthentication, mandatory separate encrypted safety backup before changing records.
- Actual SQLite state rechecked inside the transaction; ledger replacement and imported revision marker commit together. Identical import changes only the marker. Duplicate rows preserved; local integer row IDs may be regenerated.
- New desktop generator with missing security_policy module included, 13 additional policy tests, existing desktop database test extended to verify transactional rollback/commit.
- Existing Android signing, OCR, Google Drive, themes, and database schema preserved.
- Not implemented: direct Wi-Fi pairing, background transfer, automatic merging, receipt image sync, settings/chat history sync. Files may be transferred manually via USB, local file sharing, or user-owned Drive. Use one running instance per device. The export baseline advances when a file is saved; keep every revision until applied on peer.
