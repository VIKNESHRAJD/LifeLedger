"""Check required tracked engineering files; does not certify a release."""
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REQUIRED = (
    "README.md", "LICENSE", "CHANGELOG.md", "CONTRIBUTING.md", "SECURITY.md",
    "PRIVACY.md", "ROADMAP.md", "THIRD_PARTY_NOTICES.md", "pubspec.yaml",
    "pubspec.lock", "docs/ARCHITECTURE.md", "docs/TESTING.md", "docs/MAINTENANCE.md",
    "docs/KNOWN_LIMITATIONS.md", "docs/RELEASE_PROCESS.md", "docs/OPEN-PHASE13.md",
    "docs/OPEN-PHASE14.md", "docs/OPEN-PHASE15.md", "docs/OPEN-PHASE19-20.md",
    "docs/uat/cases.json", "docs/uat/finance-fixture.json",
    "scripts/check_docs.py", "scripts/check_ledger_sqlite.py",
    "scripts/check_architecture.py", "scripts/uat.py", "scripts/test_uat.py",
    "scripts/check_release.py", "scripts/test_release_policy.py",
    "scripts/release_candidate.py", "scripts/test_release_candidate.py",
    "scripts/check_open_readiness.py", "scripts/test_open_readiness.py",
    ".github/dependabot.yml", ".github/workflows/open-ci.yml",
    ".github/workflows/docs.yml", ".github/PULL_REQUEST_TEMPLATE.md",
    ".github/ISSUE_TEMPLATE/uat_bug.md", "android/app/build.gradle.kts",
)
PRIVATE = re.compile(
    r"(^|/)(uat-results|release-artifacts)(/|$)|"
    r"(^|/)(key\.properties|local\.properties|\.env(\..*)?)$|"
    r"\.(jks|keystore|p12|pfx|pem|key|db|sqlite3?|apk|aab)$", re.I
)

def inspect(root, tracked):
    blockers = []
    for name in REQUIRED:
        path = root / name
        if not path.is_file() or path.is_symlink() or not path.stat().st_size:
            blockers.append("Missing or invalid required file: " + name)
        elif name not in tracked:
            blockers.append("Required file not tracked: " + name)
    for name in sorted(tracked):
        if PRIVATE.search(name) and not name.endswith(".env.example"):
            blockers.append("Sensitive/generated path tracked: " + name)
    license_file = root / "LICENSE"
    if license_file.is_file():
        content = license_file.read_text(encoding="utf-8")
        if "Apache License" not in content or "Version 2.0" not in content:
            blockers.append("Expected Apache-2.0 license text.")
    gradle = root / "android/app/build.gradle.kts"
    if gradle.is_file():
        source = gradle.read_text(encoding="utf-8")
        if ('import java.io.File' not in source.splitlines()
                or 'val supplied = File(signingEnv("LIFELEDGER_KEYSTORE"))' not in source
                or 'lifeledgerProduction' not in source
                or 'LIFELEDGER_PRODUCTION_SIGNING' not in source):
            blockers.append("Review Phase 15 signing setup and Kotlin File import.")
    return blockers

def main():
    tracked = set(filter(None, subprocess.check_output(
        ["git", "ls-files", "-z"], cwd=ROOT).decode().split("\0")))
    blockers = inspect(ROOT, tracked)
    if blockers:
        for blocker in blockers:
            print("BLOCKED:", blocker)
        raise SystemExit(1)
    print("Required source and documentation files present and tracked.")
    print("This is a structural check only; CI, signing, licensing and physical UAT remain separate.")

if __name__ == "__main__":
    main()
