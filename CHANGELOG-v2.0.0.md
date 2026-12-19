# V2.0.0 — Complete Edition (release candidate)

- Added complete encrypted recovery bundle with finance, organiser, independent receipt images and display preferences.
- Validate receipt image integrity and references; reject ambiguous receipt identity collisions.
- Recover by merging receipts and replacing ledger records only after confirmation; preserve unrelated receipts and legacy documents. Cross-database recovery is not atomic.
- Added optional native inexact daily-review notification, permission handling, cancellation and reboot rescheduling.
- Preserve no-vault UI, current app ID, signing configuration, database schemas, dependencies and prior screens.
- Added eight automated test cases and an idempotent upgrade patch. Target 92 cumulative tests; Flutter/Android execution remains pending.
- Documented controlled signing migration and acceptance/rollback procedures. No production-security certification.
