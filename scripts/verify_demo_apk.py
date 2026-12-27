#!/usr/bin/env python3
"""Fail closed if a demo APK does not have the required package and permission properties."""
import argparse
from pathlib import Path
import subprocess
import sys

def verify(tool, apk):
    def get(command):
        return subprocess.run([str(tool),'manifest',command,str(apk)],check=True,capture_output=True,text=True,timeout=60).stdout.strip()
    if get('application-id') != 'com.vikneshraj.vikneshrajd.demo':
        raise ValueError('Wrong package ID; do not install')
    if get('debuggable').lower() != 'true':
        raise ValueError('APK is not debuggable; do not install')
    if 'android.permission.INTERNET' in get('permissions'):
        raise ValueError('APK has INTERNET permission; do not install')
    print('APK package, debug status and absence of INTERNET permission verified.')
    print('This does not verify UI protection or storage isolation on a running device.')

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('apkanalyzer',type=Path); p.add_argument('apk',type=Path)
    args=p.parse_args()
    try: verify(args.apkanalyzer,args.apk)
    except (OSError,ValueError,subprocess.SubprocessError) as exc: p.exit(1,f'Verification failed: {exc}\n')
if __name__=='__main__': main()
