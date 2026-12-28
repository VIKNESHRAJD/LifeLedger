#!/usr/bin/env python3
"""Prepare a disposable Android demo source tree. Never modify the production tree."""
import argparse
import json
from pathlib import Path
import re
import shutil
import sys
import tempfile
import xml.etree.ElementTree as ET

APP_ID = 'com.vikneshraj.vikneshrajd'
DEMO_ID = APP_ID + '.demo'
ANDROID = '{http://schemas.android.com/apk/res/android}'
TOOLS = '{http://schemas.android.com/tools}'
SECURE = 'window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)'
EXCLUDED = re.compile(r'(^[.]|secret|credential|keystore|key[.]properties|local[.]properties|google-services[.]json|client[_-]?id|signing|\.(?:jks|pem|key|p12|pfx|apk|aab|db|sqlite3?|bak|zip)$)', re.I)
ROOT_FILES = ('pubspec.yaml','pubspec.lock','analysis_options.yaml','LICENSE','NOTICE','THIRD_PARTY_NOTICES.md')
ANDROID_FILES = ('build.gradle.kts','build.gradle','settings.gradle.kts','settings.gradle','gradle.properties','gradlew','gradlew.bat','app/build.gradle.kts','app/build.gradle','app/proguard-rules.pro','gradle/wrapper/gradle-wrapper.properties','gradle/wrapper/gradle-wrapper.jar')

def replace_once(s, old, new, label):
    if s.count(old) != 1:
        raise ValueError(f'{label}: expected exactly one source match')
    return s.replace(old,new,1)


def demo_titles(src):
    main = Path('lib/main.dart')
    shell = Path('lib/app_shell.dart')
    source = (src/main).read_text(encoding='utf-8')
    source = replace_once(source, "title: 'LifeLedger',", "title: 'LifeLedger Demo',", 'Dart title')
    if "part 'app_shell.dart';" in source:
        return {
            main: source,
            shell: replace_once((src/shell).read_text(encoding='utf-8'), "                'LifeLedger',", "                'LifeLedger Demo',", 'Dart app bar'),
        }
    return {main: replace_once(source, "                'LifeLedger',", "                'LifeLedger Demo',", 'Dart app bar')}

def prepare(src, dest):
    src, dest = src.resolve(), dest.resolve()
    if dest.exists() or dest == src or src in dest.parents or dest in src.parents:
        raise ValueError('Choose a new destination outside the LifeLedger repository')
    if not (src/'lib/main.dart').is_file() or not (src/'pubspec.yaml').is_file():
        raise ValueError('Not a LifeLedger source directory')
    gradle = src/'android/app/build.gradle.kts'
    manifest = src/'android/app/src/main/AndroidManifest.xml'
    activities = list((src/'android/app/src/main').rglob('MainActivity.kt'))
    if len(activities) != 1 or not gradle.is_file() or not manifest.is_file():
        raise ValueError('Expected the Kotlin Android layout; no demo generated')
    activity = activities[0]
    g = gradle.read_text()
    if 'applicationIdSuffix' in g or 'productFlavors' in g or 'sharedUserId' in manifest.read_text():
        raise ValueError('Custom Android IDs/flavors or shared storage require manual review')
    g = replace_once(g, f'applicationId = "{APP_ID}"', f'applicationId = "{DEMO_ID}"', 'application ID')
    a = activity.read_text()
    a = replace_once(a, SECURE, f'''// Disposable demo copy only: release builds and other IDs remain secure.
        val demoCapture = packageName == "{DEMO_ID}" &&
            (applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (!demoCapture) {{
            {SECURE}
        }}''', 'secure window')
    m = replace_once(manifest.read_text(), 'android:label="LifeLedger"', 'android:label="LifeLedger Demo"', 'app label')
    if 'android:allowBackup="false"' not in m:
        raise ValueError('Expected disabled Android backups')
    # Label both the application and the refactored shell in the demo copy.
    ui_files = demo_titles(src)
    files = [src/n for n in ROOT_FILES if (src/n).is_file()]
    for folder in ('lib','assets','android/app/src'):
        for p in (src/folder).rglob('*'):
            if p.is_symlink():
                raise ValueError(f'Symlink in app sources: {p.relative_to(src)}')
            if p.is_file() and not any(EXCLUDED.search(part) for part in p.relative_to(src).parts):
                files.append(p)
    for n in ANDROID_FILES:
        p = src/'android'/n
        if p.is_file(): files.append(p)
    if activity not in files or manifest not in files or gradle not in files:
        raise ValueError('Required Android source was excluded')
    if any(p.is_symlink() or not p.resolve().is_relative_to(src) for p in files):
        raise ValueError('Source contains symlinks or external paths')
    dest.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.lifeledger-demo-',dir=dest.parent) as temp:
        out=Path(temp)/'copy'; out.mkdir()
        for p in files:
            target=out/p.relative_to(src)
            target.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(p,target)
        for relative,value in [(gradle.relative_to(src),g),(activity.relative_to(src),a),(manifest.relative_to(src),m),*ui_files.items()]:
            (out/relative).write_text(value, encoding='utf-8')
        # Deny INTERNET in final debug merged manifest (verified separately after build).
        ET.register_namespace('android',ANDROID[1:-1])
        ET.register_namespace('tools',TOOLS[1:-1])
        debug = out/'android/app/src/debug/AndroidManifest.xml'
        debug.parent.mkdir(parents=True,exist_ok=True)
        tree=ET.parse(debug) if debug.is_file() else ET.ElementTree(ET.Element('manifest'))
        root=tree.getroot()
        for child in list(root):
            if child.tag in ('uses-permission','uses-permission-sdk-23') and child.get(ANDROID+'name')=='android.permission.INTERNET':
                root.remove(child)
        for tag in ('uses-permission','uses-permission-sdk-23'):
            ET.SubElement(root,tag,{ANDROID+'name':'android.permission.INTERNET',TOOLS+'node':'remove'})
        tree.write(debug,encoding='utf-8',xml_declaration=True)
        (out/'DEMO-ONLY.json').write_text(json.dumps({'applicationId':DEMO_ID,'build':'debug-only','data':'fictional only; use an empty test emulator'},indent=2)+'\n')
        if dest.exists(): raise ValueError('Destination appeared during preparation')
        out.rename(dest)
    print(f'Disposable source prepared at {dest}; original source unchanged.')
    print('Review copied assets and use only a fresh emulator. Do not import files or sign in.')

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('source',type=Path); p.add_argument('destination',type=Path)
    p.add_argument('--apply',action='store_true')
    args=p.parse_args()
    if not args.apply:
        print(f'Preview: create separate source at {args.destination}, with application ID {DEMO_ID}.')
        print('No changes made; run with --apply to prepare the copy.')
        return
    try: prepare(args.source.expanduser(),args.destination.expanduser())
    except (OSError,ValueError,ET.ParseError) as exc: p.exit(1,f'Stopped: {exc}\n')

if __name__=='__main__': main()
