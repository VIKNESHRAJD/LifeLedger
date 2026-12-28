#!/usr/bin/env python3
"""Capture a single Android screen into an external review directory."""
import argparse
from pathlib import Path
import re
import struct
import subprocess
import sys

PNG = b'\x89PNG\r\n\x1a\n'

def dimensions(data):
    if len(data) < 33 or not data.startswith(PNG) or data[12:16] != b'IHDR':
        raise ValueError('Device did not return a PNG')
    width, height = struct.unpack('>II', data[16:24])
    if not width or not height or not data.endswith(b'IEND\xaeB`\x82'):
        raise ValueError('Incomplete PNG')
    return width, height

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--serial', required=True)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--name', required=True)
    args = parser.parse_args()
    if not re.fullmatch(r'[a-z][a-z0-9-]{0,50}', args.name):
        parser.error('Use a short lowercase name, e.g. today')
    if not re.fullmatch(r'[A-Za-z0-9_.:-]+', args.serial):
        parser.error('Invalid device serial')
    output = args.output.expanduser().resolve()
    repo = Path(__file__).resolve().parents[1]
    if output == repo or repo in output.parents or any((p / '.git').exists() for p in (output, *output.parents)):
        parser.error('Use a private review directory outside Git repositories')
    target = output / (args.name + '.png')
    if target.exists():
        parser.error('File exists; choose a new name')
    print('Only capture a spare test device with fictional data. No upload is performed.')
    if input('Type CAPTURE to confirm the device and screen are safe: ') != 'CAPTURE':
        parser.exit(1, 'Cancelled\n')
    try:
        state = subprocess.run(['adb', '-s', args.serial, 'get-state'], capture_output=True, check=True, timeout=15)
        if state.stdout.strip() != b'device':
            raise ValueError('Device is not ready')
        result = subprocess.run(['adb', '-s', args.serial, 'exec-out', 'screencap', '-p'], capture_output=True, check=True, timeout=30)
        width, height = dimensions(result.stdout)
        output.mkdir(parents=True, exist_ok=True)
        with target.open('xb') as file:
            file.write(result.stdout)
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        parser.exit(1, f'Capture failed: {exc}\n')
    print(f'Saved {target} ({width} x {height}). Review manually before committing.')

if __name__ == '__main__':
    main()
