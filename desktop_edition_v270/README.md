# LifeLedger V2.7.0 — RELAY

Conservative manual encrypted revision exchange, not live sync. Android and desktop share ledger logic. Keep normal complete backups before upgrading. No new Android dependencies or DB schema changes. Source release candidate; native builds and Flutter tests must run on your devices.

## Android (Mac)
From the extracted folder run `bash install.sh "$HOME/Projects/LifeLedger"`. Requires Android 2.5.0 (2.7.0 repeat also allowed), source backup is created before patch. `flutter analyze` and `flutter test` must pass. Target 164 Android tests if previous 151 passed. Run `bash build_drive_apk.sh "$HOME/Projects/LifeLedger" release`. Install the new app-release.apk as an update; do not uninstall or change signing keys. Data → Life / Relay.

Commit `lib`, `test`, `pubspec.yaml`, `pubspec.lock`, `desktop_edition_v270`, `docs/changelogs/CHANGELOG-v2.7.0.md` (and any earlier verified changes); never commit backups, keystores or credentials. Push private repo and tag after validation.

## Linux desktop
Close existing LifeLedger Desktop before running the new edition. Keep an encrypted ledger backup before upgrading. Pull updated repo on Ubuntu, with Flutter/toolchain set up. Generate in a NEW directory:
```
cd ~/Projects/LifeLedger
git pull origin main
python3 desktop_edition_v270/prepare_desktop.py "$PWD" "$HOME/Projects/LifeLedger-Desktop-Relay"
cd ~/Projects/LifeLedger-Desktop-Relay
flutter run -d linux --release
flutter build linux --release
bash install_linux.sh
```
The new source project uses the same name/organisation/support path as DESK; normally it reuses the existing desktop DB. Verify the records and path first. Do not run both editions concurrently. The launcher is LifeLedger Relay; existing DESK installation is retained. For Windows generate with `py -3` and compile using `flutter build windows --release` on Windows. Desktop target 22 tests (9 prior + 13 new; existing DB test also extended). Desktop PDF, OCR, Google OAuth and device lock remain pending.

## Exchange workflow
1. Start with one authoritative device and an empty or identical second ledger. Back up both independently. Do not sync a live SQLite file.
2. Open Data → Life / Relay → Export encrypted revision. Use a strong passphrase (12+ characters). Save the JSON to a safe location. Keep the file, and do not publish another changed revision until the peer imports it.
3. Transfer that file using USB, local file sharing, or a manually selected private Drive folder. The app does not upload or pair devices itself.
4. On the receiving device open Life / Relay → Import encrypted revision. Enter the passphrase. Review counts and totals. For a non-identical update, save the mandatory separate pre-sync backup; then the guarded SQLite transaction replaces ledger tables and updates the revision marker together. Android app lock, if enabled, requires device authentication. Settings, receipts and chat history remain untouched. Android rejects unknown receipt reference metadata; desktop may display references without images.
5. Make edits on either device only after both have the same revision, then export from that device and import on the other. Unchanged export retains the original parent. If you create several revisions, transfer every revision in order. Import identical file to establish a marker if needed.
6. If both devices edit independently, incoming revision is blocked (no last-write-wins). Export ordinary backups of both, reconcile manually, and keep both original files. No built-in merge or reset workflow. If initial marker write fails after saving a file, reimport that identical file locally. Keep a separate complete backup of receipt images. If DB replacement succeeds but UI reload fails, inspect records before retrying.

## Security and scope
AES-256-GCM with existing PBKDF2-HMAC-SHA256 (600,000 iterations), same envelope as encrypted backups, separate sync payload format, SHA-256 fingerprint ignores device-local row IDs, ordering and timestamps; duplicate transactions remain distinct. Full snapshot transfer, not a record-level delta. Passphrases are not retained by Relay. No independent encryption of SQLite or local chat/receipt storage. Local baseline metadata is in app-private preferences. No direct LAN discovery, live cloud sync, image transfer, or device identity pairing. Use only trusted devices and secure file transport. File size bounded by existing encrypted backup limits. This is not a substitute for a complete backup.
