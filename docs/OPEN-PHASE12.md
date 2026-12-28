# OPEN Phase 12 — Platform compatibility

The Android application remains the primary project. Windows and Linux use a
separate generated Flutter companion. macOS is a development host, not a
LifeLedger release target; no macOS or iOS runner is generated.

## Scope

| Feature | Android source | Windows/Linux companion |
| --- | --- | --- |
| Ledger | Existing application | Account creation, selection, income, expenses and balance |
| Chronos / Cortex | Existing modules | Shared scheduling and local analysis subset |
| Continuum | Existing exchange tools | Manual encrypted revision exchange |
| Receipt attachments, biometric locks and Google Drive | Existing Android integrations | Not included |
| Notifications, Selene, Scholar and Academia | Existing modules | Not included in this companion |

The Windows/Linux builds and device behaviour are not yet verified. The desktop
ledger uses SQLite through sqflite_common_ffi. It stores its database in the
platform application support directory, under continuum-ledger/lifeledger_v1.db.
The ledger's local database is not encrypted by this change. Do not treat OS
account isolation as equivalent to the Android security controls.

## Source and dependencies

- `desktop/prepare_desktop.py`: computes the import closure of the shared modules
  and desktop adapters, resolves reviewed direct packages, and generates only the
  selected native platform in a separate new directory.
- `desktop/templates/`: desktop entry point, document picker, and adapters.
  Template extensions keep these files outside the Android Dart analyzer.
- `desktop/tests/`: desktop-specific SQLite and document safety tests.
- `desktop/test_prepare_desktop.py`: read-only Python regression checks.
- `.github/workflows/open-platforms.yml`: independent Linux and Windows jobs
  for analysis, tests and debug builds. The existing Android CI is unchanged.

The generator pins the shared direct dependencies to the Android lockfile and
pins the two desktop-only packages: file_selector 1.1.0 and
sqflite_common_ffi 2.4.8. The generated project resolves its own transitive
dependencies; the Android lockfile is not copied as a desktop lockfile.
Review the generated lockfile, dependency notices and advisories before any
desktop distribution.

The generator rejects unreviewed imports instead of copying all mobile code.
Existing destinations and paths inside the Android project are rejected. No
Android data, signing configuration, OAuth credentials or build output is
copied. If generation fails, inspect the new directory and choose a new path
for another attempt.

File import is bounded to 20 MiB and rejects invalid UTF-8. The document
export path requires a new filename rather than silently replacing a file.
An interrupted write may leave a partial file; verify the result before
discarding any earlier backup. Manual revision exchange is not automatic
cross-device synchronisation.

## Validation

Run in the source checkout on any development host with Python 3:

```bash
python3 desktop/test_prepare_desktop.py
python3 desktop/prepare_desktop.py . --check --platform linux
python3 desktop/prepare_desktop.py . --check --platform windows
flutter analyze
flutter test
```

The read-only check verifies import closure and lockfile inputs. It does not
compile the code, test the file picker, or validate OS behaviour.

### Linux

Install Flutter and the Linux desktop prerequisites for your distribution.
On supported Ubuntu/Debian-based systems, the following is a starting point:

```bash
sudo apt-get update
sudo apt-get install clang cmake ninja-build pkg-config libgtk-3-dev libstdc++-12-dev libsqlite3-dev
flutter doctor -v
flutter devices
python3 desktop/prepare_desktop.py . "$HOME/Projects/LifeLedger-Desktop" --platform linux
cd "$HOME/Projects/LifeLedger-Desktop"
flutter build linux --debug
flutter run -d linux
```

### Windows

Install Flutter and Visual Studio with the Desktop development with C++
workload. Run from the source checkout in PowerShell:

```powershell
flutter doctor -v
flutter devices
py desktop/prepare_desktop.py . "$HOME/Projects/LifeLedger-Desktop" --platform windows
Set-Location "$HOME/Projects/LifeLedger-Desktop"
flutter build windows --debug
flutter run -d windows
```

The generated projects must be built on their respective native hosts. Use a
fresh test profile with fictional records. If you have an older companion
installation, make a separate verified backup before testing against that
profile; the generator does not migrate or validate existing database files.

## Manual acceptance checks

- Add two accounts and record a small income and expense in different accounts.
  Verify category, account and exact two-decimal amounts after restarting.
- Try a cancelled file picker, a malformed file and an existing export path.
  Verify that existing files are not replaced.
- Import and export a fictional encrypted revision, including a conflict case.
  Compare the before/after ledger, and test a wrong password.
- Try a narrow window, keyboard navigation and OS text scaling.
- Test non-ASCII filenames and paths, offline operation and repeated launches.
- Verify the Android application still starts and its existing data is intact.

Record the operating system, Flutter version, commit SHA, actual result and
any failure in the issue tracker. Do not mark a platform supported solely
because a source check passes.

## References

- Flutter Linux setup: https://docs.flutter.dev/platform-integration/linux/setup
- Flutter Windows setup: https://docs.flutter.dev/platform-integration/windows/setup
- SQLite FFI: https://pub.dev/packages/sqflite_common_ffi
- Native file picker: https://pub.dev/packages/file_selector
- Dart exclusive file creation: https://api.dart.dev/dart-io/File/create.html
