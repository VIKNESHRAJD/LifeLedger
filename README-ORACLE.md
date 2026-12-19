# LifeLedger 2.26.0 — O R A C L E
Offline, explainable adaptive scheduling.

## Install
This is an incremental release requiring a tested LifeLedger 2.25.0 AEON.
Extract outside the project.

    cd ~/Downloads
    unzip -o LifeLedger-V2.26.0-Oracle.zip
    cd lifeledger_v2260
    bash install.sh "$HOME/Projects/LifeLedger"

Installer backs up source only, checks version and source anchors, increments the
build code, obtains existing dependencies, formats sources and runs analysis and
tests. No schema migration or signing changes. Back up phone data separately.

## Open
Plan > Rhythm > Chronos > AEON > ORACLE.
Search for ORACLE to locate Rhythm, then follow the same route.

## Features
- Seven-day preview of proposed sessions, focus budget and due/overdue work.
- Choose focus category, daily cap, session length and time window.
- Optional adaptive budget: median recorded minutes on at least five previous
  active days in the recent 28-day window, excluding the current day, bounded
  by your daily limit and at least one selected session.
- Ranking reuses Rhythm's recency, weekday, recorded focus ratings and feedback.
- Plans subtract logged focus today and pending focus events; 10-minute buffers
  between proposed sessions and commitments.
- Scholar deadlines reserve a 15-minute interval on either side, plus buffer.
- Unknown timed calendar durations reserve 60 minutes; untimed commitments
  prevent new suggestions on that day. Calendar assumptions are displayed.
- Review and confirm each event. Re-read sources and revalidate before saving.
- Skip a suggestion to record feedback and refresh alternatives.
- Deadline counts reflect current Scholar tasks and Horizon goals, not estimated
  completion times. No task is marked done or moved automatically.
- Existing Atlas glass materials and current light/dark appearance.

## Privacy and limits
No server, no new dependencies, no diary, Selene, finance, personal contact or
note content used for scheduling. Scholar data is locally parsed to read task
status/due timestamps. This is a heuristic, not a trained AI or a calibrated
prediction. Only information logged in LifeLedger is visible; calendar duration
assumptions, external appointments and offline commitments are not verified.
Adding an event stores it in Atlas; no new push notification engine or OS
reminder scheduling is introduced. Your selected planning preferences apply
for the current ORACLE session and do not change global appearance settings.

## Build after tests pass
    cd ~/Projects/LifeLedger
    grep '^version:' pubspec.yaml
    flutter analyze
    flutter test
    bash build_drive_apk.sh "$HOME/Projects/LifeLedger" release

APK: build/app/outputs/flutter-apk/app-release.apk
Verify signing fingerprint matches the currently installed app. Install as an
update without uninstalling. On a device test light/dark, empty sources,
deadline blocks, adding/skipping, and refresh after schedule changes.
