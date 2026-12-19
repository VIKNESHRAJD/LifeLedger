# LifeLedger V2.24.0 — CHRONOS
Upgrade only from V2.23.0 MERIDIAN. Source backup is not a phone data backup. Export your backup separately. No new dependencies, signing changes, new permissions or DB migration.

    cd ~/Downloads
    unzip -o LifeLedger-V2.24.0-Chronos.zip
    cd lifeledger_v2240
    bash install.sh "$HOME/Projects/LifeLedger"

If your base is 2.23.0+39, expected new version is 2.24.0+40. Installer checks the patch and then runs formatter, analyzer and all tests. Stop if any fail.

    cd ~/Projects/LifeLedger
    grep '^version:' pubspec.yaml
    flutter analyze
    flutter test
    bash build_drive_apk.sh "$HOME/Projects/LifeLedger" release

Open Plan or search for Rhythm, then open Chronos from its card or toolbar icon. Today: focus timer and dated study-task priority. Plan: choose category, hours and starting day for seven daily suggestions with acceptance/skip feedback. Insights: 7/28-day recorded focus calendar, category breakdown and CSV export. Timer offers 25, 45, 60 and 90 minutes and a five-minute break. It uses elapsed wall time; leaving the timer screen or killing the process loses an unsaved session. No background completion notification is guaranteed. Log only a genuinely completed session. Completed sessions are stored in the existing Rhythm history, not a separate database. Suggestions use Rhythm's history and feedback; three nearby sessions across at least two days are necessary for a learned label. Existing Organiser events and Scholar deadlines block timed suggestions; untimed events and external calendars are not checked. Normal timed events reserve an estimated 60 minutes. Calendar events are created only after approval. Existing reminder facilities handle those events; CHRONOS adds no autonomous reminder rescheduling. CSV contains daily numeric totals, unencrypted.

Design research: https://developer.apple.com/design/human-interface-guidelines/charting-data and https://developer.android.com/guide/topics/ui/accessibility/apps. Apply direct labels, simple charts, accessible contrasting date cells and built-in touch controls; keep the existing Prism glass and theme settings. No heavy full-screen animation.

Validation: Python patch checks on reconstructed Rhythm source; no full installed Flutter project or SDK in this environment. Confirm analyzer, tests, Android build and on-device behaviour before distribution.
