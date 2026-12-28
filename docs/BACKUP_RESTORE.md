# Backup and recovery

Use a test device or fictional records to practise recovery before depending on backups for important data.

| Archive | Coverage |
| --- | --- |
| Ledger snapshot | Financial and organiser records supported by LedgerSnapshot |
| Complete recovery | Ledger, independent receipt archive and selected personalisation preferences |
| Legacy vault | Separate legacy encrypted document archive |
| Academia | Standalone academic archive |
| AEGIS (2.28 development) | Separate journal and notebook encrypted archives |
| Relay / CONTINUUM | Manual encrypted revision exchange with baseline checks; later package supports limited independent collection reconciliation |

The name "complete" refers to the format's defined payload. It does not mean every later module is included. Selene, planner history, cross-module preferences and other personal stores may require separate recovery support.

```mermaid
flowchart TD
  A[Select archive type] --> B[Read supported records]
  B --> C[Encrypt with passphrase]
  C --> D[Save locally or upload supported archive]
  D --> E[Validate copy for recovery]
  E --> F[Review and confirm restoration]
```

The encrypted backup format uses AES-256-GCM and PBKDF2-HMAC-SHA256 with 600,000 iterations. It checks envelope sizes and authentication during decoding. Keep passwords separately and securely. Ordinary exported Excel, CSV and PDF files are readable.

## Google Drive

The optional Drive integration requests the app-data scope and keeps its archive history in the user's account. The existing backup screen encrypts the ledger snapshot before upload. The foreground backup session checks due work approximately every 15 minutes while the screen stays open and the app is active. This is not background live synchronisation.

Use the existing build helper with a Web OAuth client ID and register the Android application's package and actual signing certificate with the OAuth configuration. See [development](DEVELOPMENT.md).

## Restore

Keep a separate recovery copy before replacing any records. Check archive type, passphrase and integrity. Review any receipt identity conflict and baseline mismatch rather than forcing an import. The complete recovery process spans multiple stores and is not fully atomic. Test record counts and linked receipts afterwards.

Never share actual backups in issues. Uninstalling, clearing storage, or losing a passphrase may make data unrecoverable.
