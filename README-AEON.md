# LifeLedger 2.25.0 — A E O N
A read-only, offline-first life analytics workspace.

## Install
Requires a validated LifeLedger 2.24.0 Chronos project. This is an incremental
release, not a standalone Flutter project. Extract outside your project.

    cd ~/Downloads
    unzip -o LifeLedger-V2.25.0-Aeon.zip
    cd lifeledger_v2250
    bash install.sh "$HOME/Projects/LifeLedger"

The installer validates the source version and anchors, takes a source-only backup,
preserves dependencies and signing, increases the Android build number by one,
formats the files, and runs analysis and tests. Stop if any check fails. Phone
data is not included in that source backup; separately back up all important
records using the app's existing facilities.

## Open
Plan > Rhythm > Chronos > AEON. The new card and toolbar shortcut both open AEON.
Search for AEON to find Rhythm and then open Chronos.

## What's new
- 7-day, 30-day and current-year view; daily, weekly-block and monthly trends.
- Recorded study/focus minutes, focus days, Horizon habit check-ins.
- Recorded income, expenses and net cash flow (explicitly reveal amounts first).
- Equal-length prior-period comparison when both periods contain recorded activity.
- Weekday with most recorded focus minutes if the sample is sufficient.
- Dated timeline and current Scholar task / Horizon goal status.
- Goal progress, overdue status and required steps per week before the deadline.
- Daily aggregate CSV with optional finance figures and explicit export confirmation.
- Existing Atlas themes and glass setting; no new package or network dependency.

## Limits and privacy
No journal, Selene, note text, contact details, or individual transaction titles
in reports. The Scholar store is parsed to get task status; note content is not
used for analytics or export. Goal titles show on screen only. Financial amounts
start hidden each time the page opens. Export is unencrypted; keep it private.
Focus reports reflect saved, finished sessions, not background phone usage.
Horizon habit check-ins are not time spent. Current tasks and goals do not have
completion-history timestamps, so no historical completion claims are made.
Required goal pace is arithmetic, not an ML prediction. The prior period is the
immediately preceding equally long date span (not necessarily the same dates last
year). Empty days mean no records, not evidence of inactivity. No medical or
financial advice. No changes to encrypted storage or the app's existing sync.

## Build APK
Only build after analysis and tests pass.

    cd ~/Projects/LifeLedger
    grep '^version:' pubspec.yaml
    flutter analyze
    flutter test
    bash build_drive_apk.sh "$HOME/Projects/LifeLedger" release

APK: build/app/outputs/flutter-apk/app-release.apk

Verify the signing fingerprint matches the app on your phone; install as an
update, not by uninstalling. Test launch, overview, date filters, timeline, goal
pace, both themes, visibility of financial amounts and CSV export before sharing.
