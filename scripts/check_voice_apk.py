"""Structural APK check only: runtime recognition still requires physical UAT."""
from pathlib import Path
import zipfile
from build_tinyasr import native_elf

LIBRARY = 'lib/arm64-v8a/liblifeledger_voice.so'
LICENSE = 'assets/tinyasr-license.txt'
VAD_LICENSE = 'assets/silero-vad-license.txt'


def verify_voice_apk(path: Path):
    try:
        with zipfile.ZipFile(path) as archive:
            if any(archive.namelist().count(name) != 1 for name in (LIBRARY, LICENSE, VAD_LICENSE)):
                raise ValueError('APK lacks exactly one ARM64 TinyASR library and required licenses.')
            with archive.open(LIBRARY) as stream:
                if not native_elf(stream.read(64)):
                    raise ValueError('TinyASR native library has unexpected ELF/ABI.')
            with archive.open(LICENSE) as stream:
                if b'Apache License' not in stream.read(200):
                    raise ValueError('TinyASR licence asset is missing or invalid.')
            with archive.open(VAD_LICENSE) as stream:
                if b'MIT License' not in stream.read(200):
                    raise ValueError('Silero license asset is invalid.')
    except (zipfile.BadZipFile, KeyError) as exc:
        raise ValueError('APK native voice structure is invalid.') from exc
