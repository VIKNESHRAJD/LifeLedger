"""Test the desktop generator without running Flutter or touching user records."""
import hashlib
import re
from unittest.mock import patch
import tempfile
import unittest
from pathlib import Path

from prepare_desktop import (
    PACKAGE, check_destination, directive_uris, locked_version,
    plan, platform_for_host, required_text,
)

ROOT = Path(__file__).resolve().parent.parent


class GeneratorTests(unittest.TestCase):
    def test_platform_selection(self):
        self.assertEqual(platform_for_host("win32"), "windows")
        self.assertEqual(platform_for_host("linux"), "linux")
        self.assertIsNone(platform_for_host("darwin"))

    def test_destination_rejects_existing_nested_and_ancestor(self):
        with tempfile.TemporaryDirectory() as folder:
            base = Path(folder).resolve()
            source = base / "source"
            source.mkdir()
            for invalid in (base, source, source / "desktop"):
                with self.assertRaises(ValueError):
                    check_destination(source, invalid)
            check_destination(source, base / "new companion")

    def test_conditional_import_requires_review(self):
        with self.assertRaises(ValueError):
            list(directive_uris("import 'a.dart' if (dart.library.io) 'b.dart';"))

    def test_lockfile_requires_hosted_dependency(self):
        hosted = "  demo:\n    source: hosted\n    version: \"1.2.3\"\n"
        self.assertEqual(locked_version(hosted, "demo"), "1.2.3")
        with self.assertRaises(ValueError):
            locked_version(hosted.replace("hosted", "path"), "demo")

    def test_version_generation_accepts_real_release_versions(self):
        for version in ("2.33.0+50", "2.34.0+51", "2.35.0+52", "2.36.0+53", "2.37.0+54", "2.38.0+55"):
            def read(source, name):
                value = required_text(source, name)
                return re.sub(r"(?m)^version:.*$", "version: " + version, value) if name == "pubspec.yaml" else value
            with self.subTest(version=version), patch("prepare_desktop.required_text", side_effect=read):
                _, _, manifest, _ = plan(ROOT)
                self.assertIn("version: " + version + "\n", manifest)

    def test_actual_source_plan_has_desktop_adapters_and_no_mobile_plugins(self):
        # Run this after installation from the repository, not the ZIP.
        files = [ROOT / "pubspec.yaml", ROOT / "pubspec.lock", ROOT / "lib/main.dart"]
        def fingerprints():
            return [hashlib.sha256(f.read_bytes()).digest() for f in files]
        before = fingerprints()
        modules, tests, manifest, deps = plan(ROOT)
        self.assertEqual(fingerprints(), before)
        self.assertIn("desktop_platform_test.dart", tests)
        self.assertIn("continuum_test.dart", tests)
        self.assertIn("security_policy.dart", modules)
        self.assertIn("File(location.path)", modules["continuum_documents.dart"])
        self.assertNotIn("MethodChannel", modules["chronos_adaptive_sources.dart"])
        self.assertIn(f"name: {PACKAGE}", manifest)
        version = re.search(r"(?m)^version:.+$", files[0].read_text())[0]
        self.assertIn(version + "\n", manifest)
        self.assertIn("file_selector", deps)
        self.assertIn("sqflite_common_ffi", deps)
        self.assertTrue({"google_sign_in", "local_auth", "google_mlkit_text_recognition"}.isdisjoint(deps))
        self.assertNotIn("package:vikneshrajd/", "".join(tests.values()))


if __name__ == "__main__":
    unittest.main()
