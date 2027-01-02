"""Actual ZIP parser checks with synthetic fixtures; not evidence of an APK build."""
from pathlib import Path
import tempfile
import unittest
import zipfile

from check_voice_apk import LICENSE, LIBRARY, VAD_LICENSE, verify_voice_apk


def elf(machine=183):
    head = bytearray(64)
    head[:7] = b'\x7fELF\x02\x01\x01'
    head[16:18] = (3).to_bytes(2, 'little')
    head[18:20] = machine.to_bytes(2, 'little')
    return bytes(head)


class NativeStructureTests(unittest.TestCase):
    def check(self, contents, valid):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'test.apk'
            with zipfile.ZipFile(path, 'w') as archive:
                for name, data in contents.items():
                    archive.writestr(name, data)
            if valid:
                verify_voice_apk(path)
            else:
                with self.assertRaises(ValueError):
                    verify_voice_apk(path)

    def test_correct_structure(self):
        self.check({LIBRARY: elf(), LICENSE: b'Apache License', VAD_LICENSE: b'MIT License'}, True)

    def test_missing_native(self):
        self.check({LICENSE: b'Apache License', VAD_LICENSE: b'MIT License'}, False)

    def test_wrong_abi(self):
        self.check({LIBRARY: elf(62), LICENSE: b'Apache License', VAD_LICENSE: b'MIT License'}, False)

    def test_missing_license(self):
        self.check({LIBRARY: elf(), VAD_LICENSE: b'MIT License'}, False)

    def test_missing_vad_license(self):
        self.check({LIBRARY: elf(), LICENSE: b'Apache License'}, False)

    def test_bad_library(self):
        self.check({LIBRARY: b'not ELF', LICENSE: b'Apache License', VAD_LICENSE: b'MIT License'}, False)


if __name__ == '__main__':
    unittest.main()
