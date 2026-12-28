# LifeLedger 2.28.0 — A E G I S

## Install
Requires 2.27.0 (Sovereign + Academia), Python 3, Flutter and Dart. Close the app before upgrading. Make a real device-data backup separately; the installer creates a source backup only.

    bash install.sh "$HOME/Projects/LifeLedger"

The installer rejects other versions and unexpected patch anchors before writing source; then formats, analyzes and tests. Version 2.27.0+43 becomes 2.28.0+44. No new packages or signing changes.

## Privacy and recovery
Open the existing Privacy screen and choose AEGIS. The central screen uses the current Atlas glass system and appearance preferences.
- View actual Android screen lock, secure-window, backup and cleartext policy checks.
- Enable device authentication for Moments, Scholar or Selene when entered via the shared launcher. These are not complete module security boundaries, and do not encrypt the entire application's storage.
- Export encrypted Moments or Scholar recovery archives. A passphrase of 12+ characters or a generated 192-bit random key is required. Keep the key separately, never with the archive. AEGIS has no key escrow.
- Verify a saved archive using its key before relying on it. Authentication and schema validation are performed without replacing current records.
- To recover, select Restore archive, supply the key, review the record count, save an encrypted rollback archive, authenticate again and confirm the replacement. Current contents must be readable for rollback; a damaged local store is intentionally not overwritten. On a clean device, the current store can be empty. Restore is supported on Android.
- Use the system file picker to save/open on local storage or Google Drive if the provider is present. Verify the saved copy. This is manual transfer, not background cloud sync.
- The journal archive includes journal records; the notebook archive includes notes, tasks, settings and embedded attachments held in the existing store. External files are not copied. Archives are limited to 12 MiB of serialized plaintext, including wrapper overhead. Existing protected flags are retained, and the target Android store uses existing Aether device encryption.
- Academia and finance keep their existing backup flows. Selene is not included in these portable archives. No automatic notification suppression or new automatic locking has been added.

## Verification before sharing
Run flutter analyze and flutter test. New tests cover archive identity, invalid input, generated key, policy persistence, wrong password and altered authentication tag. Flutter was not available in the packaging environment; full analysis, tests and device verification must be run on the Mac.
Test on a spare device or test profile: disabled/enabled launcher checks, cancelled authentication, export to local and Drive, verify with correct/wrong key, cancel rollback, restore test records to a clean device, verify flags and attachments, restart app, dark/light layout. Avoid real personal data during testing.
Build with the existing script; check that the signing certificate matches an installed APK before installing over it.

    bash build_drive_apk.sh "$HOME/Projects/LifeLedger" release

No third-party cryptographic audit has been performed. Do not describe this release as end-to-end cloud sync, complete module lock or fully encrypted app database.
