# Release process

1. Check the local and remote pubspec versions and commit history.
2. Review source diffs and exclude credentials, databases, backups, model weights and personal screenshots.
3. Back up source and test device data before applying migrations.
4. Run the commands and device checks in [TESTING.md](TESTING.md).
5. Update pubspec version and release note when an application release is actually prepared. From the 2.30.1 development package onward, About reads the bundled pubspec metadata. Keep version labels out of unrelated screens.
6. Update the changelog and describe pending work honestly. Do not add a release tag for a docs-only change.
7. Verify build signing, compatibility and release artifact checksums if distributing an APK.
8. Review staged files, commit one coherent change, push normally and tag only a validated released commit.

```bash
git status --short
git diff --check
git diff --cached --stat
git diff --cached --check
```

For a verified release, calculate the APK checksum with `shasum -a 256 build/app/outputs/flutter-apk/app-release.apk` on macOS or `sha256sum` on Linux. Do not upload production keys or signed artifacts automatically.

## Release readiness

The OPEN maintenance documentation does not change the app version, app data, dependencies or signing. A new version number and tag should come after source reconciliation, license selection and validation. Existing test results from earlier releases are not proof of this release's status.
