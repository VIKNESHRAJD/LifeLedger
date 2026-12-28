# OPEN Phases 19–20: maintenance and final review

This work keeps the application version unchanged. It prepares dependency monitoring and a structural repository check. Neither is a security audit, a license clearance, or release approval.

## Dependency maintenance

- Dependabot checks Dart packages, Android Gradle dependencies and GitHub Actions weekly. Review each proposed update, its release notes, licenses and actual tests. Do not auto-merge dependency updates.
- The existing quality workflow runs weekly once it is on the default branch, as well as on pushes and pull requests. It publishes the existing dependency and license inventories and an outdated-package report for review.
- The existing Python preflight is a limited tracked-file scan; activate GitHub secret scanning and push protection if available. Enable private vulnerability reporting and Dependabot alerts in repository settings. No setting is claimed enabled until checked.
- Review `flutter pub outdated`, the resolved dependency graph, native Gradle dependencies and published advisories. A new version is not itself a vulnerability. No findings is not proof of safety.
- Export the SPDX SBOM from GitHub Insights → Dependency graph → Export SBOM after the default branch is current. Review coverage and supplement missing native/resolved dependencies. The JSON dependency inventory from Flutter is not a standard SBOM.
- Review native dependency licenses and notices before public APK distribution. Record unresolved issues instead of claiming blanket compatibility.

## Repository consolidation

The default branch is the public entry point. Preserve its existing unique commits. First review and stage the intended local work from earlier OPEN phases, including the corrected Android signing script. Do not stage private UAT evidence, APKs, signing material, local databases or credentials. Check these commands against the current checkout:

```bash
git status --short
git diff --cached --check
python3 scripts/check_open_readiness.py
python3 scripts/test_open_readiness.py
python3 scripts/check_docs.py
python3 scripts/open_checks.py preflight
python3 scripts/check_ledger_sqlite.py
python3 scripts/check_architecture.py
python3 scripts/test_uat.py
python3 scripts/test_release_policy.py
python3 scripts/test_release_candidate.py
flutter analyze
flutter test
flutter build apk --debug
```

The structural gate checks the presence of required tracked files, selected sensitive paths and the corrected signing source. It does not assess the semantics of every document or check signing at runtime.

Push only reviewed changes. Fetch and inspect both branches, then use a pull request from the development branch into main. Resolve conflicts deliberately, retaining the comprehensive README and any meaningful main-only edits. Do not force-push, reset main or bypass failed checks. Confirm CI at the actual merge candidate, then verify main after merging. Do not tag or publish a binary as part of source consolidation.

## Final release acceptance (manual evidence still required)

- [ ] Latest main supports the declared version, license, contributor and security documents.
- [ ] Static analysis, tests, Android build and CI pass for the exact candidate.
- [ ] Approved production signing key and certificate; update compatibility and recovery exercised safely.
- [ ] Dependency and native license/advisory review completed; SBOM coverage assessed.
- [ ] Independent physical-device testing using fictional records and actual evidence.
- [ ] Real acceptance results reviewed; unresolved release-blocking issues fixed.
- [ ] Verified release APK and checksums; no private evidence or signing files published.

Use [Phase 14](OPEN-PHASE14.md) and [Phase 15](OPEN-PHASE15.md) for the acceptance and signing process. This checklist is intentionally unchecked.

## References

- [Dependabot version updates](https://docs.github.com/en/code-security/how-tos/secure-your-supply-chain/secure-your-dependencies/configure-version-updates)
- [Private vulnerability reporting](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/configure-vulnerability-reporting/configure-for-a-repository)
- [Export an SBOM](https://docs.github.com/en/code-security/how-tos/secure-your-supply-chain/establish-provenance-and-integrity/export-dependencies-as-sbom)
