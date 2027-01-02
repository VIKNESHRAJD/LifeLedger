"""Synthetic release-tool regression tests, never real APK or UAT evidence."""
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import release_candidate as rc
import uat

COMMIT='a'*40
HASH='b'*64
CERT='c'*64
XML='<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.vikneshraj.vikneshrajd"><application android:allowBackup="false" android:usesCleartextTraffic="false"/></manifest>'
SIG=f'Signer #1 certificate SHA-256 digest: {CERT}\nSigner #1 certificate DN: CN=Test Synthetic'

class ReleaseCandidateTests(unittest.TestCase):
    def test_verify_synthetic_metadata(self):
        with tempfile.TemporaryDirectory() as tmp:
            apk=Path(tmp)/'test.apk'; apk.write_bytes(b'synthetic, not APK')
            with patch.object(rc,'run_text',side_effect=[SIG,XML,rc.VERSION,rc.BUILD]), patch.object(rc, 'verify_voice_apk'):
                result=rc.verify_apk(apk,CERT)
            self.assertEqual(result['apk_sha256'],uat.sha256(apk))

    def test_reject_wrong_signer_or_version(self):
        with tempfile.TemporaryDirectory() as tmp:
            apk=Path(tmp)/'test.apk'; apk.write_bytes(b'synthetic')
            for outputs in ([SIG,XML,'0.0.0'],[SIG,XML,rc.VERSION,str(int(rc.BUILD)-1)],
                            [SIG.replace(CERT,HASH),XML],
                            [SIG.replace('Test Synthetic','Android Debug'),XML]):
                with self.subTest(outputs=outputs):
                    with patch.object(rc,'run_text',side_effect=outputs):
                        with self.assertRaises(ValueError): rc.verify_apk(apk,CERT)

    def test_reject_empty_artifact(self):
        with tempfile.TemporaryDirectory() as tmp:
            apk=Path(tmp)/'test.apk'; apk.touch()
            with self.assertRaises(ValueError): rc.verify_apk(apk,CERT)

    def test_candidate_mismatch_and_pending_gate(self):
        candidate=uat.new_candidate(COMMIT,{'Android':HASH})
        for metadata,commit in [({'apk_sha256':'d'*64},COMMIT),
                                ({'apk_sha256':HASH},'d'*40),
                                ({'apk_sha256':HASH},COMMIT)]:
            with self.assertRaises(ValueError):
                rc.validate_candidate(candidate,[],metadata,commit)

    def test_desktop_scope_not_silently_excluded(self):
        candidate=uat.new_candidate(COMMIT,{'Android':HASH,'Linux':'d'*64})
        with self.assertRaisesRegex(ValueError,'Android-only'):
            rc.validate_candidate(candidate,[],{'apk_sha256':HASH},COMMIT)

    def test_valid_shape_delegates_to_uat(self):
        candidate=uat.new_candidate(COMMIT,{'Android':HASH})
        with patch.object(uat,'evaluate',return_value=[]) as gate:
            rc.validate_candidate(candidate,[],{'apk_sha256':HASH},COMMIT)
            gate.assert_called_once_with(candidate,[])

if __name__=='__main__':
    unittest.main(verbosity=2)
