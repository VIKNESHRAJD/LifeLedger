# Development and installation

## Requirements

- Flutter and a Dart SDK meeting the current pubspec constraint (the reviewed baseline declares ^3.14.0).
- Android SDK, platform/build tools and a compatible JDK. The reviewed Android build uses Java 17 source compatibility.
- Git and Python 3 for the build helper and optional desktop generator.

Check the actual environment before changing SDK or dependency constraints.

```bash
flutter doctor -v
flutter --version
dart --version
flutter pub get
flutter analyze
flutter test
```

Launch with `flutter run` on a connected Android device or emulator. Build a debug APK with `flutter build apk --debug`; the expected artifact is `build/app/outputs/flutter-apk/app-debug.apk`.

## Optional Drive sign-in

Set up the Google Cloud project, enable the Drive API, configure consent and create Android and Web OAuth clients as appropriate. Register the Android package and certificate of the actual APK. The build helper accepts the Web client ID using the environment or a local configuration file in the home directory. The helper prompts if missing.

```bash
bash build_drive_apk.sh "$PWD" release
```

The helper verifies the syntax of the client ID and prints the APK certificate if Android tools are available. Neither check proves that Google sign-in works. Test sign-in and encrypted backup with a test account.

The inspected 2.27.0 Android configuration uses debug signing for release mode. Do not distribute it as a production-signed release. Keep the existing Android app identifier and signing identity for in-place updates. Do not uninstall to solve a signing mismatch; back up records and plan any signing transition separately.

## Update an existing development checkout

Check `grep '^version:' pubspec.yaml` before applying a version-specific package. Back up source and device data separately. Install only patches matching the local version and retain the existing signing configuration. Run analysis and tests before building. For Android, verify upgrade, appearance choices and restore on a device with fictional data.

Windows/Linux later companions are generated from a separately prepared source directory. They have limited parity and their native tests must run on the destination OS. Do not generate a macOS or iOS target for this project.

## Troubleshooting

- Analysis reports errors under a legacy desktop template: check analyzer exclusions and keep the generated desktop project outside the mobile source.
- Tests report duplicate text: target a uniquely identified widget and keep the meaningful assertion.
- Google login fails: verify OAuth clients, consent, actual signing certificate and app-data permission. Do not commit credentials.
- OCR fails: use manual entry and verify recognised totals before saving.
- Setup fails: keep exact errors and versions rather than upgrading all dependencies indiscriminately.

Refer to [testing](TESTING.md) and [release checklist](RELEASE_PROCESS.md).
