# Security and privacy review

Scope: selected source files on open-readiness, version 2.31.0+48, after the Phase 10 recovery changes appeared on the branch. This is an internal source review and hardening change, not an independent security audit. Implementation and device validation are separate steps.

## Changes

- App lock: the background interval is measured using the original wall-clock time and an elapsed stopwatch. A backwards clock change is treated conservatively. Resume no longer skips an expired lock while authentication is busy. A generation counter invalidates an older authentication result when the app relocks.
- Drive: an upload session must use HTTPS, an approved Google API host, the expected file-creation endpoint, port 443 and a single non-empty upload ID. Redirects remain disabled. Invalid envelope fields are rejected before base64 decoding; the existing encryption format, scope and archive limits remain unchanged. A structural envelope check does not authenticate the ciphertext; decryption does that.
- Notifications: Moments and Selene request secret lock-screen visibility and use a generic title and message. Existing channel preferences and device settings may affect display. Check them on the actual Android device. No channel or notification ID is changed.
- Documentation: the root README links to this review and the Phase 10 recovery instructions.

## Review matrix

The categories below are based on OWASP MASVS. A source observation is not a verified pass of a MASVS control.

| Area | Source observation and next action |
| --- | --- |
| Storage | Ledger and receipts use ordinary SQLite; app-level encryption at rest is not provided for those stores. Selected journal and note data use Android-specific protection. Review temporary files, exports, device backups and module-specific archives on a test device. |
| Cryptography | Encrypted backup v1 uses library AES-256-GCM, random salt and PBKDF2-HMAC-SHA256 with a fixed 600,000 iteration count. Existing archive compatibility is retained. Key lifecycle, backup storage and memory handling need separate review. |
| Authentication | App lock uses local_auth and accepts device credentials or enrolled biometrics. The one-minute background relock policy is hardened; cancellation, stale authentication and navigation still require device tests. This is not a cryptographic lock on all stored data. |
| Network | Drive uses appDataFolder, HTTPS and explicit redirect rejection. This phase restricts resumable upload URLs. Test actual OAuth and upload compatibility with a disposable account. No tokens should appear in logs. |
| Platform | The source manifest has backup and cleartext disabled, requests Internet, notifications, biometrics and boot events, and declares five non-exported reminder receivers. The launcher is exported by design. MainActivity uses FLAG_SECURE. Check the actual merged manifest and normal vs demo build; OEM/device behavior can differ. |
| Code | New unit tests use fictional timestamps, in-memory fixtures and mock HTTP responses; no cloud account is used. Run all existing tests as well. Check the resolved Dart and Android dependencies before release. |
| Resilience | No independent tamper-resistance or penetration test. Debug release signing remains a blocker; the release signer must be checked separately. |
| Privacy | Journal and period reminders use generic copy and request lock-screen hiding. Review all notification channels, operating-system backup settings and sharing paths. Do not include actual records in diagnostic reports. |

## Local tests

Run Flutter analysis and all tests. Then use a spare Android emulator or test phone with fictional records:

1. Enable the app lock. Cancel authentication and confirm the ledger remains hidden.
2. Unlock normally, open a detail screen, background the app for less than one minute and return. Repeat for at least one minute: the app must require authentication before any detail screen is visible.
3. Begin an authentication or lock-setting change; leave the app until the timeout, then resume. An earlier successful callback must not reopen the ledger or authorize a new setting change after invalidation. Test relocking, cancellation and a successful fresh attempt. If authenticating takes longer than the timeout, a retry can be required.
4. Schedule a journal reminder and a Selene check-in, then lock the device. Verify notification visibility in both new and existing channels. Repeat with notification settings changed by the user. Confirm reminder delivery after unlocking.
5. Verify a fictional encrypted Drive backup using a disposable account and the intended OAuth registration. Check that ordinary backup/restore remains compatible. Never print access tokens, session URLs or real archive contents.
6. Check the normal APK with the Phase 9 release policy and independently known signing certificate, not a screenshot-enabled demo APK.

## Dependencies and advisories

Run the following from the current checkout. Keep raw outputs local if they contain environment information.

    flutter pub get
    flutter pub outdated
    flutter pub deps --style=compact
    cd android
    ./gradlew :app:dependencies --configuration releaseRuntimeClasspath

Review pub advisory warnings and the resolved Dart lockfile against the current advisory database. Review the resolved Android dependencies too; a dependency listing alone is not a vulnerability scan. Record the versions, advisory IDs, applicability and decisions. Do not suppress a warning just to make the build pass. No complete advisory scan was performed in the preparation environment.

## Responsible disclosure

Check whether private vulnerability reporting is enabled for the GitHub repository. If available, enable it in repository security settings and confirm that the report form is accessible. Maintain a private reporting route in SECURITY.md; if it is not enabled, request a private contact channel without posting vulnerability details publicly. The maintainer should reproduce reports using fictional data, assess impact, prepare and verify the fix, coordinate disclosure and publish only necessary details. Do not ask for real credentials, passphrases or sensitive records.

## References

- OWASP MASVS: https://mas.owasp.org/MASVS/
- Android notification visibility: https://developer.android.com/develop/ui/compose/notifications/create-notification
- Dart Stopwatch: https://api.flutter.dev/flutter/dart-core/Stopwatch/start.html
- Google Drive resumable uploads: https://developers.google.com/workspace/drive/api/guides/manage-uploads
- Dart package advisories: https://dart.dev/tools/pub/security-advisories
- GitHub private reporting: https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/configure-vulnerability-reporting/configure-for-a-repository
