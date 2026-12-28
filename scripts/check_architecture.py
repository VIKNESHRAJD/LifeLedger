"""Check the Phase 13 source boundaries without generating or opening app data."""
import re
import tempfile
import unittest
from pathlib import Path

from prepare_demo import demo_titles

ROOT = Path(__file__).resolve().parents[1]
PARTS = ('ledger_brand.dart', 'app_shell.dart', 'ledger_widgets.dart', 'ledger_dialogs.dart')
DIRECTIVE = re.compile(r"^\s*(import|export|part)\s+['\"]([^'\"]+)['\"]", re.M)


def read(name):
    return (ROOT / 'lib' / name).read_text(encoding='utf-8')


def directives(source, kind):
    return {path for directive, path in DIRECTIVE.findall(source) if directive == kind}


class ArchitectureTests(unittest.TestCase):
    def test_ui_library_parts(self):
        self.assertEqual(directives(read('main.dart'), 'part'), set(PARTS))
        for part in PARTS:
            with self.subTest(part=part):
                source = read(part)
                self.assertTrue(source.startswith("part of 'main.dart';"))
                self.assertEqual(directives(source, 'import'), set())
        ownership = {
            'main.dart': 'LifeLedgerApp',
            'ledger_brand.dart': 'BrandMark',
            'app_shell.dart': 'LedgerShell',
            'ledger_widgets.dart': 'SummaryPanel',
            'ledger_dialogs.dart': 'EntryEditor',
        }
        for filename, name in ownership.items():
            with self.subTest(widget=name):
                self.assertIsNotNone(re.search(rf'^class {name} extends', read(filename), re.M))

    def test_domain_dependencies(self):
        allowed = {
            'ledger_models.dart': {'dart:math', 'package:flutter/foundation.dart', 'finance_models.dart'},
            'ledger_snapshot.dart': {'dart:convert', 'ledger_models.dart', 'finance_models.dart', 'organiser_models.dart'},
        }
        for name, imports in allowed.items():
            with self.subTest(module=name):
                source = read(name)
                self.assertEqual(directives(source, 'import'), imports)
                self.assertNotIn('openDatabase(', source)
                self.assertNotIn('MethodChannel(', source)

    def test_ledger_facade(self):
        source = read('ledger_data.dart')
        for name in ('ledger_models.dart', 'ledger_snapshot.dart', 'finance_models.dart', 'organiser_models.dart'):
            self.assertIn(name, directives(source, 'export'))
        self.assertIn('class LedgerStore extends ChangeNotifier', source)
        self.assertNotIn('class Entry {', source)
        self.assertNotIn('class LedgerSnapshot {', source)
        self.assertIn('version: 4,', source)

    def test_demo_rewrite_uses_parts_without_writing_source(self):
        before = {name: read(name) for name in ('main.dart', 'app_shell.dart')}
        replacements = demo_titles(ROOT)
        self.assertEqual(set(replacements), {Path('lib/main.dart'), Path('lib/app_shell.dart')})
        self.assertIn("title: 'LifeLedger Demo',", replacements[Path('lib/main.dart')])
        self.assertIn("'LifeLedger Demo',", replacements[Path('lib/app_shell.dart')])
        self.assertEqual({name: read(name) for name in before}, before)

    def test_demo_rewrite_supports_old_single_file_layout(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory)
            (source / 'lib').mkdir()
            main = source / 'lib/main.dart'
            original = "title: 'LifeLedger',\n                'LifeLedger',\n"
            main.write_text(original, encoding='utf-8')
            result = demo_titles(source)
            self.assertEqual(set(result), {Path('lib/main.dart')})
            self.assertEqual(result[Path('lib/main.dart')].count('LifeLedger Demo'), 2)
            self.assertEqual(main.read_text(encoding='utf-8'), original)


if __name__ == '__main__':
    unittest.main(verbosity=2)
