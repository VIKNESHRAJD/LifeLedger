# Changelog

This is the version index for LifeLedger. The original per-version notes remain in the repository. Entries describe development changes, not proof of publication or successful device testing.

## Development releases

### 2.38.0 — Build 55 · Harmony

- Consistent responsive main navigation, shared inset menu rows, grouped You settings, compact profile controls and a single export submenu.
- Money moves crowded toolbar actions into a labelled tools page, with monthly totals and responsive transaction amounts. Existing transaction edit/delete, auth and export callbacks remain.
- Library and Plan retain their modules; aligned feature rows and equal-height wide grids, direct Academia access and transport controls.
- Existing themes, transport-specific light/dark appearance, model download, offline voice, backups and data formats are retained. Physical visual and functional acceptance remains required.

### 2.37.0 — Build 54

- Voice Intelligence: optional, checksum-verified Telegram TinyASR English and Tamil models and local language selection on ARM64 Android.
- Foreground microphone capture, stop-to-transcribe, editable transcript and explicit ledger review. No automatic posting or cloud recognition.
- No changes to existing record schemas, transport appearance or signing configuration. Native build and physical recognition require verification.

### 2.36.0 — Build 53

- Transportation-specific appearance inspired by Selene's local glass surfaces, with sky-blue light mode, starry deep-blue dark mode and a Follow LifeLedger option.
- The palette is saved locally, independently of existing transport, finance and Selene records. Record editors follow the selected mode.
- Static stars and translucent glass-style panels; high-contrast mode uses solid surfaces. Existing responsive forms and free fares remain unchanged.

### 2.35.0 — Build 52

- Deeper Midnight Glass blue surfaces and outlines; existing light mode remains available.
- Summary PDF comparison bars, eight category colours and category percentages; Excel debit and credit columns and distinct transaction colours.
- Separate PDF/Excel, full ledger Excel and CSV shortcuts; consistent CSV line endings.
- Clearly labelled optional profiles and Academia security controls. Existing encrypted archives, passphrase requirements and signing identity remain unchanged.
- Desktop generator and regression tests; physical device acceptance remains required.

### 2.34.0 — Build 51

- Responsive Transport dashboard and scrollable, grouped Bus and Train editors.
- Vehicle profiles, fuel/charging records, optional distance and efficiency, maintenance and dated reminders.
- Calendar date and type filtering, upcoming agenda, edit/reuse/completion controls and explicit deletion.
- Integer-paise transport totals by month and vehicle, and CSV export with spreadsheet formula escaping.
- Existing ride records remain in Organiser; no database migration or automatic ledger posting. See [device acceptance addendum](docs/uat/V2.34-ADDENDUM.md).

### 2.33.0 — Build 50

- Private account cards, due-date selection, explicit removal and validated integer-paise records.
- Separate encrypted private account export, verification and confirmed restore. The existing book format is retained.
- Dedicated subscription workspace for mobile recharge, fibre and OTT plans, with provider selection, day/month renewal cycles, due filters and CSV export.
- Explicit renewal confirmation with month-end anchors; existing one-time subscription bills remain unchanged until edited.

The ordinary ledger and receipt storage are unchanged. Private account backups remain separate from complete recovery. Subscription renewals are planning records, not automatic payments. See [device acceptance addendum](docs/uat/V2.33-ADDENDUM.md).

### 2.32.0 — Build 49

- Home navigation and direct Academia access.
- Simpler planner labels, a second optional profile card and a security shortcut.
- Local travel and subscription plans integrated with the Organiser agenda.
- Private account snapshots with a separate passphrase and device biometrics.
- Midnight glass appearance and updated financial export layouts.

Private account snapshots have no backup/recovery integration yet. Profiles share the ledger. Subscription records do not automatically renew. Release signing and acceptance remain separate steps.

### Previous source history

The 2.31.0+48 baseline is commit `2378a81`. The following entries describe development history.

| Version | Changes |
| --- | --- |
| 2.31.0 — CORTEX | Local logistic and ridge regression, spending smoothing, unusual-spending review and chronological backtests. Suggestions retain explanations and require approval before scheduling. |
| 2.30.1 — CHRONOS refinement | Correct local-time greetings, refresh on resume and date changes, remove stale version labels, and centralise release information in About. |
| 2.30.0 — CHRONOS | Adaptive planning, routine and workload summaries, exam preparation, postponement tracking and optional session alerts. |
| 2.29.0 — CONTINUUM | Encrypted revision exchange, checkpoint verification, limited conflict handling and separate Windows/Linux companion generation. |
| 2.28.0 — AEGIS | Portable encrypted journal/notebook archives, recovery keys, rollback checks and launcher-level module authentication preferences. |

A separate appearance patch for 2.31.0 sets Gold, light mode and glass on for new installations; saved appearance choices should be preserved. No additional version number was assigned to this patch.

## Earlier source history

