# Financial integrity

This maintenance change was prepared against the 2.31.0+48 CORTEX source and its separate Gold defaults patch. It does not change the version, database schema (4), ledger snapshot format (3), dependency declarations, signing, user interface or existing records.

## Rules enforced

- Store transaction, account, transfer, budget and goal amounts as integer paise, not floating-point rupees. Display and forecast calculations can use fractional values. The amount parser accepts positive values up to 999,999,999.99 rupees with at most two decimal places.
- Internal transfers move money between accounts without counting as income or spending. Negative account balances remain possible. Two identical ordinary purchases are not necessarily duplicates and should remain separate records.
- Linking a receipt requires an expense and a unique receipt reference. An ordinary edit preserves the existing link; it must not introduce or substitute a receipt reference. An attachment to an existing expense rechecks its title, category, account, date and amount before linking.
- A recurring rule is posted only when its stored fields still match the confirmed rule and it is due. Inserting the expense or income and advancing the date happen in the same transaction. Replaying an old confirmation fails.
- Budget rollover recomputes the proposed amount using persisted entries and budgets inside the create transaction. A newly created budget must not be replaced by rollover; ordinary budget edits remain available.
- Validate and copy a ledger snapshot before replacing any table. Keep replacement and the optional sync revision marker in one SQLite transaction. Read the refreshed ledger together rather than assigning one collection at a time while queries are pending.
- Check referenced accounts inside entry, receipt, recurring-rule and transfer write transactions. A database upgraded from schema 1 has no declarative entry-account foreign key because its earlier ALTER TABLE added a plain column. This change does not rebuild the table or add a schema migration.

## Verification

Run:

```bash
python3 scripts/check_ledger_sqlite.py
flutter analyze
flutter test test/open_financial_integrity_test.dart
flutter test
```

The Python script extracts SQL statements from the Dart source and exercises them using disposable in-memory SQLite databases. It does not execute the Dart store or Flutter. It covers schema integrity, constraints, valid identical purchases, receipt uniqueness, budget insertion, rollback and a reconstructed v1 schema upgrade.

The Dart unit tests exercise monetary boundaries, account balance conservation, linked receipt editing, stale recurring confirmations, restore validation and legacy backup decoding.

For maintainers who want native SQLite store tests, a separate optional suite is supplied with the maintenance package. Enable it only in a development checkout after resolving the test-only sqflite_common_ffi dependency. Run on a supported host with an actual Flutter SDK. Keep test dependency and lockfile changes reviewed.

## Limits

SQLite transaction checks do not establish whole-app recovery atomicity: receipts, academic records, notes and the diary use independent stores. The ordinary financial database is not encrypted at rest by the app. This change is not a full security or financial correctness audit. Older data with an income-linked receipt can still be loaded for correction, but invalid links are rejected on backup decoding and restore. There is no automated deduplication of legitimate repeated purchases or general cross-device conflict resolution.

No actual Flutter analyzer, Dart unit suite, native SQLite store suite or device upgrade has been run in the preparation environment. The 8 supplementary Python SQLite tests passed. Verify all tests and a device upgrade with fictional records before release.
