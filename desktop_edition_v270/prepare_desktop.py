#!/usr/bin/env python3
"""Create a separate Flutter desktop project from verified Aperture sources."""
import argparse, os, re, shutil, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MODULES = '''ledger_data finance_models organiser_models personalisation ledger_export
finance_page organiser_page organiser_export backup_crypto security_policy nocturne_theme
report_engine report_export report_page assistant_engine assistant_context assistant_memory assistant_page sync_policy sync_page'''.split()

def fail(message):
    raise SystemExit(message)

def prepare_sources(source):
    pub = (source / 'pubspec.yaml').read_text()
    if not re.search(r'^version:\s*2\.(?:7|8)\.0(?:\+\d+)?\s*$', pub, re.M):
        fail('Expected validated Android V2.7.0 source (Relay).')
    libs = {}
    for module in MODULES:
        path = source / 'lib' / (module + '.dart')
        if not path.is_file(): fail(f'Missing {path.name}; complete V2.7.0 first.')
        libs[path.name] = path.read_text().replace('package:flutter/material.dart', 'package:material_ui/material_ui.dart')
    for name in ['desktop_main.dart','desktop_policy.dart']:
        libs[name] = (HERE / 'lib' / name).read_text()
    # In the desktop copy only, replace the Android-only document bridge.
    export = libs['ledger_export.dart']
    export, n = re.subn(r"import\s+['\"]package:flutter/services.dart['\"];", "import 'dart:typed_data';\nimport 'package:file_selector/file_selector.dart';", export, count=1)
    if n != 1: fail('Unexpected ledger_export.dart import; no files generated.')
    bridge = '''Future<bool> saveDocument(String name, String mime, Uint8List data) async {
  final location = await getSaveLocation(suggestedName: name);
  if (location == null) return false;
  await XFile.fromData(data, mimeType: mime, name: name).saveTo(location.path);
  return true;
}
Future<String?> readBackup() async {
  final file = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'Ledger backup', extensions: ['json', 'llbackup'])]);
  if (file == null) return null;
  if (await file.length() > 22 * 1024 * 1024) throw const FormatException('Backup exceeds supported size');
  return utf8.decode(await file.readAsBytes());
}

'''
    export, n = re.subn(r"const\s+_documents\s*=\s*MethodChannel\([^;]+;.*?(?=Uint8List\s+buildWorkbook\s*\()", lambda _: bridge, export, flags=re.S)
    if n != 1: fail('Unexpected document bridge; no files generated.')
    libs['ledger_export.dart'] = export
    # The phone's native PDF generator cannot run on desktop. Remove its UI entry.
    report = libs['report_page.dart']
    report, n = re.subn(r"OutlinedButton\.icon\(\s*onPressed:\s*exporting\s*\?\s*null\s*:\s*\(\)\s*=>\s*_export\(true\)\s*,\s*icon:\s*const\s+Icon\(Icons\.picture_as_pdf_outlined\s*,?\)\s*,\s*label:\s*const\s+Text\(['\"]Export PDF summary['\"]\s*,?\)\s*,?\s*\)\s*,", '', report, count=1)
    if n != 1: fail('Unexpected Reporting Studio PDF action; no files generated.')
    libs['report_page.dart'] = report
    # Verify local imports are all available. Copy extra relative libraries only if
    # explicitly supported; never silently copy platform-specific modules.
    for name, text in libs.items():
        for imported in re.findall(r"(?:import|export)\s+['\"]([^'\"]+)['\"]", text):
            if ':' not in imported and imported not in libs:
                fail(f'{name} requires {imported}; inspect source before building.')
    # Preserve existing direct library versions from phone lockfile.
    lock = (source / 'pubspec.lock').read_text()
    deps = {}
    names = {m for text in libs.values() for m in re.findall(r"(?:import|export)\s+['\"]package:([\w_]+)/", text)}
    for name in sorted(names - {'flutter','file_selector','sqflite_common_ffi'}):
        match = re.search(r'^  '+re.escape(name)+r':\s*\n((?:^    .*\n|^      .*\n)*)', lock, re.M)
        version = re.search(r'^    version:\s*[\"\']?([0-9][^\s\"\']*)', match[1], re.M) if match else None
        if not version: fail(f'Cannot find locked version of {name}; run flutter pub get in the phone project first.')
        deps[name] = version[1]
    deps['file_selector'] = '^1.0.3'
    deps['sqflite_common_ffi'] = '^2.4.0'
    return libs, deps

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('source', type=Path, help='Existing phone project')
    parser.add_argument('destination', type=Path, help='New desktop project directory (must not exist)')
    parser.add_argument('--check', action='store_true', help='Validate source inputs only; no project generated')
    args = parser.parse_args()
    source, dest = args.source.expanduser().resolve(), args.destination.expanduser().resolve()
    libs, deps = prepare_sources(source)
    print(f'Validated {len(libs)} source modules. Direct dependencies: {", ".join(deps)}')
    if args.check: return
    if dest.exists() or source == dest or source in dest.parents: fail('Choose a new directory outside the phone repository.')
    if sys.platform.startswith('linux'): platform = 'linux'
    elif sys.platform == 'win32': platform = 'windows'
    else: fail('Run on the target Linux or Windows computer. Mac desktop is not part of this release.')
    flutter = shutil.which('flutter')
    if not flutter: fail('Flutter is not on PATH. Install Flutter and validate desktop toolchain first.')
    def run(*args, cwd=None):
        subprocess.run([flutter, *args], cwd=cwd, check=True)
    run('create','--no-pub',f'--platforms={platform}','--project-name','lifeledger_desktop','--org','com.vikneshraj',str(dest))
    # All work takes place in the newly created, separate project.
    for name, text in libs.items():
        (dest/'lib'/name).write_text(text, encoding='utf-8')
    shutil.copyfile(dest/'lib/desktop_main.dart', dest/'lib/main.dart')
    (dest/'lib/desktop_main.dart').unlink()
    pubspec = '''name: lifeledger_desktop
publish_to: none
version: 2.7.0+21
environment:
  sdk: '>=3.10.0 <4.0.0'
dependencies:
  flutter:
    sdk: flutter
'''
    pubspec += ''.join(f'  {name}: "{version}"\n' for name, version in sorted(deps.items()))
    pubspec += '''dev_dependencies:
  flutter_test:
    sdk: flutter
flutter:
  uses-material-design: true
'''
    (dest/'pubspec.yaml').write_text(pubspec)
    # Use a small desktop-specific lint config (no undeclared flutter_lints).
    (dest/'analysis_options.yaml').write_text('analyzer:\n  exclude:\n    - build/**\n')
    testdir=dest/'test'; testdir.mkdir(exist_ok=True)
    if (testdir/'widget_test.dart').exists(): (testdir/'widget_test.dart').unlink()
    shutil.copyfile(HERE/'test/desktop_test.dart',testdir/'desktop_test.dart')
    (testdir/'sync_policy_test.dart').write_text((source/'test/sync_policy_test.dart').read_text().replace('package:vikneshrajd/', 'package:lifeledger_desktop/'))
    shutil.copyfile(HERE/'README.md',dest/'DESKTOP-README.md')
    shutil.copyfile(HERE/'install_linux.sh',dest/'install_linux.sh')
    run('pub','get',cwd=dest)
    run('analyze',cwd=dest)
    run('test',cwd=dest)
    print(f'Desktop source ready: {dest}\nBuild on this computer: flutter build {platform} --release')
if __name__ == '__main__': main()
