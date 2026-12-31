#!/usr/bin/env python3
"""Generate a separate Windows/Linux LifeLedger companion from the shared source."""
import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PACKAGE = "lifeledger_continuum"
SHARED_TESTS = (
    "continuum_test.dart", "chronos_adaptive_test.dart",
    "app_release_test.dart", "cortex_test.dart",
)
ADDED = {"file_selector": "1.1.0", "sqflite_common_ffi": "2.4.8"}
SHARED_PACKAGES = {"material_ui", "path", "path_provider", "sqflite", "cryptography"}
SDK_LIBS = {"async", "convert", "io", "isolate", "math", "typed_data"}
DIRECTIVE = re.compile(r"""^\s*(import|export|part)\s+(['"])([^'"]+)\2([^;]*);""", re.M)
FLAT = re.compile(r"^[a-zA-Z0-9_]+\.dart$")


def platform_for_host(host):
    if host == "win32":
        return "windows"
    if host.startswith("linux"):
        return "linux"
    return None


def check_destination(source, destination):
    if destination.exists() or destination.is_symlink():
        raise ValueError("Choose a new destination directory; existing files will not be replaced.")
    if source == destination or source in destination.parents or destination in source.parents:
        raise ValueError("Choose a separate destination outside the source repository.")


def required_text(root, relative):
    target = (root / relative).resolve()
    if root.resolve() not in target.parents or not target.is_file():
        raise ValueError(f"Missing or unsafe source file: {relative}")
    return target.read_text(encoding="utf-8")


def directive_uris(text):
    for m in DIRECTIVE.finditer(text):
        if re.search(r"\bif\s*\(", m[4]):
            raise ValueError("Conditional import/export requires a platform adapter review.")
        yield m[3]


def locked_version(lock, name):
    match = re.search(
        rf"^  {re.escape(name)}:[ \t]*\n((?:(?: {{4,}}[^\n]*)\n)*)",
        lock, re.M,
    )
    version = re.search(r"""^    version:\s*["']?([0-9][0-9A-Za-z.+-]*)""",
                        match[1] if match else "", re.M)
    if (not match or not version or
            not re.search(r"^    source: hosted\s*$", match[1], re.M)):
        raise ValueError(f"Missing hosted locked package {name}; run flutter pub get in the Android project.")
    return version[1]


