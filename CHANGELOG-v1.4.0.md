# LifeLedger 1.4.0 — Secure Vault & Device Security

- Separate encrypted document vault; document names, categories, expiry dates and bytes are encrypted together using the existing AES-256-GCM / PBKDF2 backup envelope.
- Import through Android Storage Access Framework; 4 MiB per document, 8 MiB total and 100 documents maximum. No plaintext temporary files created by LifeLedger.
- Edit metadata, track expiry in app, delete and explicitly export a readable copy.
- Separate encrypted vault archive export/restore to device storage or Google Drive; requires original passphrase and confirmation before replacement. Existing vault must be unlocked to replace it.
- Optional Android device authentication at app launch, after 60 seconds away and on demand. Device PIN/pattern or biometrics, not an independent app PIN. Lock preference persists outside financial backups.
- Native screenshot protection and Android backup exclusions. Existing financial SQLite schema remains version 3; new vault database is separate. Financial database and Excel reports remain unencrypted by the app.
- Eight new tests. Existing tests retained. Android runtime testing and compilation required.

Deferred: database encryption, Android background notifications, automatic Drive sync, permanent APK signing, in-app PDF viewer, large document support, passphrase rotation and recovery.
