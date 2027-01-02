"""Check a locally built LifeLedger APK against independently approved release metadata."""
import argparse
from pathlib import Path
import re
import subprocess
import xml.etree.ElementTree as ET

A = '{http://schemas.android.com/apk/res/android}'
PACKAGE = 'com.vikneshraj.vikneshrajd'
ALLOWED = {'android.permission.' + name for name in (
    'INTERNET', 'POST_NOTIFICATIONS', 'RECEIVE_BOOT_COMPLETED',
    'USE_BIOMETRIC', 'USE_FINGERPRINT', 'ACCESS_NETWORK_STATE', 'WAKE_LOCK', 'RECORD_AUDIO'
)} | {PACKAGE + '.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'}

def fingerprint(value):
    value = value.replace(':', '').strip().lower()
    if not re.fullmatch('[a-f0-9]{64}', value):
        raise ValueError('Expected a SHA-256 certificate fingerprint')
    return value

def check(xml, cert, expected):
    root = ET.fromstring(xml)
    app = root.find('application')
    if app is None or root.get('package') != PACKAGE:
        raise ValueError('Unexpected app ID or missing application')
    for name in ['debuggable', 'testOnly', 'allowBackup', 'usesCleartextTraffic']:
        default = 'false' if name in ('debuggable', 'testOnly') else None
        if app.get(A+name, default) != 'false':
            raise ValueError('Review manifest attribute ' + name)
    permissions = {tag.get(A+'name','') for tag in root if tag.tag.startswith('uses-permission')}
    extra = permissions - ALLOWED
    if extra:
        raise ValueError('Review additional permissions: ' + ', '.join(sorted(extra)))
    for tag in app:
        if tag.tag in ('activity','activity-alias','receiver','provider','service') and tag.get(A+'exported') == 'true':
            if tag.tag == 'activity' and tag.get(A+'name') in ('.MainActivity', PACKAGE+'.MainActivity'):
                continue
            # Google Play Services account revocation: exact component and permission.
            revocation_service = 'com.google.android.gms.auth.api.signin.RevocationBoundService'
            revocation_permission = 'com.google.android.gms.auth.api.signin.permission.REVOCATION_NOTIFICATION'
            if tag.get(A+'name') == revocation_service or tag.get(A+'permission') == revocation_permission:
                if (tag.tag == 'service' and tag.get(A+'name') == revocation_service
                        and tag.get(A+'permission') == revocation_permission
                        and not any(p.get(A+'name') == revocation_permission
                                    for p in root.findall('permission'))):
                    continue
                raise ValueError('Review Google account revocation component')
            if tag.get(A+'permission') in ('android.permission.DUMP','android.permission.BIND_JOB_SERVICE'):
                continue
            raise ValueError('Review exported component ' + tag.get(A+'name','unknown'))
    hashes = re.findall(r'^Signer #\d+ certificate SHA-256 digest:\s*([a-fA-F0-9:]+)\s*$', cert, re.M)
    if len(hashes) != 1 or fingerprint(hashes[0]) != fingerprint(expected):
        raise ValueError('Expected exactly one approved release signer')
    if re.search(r'CN\s*=\s*Android Debug',cert,re.I):
        raise ValueError('Android debug certificate rejected')

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('apk',type=Path)
    p.add_argument('--sha256', required=True,help='Trusted release certificate SHA-256, not APK hash')
    p.add_argument('--apkanalyzer',default='apkanalyzer')
    p.add_argument('--apksigner',default='apksigner')
    a=p.parse_args()
    def run(*cmd):
        return subprocess.run([*cmd,str(a.apk.resolve())],check=True,timeout=120,
                              stdout=subprocess.PIPE,text=True).stdout
    try:
        if not a.apk.is_file(): raise ValueError('APK missing')
        cert=run(a.apksigner,'verify','--print-certs')
        check(run(a.apkanalyzer,'manifest','print'),cert,a.sha256)
    except (ValueError,ET.ParseError,OSError,subprocess.SubprocessError) as e:
        p.exit(1,'Release check stopped: '+str(e)+'\n')
    print('APK signature, certificate pin and selected manifest checks passed.')

if __name__=='__main__': main()
