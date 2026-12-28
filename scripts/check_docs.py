"""Check local Markdown link targets in the maintained documentation."""
from pathlib import Path
import re
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
DOCUMENTS = [
    ROOT / name
    for name in (
        "README.md", "CHANGELOG.md", "CONTRIBUTING.md",
        "SECURITY.md", "PRIVACY.md", "ROADMAP.md", "THIRD_PARTY_NOTICES.md",
    )
] + sorted((ROOT / "docs").rglob("*.md"))

errors = []
checked = 0
for document in DOCUMENTS:
    if not document.is_file():
        errors.append(f"Missing document: {document.relative_to(ROOT)}")
        continue
    # The maintained documents use inline Markdown links. Ignore fenced code.
    prose = re.sub(r"(?ms)^\s*```.*?^\s*```[^\n]*", "", document.read_text(encoding="utf-8"))
    for target in re.findall(r"\]\(([^)]+)\)", prose):
        parts = urlsplit(target)
        if parts.scheme or parts.netloc or not parts.path:
            continue
        checked += 1
        destination = (document.parent / unquote(parts.path)).resolve()
        if not destination.is_relative_to(ROOT) or not destination.exists():
            errors.append(f"{document.relative_to(ROOT)}: {target}")

for error in errors:
    print(error)
if errors:
    raise SystemExit(1)
print(f"Checked {checked} local link targets in {len(DOCUMENTS)} documents.")