def plan(source):
    pub = required_text(source, "pubspec.yaml")
    lock = required_text(source, "pubspec.lock")
    package = re.search(r"(?m)^name:\s*([a-z][a-z0-9_]*)\s*$", pub)
    version = re.search(r"(?m)^version:\s*(\d+\.\d+\.\d+\+[1-9]\d*)\s*$", pub)
    note = re.search(r'(?m)^lifeledger_release_note:[ \t]*("[^\r\n]*")[ \t]*$', pub)
    sdk = re.search(r"(?m)^  sdk:[ \t]*([^\r\n]+)$", pub)
    if not package or package[1] != "vikneshrajd" or not version or not note or not sdk:
        raise ValueError("Expected a LifeLedger source checkout with valid release metadata.")
    if not (source / "docs/OPEN-PHASE11.md").is_file():
        raise ValueError("Apply and validate Phase 11 first.")
    templates = HERE / "templates"
    modules = {f.name.removesuffix(".template"): f.read_text(encoding="utf-8") for f in templates.glob("*.dart.template")}
    required = {"main.dart", "continuum_documents.dart", "continuum_surface.dart",
                "chronos_adaptive_sources.dart", "chronos_adaptive_surface.dart"}
    if set(modules) != required:
        raise ValueError("Incomplete desktop adapters.")
    tests = {name: required_text(source, f"test/{name}") for name in SHARED_TESTS}
    tests.update({f.name.removesuffix(".template"): f.read_text(encoding="utf-8") for f in (HERE / "tests").glob("*.dart.template")})
    dependencies = dict(ADDED)
    pending = [("lib", name) for name in modules] + [("test", name) for name in tests]
    visited = set()

    def add_module(name):
        if not FLAT.fullmatch(name):
            raise ValueError(f"Unsupported local module: {name}")
        if name not in modules:
            modules[name] = required_text(source, f"lib/{name}")
        pending.append(("lib", name))

    while pending:
        kind, name = pending.pop()
        if (kind, name) in visited:
            continue
        visited.add((kind, name))
        content = (tests if kind == "test" else modules)[name]
        for uri in directive_uris(content):
            if uri.startswith("dart:"):
                if uri[5:] not in SDK_LIBS:
                    raise ValueError(f"Unreviewed Dart platform library: {uri}")
            elif uri.startswith("package:"):
                dep, _, item = uri[8:].partition("/")
                if dep in {package[1], PACKAGE}:
                    add_module(item)
                elif dep == "flutter":
                    pass
                elif dep == "flutter_test" and kind == "test":
                    pass
                elif dep in ADDED:
                    pass
                elif dep in SHARED_PACKAGES:
                    dependencies[dep] = locked_version(lock, dep)
                else:
                    raise ValueError(f"Unreviewed dependency in {kind}/{name}: {dep}")
            elif ":" not in uri:
                if kind == "test":
                    raise ValueError(f"Use a package import in desktop tests: {uri}")
                add_module(uri)
            else:
                raise ValueError(f"Unsupported import: {uri}")
    old_prefix = f"package:{package[1]}/"
    new_prefix = f"package:{PACKAGE}/"
    modules = {k: v.replace(old_prefix, new_prefix) for k, v in modules.items()}
    tests = {k: v.replace(old_prefix, new_prefix) for k, v in tests.items()}
    manifest = (
        f"name: {PACKAGE}\npublish_to: none\nversion: {version[1]}\n"
        f"lifeledger_release_note: {note[1]}\nenvironment:\n  sdk: {sdk[1]}\n"
        "dependencies:\n  flutter:\n    sdk: flutter\n"
        + "".join(f'  {k}: "{v}"\n' for k, v in sorted(dependencies.items()))
        + "dev_dependencies:\n  flutter_test:\n    sdk: flutter\n"
        "flutter:\n  uses-material-design: true\n  assets:\n    - pubspec.yaml\n"
    )
    return modules, tests, manifest, dependencies


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", nargs="?", type=Path)
    parser.add_argument("--check", action="store_true", help="read-only dependency-closure check")
    parser.add_argument("--platform", choices=("windows", "linux"))
    args = parser.parse_args()
    host = platform_for_host(sys.platform)
    target = args.platform or host
    if target is None:
        parser.error("Select --platform linux or --platform windows for a read-only check.")
    source = args.source.expanduser().resolve()
    if args.destination and args.destination.expanduser().is_symlink():
        parser.error('Destination may not be a symbolic link.')
    destination = args.destination.expanduser().resolve() if args.destination else None
    try:
        if destination:
            check_destination(source, destination)
        modules, tests, manifest, deps = plan(source)
    except (ValueError, OSError) as exc:
        parser.error(str(exc))
    print(f"{target}: {len(modules)} modules, {len(tests)} test files, {len(deps)} non-SDK dependencies.")
    print("Direct dependencies:", ", ".join(f"{k}={v}" for k, v in sorted(deps.items())))
    if args.check:
        print("Read-only preflight passed; native compilation and tests are still required.")
        return
    if host != target:
        parser.error("Generate and build on the matching Windows or Linux host.")
    if destination is None:
        parser.error("Choose a new destination for generation.")
    flutter = shutil.which("flutter")
    dart = shutil.which("dart")
    if not flutter or not dart:
        parser.error("Install the matching Flutter SDK and ensure flutter and dart are on PATH.")

    def run(*cmd, cwd=None):
        subprocess.run(cmd, cwd=cwd, check=True)

    # No generated project, private records or host configuration is copied
    # from Android. The only source files written are in the new destination.
    destination.mkdir(parents=True, exist_ok=False)
    run(flutter, "create", "--no-pub", f"--platforms={target}",
        "--project-name", PACKAGE, "--org", "com.vikneshraj", str(destination))
    for name, content in modules.items():
        (destination / "lib" / name).write_text(content, encoding="utf-8")
    test_dir = destination / "test"
    test_dir.mkdir(exist_ok=True)
    (test_dir / "widget_test.dart").unlink(missing_ok=True)
    for name, content in tests.items():
        (test_dir / name).write_text(content, encoding="utf-8")
    # The fresh template references flutter_lints, which is not part of the
    # generated companion dependency plan. The analyzer still checks Dart code.
    (destination / "analysis_options.yaml").unlink(missing_ok=True)
    (destination / "pubspec.yaml").write_text(manifest, encoding="utf-8")
    run(flutter, "pub", "get", cwd=destination)
    run(dart, "format", "lib", "test", cwd=destination)
    run(flutter, "analyze", cwd=destination)
    run(flutter, "test", cwd=destination)
    print(f"Companion prepared: {destination}. Run flutter build {target} --debug there.")


if __name__ == "__main__":
    main()
