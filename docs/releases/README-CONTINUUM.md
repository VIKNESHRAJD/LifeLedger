# LifeLedger 2.29.0 — C O N T I N U U M

## Android upgrade
Requires installed V2.28.0 AEGIS. Make a separate verified phone-data backup, then run:
```bash
bash install.sh "$HOME/Projects/LifeLedger"
```
The installer backs up source files, validates revision APIs before changing them, updates version 2.28.0+44 to 2.29.0+45, and runs formatting, analysis and tests. It does not modify signing, Android dependencies or the SQLite schema. The existing AEGIS screen and journal/notebook protection remain separate.

## Exchange workflow
Open the former Relay entry (Life / Continuum).
1. On the device holding records, export a full checkpoint with a passphrase of 12+ characters. Use the same passphrase for subsequent changes.
2. Import on an empty or identical second ledger, and verify counts. Retain the encrypted full checkpoint on both devices. Files can be transferred using USB, local sharing, or a user-selected folder in Drive.
3. After offline edits, choose Export changes only and select the shared full checkpoint. The delta contains only additions and removals of canonical record versions (an edit is recorded as one remove and one add). Duplicates are preserved.
4. On the other device, Import or review. If current fingerprint matches the parent, the incoming delta reconstructs and verifies the exact target. Identical replays do nothing. An encrypted local safety backup must be saved before replacement. Keep every file until the exchange is verified.
5. After a successful exchange, save an unchanged full checkpoint from the current revision (locally on each device, or transfer the same file); it becomes the baseline for the next delta. Do not edit or publish on both devices without retaining the common checkpoint.

## Conflict handling
If both devices edited, a delta can be reviewed by selecting the original, authenticated shared full checkpoint. Only independent collections are merged automatically, e.g. custom categories on one device and transactions on the other. Identical changes are not duplicated. If both sides changed the same collection differently, the process stops, preserving both ledgers. Cross-collection referential validation also must pass. Keep encrypted copies, review manually and coordinate a common baseline instead of force replacing.
After a successful merge, export a full checkpoint and send it to the device that produced the incoming delta (it must still hold the incoming digest). Do not send further edits first. Every actual replacement uses the existing SQLite transactional stale-preview guard and separate encrypted rollback file.

## Desktop companion (experimental)
This is a limited transaction workspace with the same encrypted checkpoint/delta protocol. It includes a local ledger, offline transaction creation, title/amount editing, deletion and listing, income/expense/net totals, dark/light modes, and the Continuum exchange screen. Other synced collections are retained but not editable in this companion. The main Android app retains all existing modules. No paid backend is required.

Generate on the target OS from a validated 2.29.0 Android source tree. Example on your Mac:
```bash
cd ~/Downloads/lifeledger_v2290
python3 desktop/prepare_desktop.py "$HOME/Projects/LifeLedger" "$HOME/Projects/LifeLedger-Continuum"
cd ~/Projects/LifeLedger-Continuum
flutter run -d macos
```
On Windows or Linux copy the validated source (without private signing secrets) and installer ZIP to that computer, then run the same Python generator using its paths. Run `flutter doctor` and install target toolchain prerequisites first. Use `flutter run -d windows` or `flutter run -d linux`. Build using `flutter build macos`, `flutter build windows`, or `flutter build linux` on its corresponding OS. The generator requires a new sibling directory outside your Android repository, reads locked dependencies, uses a native file selector and platform SQLite, and runs analysis/tests. Linux system SQLite may need to be installed.
The companion's local SQLite database is app-private/OS-protected, not separately encrypted. No module biometric support or full mobile feature parity. On macOS the generator adds only the user-selected read/write file entitlement.

## Limitations / verification
- No server, background sync, automatic Drive monitoring, Wi-Fi discovery, or OAuth upload changes. Drive transfer is manual, using the operating system's file picker or a user-managed shared folder.
- Finance and organiser only, subject to the existing Relay collections. Receipts are references, not image bytes. Android rejects unknown references.
- Journals, Scholar and Selene stay separate. AEGIS recovery remains available.
- Incremental files require the exact parent checkpoint. Full checkpoint refresh remains necessary for subsequent exchanges. No general-purpose CRDT or record-level divergent merge.
- Nine new Dart tests included; the packaging environment has no Flutter runtime. Validate on the Mac, then test actual APK and desktop exchange with non-sensitive sample data before using real records.
- Source backup is not a phone-data backup. Verify encrypted saved files before deleting originals. Never clear existing phone data simply to resolve a conflict.
