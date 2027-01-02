#!/usr/bin/env python3
"""Build, verify and package an Android candidate; never publish automatically."""
import argparse
import getpass
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from xml.etree.ElementTree import ParseError

import check_release
from check_voice_apk import verify_voice_apk
import uat

ROOT = Path(__file__).resolve().parents[1]
VERSION, BUILD = uat.VERSION.split('+')
APK_NAME = f'LifeLedger-v{VERSION}.apk'


def run_text(*args):
    return subprocess.run(args, cwd=ROOT, check=True, timeout=120,
                          capture_output=True, text=True).stdout.strip()


def verify_apk(apk, expected, apksigner='apksigner', apkanalyzer='apkanalyzer'):
    apk = Path(apk).expanduser().resolve()
    if not apk.is_file() or apk.suffix.lower() != '.apk' or apk.stat().st_size == 0:
        raise ValueError('Expected a nonempty APK.')
    expected = check_release.fingerprint(expected)
    before = uat.sha256(apk)
    cert = run_text(apksigner, 'verify', '--print-certs', str(apk))
    xml = run_text(apkanalyzer, 'manifest', 'print', str(apk))
    check_release.check(xml, cert, expected)
    for field, value in [('version-name', VERSION), ('version-code', BUILD)]:
        if run_text(apkanalyzer, 'manifest', field, str(apk)) != value:
            raise ValueError(f'Unexpected APK {field}; expected {value}.')
    verify_voice_apk(apk)
    if before != uat.sha256(apk):
        raise ValueError('APK changed during verification.')
    return {'version': VERSION, 'build': int(BUILD), 'package': check_release.PACKAGE,
            'certificate_sha256': expected, 'apk_sha256': before}


def build(args):
    commit = uat.clean_commit()
    key = Path(args.keystore).expanduser().resolve()
    if not key.is_file() or key.is_relative_to(ROOT.resolve()):
        raise ValueError('Supply an existing keystore outside the repository. No key is created.')
    if not args.alias.strip():
        raise ValueError('Specify an approved existing key alias.')
    expected = check_release.fingerprint(args.certificate_sha256)
    client = os.environ.get('LIFELEDGER_GOOGLE_WEB_CLIENT_ID', '').strip()
    config = Path.home() / '.config/lifeledger/web-client-id'
    if not client and config.is_file():
        client = config.read_text(encoding='utf-8').strip()
    if not re.fullmatch(r'[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com', client):
        raise ValueError('Configure the Web OAuth client ID first (public identifier, not secret).')
    if not sys.stdin.isatty():
        raise ValueError('Use an interactive terminal to enter signing passwords.')
    # Fail before collecting private signing credentials if the native build fails.
    subprocess.run([sys.executable, str(ROOT / 'scripts/build_tinyasr.py')], cwd=ROOT, check=True)
    store = getpass.getpass('Keystore password: ')
    secret = getpass.getpass('Key password: ')
    if not store or not secret:
        raise ValueError('Signing passwords cannot be empty.')
    env = os.environ.copy()
    env.update(LIFELEDGER_PRODUCTION_SIGNING='1',
               LIFELEDGER_KEYSTORE=str(key), LIFELEDGER_KEY_ALIAS=args.alias,
               LIFELEDGER_STORE_PASSWORD=store, LIFELEDGER_KEY_PASSWORD=secret)
    try:
        subprocess.run(['flutter','build','apk','--release','--no-pub',
                        f'--dart-define=LIFELEDGER_GOOGLE_WEB_CLIENT_ID={client}'],
                       cwd=ROOT, env=env, check=True)
    finally:
        for name in ('LIFELEDGER_STORE_PASSWORD','LIFELEDGER_KEY_PASSWORD'):
            env.pop(name, None)
        del store, secret
    if uat.clean_commit() != commit:
        raise ValueError('Source commit changed during build.')
    apk = ROOT / 'build/app/outputs/flutter-apk/app-release.apk'
    result = verify_apk(apk, expected, args.apksigner, args.apkanalyzer)
    print('Candidate verified against independent certificate and manifest policy.')
    print('APK:', apk)
    print('SHA-256:', result['apk_sha256'])
    print('Commit:', commit, '\nComplete physical-device UAT before packaging.')


