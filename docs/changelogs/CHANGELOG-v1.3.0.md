# LifeLedger V1.3.0 — Personal Organisation

## Added
- Life / Organiser entry from Home and Plan, retaining the five main navigation tabs.
- Calendar date picker and weekly date rail, scheduled tasks and events, overdue and upcoming lists, completion tracking.
- Bill reminders and monthly subscription renewals, independent of financial ledger entries.
- Personal notes, daily habit check-ins, completion history and streaks.
- Daily overview and monthly planned bill total.
- SQLite schema v3, full encrypted-backup payload v3 (v1 and v2 import retained).
- Separate three-sheet, colour-formatted Excel organiser report.
- Eight additional test cases; existing tests, including the corrected Excel assertions, are retained.

## Deferred / limitations
- In-app reminders only: no Android system notifications, alarm scheduling or background service.
- No automatic payment posting, direct Drive OAuth, cloud synchronisation, PIN, biometrics, or local DB encryption.
- Export files are unencrypted. Notes and financial data share the same existing local database.
- Flutter build and device validation are pending; this is a source preview.
