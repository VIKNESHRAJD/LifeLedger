# LifeLedger 2.23.0 — MERIDIAN

Upgrade from **2.22.0** only. Export a phone backup first; a source backup is not a device backup.

```bash
bash install.sh "$HOME/Projects/LifeLedger"
cd "$HOME/Projects/LifeLedger"
bash build_drive_apk.sh "$HOME/Projects/LifeLedger" release
```

Install the APK as an update with the same signing identity. Do not uninstall the current app. The script stops if analysis or tests fail. The source archive is a patch, not a standalone Flutter project.

Finance Studio > Intelligence: forecast, recurring, rollover, savings. Forecast uses six closed calendar months with at least three months containing transactions, estimates the median of recorded expenses, and shows their observed range (not a confidence interval). Missing months are not zero, and recorded months can still be incomplete. Recurring candidates require matching title, account and category and three consecutive monthly payments with similar date and amount. They never post automatically. Rollover creates individual monthly category budgets on confirmation; existing budgets, debt, and global budgets are not carried. Savings uses recorded goal values, not inferred asset balances. Finance Studio > Statements: export filtered PDF (Android), Excel, or CSV. Exports are unencrypted and exclude transfers.

No new dependencies, schema migration or signing changes. Native PDF uses Android's PDF API; no server or data collection. Flutter analysis, tests and Android build must be verified on your Mac before distribution.

Design research: Apple Human Interface Guidelines, Charting data: https://developer.apple.com/design/human-interface-guidelines/charting-data — use direct labels, single-purpose panels, simple progress indicators, consistent hierarchy and wide touch targets. Existing LifeLedger glass design remains.
