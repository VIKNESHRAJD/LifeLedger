# LifeLedger

LifeLedger is a personal finance and organisation app built with Flutter. I am developing it around a simple idea: keep everyday records on the device, make them useful through analysis, and let the user decide when to back them up.

The main focus is Android. Finance, planning and study tools share the same application, so they can be used without maintaining a separate account or server for every feature.

## Project status

The source on GitHub was at **2.27.0 (SOVEREIGN / ACADEMIA)** when this documentation was prepared on 27 December 2026. Later development packages extend it through **2.31.0 (CORTEX)** and a separate Gold appearance patch. Those packages need to be integrated and validated before the newer version is published here. The current checkout's [pubspec.yaml](pubspec.yaml) is the authority for its build version.

See the [changelog](CHANGELOG.md) for the development history and [roadmap](ROADMAP.md) for remaining work.

## What the app does

| Area | Features in the source through 2.27.0 |
| --- | --- |
| Money | Income, expenses, multiple accounts, transfers, monthly budgets, savings goals and recurring expense review |
| Reports | Cash flow, spending by category, monthly comparisons, Excel export and report preparation |
| Receipts | Image capture or import, OCR suggestions, duplicate review and manual correction |
| Planning | Calendar, tasks, bills, focus sessions, habits and adaptive planning |
| Library | Scholar notes and tasks, Moments diary, linked personal records and local search |
| Academia | Separate encrypted academic workspace, syllabus, exam dates, flashcards, grades and projects |
| Selene | Optional cycle and wellness logs, history and estimates based on recorded cycles |
| Appearance | Light and dark modes, colour palettes, glass-style surfaces and dashboard layouts |
| Privacy and backups | Device authentication options, encrypted export and optional Google Drive archive backup |

Later development adds AEGIS recovery tools, CONTINUUM revision exchange, the CHRONOS adaptive planner and CORTEX's lightweight local models. Details are in [the changelog](CHANGELOG.md) and [intelligence notes](docs/MACHINE_LEARNING.md).

## Platforms

- **Android:** main application and primary development target.
- **Windows and Linux:** limited desktop companion (manual generation in later development packages). Full mobile feature parity is pending.
- macOS is used for development. A native macOS or iOS release is not part of the current plan.

## Getting started

Install Flutter with a Dart SDK compatible with the constraint in pubspec.yaml, Android SDK and a compatible Java toolchain. Use `flutter doctor -v` to check the local environment.

```bash
git clone https://github.com/VIKNESHRAJD/LifeLedger.git
cd LifeLedger
flutter pub get
flutter analyze
flutter test
flutter run
```

For a debug APK, run `flutter build apk --debug`. Google Drive sign-in requires separate OAuth setup. For configuration, signing and updating an existing installation, see [development and installation](docs/DEVELOPMENT.md).

## How it works

The application uses SQLite for ledger records and separate local repositories for personal tools. UI state is managed with Flutter widgets, ChangeNotifier and value notifiers. Reports and scheduling use recorded data. Selected backup archives are encrypted before export.

```mermaid
flowchart TD
  A[Flutter screens] --> B[Ledger and module services]
  B --> C[SQLite and local files]
  B --> D[Reports and local analysis]
  B --> E[Android platform services]
  C --> F[Encrypted archive]
  F --> G[Optional Google Drive]
```

See [architecture and database](docs/ARCHITECTURE.md), [privacy](PRIVACY.md) and [backup notes](docs/BACKUP_RESTORE.md).

## Limitations

- The financial database and ordinary receipt files are not encrypted by the application at rest. An app lock and encrypted export do not imply whole-device encryption.
- Backup coverage differs by archive type. Back up each relevant module before an update.
- Forecasts are estimates based on recorded history. Health-related estimates are not medical guidance.
- Google Drive archives do not provide automatic live cross-device synchronisation.
- The newer development packages still need full Flutter, device and platform validation before publication.
- English and Tamil support is partial. OCR results require manual review.

## Contributing

The [contribution guide](CONTRIBUTING.md) describes how to report bugs and test changes with fictional records. See [security reporting](SECURITY.md) for sensitive issues. I welcome practical feedback on installation, accessibility, accuracy and reliability.

## License and acknowledgements

A project-level open-source license has not yet been selected. Public source availability does not itself grant redistribution rights. Third-party components keep their own licenses. See [dependency notes](THIRD_PARTY_NOTICES.md).

Maintainer: [Vikneshraj D](https://github.com/VIKNESHRAJD).

<!-- lifeledger-open-phase7:start -->
## Visual overview

![LifeLedger project graphic](docs/visuals/social-preview.png)

See the [architecture diagram](docs/visuals/ARCHITECTURE.md), [demonstration guide](docs/visuals/DEMO.md) and [contributor onboarding](docs/visuals/COMMUNITY.md).
<!-- lifeledger-open-phase7:end -->

## Screenshots

LifeLedger Demo on Android

Library | Finance Studio | Appearance
:---: | :---: | :---:
![Library](docs/screenshots/library-overview.png) | ![Category icons](docs/screenshots/finance-category-icons.png) | ![Dark appearance](docs/screenshots/appearance-dark.png)

[View all 10 demo screenshots](docs/screenshots/README.md)

