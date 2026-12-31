#!/usr/bin/env python3
"""Prepare and evaluate local, human-recorded LifeLedger UAT evidence."""
import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
def version_from_pubspec(source):
    matches = re.findall(r'^version:[ \t]*(\d+\.\d+\.\d+\+[1-9]\d*)[ \t]*$', source, re.M)
    if len(matches) != 1:
        raise ValueError('Expected exactly one version and positive build number in pubspec.yaml.')
    return matches[0]


VERSION = version_from_pubspec((ROOT / 'pubspec.yaml').read_text(encoding='utf-8'))
PLATFORMS = ('Android', 'Windows', 'Linux')
STATUSES = {'NOT_RUN', 'PASS', 'FAIL', 'BLOCKED'}
COMMON = (
    'flutter_analysis', 'flutter_tests', 'sqlite_integrity', 'architecture_checks',
    'uat_gate_tests', 'documentation', 'dependency_license_review',
    'dependency_advisory_review', 'secret_scan', 'security_review',
    'recovery_review', 'ci_candidate_commit',
)
ANDROID = ('android_release_build', 'android_signature_verification',
           'android_manifest_and_demo_isolation', 'drive_oauth_review')


def read_json(path):
    with Path(path).open(encoding='utf-8') as handle:
        return json.load(handle)


def catalog():
    cases = read_json(ROOT / 'docs/uat/cases.json')
    ids = [row['id'] for row in cases]
    if len(ids) != len(set(ids)) or not cases:
        raise ValueError('Invalid case catalog: duplicate or missing case IDs')
    return cases


def sha256(path):
    digest = hashlib.sha256()
    with Path(path).open('rb') as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(block)
    return digest.hexdigest()


def catalog_digest():
    return sha256(ROOT / 'docs/uat/cases.json')


def exact_hex(value, length):
    return isinstance(value, str) and re.fullmatch(r'[0-9a-f]{%d}' % length, value) is not None


def alias(value):
    return isinstance(value, str) and re.fullmatch(r'[A-Za-z0-9_-]{1,40}', value) is not None


def evidence(value):
    return isinstance(value, str) and 3 <= len(value.strip()) <= 1000


def check_ids(platforms):
    return set(COMMON + ANDROID + tuple(
        platform.lower() + '_native_release_build'
        for platform in platforms if platform != 'Android'
    ))


def required_cases(platform, role):
    return {row['id'] for row in catalog()
            if platform in row['platforms']
            and (role == 'maintainer' or row['independent'])}


def new_candidate(commit, artifacts):
    if not exact_hex(commit, 40) or 'Android' not in artifacts:
        raise ValueError('A Git commit SHA and Android candidate artifact are required.')
    if not set(artifacts).issubset(PLATFORMS) or not all(exact_hex(v, 64) for v in artifacts.values()):
        raise ValueError('Invalid platform or artifact SHA-256.')
    return {
        'schema': 1, 'version': VERSION, 'commit': commit,
        'catalog_sha256': catalog_digest(), 'artifacts': artifacts,
        'checks': {key: {'status': 'NOT_RUN', 'evidence': ''}
                   for key in sorted(check_ids(artifacts))},
    }


def new_run(candidate, platform, role, tester, device, kind, os_version, digest):
    if platform not in candidate['artifacts'] or digest != candidate['artifacts'][platform]:
        raise ValueError('Artifact does not match the selected candidate platform.')
    if role not in ('maintainer', 'independent') or not alias(tester) or not alias(device):
        raise ValueError('Use short pseudonymous tester and device IDs.')
    if platform != 'Android' and role == 'independent':
        raise ValueError('This protocol requires independent feedback for Android only.')
    if kind not in ('physical', 'emulator', 'native', 'virtual') or not evidence(os_version):
        raise ValueError('Specify device kind and OS version (without serial number).')
    return {
        'schema': 1, 'version': candidate['version'], 'commit': candidate['commit'],
        'catalog_sha256': candidate['catalog_sha256'], 'artifact_sha256': digest,
        'platform': platform, 'tester_role': role, 'tester_id': tester,
        'device_id': device, 'device_kind': kind, 'os_version': os_version,
        'build_kind': 'UNVERIFIED', 'fictional_data_only': False,
        'cases': {key: {'status': 'NOT_RUN', 'evidence': '', 'issue': ''}
                  for key in sorted(required_cases(platform, role))},
        'feedback': {'consent': False, 'rating': None, 'comment': '',
                     'blocking_concern': None},
    }