| Version | Main changes |
| --- | --- |
| [2.27.0 — SOVEREIGN / ACADEMIA](docs/changelogs/CHANGELOG-v2.27.0.md) | Encrypted academic workspace, semesters, subjects, revision, grades and research records. |
| [2.26.0 — ORACLE](docs/changelogs/CHANGELOG-v2.26.0.md) | Adaptive seven-day planning, conflict checks and explicit approval. |
| [2.25.0 — AEON](docs/changelogs/CHANGELOG-v2.25.0.md) | Activity insights across focus, habits, goals and finances. |
| [2.24.0 — CHRONOS](docs/changelogs/CHANGELOG-v2.24.0.md) | Focus timer, free-window detection and study scheduling suggestions. |
| [2.23.0 — MERIDIAN](docs/changelogs/CHANGELOG-v2.23.0.md) | Spending estimates, recurring candidates, budget rollover and statements. |
| [2.22.0 — SELENE ELITE](docs/changelogs/CHANGELOG-v2.22.0.md) | Cycle estimates, monthly reports, optional reminders and access lock. |
| [2.21.1 — PRISM hotfix](docs/changelogs/CHANGELOG-v2.21.1.md) | Compilation and reorder fixes; upgrade path from Aether. |
| [2.21.0 — PRISM](docs/changelogs/CHANGELOG-v2.21.0.md) | Dashboard customisation, glass finishes, palettes, typography and haptics. |
| 2.20.0 — AETHER | Custom categories, monthly category limits, encrypted Android diary and selected notes, and cycle phase education. Source package notes reviewed. |
| [2.19.0 — LUMEN](docs/changelogs/CHANGELOG-v2.19.0.md) | Feature finder, grouped navigation and dashboard refinement. |
| [2.18.0 — SYNAPSE](docs/changelogs/CHANGELOG-v2.18.0.md) | Local suggestions based on recorded tasks, notes and progress. |
| [2.17.1 — SELENE GLASS](docs/changelogs/CHANGELOG-v2.17.1.md) | Independent rose themes, wellness logs and history-based cycle estimates. |
| [2.17.0 — AURA](docs/changelogs/CHANGELOG-v2.17.0.md) | Local assistant, shorter navigation and expanded palettes. |
| [2.16.0 — NEXUS](docs/changelogs/CHANGELOG-v2.16.0.md) | Five-tab shell and linked personal records. |
| [2.15.0 — RHYTHM](docs/changelogs/CHANGELOG-v2.15.0.md) | Focus history and heuristic scheduling suggestions. |
| [2.14.0 — ATLAS](docs/changelogs/CHANGELOG-v2.14.0.md) | Unified calendar and agenda. |
| [2.13.0 — HORIZON](docs/changelogs/CHANGELOG-v2.13.0.md) | Goals, habits, vision board; LUNA renamed SELENE. |
| [2.12.0 — LUNA](docs/changelogs/CHANGELOG-v2.12.0.md) | Optional cycle tracking and history. |
| [2.10.0 — MOMENTS](docs/changelogs/CHANGELOG-v2.10.0.md) | Diary, mood, memories and timeline. |
| [2.9.0 — SCHOLAR](docs/changelogs/CHANGELOG-v2.9.0.md) | Notes and tasks workspace, themes and light/dark modes. |
| [2.8.0 — BLOOM](docs/changelogs/CHANGELOG-v2.8.0.md) | Personal profile, daily dashboard and appearance changes. |
| [2.7.0 — RELAY](docs/changelogs/CHANGELOG-v2.7.0.md) | Manual encrypted revision exchange. |
| 2.6.0 — DESK | Desktop workspace development, recorded in earlier project archive history. |
| [2.5.0 — APERTURE](docs/changelogs/CHANGELOG-v2.5.0.md) | Neutral appearance and mixed Tamil/English OCR option. |
| [2.4.0 — SIGNAL](docs/changelogs/CHANGELOG-v2.4.0.md) | Local conversational assistant and structured follow-ups. |
| [2.3.1 — NOCTURNE](docs/changelogs/CHANGELOG-v2.3.1.md) | Light/dark appearance and dashboard hierarchy. |
| [2.3.0 — Reporting Studio](docs/changelogs/CHANGELOG-v2.3.0.md) | Financial analysis and improved navigation. |
| [2.2.0 — Background Automation](docs/changelogs/CHANGELOG-v2.2.0.md) | Grouped reminders and due-record review. |
| [2.1.0 — Advanced Security](docs/changelogs/CHANGELOG-v2.1.0.md) | Privacy diagnostics and hardened backup parsing. |
| [2.0.1 — Stability and Drive fix](docs/changelogs/CHANGELOG-v2.0.1.md) | Google sign-in and Drive error handling. |
| [2.0.0 — Complete Edition](docs/changelogs/CHANGELOG-v2.0.0.md) | Encrypted recovery bundle and receipt integrity checks. |
| [1.9.0 — Personalisation](docs/changelogs/CHANGELOG-v1.9.0.md) | Profile, partial English/Tamil support and appearance settings. |
| [1.8.0 — Predictive Analytics](docs/changelogs/CHANGELOG-v1.8.0.md) | Historical financial estimates and error reporting. |
| [1.7.0 — Personal Intelligence](docs/changelogs/CHANGELOG-v1.7.0.md) | Local assistant and explicit expense draft review. |
| [1.6.1 / 1.7.1 — Receipt repair](docs/changelogs/CHANGELOG-receipt-fix.md) | Independent receipt storage and manual OCR correction. |
| [1.6.0 — Receipt Intelligence](docs/changelogs/CHANGELOG-v1.6.0.md) | Receipt capture, text recognition and duplicate detection. |
| [1.5.0 — Google Drive Automation](docs/changelogs/CHANGELOG-v1.5.0.md) | Optional encrypted archive upload and recovery. |
| [1.4.0 — Secure Vault](docs/changelogs/CHANGELOG-v1.4.0.md) | Encrypted document import and device security; later receipt repair removed its regular UI entry point. |
| [1.3.0 — Personal Organisation](docs/changelogs/CHANGELOG-v1.3.0.md) | Calendar, tasks, bill reminders and renewals. |
| 1.2.0 — Financial Intelligence | Earlier financial analysis and budgeting development. |
| 1.1.0 — FieldNotes | Earlier interface development, recorded in project archive history. |

No verified 2.11.0 notes were located. Missing versions are left undocumented rather than inferred.

See [ROADMAP.md](ROADMAP.md) for work not yet completed.
