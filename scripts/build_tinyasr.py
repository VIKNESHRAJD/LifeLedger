#!/usr/bin/env python3
"""Build the pinned, dependency-free TinyASR engine for Android arm64-v8a.

Uses installed Rust stable + Android NDK. No model downloads, keys or user
records. Native output is deliberately ignored by Git.
"""
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
UPSTREAM = 'https://github.com/dkaraush/tinyasr.git'
REVISION = '82df8aaa266baacd80f54f80459028dd24e55b31'
TARGET = 'aarch64-linux-android'
BRIDGE = ROOT / 'android/app/src/main/cpp/voice_jni.c'
OUTPUT = ROOT / 'android/app/src/main/jniLibs/arm64-v8a/liblifeledger_voice.so'


def run(*args, cwd=None, env=None):
    subprocess.run([str(x) for x in args], cwd=cwd, env=env, check=True)


def native_elf(header):
    # ELF64 little-endian shared object, AArch64 (Android arm64-v8a).
    return (len(header) >= 64 and header[:7] == b'\x7fELF\x02\x01\x01'
            and int.from_bytes(header[16:18], 'little') == 3
            and int.from_bytes(header[18:20], 'little') == 183)


def find_ndk():
    explicit = os.environ.get('LIFELEDGER_NDK')
    sdk = Path(os.environ.get('ANDROID_HOME') or os.environ.get('ANDROID_SDK_ROOT')
               or (Path.home() / 'Library/Android/sdk'))
    candidates = [Path(explicit)] if explicit else list((sdk / 'ndk').glob('*'))
    found = []
    for ndk in candidates:
        props = ndk / 'source.properties'
        if not props.is_file():
            continue
        match = re.search(r'^Pkg.Revision\s*=\s*(\d+(?:\.\d+)+)', props.read_text(), re.M)
        if not match:
            continue
        version = tuple(map(int, match[1].split('.')))
        if version[0] < 28:
            continue
        for compiler in (ndk / 'toolchains/llvm/prebuilt').glob('*/bin/aarch64-linux-android24-clang'):
            if compiler.is_file() and os.access(compiler, os.X_OK):
                found.append((version, compiler))
    if not found:
        raise ValueError('Install Android NDK r28+ via SDK Manager; or set LIFELEDGER_NDK to that installed NDK directory.')
    return max(found, key=lambda x: x[0])[1]


def build():
    if not shutil.which('rustup'):
        raise ValueError('Rustup is required. Install it from https://rustup.rs/ then run this command again.')
    compiler = find_ndk()
    run('rustup', 'target', 'add', '--toolchain', 'stable', TARGET)
    with tempfile.TemporaryDirectory(prefix='lifeledger-tinyasr-') as folder:
        work = Path(folder)
        source = work / 'tinyasr'
        source.mkdir()
        run('git', 'init', '-q', cwd=source)
        run('git', 'remote', 'add', 'origin', UPSTREAM, cwd=source)
        run('git', '-c', 'protocol.file.allow=never', 'fetch', '--depth=1', '--filter=blob:none', 'origin', REVISION, cwd=source)
        # Only engine code / headers: no large model or training files.
        run('git', 'sparse-checkout', 'init', '--cone', cwd=source)
        run('git', 'sparse-checkout', 'set', 'src', 'include', cwd=source)
        run('git', 'checkout', '--detach', 'FETCH_HEAD', cwd=source)
        head = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=source, text=True).strip()
        if head != REVISION:
            raise ValueError('TinyASR source revision mismatch')
        # Verify the exact API reviewed when writing our bridge.
        for name, blob in (
            ('tinyasr.h', '2e97db74fb34a57ca76f9f52c70d263620d5b6be'),
            ('tinylid.h', '67c2980ec9ce21c59df2096e2b38519986e9a090'),
        ):
            data = (source / 'include' / name).read_bytes()
            actual = hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()
            if actual != blob:
                raise ValueError('TinyASR header mismatch: ' + name)
        env = os.environ.copy()
        env['CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER'] = str(compiler)
        # Compile using the NDK linker, without inherited arbitrary Rust flags.
        env.pop('RUSTFLAGS', None)
        env.pop('CARGO_ENCODED_RUSTFLAGS', None)
        target = work / 'target'
        run('rustup', 'run', 'stable', 'cargo', 'build', '--offline', '--release',
            '--features', 'c-api', '--target', TARGET, '--target-dir', target,
            cwd=source, env=env)
        archive = target / TARGET / 'release/libtinyasr.a'
        library = work / OUTPUT.name
        run(compiler, '-std=c11', '-O2', '-fPIC', '-shared', '-Wall', '-Wextra',
            '-I', source / 'include', BRIDGE, archive,
            '-Wl,--no-undefined', '-Wl,--exclude-libs,ALL', '-Wl,-z,max-page-size=16384',
            '-ldl', '-llog', '-lm', '-landroid', '-lunwind', '-o', library)
        with library.open('rb') as stream:
            if not native_elf(stream.read(64)):
                raise ValueError('Unexpected native library format/ABI')
        OUTPUT.parent.mkdir(parents=True, exist_ok=True)
        stage = OUTPUT.with_suffix('.tmp')
        try:
            shutil.copyfile(library, stage)
            stage.replace(OUTPUT)
        finally:
            stage.unlink(missing_ok=True)
    print('Pinned TinyASR ARM64 native library built:', OUTPUT)


if __name__ == '__main__':
    try:
        build()
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        raise SystemExit(f'TinyASR build stopped: {exc}') from None
