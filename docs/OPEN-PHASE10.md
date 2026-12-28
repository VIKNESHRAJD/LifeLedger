# Backup verification and recovery

The complete recovery page can now verify an encrypted bundle without restoring it. It decrypts and parses the selected archive, validates the ledger, checks receipt image hashes and verifies receipt references. This is a check of the selected file, not a guarantee that a restore will succeed on every device.

A complete restore merges receipt images before replacing ledger records. The receipt database and ledger database are separate SQLite files, so the two operations are not atomic together. A receipt identity collision or invalid stored image now aborts the receipt merge. An existing image with the same ID and hash is not imported again; existing receipt metadata is retained.

The ledger and display preferences are restored in one transaction. A changed ledger preview is checked again in that transaction. This check does not detect concurrent edits to display settings or guarantee isolation across the two databases.

## Recovery drill

Use a fresh test emulator with fictional records. Do not uninstall a production app to run this drill.

1. Add expenses, an account, a task, a linked receipt and display preferences.
2. Export an encrypted complete bundle. Keep two independent copies and the passphrase separately.
3. Select Verify backup without restoring. Confirm it reports successful validation.
4. Use a wrong passphrase and a damaged copy; both must fail without changing data.
5. Change the fictional records, then restore the original archive and compare balances, tasks, preferences and linked receipt images.
6. Repeat the restore; receipt images must not duplicate.
7. If a restore reports a partial or uncertain result, keep the source and pre-restore copies. Reopen the app, verify the records and resolve receipt conflicts before retrying.

The complete backup covers finance, organiser, local receipts and display preferences. Independent encrypted diaries, notebooks and other module archives are not added by this phase. Keep separate exports where supported. The archive limits and encryption format are unchanged. Verification does not verify the security of a device or remote storage.

## Developer checks

Run Flutter analysis and tests. The additional receipt checks are in test/complete_backup_test.dart. The optional native SQLite suite exercises rollback and persistence in temporary databases; its dependency is not added to the app. Record only results actually observed.