def evaluate(candidate, runs):
    """Validate assertions; this never executes the app or authenticates evidence."""
    failures = []
    if not isinstance(candidate, dict):
        return ['Candidate must be a JSON object.']
    artifacts = candidate.get('artifacts')
    if (candidate.get('schema') != 1 or candidate.get('version') != VERSION
            or not exact_hex(candidate.get('commit'), 40)
            or candidate.get('catalog_sha256') != catalog_digest()):
        failures.append('Candidate version, commit, schema or catalog hash invalid.')
    if (not isinstance(artifacts, dict) or 'Android' not in artifacts
            or not set(artifacts).issubset(PLATFORMS)
            or not all(exact_hex(v, 64) for v in artifacts.values())):
        return failures + ['Candidate artifacts invalid or Android missing.']
    checks = candidate.get('checks')
    required_checks = check_ids(artifacts)
    if not isinstance(checks, dict) or set(checks) != required_checks:
        failures.append('Candidate review checks missing or unexpected.')
    else:
        for key, row in checks.items():
            if not isinstance(row, dict) or row.get('status') != 'PASS' or not evidence(row.get('evidence')):
                failures.append('Review not passed with evidence: ' + key)
    qualified = {p: {'maintainer': [], 'independent': []} for p in artifacts}
    seen = set()
    for index, run in enumerate(runs, 1):
        prefix = f'Run {index}: '
        start = len(failures)
        if not isinstance(run, dict):
            failures.append(prefix + 'not a JSON object')
            continue
        platform, role = run.get('platform'), run.get('tester_role')
        if not isinstance(platform, str) or platform not in artifacts or role not in ('maintainer', 'independent'):
            failures.append(prefix + 'platform or role outside release scope')
            continue
        if platform != 'Android' and role == 'independent':
            failures.append(prefix + 'independent desktop run is outside this protocol')
            continue
        for key in ('schema', 'version', 'commit', 'catalog_sha256'):
            if run.get(key) != candidate.get(key):
                failures.append(prefix + key + ' does not match candidate')
        if run.get('artifact_sha256') != artifacts[platform]:
            failures.append(prefix + 'artifact hash mismatch')
        tester, device = run.get('tester_id'), run.get('device_id')
        if not alias(tester) or not alias(device) or not evidence(run.get('os_version')):
            failures.append(prefix + 'tester/device/OS metadata missing')
        else:
            identity = (platform, role, tester, device)
            if identity in seen:
                failures.append(prefix + 'duplicate run identity')
            seen.add(identity)
        if run.get('build_kind') != 'release' or run.get('fictional_data_only') is not True:
            failures.append(prefix + 'must attest to release candidate and fictional data only')
        if run.get('device_kind') != ('physical' if platform == 'Android' else 'native'):
            failures.append(prefix + 'real Android device or native desktop host required')
        rows = run.get('cases')
        expected = required_cases(platform, role)
        if not isinstance(rows, dict) or set(rows) != expected or not expected:
            failures.append(prefix + 'case IDs missing or unexpected')
        else:
            for key, row in rows.items():
                if (not isinstance(row, dict) or row.get('status') != 'PASS'
                        or not evidence(row.get('evidence')) or row.get('issue') != ''):
                    failures.append(prefix + key + ' not passed with evidence or unresolved issue')
        if role == 'independent':
            f = run.get('feedback')
            if (not isinstance(f, dict) or f.get('consent') is not True
                    or type(f.get('rating')) is not int or not 1 <= f['rating'] <= 5
                    or not evidence(f.get('comment')) or f.get('blocking_concern') is not False):
                failures.append(prefix + 'independent consent, feedback or blocking concern incomplete')
        if start == len(failures):
            qualified[platform][role].append((tester, device))
    for platform, roles in qualified.items():
        if not roles['maintainer']:
            failures.append(platform + ': no complete maintainer native-device acceptance run')
        if platform == 'Android' and not any(
            a != b and da != db
            for a, da in roles['maintainer'] for b, db in roles['independent']
        ):
            failures.append('Android: independent tester on a distinct physical device required')
    return failures


