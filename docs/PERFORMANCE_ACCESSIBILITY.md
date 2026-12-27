# Performance and accessibility

The V2.30 source shows a full ledger reload ordered by date and ID, with an existing date index. Measure before changing indexes or introducing pagination. The synthetic benchmark compares query plans and timings for full reload, first-page retrieval and monthly aggregation. It does not measure Dart object construction, disk I/O or device latency. No database migration is included.

Run `python3 scripts/benchmark_ledger.py --output /tmp/lifeledger-sqlite.json`. Use a disposable Android emulator or test phone with fictional records for all device checks. Do not clear a personal installation.

## Device baseline

Run `flutter devices`, then `flutter run --profile -d DEVICE_ID` on a supported physical Android device. Open Flutter DevTools using the URL printed by Flutter. Record startup to usable dashboard (five cold starts), frame build/raster timings during scrolling, memory before and after repeated navigation, and OCR and local ML elapsed time with fixed synthetic inputs. Record device, OS, version, dataset size and thermal conditions. Repeat under identical conditions after changes. Use Android Studio Energy Profiler or system battery tools where supported; do not infer battery life from CPU timing alone.

Run `flutter build apk --release --analyze-size --target-platform android-arm64` locally only if the current signing configuration is understood. Do not distribute the result. Compare like-for-like ABI and build mode.

## Accessibility checks

On a test installation, enable TalkBack and navigate dashboard, transactions, budgets, backup and settings. Verify meaningful names, roles, focus order and error announcements. Repeat in English and Tamil. Test system text scaling at default and maximum, reduced motion, light/dark/Gold and Liquid Glass backgrounds. Check text contrast against actual composited backgrounds (WCAG AA targets 4.5:1 normal text, 3:1 large text); check 48dp Android touch targets. Verify that color is not the only indicator of financial status. Record screen, reproduction steps and observed result. Do not use real receipts or financial records in captures.

## Optimization gate

Only change an index after measuring query and write costs on a representative database. Pagination must preserve totals, filters, ordering and exports. Cache invalidation must account for edits, deletion, restore and transfers. Do not remove animations or change user preferences globally to improve benchmark scores. OCR and ML optimizations must preserve correctness and uncertainty handling. Re-run Phase 4 regression tests and Phase 5 CI after each change.
