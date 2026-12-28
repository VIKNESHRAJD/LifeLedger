# V2.2.0 — Background Automation

- Opt-in Android background daily due-record review with configurable local hour.
- Read-only inspection of due tasks, events, bills, subscriptions and recurring rules. One grouped generic notification per day; no automatic posting or modification of transactions.
- Daily, weekly and calendar-monthly encrypted backup reminders. No unattended upload, password storage or background OAuth.
- Automation Centre with notification permission, next requested check, last execution outcome and last backup reminder date. Device-local settings; not included in backup bundle.
- Re-arm inexact alarms after boot, package replacement and time/time-zone changes. No new permissions or Flutter dependencies beyond V2.1.0.
- Preserve no-vault navigation, database schema, application ID, signing and Google Drive build helper.
- Eight new Dart tests (114 cumulative target) and standalone Kotlin policy checks.

Known limits: Android can delay or suppress alarms; one day-level digest, not individual timed alerts. Existing generic daily reminder is independent. No unattended encrypted Drive backup; no full database encryption. Android compilation and physical-device testing pending.
