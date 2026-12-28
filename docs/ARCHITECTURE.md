# Architecture

LifeLedger is a Flutter application in which most personal tools have their own model, screen and repository. `lib/main.dart` contains the application shell, startup and finance flows. `nexus_shell.dart` and `lumen_navigation.dart` group the main destinations and route users to modules.

## Main layers

| Area | Source |
| --- | --- |
| Navigation and application state | main.dart, nexus_shell.dart, lumen_navigation.dart |
| Ledger and persistence | ledger_data.dart, finance_models.dart, organiser_models.dart |
| Finance | finance_page.dart, finance_studio_page.dart, category_plan.dart, report_engine.dart, meridian_model.dart |
| Personal modules | scholar_store.dart, moments_store.dart, horizon_store.dart, luna_store.dart, nexus_model.dart |
| Academic workspace | academia_model.dart, academia_store.dart, academia_page.dart |
| Analytics and planner | predictive_engine.dart, rhythm_model.dart, oracle_model.dart, aeon_model.dart |
| Backups | backup_crypto.dart, complete_backup.dart, drive_backup.dart, sync_policy.dart |
| UI preferences | atlas_appearance.dart, prism_style.dart, personalisation.dart |

Later development adds aegis_store.dart, continuum_model.dart, chronos_adaptive_model.dart and cortex_model.dart. These files should be inspected after applying the corresponding development packages.

The main ledger uses ChangeNotifier; appearance uses value notifiers; many modules own their state in stateful widgets. Android platform channels provide native picker, notification and privacy-related functions.

## Ledger schema

`LedgerStore` opens `lifeledger_v1.db` with schema version 4, enables foreign keys and upgrades earlier versions incrementally. The application's release version is independent of the database schema number.

```mermaid
erDiagram
  ACCOUNTS ||--o{ ENTRIES : contains
  ACCOUNTS ||--o{ TRANSFERS : source
  ACCOUNTS ||--o{ TRANSFERS : destination
  ACCOUNTS ||--o{ RULES : references
  ACCOUNTS {
    string id PK
    string name
    string kind
    int opening
  }
  ENTRIES {
    int id PK
    string account_id FK
    int paise
    string date
    string category
    int income
    string receipt_ref
  }
  TRANSFERS {
    string id PK
    string source FK
    string destination FK
    int paise
    string date
  }
```

Budgets use month and category as a compound key. Savings goals use their own identifiers and integer amounts. Other tables hold recurring rules, custom categories, organiser payloads and preferences. Schema v4 adds a nullable receipt reference and a unique index for non-null references. Receipt data lives separately; the reference is not a cross-database foreign key.

## Monetary calculations

Money is stored as integer paise in ledger entries and account amounts. Aggregate totals separate income and expense. Net is income minus expense. Account transfers affect account balances and should not increase income or expense totals. A transfer uses separate source and destination account references. Review goal progress and recurring entries through their owning models.

Keep calculations in integer units as long as possible. Display formatting and ratios may use decimal calculations. Tests should cover rounding, transfers, duplicate receipts, partial periods, empty records and updates. No migration of money storage is proposed in this documentation change.

## Module storage

Many tools keep independent application-support files. The ordinary ledger database, receipt storage and unprotected module files must be treated as sensitive. Academia uses a separate encrypted archive. Scholar supports selected-note encryption, Moments encrypts its journal file on Android, and Selene uses Android-side protected storage. Legacy vault code is retained for compatibility; its earlier regular document-vault workflow was removed during receipt repair.

This separation supports gradual development but means whole-app restoration is not a single atomic database transaction. See [backup and restoration](BACKUP_RESTORE.md).
