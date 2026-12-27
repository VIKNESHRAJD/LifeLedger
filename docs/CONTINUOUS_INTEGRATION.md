# Continuous integration

The OPEN workflow checks pull requests and pushes to main and open-readiness. It uses read-only repository permissions and does not need signing secrets. Debug APKs are temporary CI artifacts, not production releases. Use synthetic test data only.

## Local checks

Run from the project root after installing the documentation, license and Phase 4 updates:

```sh
python3 scripts/open_checks.py preflight
python3 scripts/check_docs.py
python3 scripts/check_ledger_sqlite.py
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --coverage
python3 scripts/open_checks.py coverage
python3 scripts/open_checks.py licenses
flutter build apk --debug
python3 scripts/open_checks.py apk
```

Flutter 3.50.1 and Java 17 are the proposed CI toolchain; verify SDK availability and Gradle compatibility on the first run. Formatting is a strict gate and may expose existing formatting debt. Coverage is reported without an arbitrary threshold until a baseline is established. The license inventory records notice filenames and hashes, not a legal compatibility verdict. Review missing notices, native Android dependencies and bundled assets separately. The limited secret scan checks tracked filenames and selected token patterns, skips files over 5 MB and does not scan Git history. Use a dedicated history scanner and manual review before publishing. Generated inventories and coverage should not be committed.

## Release checklist

- All CI jobs pass on the intended commit.
- Dependency and asset rights reviewed; third-party notices complete.
- History secret audit completed; exposed credentials rotated if necessary.
- Upgrade, migration, backup and restore tested on Android with fictional records.
- Existing signing identity and package identifier preserved.
- Version, changelog and release notes reviewed; production signing and publication approved separately.

CI does not establish device-level correctness, security certification or release approval. Enable required status checks in GitHub branch protection only after the first successful run.
