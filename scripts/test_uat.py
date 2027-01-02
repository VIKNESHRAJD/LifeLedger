"""Synthetic tests only: no simulated result is saved as release evidence."""
import copy
import unittest
from uat import catalog, evaluate, new_candidate, new_run, read_json, ROOT, VERSION, version_from_pubspec

COMMIT = 'a' * 40
APK = 'b' * 64
DESKTOP = 'c' * 64


def claimed_candidate(desktop=False):
    manifest = new_candidate(COMMIT, {'Android': APK, **({'Linux': DESKTOP} if desktop else {})})
    for row in manifest['checks'].values():
        row.update(status='PASS', evidence='SYNTHETIC UNIT TEST ONLY')
    return manifest


def claimed_run(manifest, platform='Android', role='maintainer', tester='t1', device='d1'):
    run = new_run(manifest, platform, role, tester, device,
                  'physical' if platform == 'Android' else 'native',
                  'Synthetic OS', manifest['artifacts'][platform])
    run.update(build_kind='release', fictional_data_only=True)
    for row in run['cases'].values():
        row.update(status='PASS', evidence='SYNTHETIC UNIT TEST ONLY')
    if role == 'independent':
        run['feedback'].update(consent=True, rating=3, comment='Synthetic response', blocking_concern=False)
    return run


class GateTests(unittest.TestCase):
    def setUp(self):
        self.candidate = claimed_candidate()
        self.maintainer = claimed_run(self.candidate)
        self.independent = claimed_run(self.candidate, role='independent', tester='t2', device='d2')

    def test_version_tracks_pubspec(self):
        self.assertEqual(version_from_pubspec('name: example\nversion: 9.2.1+87\n'), '9.2.1+87')
        self.assertEqual(self.candidate['version'], VERSION)
        self.assertEqual(VERSION, version_from_pubspec((ROOT / 'pubspec.yaml').read_text(encoding='utf-8')))

    def test_version_rejects_missing_duplicate_or_invalid_build(self):
        for source in ('name: example', 'version: 2.32.0', 'version: 2.32.0+0',
                       'version: 2.32.0+49\nversion: 2.32.0+50'):
            with self.subTest(source=source):
                with self.assertRaises(ValueError):
                    version_from_pubspec(source)

    def test_catalog_and_financial_fixture(self):
        cases = catalog()
        self.assertEqual(len(cases), 69)
        self.assertEqual(sum(c['independent'] for c in cases), 29)
        f = read_json(ROOT / 'docs/uat/finance-fixture.json')
        income = sum(e['paise'] for e in f['entries'] if e['income'])
        expense = sum(e['paise'] for e in f['entries'] if not e['income'])
        balances = {a['id']: a['opening'] for a in f['accounts']}
        for e in f['entries']:
            balances[e['account_id']] += e['paise'] if e['income'] else -e['paise']
        for t in f['transfers']:
            balances[t['source']] -= t['paise']
            balances[t['destination']] += t['paise']
        self.assertEqual((income, expense, income-expense), tuple(f['expected'][k] for k in ('income','expense','net')))
        self.assertEqual(balances, f['expected']['account_balances'])
        self.assertEqual(sum(balances.values()), f['expected']['total_balances'])

    def test_valid_synthetic_shape(self):
        self.assertEqual(evaluate(self.candidate, [self.maintainer, self.independent]), [])

    def test_new_drafts_block(self):
        candidate = new_candidate(COMMIT, {'Android': APK})
        run = new_run(candidate, 'Android', 'maintainer', 't1', 'd1', 'physical', 'Android 13', APK)
        self.assertTrue(evaluate(candidate, [run]))

    def test_fail_blocked_missing_evidence_and_issue(self):
        for status, ev, issue in [('FAIL','failure','ISSUE-1'), ('BLOCKED','blocked',''),
                                   ('NOT_RUN','',''), ('PASS','',''), ('PASS','observation','ISSUE-2')]:
            with self.subTest(status=status, evidence=ev, issue=issue):
                run = copy.deepcopy(self.maintainer)
                run['cases']['AND-05'].update(status=status, evidence=ev, issue=issue)
                self.assertTrue(evaluate(self.candidate, [run, self.independent]))

    def test_mismatches_and_missing_cases(self):
        for key, value in [('commit','d'*40), ('artifact_sha256','e'*64),
                           ('catalog_sha256','f'*64), ('build_kind','debug'),
                           ('device_kind','emulator'), ('fictional_data_only',False)]:
            with self.subTest(key=key):
                run = copy.deepcopy(self.maintainer)
                run[key] = value
                self.assertTrue(evaluate(self.candidate, [run, self.independent]))
        run = copy.deepcopy(self.maintainer)
        del run['cases']['AND-01']
        self.assertTrue(evaluate(self.candidate, [run, self.independent]))

    def test_independent_distinct_device_and_feedback(self):
        for key, value in [('tester_id','t1'), ('device_id','d1')]:
            run = copy.deepcopy(self.independent)
            run[key] = value
            self.assertTrue(evaluate(self.candidate, [self.maintainer, run]))
        run = copy.deepcopy(self.independent)
        run['feedback']['blocking_concern'] = True
        self.assertTrue(evaluate(self.candidate,[self.maintainer,run]))
        self.assertTrue(evaluate(self.candidate,[self.maintainer]))

    def test_desktop_scope_and_review_missing(self):
        candidate = claimed_candidate(desktop=True)
        a = claimed_run(candidate)
        b = claimed_run(candidate,role='independent',tester='t2',device='d2')
        c = claimed_run(candidate,platform='Linux',tester='t3',device='d3')
        self.assertTrue(evaluate(candidate,[a,b]))
        self.assertEqual(evaluate(candidate,[a,b,c]),[])
        del candidate['checks']['linux_native_release_build']
        self.assertTrue(evaluate(candidate,[a,b,c]))

    def test_no_overwrite_and_wrong_digest(self):
        from pathlib import Path
        from tempfile import TemporaryDirectory
        from uat import write_new
        with TemporaryDirectory() as tmp:
            path = Path(tmp)/'run.json'
            write_new(path, {'first':True})
            with self.assertRaises(FileExistsError):
                write_new(path, {'first':False})
            self.assertEqual(read_json(path), {'first':True})
        with self.assertRaises(ValueError):
            new_run(self.candidate,'Android','maintainer','a','b','physical','Android 13',DESKTOP)

    def test_duplicate_run_cannot_hide_failures(self):
        duplicate = copy.deepcopy(self.maintainer)
        self.assertTrue(evaluate(self.candidate,[self.maintainer,duplicate,self.independent]))
        duplicate['cases']['AND-01']['status'] = 'FAIL'
        self.assertTrue(evaluate(self.candidate,[self.maintainer,duplicate,self.independent]))


if __name__ == '__main__':
    unittest.main(verbosity=2)
