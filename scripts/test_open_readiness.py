"""Synthetic coverage for the structural gate."""
import tempfile
import unittest
from pathlib import Path
import check_open_readiness as gate

class GateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.tracked = set(gate.REQUIRED)
        for name in self.tracked:
            p = self.root / name
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text("fixture")
        (self.root / "LICENSE").write_text("Apache License\nVersion 2.0")
        (self.root / "android/app/build.gradle.kts").write_text(
            'import java.io.File\nval supplied = File(signingEnv("LIFELEDGER_KEYSTORE"))\n'
            'lifeledgerProduction\nLIFELEDGER_PRODUCTION_SIGNING\n')

    def test_complete_shape(self):
        self.assertEqual(gate.inspect(self.root, self.tracked), [])

    def test_untracked_required(self):
        self.tracked.remove("SECURITY.md")
        self.assertIn("Required file not tracked: SECURITY.md",
                      gate.inspect(self.root, self.tracked))

    def test_missing_file(self):
        (self.root / "docs/OPEN-PHASE14.md").unlink()
        self.assertTrue(gate.inspect(self.root, self.tracked))

    def test_sensitive_artifacts(self):
        self.tracked.update({"uat-results/owner.json", "release-artifacts/meta.json", "keys/release.jks"})
        findings = gate.inspect(self.root, self.tracked)
        self.assertEqual(len(findings), 3)

    def test_old_signing_reference(self):
        (self.root / "android/app/build.gradle.kts").write_text(
            'val supplied = java.io.File(signingEnv("LIFELEDGER_KEYSTORE"))')
        self.assertTrue(gate.inspect(self.root, self.tracked))

    def test_wrong_license(self):
        (self.root / "LICENSE").write_text("not the expected license")
        self.assertTrue(gate.inspect(self.root, self.tracked))

if __name__ == "__main__":
    unittest.main(verbosity=2)
