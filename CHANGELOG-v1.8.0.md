# V1.8.0 — Predictive Analytics
- Offline, read-only Outlook page: completed-month history, month-end pace, next-month income/expense/net means, historical ranges, budget outlook, savings scenarios, rolling-origin MAE.
- Requires 3 consecutive completed months with entries for next-month estimates; missing months break the training window. Historical ranges are not confidence intervals.
- No vault reintroduction, database changes, new dependencies or network requests.
- Includes 12 new unit tests; preserves existing tests, can add assistant if upgrading from 1.6.1.
- Installer checks receipt-repair baseline and dependency resolution, edits only one pubspec version line, creates source backup.
- No new Excel report, recurring pattern discovery or calibrated prediction intervals in this build.
