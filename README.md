# LifeLedger

**Personal finance, planning, study and everyday organisation in one offline-first application.**

[![License: Apache 2.0](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-Dart-blue)](https://flutter.dev)
[![Build status](https://img.shields.io/badge/Development-open--readiness-lightgrey)](https://github.com/VIKNESHRAJD/LifeLedger/tree/open-readiness)

![LifeLedger project graphic](docs/visuals/social-preview.png)

LifeLedger is a Flutter application for managing everyday records without requiring a separate account or paid server for each feature. It combines finance, planning, academic work and personal organisation with local storage and optional encrypted backups.

The primary target is Android. The project is maintained by [Vikneshraj D](https://github.com/VIKNESHRAJD).

## Project status

The source currently declares **2.38.0+55** in [pubspec.yaml](pubspec.yaml). Harmony reorganises the five main destinations and You settings; see [interface layout and acceptance](docs/HARMONY-INTERFACE.md). Voice Intelligence adds optional offline English and Tamil dictation on supported Android ARM64 devices; see [setup, model sources and limitations](docs/VOICE-INTELLIGENCE.md). Transportation has independent Sky Blue Glass, Starry Night Blue and Follow LifeLedger appearance options, with matching record editors. Midnight Glass, export and profile improvements remain in place. Responsive transport forms and vehicle records remain in place. The private account and subscription features remain in place. The 2.32.0 navigation, study access, transport and reporting improvements remain in place. A signed binary, physical-device acceptance and recovery review are required before public distribution.

## Screenshots

These images show the Android demonstration build. The normal application retains screenshot protection.

Library | Finance Studio | Dark appearance
:---: | :---: | :---:
![Library](docs/screenshots/library-overview.png) | ![Finance](docs/screenshots/finance-category-icons.png) | ![Appearance](docs/screenshots/appearance-dark.png)

[View the full gallery](docs/screenshots/README.md) · [Demonstration guide](docs/visuals/DEMO.md)

## Features

| Area | Capabilities |
| --- | --- |
| Today | Dashboard and daily review |
| Money | Income, expenses, accounts, transfers, budgets, savings goals and recurring entries |
| Private Accounts | Up to three manual bank snapshots with device biometrics, a separate passphrase and dedicated encrypted recovery |
| Subscriptions | Recharge, fibre and OTT renewal plans with explicit day/month durations and CSV export |
| Finance Studio | Cash flow, category totals, monthly comparisons and Excel exports |
| Receipts | Image import, OCR suggestions, duplicate review and manual correction |
| Atlas | Calendar and scheduling |
| Rhythm | Focus sessions and habit tracking |
| Scholar | Notes, tasks and study organisation |
| Academia | Academic workspace, syllabus, exam dates, flashcards, grades and projects |
| Moments | Personal journal |
| Selene | Optional cycle and wellness records and estimates |
| Meridian | Spending forecasts |
| Chronos | Adaptive planning |
| Cortex | Local analysis of focus, spending and habits |
| Aegis | Recovery tools |
| Continuum | Encrypted revision exchange |
| Appearance | Light and dark themes, palettes, glass-style surfaces and dashboard layouts |
| Backup | Encrypted archives and optional Google Drive backup |

### Finance and receipts

Amounts are stored as integer paise rather than floating-point currency. Transfers are separate from income and expenses. Receipt recognition provides suggestions that users must review before saving. Receipt references and duplicate checks help maintain consistent records.

### Planning and academic work

Tasks, calendars, focus sessions and habits support daily organisation. Scholar and Academia provide study-oriented tools. The academic workspace includes syllabus and exam organisation, grades, flashcards and projects.

### Local intelligence

CORTEX uses lightweight statistical and machine learning techniques on recorded history, including logistic and ridge regression, exponential smoothing and median-based analysis. Chronological evaluation against simple baselines is part of the design. These models do not require a remote LLM. Predictions are estimates, not guarantees, and general-population performance has not been established.

### Privacy and wellness

Selene is an optional personal logging tool. Its estimates are not medical advice or a reliable method of contraception. Personal records should not be shared in bug reports or screenshots.

## Architecture

```mermaid
flowchart TD
    UI[Flutter interface] --> S[Ledger and module services]
    S --> DB[SQLite and local repositories]
    S --> ML[Local analysis and reports]
    S --> AND[Android platform services]
    DB --> B[Selected encrypted archives]
    B --> F[Local export]
    B --> G[Optional Google Drive]
```

The ledger uses SQLite schema version 4. Module repositories have separate storage and recovery boundaries. Flutter widgets, ChangeNotifier and value notifiers manage UI state. Android platform services support authentication, reminders and file selection.

[Detailed architecture diagram](docs/visuals/ARCHITECTURE.md) · [Current source boundaries](docs/OPEN-PHASE13.md)

## Technology stack

| Component | Technology |
| --- | --- |
| Application | Flutter and Dart (SDK constraint ^3.14.0) |
| Local database | SQLite / sqflite |
| Android integration | Kotlin, Android SDK and Gradle |
| Encryption | cryptography, AES-256-GCM and PBKDF2-HMAC-SHA256 |
| Authentication | local_auth |
| OCR | Google ML Kit text recognition |
| Reports | excel |
| Optional cloud backup | Google Sign-In and Drive app-data API |
| Testing | flutter_test and GitHub Actions |

## Platforms

Android is the main development target. Windows and Linux companion work has limited scope and does not establish full feature parity. macOS is a development environment; native macOS and iOS releases are not currently planned.

The Windows/Linux companion can be generated on the matching native host.
It includes the local ledger, selected Chronos and Cortex tools, and manual
encrypted revision exchange. It does not include the Android biometric lock,
Google Drive integration, receipt capture or every personal module.

To check the shared source before preparing a desktop build:

```bash
python3 desktop/test_prepare_desktop.py
python3 desktop/prepare_desktop.py . --check --platform linux
python3 desktop/prepare_desktop.py . --check --platform windows
```

These checks do not establish native build success. See the
[platform setup and test instructions](docs/OPEN-PHASE12.md).

## Getting started

Install Flutter, Android SDK and a compatible Java toolchain. Check the SDK constraint in pubspec.yaml.

```bash
git clone https://github.com/VIKNESHRAJD/LifeLedger.git
cd LifeLedger
flutter doctor -v
flutter pub get
flutter analyze
flutter test
flutter run
```

To build a development APK:

```bash
flutter build apk --debug
```

The output is `build/app/outputs/flutter-apk/app-debug.apk`. A debug APK is not a production release. Do not replace an existing installation with a differently signed APK without verifying recovery first. Google Drive sign-in requires separate OAuth configuration.

## Security and privacy

The normal Android application uses screenshot protection and supports device authentication. Selected backup archives use AES-256-GCM with PBKDF2-HMAC-SHA256 (600,000 iterations). Google Drive integration uses the app-data scope rather than broad Drive access.

The ordinary financial and receipt databases are not application-encrypted at rest. App locking is not equivalent to database encryption. Security review is partial; no independent audit or OWASP compliance certification is claimed. Production signing remains a release blocker.

## Backup and recovery

Ledger archives cover finance and organiser records. Complete recovery bundles also include local receipt images and display preferences. Separate protected module archives require their own backups. The encrypted backup format has a 14 MiB plaintext limit; receipt archives have an 8 MiB image limit. Ledger and receipt databases are separate, so recovery across them is not fully atomic.

Keep an encrypted copy outside the device, retain its passphrase securely, and test restoration with fictional data on a spare installation. Google Drive backups are not automatic live cross-device synchronisation.

## Development history

- [Version changelogs](docs/changelogs/)
- [Historical release guides](docs/releases/)
- [UI/UX research notes](docs/ui-ux/)


| Version | Development focus |
| --- | --- |
| 1.1–1.5 | FieldNotes, finance, organisation, secure vault and Drive backup |
| 1.6–1.9 | Receipts, local intelligence, predictive analytics and personalisation |
| 2.0–2.4 | Complete edition, security, automation, reporting and Signal |
| 2.5–2.10 | Aperture, Desk, Relay, Bloom, Scholar and Moments |
| 2.12–2.17 | Luna, Horizon, Atlas, Rhythm, Nexus and Aura |
| 2.18–2.23 | Synapse, Lumen, Aether, Prism, Selene Elite and Meridian |
| 2.24–2.27 | Chronos, Aeon, Oracle, Sovereign and Academia |
| 2.28 | AEGIS recovery |
| 2.29 | CONTINUUM revision exchange |
| 2.30–2.30.1 | CHRONOS adaptive planning and maintenance |
| 2.31 | CORTEX local intelligence |

This is a development history, not a list of verified GitHub releases.

## OPEN readiness

| Phase | Scope |
| --- | --- |
| 1–3 | Repository documentation and Apache-2.0 licensing |
| 4 | Financial correctness and database integrity |
| 5 | Automated tests and continuous integration |
| 6 | Performance review |
| 7 | Visual documentation and screenshot gallery |
| 8 | Accessibility and isolated demonstration builds |
| 9 | Android release checks and partial security review |
| 10 | Backup verification and recovery improvements (local validation pending) |
| 11 | App relocking, Drive upload validation and sensitive notification privacy (local validation pending) |
| 12 | Windows/Linux companion generation, platform regression checks and independent native CI (native validation pending) |
| 13 | UI and ledger module boundaries, architecture checks and regression tests (Flutter validation pending) |
| 14 | Device acceptance protocol, fictional finance fixture and release evidence gate (device validation pending) |
| 15 | Release-candidate signing, artifact verification and distribution checklist (publication pending) |
| 16–18 | Beta feedback, distribution planning and contributor onboarding (acceptance pending) |
| 19–20 | Dependency monitoring and structural readiness review (release approval pending) |

## Testing

Run `flutter analyze` and `flutter test` before submitting changes. A local Phase 8 run reported 334 passing tests and no analysis issues. The separate demo APK was built and its package identity, debug status and absence of Internet permission were checked. These results apply to that run, not all future revisions.

[GitHub Actions](https://github.com/VIKNESHRAJD/LifeLedger/actions) · [Phase 8 notes](docs/OPEN-PHASE8.md) · [Phase 9 review](docs/SECURITY-REVIEW-OPEN9.md) · [Phase 10 recovery](docs/OPEN-PHASE10.md) · [Phase 11 security review](docs/OPEN-PHASE11.md) · [Phase 12 platform compatibility](docs/OPEN-PHASE12.md) · [Phase 13 architecture](docs/OPEN-PHASE13.md) · [Phase 14 acceptance](docs/OPEN-PHASE14.md) · [Phase 15 release preparation](docs/OPEN-PHASE15.md) · [Phases 19–20 maintenance and review](docs/OPEN-PHASE19-20.md)

## Limitations and roadmap

- Complete recovery is not atomic across every module.
- English and Tamil localisation is partial.
- OCR and predictions require user review.
- Desktop feature parity and device accessibility testing remain incomplete.
- Production signing, dependency advisory review and independent acceptance testing remain necessary.

## Contributing

Use fictional data when reporting a bug. Include the app version, platform, reproduction steps and expected behaviour. Do not attach private databases, credentials, personal screenshots or backup archives. Review the [contributor onboarding guide](docs/visuals/COMMUNITY.md) and open an [issue](https://github.com/VIKNESHRAJD/LifeLedger/issues) for ordinary bugs. Avoid public disclosure of sensitive vulnerability details; confirm a private reporting channel with the maintainer first.

## License

LifeLedger is licensed under the [Apache License 2.0](LICENSE). Third-party dependencies and assets retain their respective licenses.

Maintainer: [Vikneshraj D](https://github.com/VIKNESHRAJD)
