# LifeLedger 2.38.0 — release notes draft

LifeLedger is a local-first Flutter application for personal finance, planning,
notes, academic organisation and optional wellness tracking. CORTEX adds
local analysis of recorded spending, habits and focus sessions. OPEN readiness
work includes financial integrity tests, accessibility, documentation,
recovery and privacy improvements, and release validation.

## Included

- Income, expenses, accounts, transfers, budgets, recurring entries and reports.
- Finance Studio, receipt review, Excel/CSV export and local statistics.
- Organiser, Atlas, Rhythm, Scholar, Academia, Moments and Selene.
- Chronos adaptive planning, Cortex local analysis and selected encrypted
  archive/exchange tools including Aegis and Continuum.
- Light and dark themes, customizable palettes and glass-style surfaces.

## Changes in 2.38.0

- Harmony interface: consistent section headings, inset menu rows, icon sizes, spacing and wider-screen content bounds across the five main destinations.
- You: profiles, preferences, money and services, privacy, backup and recovery, and information. CSV/PDF/Excel are grouped without duplicating the ledger Excel action.
- Money: accessible accounts and reports group, monthly summary and responsive amount placement; feature finder, Library, Plan and Transport use aligned layouts.
- Original light/dark, glass, security, financial storage, and TinyASR settings remain unchanged. Device acceptance is pending; see [Harmony interface](HARMONY-INTERFACE.md).

## Retained from 2.37.0

- Voice Intelligence: English and Tamil dictation with optional local model downloads, foreground-only recording and editable results.
- Auto uses one recognised language per recording. Spoken numbers and code-switching require manual review.
- Ledger suggestions are never saved automatically. No new financial or personal-data storage schema.
- The native engine is supported on ARM64 Android only in this phase. See [voice documentation](VOICE-INTELLIGENCE.md); actual recognition, performance and release acceptance are unverified until device testing.

## Retained from 2.36.0

- Independent Transportation appearance menu: Follow LifeLedger, Sky Blue Glass and Starry Night Blue.
- Blue glass-style dashboard and matching forms with static stars in dark mode, solid high-contrast fallback and local preference persistence.
- No transport data migration or change to fares, vehicle records, reminders or exports.

## Retained from 2.35.0

- Midnight Glass improves blue surfaces and outlines while keeping dark canvas black.
- PDF summary comparison bars use a common scale; categories show coloured bars and percentages.
- Excel preserves numeric values and existing columns; debit and credit are appended. CSV retains separate columns with consistent CRLF records.
- Settings groups export shortcuts and labels optional profiles; Academia security settings are accessible while locked, without opening private records.
- Acceptance on physical Android devices is still required. Native desktop build and runtime acceptance are separate.

## Retained from 2.34.0

- Grouped, accessible transportation forms with vehicle-linked fuel and maintenance logs.
- Calendar filters, upcoming agenda, monthly cost summaries and private local CSV export.
- Existing Organiser records stay in place. Costs represent recorded/planned transport amounts, not bank or ledger transactions; no live transit feed or dedicated notifications.
- Physical-device acceptance is required; see the [2.34 acceptance addendum](uat/V2.34-ADDENDUM.md).

## Retained from 2.33.0

- Private account snapshot editing, removal, date selection and separate encrypted backup verification and restore.
- A dedicated subscription workspace with mobile/fibre providers, OTT names, day/month renewal cycles and CSV export.
- Explicit renewal confirmation; existing one-time bills remain unchanged until edited. No payment is recorded by renewal.

## Retained from 2.32.0

- Direct Academia access, Home navigation and clearer planner labels.
- Optional second profile card sharing the existing ledger.
- Private account snapshots, separate from the main ledger totals.
- Travel and subscription records stored alongside Organiser records.
- Midnight glass palette and updated PDF, Excel and CSV presentation.

The private account book uses a separate passphrase and platform biometrics.
It has a dedicated encrypted archive export, verification and restore workflow. Its data is not included in the complete backup workflow. Other enrolled biometric modalities may be accepted by Android. Profiles do not
isolate their data. Travel reminders and subscription renewals are dated
agenda items, without automatic billing or dedicated notification scheduling.
The new behaviour requires physical-device acceptance and recovery review; see the [2.33 acceptance addendum](uat/V2.33-ADDENDUM.md).

## Distribution scope

Android direct-distribution candidate only. Windows and Linux limited companion
source exists, but this Android package does not include desktop binaries.
macOS and iOS are not release targets. No Play Store listing is implied.

## Limitations

Predictions are estimates, not guarantees. Selene is not a diagnostic tool
or reliable contraception method. Local financial and receipt databases are
not application-encrypted at rest. Some module recovery is separate and
complete recovery across stores is not atomic. OCR suggestions require review.
English/Tamil localization is partial. Google Drive depends on valid OAuth
configuration and is not automatic live synchronization.

## Installation and integrity

Verify the APK SHA-256 against the checksum file from the trusted release
channel and confirm the app's expected signing identity. A prior build signed
with a different key cannot normally be updated in place. Do not uninstall an
installation containing personal data to force the update; first establish
verified recovery on an isolated test installation.

The source is Apache-2.0; third-party licenses and notices retain their own
terms. Review the license inventory and actual included native dependencies.

## Publication review

This is a draft, not an announcement. Before publishing, the maintainer must
review the final artifact, independently approved signing certificate,
actual acceptance runs, CI, dependency advisories, license notices, and
unresolved issues. Do not claim independent audits, device adoption or any
specific test result unless confirmed for this exact candidate.
