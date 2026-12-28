# Android release review

Scope covers selected files in open-readiness at d32377f, version 2.31.0+48. This is a partial source review. The Android release signer remains a publication blocker.

## Release identity

android/app/build.gradle.kts selects the debug signing configuration in release. Retain the existing installation and its data while planning a release key. Check whether a production signing key already exists before creating one. Keep private keys and passwords outside Git. A different signer can prevent an in-place update. Verify restoration on a spare device before considering removal of a previous installation. Confirm OAuth registration for the intended signer.

Run python3 scripts/test_release_policy.py from the repository. These synthetic fixtures exercise one accepted case and eleven rejected cases. They do not invoke Android tools.

For an independently signed direct-distribution APK, put apkanalyzer and apksigner on PATH. Obtain the trusted certificate SHA-256 from the separately maintained release keystore or approved signing record. Never derive the expected fingerprint from the artifact under inspection.

    python3 scripts/check_release.py build/app/outputs/flutter-apk/app-release.apk --sha256 "$RELEASE_CERT_SHA256"

The tool invokes apksigner verify and reads the merged APK manifest. It expects one signer, the normal app ID, disabled backup and cleartext flags, and a restricted permission and exported-component list. A review stop for a plugin permission requires investigation. The list is provisional until checked against a real release APK. This tool does not inspect runtime behavior, resource overrides, app bundles or key rotation.

## Data and trust boundaries

- Device access. MainActivity sets FLAG_SECURE. The app lock policy in lib/app_security.dart uses a one-minute background interval. Check recent-app previews, cancellation, lock timing and notification redaction on a spare device. Keep screenshot-enabled builds separate.
- Local storage. lib/ledger_data.dart uses SQLite. Treat financial records and exports as sensitive. Review receipt files, temporary copies, logs and deletion separately. No storage migration is included.
- Backups. lib/backup_crypto.dart uses AES-GCM and PBKDF2 through a library. lib/drive_backup.dart uses the Drive app data folder. Verify a fictional round trip, wrong password, corrupted archive and interrupted restore. Compare records and balances before and after failures. Key custody, recovery and every module's inclusion remain unverified.
- Android platform. The source manifest requests biometric authentication, network, notifications and boot events. Five reminder receivers are non-exported. The network policy blocks cleartext by default. Check the merged release artifact for plugin additions and review notification contents on a locked device.
- Dependencies. Review pubspec.lock and resolved Gradle dependencies against current advisories. No advisory scan was performed here. Keep reports containing machine details private.
- Reporting. Confirm a monitored private reporting channel before publishing SECURITY.md. Request only synthetic reproductions. Never request passwords or private archives.

References

- https://mas.owasp.org/MASVS/
- https://developer.android.com/studio/publish/app-signing
- https://developer.android.com/tools/apksigner
- https://developer.android.com/tools/apkanalyzer
