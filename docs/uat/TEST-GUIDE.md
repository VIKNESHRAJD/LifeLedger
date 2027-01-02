# Device acceptance testing

Phase 14 records acceptance of one exact candidate. It does not create a
public release, certify security or demonstrate medical prediction accuracy.
Use the [case catalog](cases.json) and the [fictional finance fixture](finance-fixture.json).

## Test environment

- Android is the required release target. Use one maintainer physical device
  and a different physical device with a consenting independent tester.
- Windows and Linux are optional, limited companions. Include a platform in
  the candidate only when its actual release bundle will be distributed.
  Use a native host for each. Do not advertise untested parity.
- Emulators are useful for preliminary testing but do not satisfy the physical
  device gate. The screenshot demo is never a release candidate.
- Use isolated test profiles/devices and fictional records. Before any update
  on a device with existing personal records, stop and establish a verified
  backup and compatible signing identity; use a spare test installation instead.
  Never uninstall a personal installation to force a signing mismatch.
- For Drive, use an authorized test account and the candidate's configured
  OAuth client. If unavailable, mark BLOCKED. Do not use a personal account.
- Never collect identities, email, credentials, device serials, private
  screenshots, menstrual logs, financial records or recovery secrets. No
  telemetry is added. Keep reports local under ignored uat-results/.

## Build and identify the candidate

Complete Phase 13, fix failures, review the two CI prerequisite files
(scripts/check_docs.py and THIRD_PARTY_NOTICES.md), and commit the Phase 14
source. Start from a clean checkout. Run:

```bash
flutter pub get
flutter analyze
flutter test
python3 scripts/check_ledger_sqlite.py
python3 scripts/check_architecture.py
python3 scripts/test_uat.py
python3 scripts/check_docs.py
python3 scripts/open_checks.py preflight
flutter build apk --release
```

A successful build is not proof of production signing. Review the actual
certificate, package, manifest, debug status, permissions, OAuth setup and
release process; compare with the intended signing identity. Do not distribute
a debug-signed or demo APK as a production release. If proper signing is absent,
record BLOCKED and use debug builds only for preliminary checks.
Refer to the existing [release checks](../SECURITY-REVIEW-OPEN9.md) and
[security maintenance notes](../OPEN-PHASE11.md).

From the committed candidate checkout, register the exact release artifact.
The command computes SHA-256 and records HEAD, but cannot prove the binary
was built from that commit. Keep the build command/log and independently
check that association.

```bash
python3 scripts/uat.py candidate \
  --artifact Android=build/app/outputs/flutter-apk/app-release.apk \
  --out uat-results/candidate.json
```

For a distributed Windows/Linux companion, add
`--artifact Windows=/path/to/windows-release-bundle.zip` or
`--artifact Linux=/path/to/linux-release-bundle.tar.gz` when creating the
candidate. Use the actual bundle, not an unrelated file or native debug build.
If source or artifact changes, create a new candidate and repeat acceptance.

## Voice Intelligence acceptance

For 2.37.0, use the production preparation command in [Voice Intelligence](../VOICE-INTELLIGENCE.md), not a plain debug-signed release build. Complete VOICE-37-01 through VOICE-37-06 with fictional speech and both physical devices. Measure real latency and accuracy, test airplane mode only after model installation, and confirm that cancelled drafts are not saved. Never treat a successful ZIP structure check as recognition evidence.

## Record results

List tasks with expected observations:

```bash
python3 scripts/uat.py list
```

Create the maintainer run using the exact candidate APK:

```bash
python3 scripts/uat.py run --candidate uat-results/candidate.json \
  --platform Android --artifact build/app/outputs/flutter-apk/app-release.apk \
  --role maintainer --tester owner-01 --device device-a \
  --kind physical --os "Android 13" --out uat-results/owner.json
```

Replace the example OS with the actual version. For the independent run,
supply the same artifact (verify SHA-256), use role independent, a different
tester ID and device ID, the actual OS, and an unused output path.

For desktop, choose Windows or Linux, role maintainer, kind native and
the matching candidate bundle. Desktop case IDs are separate from Android.

Every new record starts NOT_RUN and unverified. After observing each case,
edit its status and evidence as follows:

| Status | Meaning |
| --- | --- |
| NOT_RUN | Not yet performed |
| PASS | Actual expected outcome observed; record concise evidence |
| FAIL | Expected outcome not met; record a sanitized issue identifier |
| BLOCKED | Cannot complete due to prerequisites or environment |

No N/A bypass exists for a selected platform's required cases. For a prior
compatible build that is unavailable, record BLOCKED rather than assuming
upgrade safety. For the independent tester, complete their assigned subset
and record voluntary feedback using [the feedback guide](FEEDBACK.md).

Review the candidate entries separately. For each review mark PASS only if
actual evidence was inspected (CI job at candidate SHA, local command results,
license/advisory review, signing verification, security/recovery review).
Filenames or log references can be pseudonymous and local; never paste raw
sensitive output. A structured PASS is not cryptographic proof of evidence.
Preserve all runs and unresolved issue reports, including failures; do not
omit adverse results. For fixes, retest the new committed build with new
candidate records. Avoid stale PASS labels.

## Financial fixture procedure

Select December 2026. Create UAT Cash with opening balance ₹100.00 and
UAT Bank with ₹200.00. Add salary ₹1000.10 to Bank, groceries ₹125.25 and
bus ₹24.75 to Cash, using the fixture dates/categories. Transfer ₹50.00
from Bank to Cash. Expected figures:

| Metric | Expected |
| --- | ---: |
| Income | ₹1000.10 |
| Expense | ₹150.00 |
| Net flow | ₹850.10 |
| Food | ₹125.25 |
| Transport | ₹24.75 |
| Cash balance | ₹0.00 |
| Bank balance | ₹1150.10 |
| Combined balance | ₹1150.10 |
| Food budget remaining from ₹200 | ₹74.75 |

Transfer is not income or expenditure. Use the same clean fixture for
reports before adding other financial tests. Restore each scenario from
fictional data or reset a disposable profile deliberately; do not reset
real app data. Compare exported numeric cells and on-screen totals.

## Final decision

Complete the maintainer run plus the independent Android subset on the
second device, and any desktop runs within scope. In every submitted record
review build_kind and fictional_data_only. Run:

```bash
python3 scripts/uat.py gate --candidate uat-results/candidate.json \
  --runs uat-results/owner.json uat-results/independent.json
```

Add desktop run paths if included. All checks and applicable cases must
have PASS with evidence, no unresolved issue, the same commit, artifact
digest and catalog digest. Unfinished, unmatched, duplicate, debug, demo
or emulator-only records block the release. Independent feedback must be
voluntary and include whether any concern blocks release. The evaluator
checks records, not actual device behavior or evidence authenticity. The
maintainer must inspect the evidence, confirm no omitted failures, and
decide whether to proceed. Never present this check as a security audit.
