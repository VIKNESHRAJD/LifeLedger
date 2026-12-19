# LifeLedger 2.22.0 — SELENE ELITE

Incremental Android Flutter source patch for V2.21.0 Prism. Existing LunaVault encrypted records and signing are retained. No new Flutter dependency. Do not uninstall or clear storage.

    cd ~/Downloads
    unzip -o LifeLedger-V2.22.0-Selene-Elite.zip
    cd lifeledger_v2220
    bash install.sh "$HOME/Projects/LifeLedger"

After full analysis and tests pass:

    bash build_drive_apk.sh "$HOME/Projects/LifeLedger" release

## What changed
- Next-period estimate uses a recent six-interval median and a descriptive range based on observed lengths and rolling historical absolute errors. At least three start dates are required. Calendar and summary use the same forecast. Historical mean absolute error appears when enough observations exist. No fertility or ovulation prediction.
- Monthly report covers recorded bleeding days, starts, log coverage, flow, pain, energy, sleep and symptom counts. Missing data is distinct from a zero rating. No export of confidential health records in this release.
- Two independent appearance modes: Barbie glass (light) and Ruby glass (dark). Existing Rose and System choices remain available. Petal touch animation is preserved.
- Privacy tab provides optional daily check-ins and a manually scheduled one-time reminder two days before the estimated start, when the date is still in the future. Both notifications say only “You have a private check-in.” Inexact Android alarms may be delayed by battery management. An edited period history cancels the one-time reminder when possible. Date and reminder preferences are separate app-local settings; they are not encrypted health logs.
- Private-space lock uses Android 11+ strong biometric or device credential prompt. It gates the Selene navigation stack on re-entry or backgrounding, including editors. It is an app-level access control, not a second cryptographic key or protection against device compromise. Unsaved edits may be discarded when locking. On older Android the lock option is unavailable. The original app lock remains separate.
- No external analytics or cloud transfer.

## Validate on a spare device
1. Open Selene with existing sample data. Verify prior period, symptom and diary records.
2. Add more period starts, verify the dashboard and calendar use matching windows. Switch reports across month and year boundaries, including empty months.
3. Enable and disable private-space lock via device authentication. Cancel a prompt, reopen, background an editor, unlock and verify no records show while locked. Test device lock removal before using sensitive real data.
4. Enable daily reminder, grant Android notification permission and schedule a forecast reminder with test dates. Confirm generic text, cancellation, reboot scheduling and disabled permission handling.
5. Switch all themes, test text scaling and reduced motion. Review all other modules and run the complete regression suite.

Source checks were performed using reconstructed source files. Flutter SDK and physical Android testing are not available in the packaging environment. This is a proposed source release, not a clinically validated forecast.

## Medical and technical reading
- https://womenshealth.gov/menstrual-cycle/period-problems
- https://www.nhs.uk/symptoms/period-pain/
- https://developer.android.com/identity/sign-in/biometric-auth
- https://developer.android.com/develop/ui/views/notifications/notification-permission

The guide offers general wellness education. Estimates cannot determine fertility, pregnancy, irregular-cycle diagnoses or emergency decisions.
- https://developer.android.com/develop/background-work/services/alarms
- https://developer.apple.com/design/human-interface-guidelines/materials
- https://developer.apple.com/design/human-interface-guidelines/motion

Design notes: use clearly differentiated recorded and estimated date colours, keep uncertainty adjacent to the date, retain readable text and limit effects to short non-blocking animations. System reduced motion and PRISM's own motion control both suppress petals.
