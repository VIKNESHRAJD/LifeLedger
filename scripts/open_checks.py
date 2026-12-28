"""Local and CI checks. Never print matched secret values."""
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import urljoin, urlparse, unquote

ROOT = Path(__file__).resolve().parents[1]


def preflight():
    required = ['LICENSE', 'pubspec.lock', 'scripts/check_docs.py',
                'scripts/check_ledger_sqlite.py', 'test/open_financial_integrity_test.dart',
                'THIRD_PARTY_NOTICES.md']
    missing = [p for p in required if not (ROOT / p).is_file()]
    if missing:
        raise SystemExit('Missing prerequisites: ' + ', '.join(missing))
    license_text = (ROOT / 'LICENSE').read_text()
    if 'Apache License' not in license_text or 'Version 2.0' not in license_text:
        raise SystemExit('Expected Apache-2.0 project license')
    names = subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode().split('\0')
    forbidden = re.compile(r'(^|/)(\.env(?:\..*)?|key\.properties|local\.properties|client_secret[^/]*|service.account[^/]*)$|\.(jks|keystore|pem|key|db|sqlite3?|apk|aab)$', re.I)
    patterns = [re.compile(rb'-----BEGIN (?:RSA |EC |OPENSSH |ENCRYPTED )?PRIVATE KEY-----'),
                re.compile(rb'gh[pousr]_[A-Za-z0-9]{30,}'),
                re.compile(rb'github_pat_[A-Za-z0-9_]{40,}'),
                re.compile(rb'AKIA[A-Z0-9]{16}'),
                re.compile(rb'AIza[A-Za-z0-9_-]{35}')]
    findings = []
    for name in filter(None, names):
        path = ROOT / name
        if forbidden.search(name) and not name.endswith('.env.example'):
            findings.append(name + ': sensitive filename')
        if path.is_symlink() or not path.is_file():
            continue
        if path.stat().st_size > 5_000_000:
            continue
        if any(p.search(path.read_bytes()) for p in patterns):
            findings.append(name + ': possible credential')
    if findings:
        raise SystemExit('\n'.join(findings))
    print('Preflight passed; limited tracked-file scan, not a full secret audit.')


def coverage():
    data = (ROOT / 'coverage/lcov.info').read_text().splitlines()
    found = sum(int(x[3:]) for x in data if x.startswith('LF:'))
    hit = sum(int(x[3:]) for x in data if x.startswith('LH:'))
    if not found or not 0 <= hit <= found:
        raise SystemExit('Missing or invalid line coverage')
    print(f'Line coverage: {hit}/{found} ({100*hit/found:.2f}%)')


def licenses():
    config = ROOT / '.dart_tool/package_config.json'
    packages = json.loads(config.read_text())['packages']
    rows = []
    for p in packages:
        root = Path(unquote(urlparse(urljoin(config.as_uri(), p['rootUri'])).path))
        files = sorted(x for x in root.iterdir() if x.is_file() and x.name.upper().startswith(('LICENSE', 'COPYING', 'NOTICE')))
        rows.append({'package': p['name'], 'notices': [{'name': x.name, 'sha256': hashlib.sha256(x.read_bytes()).hexdigest()} for x in files]})
    (ROOT / 'open-license-inventory.json').write_text(json.dumps(rows, indent=2)+'\n')
    missing = [p['package'] for p in rows if not p['notices']]
    print('Packages inspected:', len(rows), '; missing root notices:', ', '.join(missing) or 'none')
    print('Manual license compatibility and native dependency review still required.')


def apk():
    path = ROOT / 'build/app/outputs/flutter-apk/app-debug.apk'
    if not path.is_file() or not path.stat().st_size:
        raise SystemExit('Debug APK missing')
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    path.with_suffix('.apk.sha256').write_text(f'{digest}  {path.name}\n')
    print('Debug APK checksum generated')


if __name__ == '__main__':
    commands = {'preflight': preflight, 'coverage': coverage, 'licenses': licenses, 'apk': apk}
    if len(sys.argv) != 2 or sys.argv[1] not in commands:
        raise SystemExit('Usage: open_checks.py preflight|coverage|licenses|apk')
    commands[sys.argv[1]]()
