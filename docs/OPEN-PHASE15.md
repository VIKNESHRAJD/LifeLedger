# OPEN Phase 15 — Release candidate and maintenance handoff

This phase prepares the final release process for LifeLedger 2.31.0+48.
It does not publish a release, change the app version, enroll Google Play,
generate a key or mark acceptance tests as passed.

## Source consolidation

The main README remains the central project overview. It links to the
phase/recovery/architecture/test records instead of repeating each
implementation document. Review existing CHANGELOG.md, CONTRIBUTING.md,
SECURITY.md, PRIVACY.md, ROADMAP.md and THIRD_PARTY_NOTICES.md for accuracy
before committing. Do not replace local draft documentation blindly.
Commit scripts/check_docs.py and the reviewed third-party notices;
they are required by existing CI. Never commit credentials, private
databases, test evidence or signing material.

## Production signing

The existing Gradle release configuration signs with the debug key.
Phase 15 adds an opt-in production-signing configuration. Development and
CI default behavior is unchanged. Do not distribute development builds.
The production wrapper uses an existing independently approved keystore
outside the repository and prompts for passwords without storing them in
the source or shell history. The Gradle build receives the credentials
through its process environment. Do not use untrusted/shared machines or
verbose logging for signing. Keep secure external backups of the key.

Identify the intended signing key before proceeding. Do not generate a new
key or overwrite a prior key just to pass the gate. A different signer can
prevent earlier installations from updating in place. Verify fictional
recovery on a spare device and confirm a safe migration plan; never delete
personal installation data to resolve a certificate mismatch. Android OAuth
registration must match the intended signer (SHA-1 as required by the client
registration); public Web client ID is separate from signing credentials.

Obtain the expected certificate SHA-256 independently from the approved
keystore or signing record. An APK hash is not a certificate fingerprint.
Never derive the expected fingerprint from the APK being verified.

## Release workflow

1. Review and commit source changes, including Phases 13–15 and the
   prerequisite documentation. Start from a clean Git checkout.
2. Run existing checks and the synthetic release test suite:
   flutter pub get --enforce-lockfile, flutter analyze, flutter test,
   scripts/check_ledger_sqlite.py, scripts/check_architecture.py,
   scripts/test_uat.py, scripts/test_release_candidate.py,
   scripts/test_release_policy.py, scripts/check_docs.py and
   scripts/open_checks.py preflight. Review actual CI at the commit.
   Run scripts/open_checks.py licenses and review the inventory and resolved
   Gradle dependencies against applicable licenses/advisories.
3. Configure the approved Google Web client ID (existing
   ~/.config/lifeledger/web-client-id or LIFELEDGER_GOOGLE_WEB_CLIENT_ID).
   Use apkanalyzer and apksigner from the installed Android SDK on PATH
   or specify their executable paths. Then run the wrapper:

```bash
python3 scripts/release_candidate.py build \
  --keystore /absolute/path/to/approved-release-key.jks \
  --alias APPROVED_KEY_ALIAS \
  --certificate-sha256 APPROVED_CERT_SHA256
```

The example paths and certificate are placeholders: replace with your
approved values. The wrapper fails on missing credentials, wrong signer,
wrong package/manifest or version mismatch. It does not test actual
runtime security. It does not create or modify a keystore. Build errors
must be fixed rather than bypassing policy. If no approved key exists,
pause and plan signing and recovery before any public binary release.

4. Run actual Phase 14 device acceptance using the verified APK. Use
   [test guide](uat/TEST-GUIDE.md), an independent consenting tester on a
   distinct device and no real records. If the candidate changes, repeat
   acceptance at the new clean source commit and actual artifact hash.
5. Verify the existing acceptance gate with the submitted runs, review
   all real evidence and unresolved issues, then prepare an Android-only
   local distribution directory:

```bash
python3 scripts/release_candidate.py package \
  --apk build/app/outputs/flutter-apk/app-release.apk \
  --certificate-sha256 APPROVED_CERT_SHA256 \
  --candidate uat-results/candidate.json \
  --runs uat-results/owner.json uat-results/independent.json \
  --out release-artifacts/v2.31.0 \
  --reviewed
```

The last flag is an explicit maintainer attestation after inspecting the
evidence; it cannot waive the structural gate and is not an audit. The
packager rejects pending checks, mismatched artifacts, debug certs and
unreviewed evidence. It supports Android-only candidate scope. A desktop
release must use separately validated native artifacts and its own
distribution procedure, not be silently omitted from a multi-target UAT record.

The directory includes the verified APK, its SHA-256 checksum, metadata
(source commit, approved certificate fingerprint, package/version) and
draft release notes. Actual private evidence is never copied into it.
Use sha256sum -c SHA256SUMS.txt (Linux) or shasum -a 256 -c SHA256SUMS.txt
(macOS) in that directory. A checksum does not prove source reproducibility,
software safety or publisher identity on its own.

6. Manually review [release notes draft](OPEN-RELEASE-NOTES.md),
   check Git tags/releases for version conflicts, and publish only when
   approved. The script never tags, pushes, uploads or publishes.
   Preserve any earlier tag; do not force-update an existing tag.
   Existing CI, license and UAT requirements remain blockers.

## Maintenance

Keep financial calculations in integer paise and retain migration and
archive compatibility tests. Preserve user data; validate recovery on
fictional fixtures. Triage bug reports with reproduction steps,
environment and release identifier, never private records. Review
advisories and dependency updates on an ongoing basis. Future platform
expansion requires its own native verification. Update the About release
metadata only when a new application version is intentionally chosen.

## References

- https://developer.android.com/studio/publish/app-signing
- https://developer.android.com/tools/apksigner
- https://developer.android.com/tools/apkanalyzer
- [Earlier Android review](SECURITY-REVIEW-OPEN9.md)