def validate_candidate(candidate, runs, metadata, commit):
    if not isinstance(candidate, dict) or candidate.get('commit') != commit:
        raise ValueError('Candidate does not match current clean commit.')
    if candidate.get('artifacts') != {'Android': metadata['apk_sha256']}:
        raise ValueError('This packager handles Android-only scope; candidate artifact must match exactly.')
    blockers = uat.evaluate(candidate, runs)
    if blockers:
        raise ValueError('UAT gate blocked: ' + '; '.join(blockers[:10]) +
                         (f'; and {len(blockers)-10} more' if len(blockers)>10 else ''))


def package(args):
    commit = uat.clean_commit()
    metadata = verify_apk(args.apk, args.certificate_sha256, args.apksigner, args.apkanalyzer)
    candidate = uat.read_json(args.candidate)
    runs = [uat.read_json(path) for path in args.runs]
    validate_candidate(candidate, runs, metadata, commit)
    if not args.reviewed:
        raise ValueError('Review actual test evidence, unresolved issues and licensing before using --reviewed.')
    out = Path(args.out).expanduser().resolve()
    allowed = (ROOT / 'release-artifacts').resolve()
    if out.is_relative_to(ROOT.resolve()) and not out.is_relative_to(allowed):
        raise ValueError('Output must be outside source or inside ignored release-artifacts/.')
    if out.exists():
        raise ValueError('Output already exists. Choose a new directory.')
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent, prefix='.lifeledger-package-') as tmp:
        stage = Path(tmp) / 'bundle'
        stage.mkdir()
        target = stage / APK_NAME
        shutil.copyfile(Path(args.apk).expanduser().resolve(), target)
        if uat.sha256(target) != metadata['apk_sha256']:
            raise ValueError('Copied APK digest mismatch.')
        metadata.update(source_commit=commit, scope='Android direct distribution',
                        review='maintainer-attested acceptance; not an independent audit')
        (stage/'release-metadata.json').write_text(json.dumps(metadata, indent=2)+'\n', encoding='utf-8')
        (stage/'SHA256SUMS.txt').write_text(
            f"{metadata['apk_sha256']}  {APK_NAME}\n", encoding='utf-8')
        shutil.copyfile(ROOT/'docs/OPEN-RELEASE-NOTES.md', stage/'RELEASE-NOTES-DRAFT.md')
        if uat.clean_commit() != commit or out.exists():
            raise ValueError('Source or output changed during packaging.')
        stage.rename(out)
    print('Local release package prepared:', out)
    print('Nothing published. Review notes, verify checksums, then publish manually if approved.')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest='command', required=True)
    for name in ('build','verify','package'):
        s = sub.add_parser(name)
        s.add_argument('--certificate-sha256',required=True,
                       help='Independently approved signing certificate SHA-256, not APK hash')
        s.add_argument('--apksigner',default='apksigner')
        s.add_argument('--apkanalyzer',default='apkanalyzer')
        if name=='build':
            s.add_argument('--keystore',required=True)
            s.add_argument('--alias',required=True)
        else:
            s.add_argument('--apk',required=True)
        if name=='package':
            s.add_argument('--candidate',required=True)
            s.add_argument('--runs',nargs='+',required=True)
            s.add_argument('--out',required=True)
            s.add_argument('--reviewed',action='store_true')
    args=p.parse_args()
    try:
        if args.command=='build':
            build(args)
        elif args.command=='verify':
            print(json.dumps(verify_apk(args.apk,args.certificate_sha256,
                                       args.apksigner,args.apkanalyzer),indent=2))
        else:
            package(args)
    except (ValueError,OSError,TypeError,KeyError,ParseError,subprocess.SubprocessError) as exc:
        p.exit(1,f'Release preparation stopped: {exc}\n')


if __name__=='__main__':
    main()
