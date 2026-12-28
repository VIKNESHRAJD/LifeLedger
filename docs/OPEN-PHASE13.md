# OPEN Phase 13 — Architecture and maintainability

This refactor separates the app entry point, UI sections, ledger models and
backup validation. It keeps the existing app version, public Dart entry points,
SQLite version 4, backup versions 1–3, Android signing and dependency versions.
It is not a new app release or a database migration.

## Current boundaries

```mermaid
flowchart TD
    Main[main.dart: session, theme and lifecycle] --> Shell[app_shell.dart: navigation and workflows]
    Shell --> UI[ledger_widgets / ledger_dialogs / ledger_brand]
    Shell --> Store[ledger_data.dart: LedgerStore]
    Shell --> Services[Existing reports, backups and module services]
    Store --> Models[ledger_models.dart: records, totals and validation]
    Store --> Snapshot[ledger_snapshot.dart: archive codec]
    Snapshot --> Models
    Store --> SQLite[(SQLite schema v4)]
    Services --> Store
    Desktop[Windows / Linux companion] --> Store
```

The first four UI files are Dart library parts, not separately importable
components. They retain the original imports and public widget names to avoid
widespread navigation changes. Later changes can turn individual components
into independently imported libraries with narrower dependencies.

| File | Responsibility |
| --- | --- |
| `lib/main.dart` | App startup, theme, app lock lifecycle and shared formatting |
| `lib/app_shell.dart` | Navigation, monthly views, actions and settings |
| `lib/ledger_brand.dart` | Brand mark and opening screen |
| `lib/ledger_widgets.dart` | Monthly summaries, chart widgets and transaction rows |
| `lib/ledger_dialogs.dart` | Entry editor and backup passphrase dialog |
| `lib/ledger_models.dart` | Entry records, paise parsing, totals, search and edit validation |
| `lib/ledger_snapshot.dart` | Backup representation and validation |
| `lib/ledger_data.dart` | SQLite schema, transactions and change notification |

Existing imports of ledger_data.dart continue to expose the public models.
New domain code can import ledger_models.dart directly, avoiding a dependency
on LedgerStore. The models still use Flutter foundation for map equality.
Archive validation depends on the ledger, finance and organiser model types,
not on an open database. The shared desktop generator follows these imports.

## Implementation notes

- The LedgerStore class body is moved without changing its SQL and transactions.
- Snapshot encoding, supported versions and receipt identity checks use the
  existing implementations. No stored keys, filenames or schema versions change.
- Transaction search uses a named function with the same case-insensitive
  title/category matching, type filter and ordering as the previous UI code.
- The demo generator rewrites the app title and the separate app bar part in
  the disposable copy. It retains the existing secure-window and manifest
  controls. Do not use a demo build for real records.
- The update adds a static architecture check to the existing CI workflow.

This is deliberately an incremental refactor. The shell still owns UI
orchestration; further service extraction, cancellation/error handling and
platform abstractions need targeted tests before changing behaviour.

## Local verification

Run from the source checkout:

```bash
python3 scripts/check_architecture.py
python3 scripts/check_ledger_sqlite.py
python3 desktop/test_prepare_desktop.py
python3 desktop/prepare_desktop.py . --check --platform linux
python3 desktop/prepare_desktop.py . --check --platform windows
dart format lib/main.dart lib/app_shell.dart lib/ledger_brand.dart lib/ledger_widgets.dart lib/ledger_dialogs.dart lib/ledger_data.dart lib/ledger_models.dart lib/ledger_snapshot.dart test/open_architecture_test.dart
flutter analyze
flutter test
```

The architecture checks inspect library parts, imports, facade exports and
demo title replacement. The existing Python schema tests exercise real SQLite
in memory but do not execute the Dart repository. The new Flutter tests cover
model compatibility, historical backup formats, transaction search and receipt
edit protection. Native Flutter tests and builds must pass on the maintainer's
environment or CI before marking Phase 13 validated.

Use fictional transactions to check navigation, search, month totals, entry
editing, encrypted export/restore and locking. Do not import production data
into the desktop or demo test installation.

## Repository readiness

The CI workflow already expects scripts/check_docs.py and
THIRD_PARTY_NOTICES.md. During the Phase 13 source inspection, neither file was
available on the open-readiness branch through the GitHub contents API. The
maintainer should review and commit the previously prepared local files if
present; if absent, restore or recreate them before reporting CI readiness.
Do not publish an unverified third-party license inventory as a completed legal
review.

Phase 14 should focus on acceptance testing rather than adding more modules.
