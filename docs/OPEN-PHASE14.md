# OPEN Phase 14 — User acceptance and release reliability

Phase 14 introduces a device-based acceptance protocol for LifeLedger
2.31.0+48. It does not change the application version, storage schema,
security configuration, signing or existing feature behavior.

- [Test guide and release gate](uat/TEST-GUIDE.md)
- [Case catalog](uat/cases.json): 41 Android cases and nine companion
  cases for each selected desktop platform. Fifteen Android cases form
  the independent tester subset.
- [Finance fixture](uat/finance-fixture.json): fictional integer-paise
  data and independently specified expected totals.
- [Independent feedback guide](uat/FEEDBACK.md)
- scripts/uat.py: creates unchecked evidence records and evaluates
  candidate/commit/artifact consistency, required evidence and blockers.
- scripts/test_uat.py: synthetic tests of the evaluator (never release
  evidence). test/open_uat_finance_test.dart reads the shared fictional
  fixture and checks the actual ledger calculation API.

The primary release scope is Android. Windows/Linux are optional limited
companions. macOS and iOS are not release targets. Native security,
complete recovery across multiple stores, production OAuth/signing,
desktop parity and clinical estimate validity must not be inferred
from automated unit tests.

No physical device or independent feedback was available during package
preparation. All acceptance cases start NOT_RUN. A gate pass indicates
complete submitted assertions, not authenticated observations or independent
certification. The maintainer should review actual test logs, unresolved
issues and evidence before publishing any artifact.

Phase 15 is blocked until the real acceptance requirements and the
existing CI/signing/license prerequisites pass. Treat failures as
development work, not as results to be silently excluded.
