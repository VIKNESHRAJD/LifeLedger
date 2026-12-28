# Receipt repair — V1.6.1 / V1.7.1
- Direct receipt screen from Home and Data, no vault unlock.
- Separate app-private SQLite receipt storage with stable IDs and unique SHA-256 image hashes.
- Manual OCR correction remains available when supported native recognition returns an error.
- Removed regular Secure Document Vault screen and new scheduled/manual legacy vault uploads from Drive centre.
- Old encrypted vault database and cloud archives retained for recovery. Optional one-time receipt import preserves IDs; existing non-receipt documents remain encrypted in legacy archive.
- Optional encrypted receipt backup/merge, individual or whole collection up to 8 MiB per archive. Finance backups contain references, not new receipt images.
- Optional Android device authentication retained. New local receipts are not app-encrypted. No changes to application ID, signing, ledger database filename, or existing ledger schema v4.
- Adds four receipt archive tests. Previous receipt tests retained; installs the v4 ledger migration and original receipt tests on V1.5.0.
