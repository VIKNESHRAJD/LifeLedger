# Privacy

LifeLedger is designed for local use. The following describes the code on the 2.27.0 baseline and the development direction through 2.31.0. Verify the version in pubspec.yaml before relying on a later feature.

## Records on the device

Financial transactions, accounts, budgets, schedules, notes, study records, diary entries and optional wellness logs are stored in local databases or application-support files. Receipt images and optional personal photos are also stored locally. The app does not need a developer-operated backend for its core records.

Different modules have different protection. The ordinary financial database and independent receipt store are not encrypted by LifeLedger at rest. Selected note and journal encryption, the encrypted Academia archive, and protected Selene storage have their own mechanisms. Device authentication can restrict entry, but it is not a substitute for encryption or a guarantee of access control across every route.

## Network access

Google Drive connection is optional. When enabled, Google sign-in and the Drive API use the user's account and the app-specific data scope. Archive creation encrypts selected data before upload. Google can process account and service metadata under its own terms. A foreground schedule may check for due backups while the backup screen is open. Native reminder scheduling is distinct from cloud backup.

The reviewed code includes local OCR and local statistical/ML components. No remote LLM is required for core functionality. A full network and dependency audit has not been completed, so this document does not promise that every dependency is free of network activity.

## Export, restore and deletion

Excel, CSV, PDF and manually exported readable documents can contain sensitive information. Store them carefully. A backup encrypted with a forgotten passphrase may be unrecoverable. Backup categories and recovery options are described in [the backup guide](docs/BACKUP_RESTORE.md).

Use the owning module to delete records, and empty recoverable trash where relevant. Export copies and Drive backup archives remain separate; review and remove those separately when needed. Uninstalling or clearing application storage may erase local records. Do not rely on uninstalling to delete files saved elsewhere.

## Android permissions

| Permission declared in the 2.27.0 main manifest | Purpose |
| --- | --- |
| Internet | Optional Google authentication and Drive archive transfer |
| Biometric | Optional device authentication |
| Post notifications | User-enabled reminders |
| Receive boot completed | Rescheduling supported reminders after reboot |

Image selection and document picking also use platform APIs. Review the merged Android manifest when building because dependencies can add permissions.

No health-related estimates are guaranteed or intended for contraception or diagnosis. Review future privacy changes through the changelog and report concerns using [the security policy](SECURITY.md).
