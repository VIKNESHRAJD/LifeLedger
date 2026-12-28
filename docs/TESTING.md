# Testing

The reviewed repository contains Flutter unit and widget tests. The local 2.31.0 development reconstruction with the separate Gold patch contains 47 test files. This is a count of files, not the number of passing tests.

## Commands

```bash
flutter pub get
flutter analyze
dart format --output=none --set-exit-if-changed lib test
flutter test
flutter test --coverage
flutter build apk --debug
```

Run the checks with a compatible SDK. The documentation preparation environment did not have Flutter or Android build tools, so no new test pass counts, coverage or APK status are reported.

## Regression checklist

| Area | Cases |
| --- | --- |
| Ledger | Empty state, positive/invalid amounts, transfers, add/edit/delete, recurring review, budget rollover, rounding |
| Migration | Fresh schema, upgrade from older schema, unchanged records and references |
| Receipts | Capture cancellation, OCR failure, manual correction, duplicate image and linked transaction |
| Backup | Wrong passphrase, corrupted payload, size limits, receipt conflict, rollback and actual restore |
| Privacy | App and module entry, lock/resume, cross-module search, notification content, exported files |
| Appearance | Fresh Gold/Light/Glass after separate patch, existing saved choices, large text, reduced motion, dark theme |
| Planner | Collision checks, missed deadlines, sparse history, approval before changes |
| CORTEX | Cold start, chronology, baseline comparison, missing data and explanation |
| UI | Narrow screens, keyboard, English and Tamil, screen reader and navigation |
| Android | Permissions denied, offline start, notification behaviour, signed in-place upgrade, Drive failure |
| Desktop | Separate Windows/Linux build and local data exchange |

Use synthetic records. Record device, OS, Flutter/Dart version, command, result and unresolved issues in each release report. Verify actual APK signature and build variant. Source review alone is insufficient for runtime or security claims.

## Documentation checks

Run `python3 scripts/check_docs.py` from the repository root. The documentation workflow checks relative Markdown link targets. It does not run Flutter tests, validate external links or certify the technical claims. Full application CI remains pending.
