# Application architecture

![Application architecture: Flutter screens route to ledger and personal modules; the ledger writes SQLite and supports reports and encrypted archive export; personal modules use independent local storage.](architecture.png)

The PNG records the source at version 2.27.0+43, inspected on 28 December 2026. It is a historical simplified dependency and data-flow view. The current Phase 13 source boundaries are shown in the [updated architecture diagram](../OPEN-PHASE13.md).

| Component | Source to inspect |
| --- | --- |
| Application entry and shell | `lib/main.dart`, `lib/app_shell.dart`, `lib/nexus_shell.dart`, `lib/lumen_navigation.dart` |
| UI library parts | `lib/ledger_brand.dart`, `lib/ledger_widgets.dart`, `lib/ledger_dialogs.dart` |
| Ledger and SQLite | `lib/ledger_data.dart` |
| Domain models and archive validation | `lib/ledger_models.dart`, `lib/ledger_snapshot.dart` |
| Finance and analysis | `lib/finance_page.dart`, `lib/report_engine.dart`, `lib/meridian_model.dart` |
| Module persistence | `lib/scholar_store.dart`, `lib/moments_store.dart`, `lib/academia_store.dart`, `lib/luna_store.dart` |
| Archive and encryption | `lib/complete_backup.dart`, `lib/backup_crypto.dart`, `lib/drive_backup.dart` |

The ledger uses integer paise and SQLite. Separate modules have separate storage. Selected archives can be encrypted before upload to Google Drive; this does not imply all module data is included or all local data is encrypted. The diagram does not represent live synchronisation, medical prediction accuracy, or desktop feature parity.

The editable diagram is [architecture.dot](architecture.dot). To regenerate the PNG with Graphviz:

```bash
dot -Tpng docs/visuals/architecture.dot -o docs/visuals/architecture.png
```

Update this diagram after architecture changes. In particular, the later AEGIS, CONTINUUM, CHRONOS and CORTEX development packages are not depicted here.
