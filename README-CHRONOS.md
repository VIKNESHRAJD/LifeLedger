# LifeLedger 2.30.0 — C H R O N O S
Incremental source upgrade from installed 2.29.0 CONTINUUM. Android, Windows and Linux only. macOS may still be used as an Android development host.

## Android
Before starting, verify your existing project version, commit your source and make a separate device data backup. The installer backs up source files only; it does not touch installed phone data, Android signing, or dependencies.
```sh
cd ~/Downloads
unzip LifeLedger-V2.30.0-Chronos.zip
cd lifeledger_v2300
bash install.sh "$HOME/Projects/LifeLedger"
cd ~/Projects/LifeLedger
grep '^version:' pubspec.yaml
flutter analyze
flutter test
bash build_drive_apk.sh "$HOME/Projects/LifeLedger" release
```
Expected version 2.30.0+46 when upgrading from 2.29.0+45. Stop if analysis or tests fail. Test the APK on a device before distributing. Keep signing identity for in-place Android updates.

## Using CHRONOS
Open the existing Chronos or Oracle page and choose the adaptive planning card. Add a study, exam, assignment or personal workload, with deadline and estimated duration. Set daily capacity, working hours, block length and breaks. Review seven-day proposals, then explicitly approve a day. Record completed sessions with actual start time and duration, or postpone/cancel an approved session. Reminders are optional and generic, using the existing Android reminder channel; notification permissions and OS scheduling restrictions apply. Desktop reminders are foreground schedule cues only.
Academia has an explicit route to share anonymous exam/assignment deadline estimates (120 minutes each, editable). The archive remains locked when leaving its page; importing is a separate action. No notebook text or named academic records are copied.

## Intelligence and privacy
The rule-based planner uses up to 28 previous days of completed focus/session logs. After at least 3 logged days, it can suggest a historically frequent focus hour. After 5 active days, it can adapt its capacity to the median logged total, bounded by the selected cap. Logged focus time is not a measure of quality or productivity. It avoids known commitments, uses conservative buffers and prioritises deadlines. Exam preparation is planned before the exam date. Proposals cannot silently replace approved events. Missing/invalid calendar inputs prevent approval. Review all output, especially commitments not recorded in the app.
CHRONOS has its own app-private local JSON history and settings, not encrypted by CHRONOS and not included in existing AEGIS/Drive backup or sync. Do not store sensitive content in workload titles. No external AI, network service, or paid server is used.

## Windows and Linux
Copy the upgraded Android source tree (without build/signing secrets) and this release's desktop folder to your Windows/Linux machine with Flutter desktop tooling installed. Run the generator from the extracted release. Choose a new destination outside the Android source. The generator will not overwrite your previous project. Back up the previous desktop data separately.
Linux:
```sh
python3 desktop/prepare_desktop.py "$HOME/Projects/LifeLedger" "$HOME/Projects/LifeLedger-Chronos"
cd "$HOME/Projects/LifeLedger-Chronos"
flutter run -d linux
flutter build linux --release
```
Windows PowerShell:
```powershell
py desktop/prepare_desktop.py "$HOME\Projects\LifeLedger" "$HOME\Projects\LifeLedger-Chronos"
cd "$HOME\Projects\LifeLedger-Chronos"
flutter run -d windows
flutter build windows --release
```
Desktop remains the CONTINUUM companion plus CHRONOS, not full mobile feature parity. It learns from its own local CHRONOS sessions and has no Android alarm integration. No macOS or iOS app is generated.
## Validation status
Flutter/Dart and platform SDKs were unavailable in the packaging environment. Source integration and packaging checks are not equivalent to passing Flutter analysis, widget tests, or native builds. Run the above checks locally.