def write_new(path, value):
    target = Path(path).expanduser()
    target.parent.mkdir(parents=True, exist_ok=True)
    with target.open('x', encoding='utf-8') as handle:
        json.dump(value, handle, ensure_ascii=False, indent=2)
        handle.write('\n')
    print('Draft created:', target, '(no tests marked as passed)')


def clean_commit():
    sha = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    dirty = subprocess.check_output(['git', 'status', '--porcelain'], cwd=ROOT, text=True)
    if dirty.strip():
        raise ValueError('Use a clean Git checkout for candidate or gate. Keep evidence under ignored uat-results/.')
    return sha


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    sub.add_parser('list', help='list all cases and expected observations')
    create = sub.add_parser('candidate', help='create unchecked release candidate record')
    create.add_argument('--artifact', action='append', required=True, metavar='PLATFORM=FILE')
    create.add_argument('--out', required=True)
    run = sub.add_parser('run', help='create unchecked device test record')
    run.add_argument('--candidate', required=True)
    run.add_argument('--platform', choices=PLATFORMS, required=True)
    run.add_argument('--artifact', required=True)
    run.add_argument('--role', choices=('maintainer', 'independent'), required=True)
    run.add_argument('--tester', required=True)
    run.add_argument('--device', required=True)
    run.add_argument('--kind', choices=('physical','emulator','native','virtual'), required=True)
    run.add_argument('--os', required=True)
    run.add_argument('--out', required=True)
    gate = sub.add_parser('gate', help='fail closed on incomplete release evidence')
    gate.add_argument('--candidate', required=True)
    gate.add_argument('--runs', nargs='+', required=True)
    args = parser.parse_args()
    if args.command == 'list':
        for c in catalog():
            print(f"{c['id']} [{','.join(c['platforms'])}] {c['area']}\n  {c['steps']}\n  Expected: {c['expected']}")
        return
    try:
        if args.command == 'candidate':
            artifacts = {}
            for item in args.artifact:
                platform, separator, path = item.partition('=')
                if not separator or platform in artifacts or platform not in PLATFORMS:
                    raise ValueError('Specify each artifact once: Android=/path/to/file.apk')
                artifacts[platform] = sha256(path)
            write_new(args.out, new_candidate(clean_commit(), artifacts))
        elif args.command == 'run':
            candidate = read_json(args.candidate)
            write_new(args.out, new_run(candidate, args.platform, args.role, args.tester,
                                        args.device, args.kind, args.os, sha256(args.artifact)))
        else:
            candidate = read_json(args.candidate)
            if not isinstance(candidate, dict) or candidate.get('commit') != clean_commit():
                raise ValueError('Candidate does not match current clean commit.')
            failures = evaluate(candidate, [read_json(p) for p in args.runs])
            if failures:
                print(f'BLOCKED: {len(failures)} outstanding checks')
                for reason in failures:
                    print('-', reason)
                raise SystemExit(1)
            print('RECORD CHECK PASSED: all required assertions submitted. Maintainer must verify evidence; this is not an independent audit or release authorization.')
    except (ValueError, OSError, KeyError, TypeError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f'Stopped: {exc}\n')


if __name__ == '__main__':
    main()
