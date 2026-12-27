"""Exercise the ledger's literal SQL schema with Python's SQLite.

This is a supplementary schema/transaction check, not a Flutter integration
test. It creates only in-memory databases and never opens a user database.
"""
import re
import sqlite3
import unittest
from pathlib import Path

SOURCE = (Path(__file__).resolve().parents[1] / "lib/ledger_data.dart").read_text(
    encoding="utf-8"
)


def statements(begin, end):
    block = SOURCE.split(begin, 1)[1].split(end, 1)[0]
    return [
        match[1]
        for match in re.findall(
            r"""db\.execute\(\s*(['"])(.*?)\1\s*,?\s*\)""",
            block,
            flags=re.S,
        )
    ]


V2 = statements("static Future<void> createV2", "static Future<void> createV3")
V3 = statements("static Future<void> createV3", "static Future<void> createV4")
V4 = statements("static Future<void> createV4", "Future<void> open()")
FRESH = statements("onCreate: (db, v)", "onUpgrade: (db, old, v)")
UPGRADE = statements("onUpgrade: (db, old, v)", "goldInstallation =")
LEGACY = ("legacy", "Unassigned / legacy", "Other", 0)


def run_sql(db, commands):
    for command in commands:
        db.execute(command)


def create_db():
    db = sqlite3.connect(":memory:")
    db.execute("PRAGMA foreign_keys=ON")
    run_sql(db, V2)
    db.execute("INSERT INTO accounts VALUES (?, ?, ?, ?)", LEGACY)
    run_sql(db, V3)
    # Apply the actual CREATE statements and the receipt migration in app order.
    before = [s for s in FRESH if "preferences" not in s]
    after = [s for s in FRESH if "preferences" in s]
    run_sql(db, before)
    run_sql(db, V4)
    run_sql(db, after)
    db.commit()
    return db


def entry(db, paise=101, income=0, account="legacy", receipt=None):
    db.execute(
        "INSERT INTO entries(title,category,date,paise,income,account_id,receipt_ref)"
        " VALUES (?,?,?,?,?,?,?)",
        ("Tea", "Food", "2026-12-01", paise, income, account, receipt),
    )


class LedgerSchemaTests(unittest.TestCase):
    def setUp(self):
        self.db = create_db()

    def tearDown(self):
        self.db.close()

    def test_schema_and_integrity(self):
        self.assertEqual(self.db.execute("PRAGMA integrity_check").fetchone(), ("ok",))
        self.assertEqual(self.db.execute("PRAGMA foreign_keys").fetchone(), (1,))
        self.assertEqual(len(V2), 6)
        self.assertEqual(len(V3), 1)
        self.assertEqual(len(V4), 2)
        self.assertEqual(len(FRESH), 3)
        self.assertEqual(len(UPGRADE), 1)

    def test_invalid_amount_flag_and_account(self):
        for amount, income, account in [(0, 0, "legacy"), (-1, 0, "legacy"),
                                       (100, 2, "legacy"), (100, 0, "missing")]:
            with self.subTest(amount=amount, income=income, account=account):
                with self.assertRaises(sqlite3.IntegrityError), self.db:
                    entry(self.db, amount, income, account)

    def test_legitimate_duplicates_but_not_receipt_reuse(self):
        with self.db:
            entry(self.db)
            entry(self.db)
            entry(self.db, receipt="a" * 32)
        with self.assertRaises(sqlite3.IntegrityError), self.db:
            entry(self.db, receipt="a" * 32)
        self.assertEqual(self.db.execute("SELECT count(*), sum(paise) FROM entries").fetchone(),
                         (3, 303))

    def test_transfer_foreign_keys_and_self_transfer(self):
        self.db.execute("INSERT INTO accounts VALUES ('cash','Cash','Cash',0)")
        self.db.commit()
        for source, destination in [("legacy", "legacy"), ("legacy", "missing")]:
            with self.subTest(source=source, destination=destination):
                with self.assertRaises(sqlite3.IntegrityError), self.db:
                    self.db.execute("INSERT INTO transfers VALUES (?,?,?,?,?)",
                                    ("t", source, destination, "2026-12-01", 100))
        with self.db:
            self.db.execute("INSERT INTO transfers VALUES (?,?,?,?,?)",
                            ("t", "legacy", "cash", "2026-12-01", 100))
        self.assertEqual(self.db.execute("SELECT count(*) FROM transfers").fetchone(), (1,))

    def test_budget_insert_aborts_without_replacing_limit(self):
        with self.db:
            self.db.execute("INSERT INTO budgets VALUES ('2026-12','Food',500)")
        with self.assertRaises(sqlite3.IntegrityError), self.db:
            self.db.execute("INSERT INTO budgets VALUES ('2026-12','Food',900)")
        self.assertEqual(self.db.execute("SELECT amount FROM budgets").fetchone(), (500,))

    def test_failed_replacement_rolls_back_deletion(self):
        with self.db:
            entry(self.db)
        with self.assertRaises(sqlite3.IntegrityError), self.db:
            self.db.execute("DELETE FROM entries")
            entry(self.db, paise=0)
        self.assertEqual(self.db.execute("SELECT paise FROM entries").fetchone(), (101,))

    def test_failed_recurring_transaction_rolls_back_insert(self):
        with self.db:
            self.db.execute("INSERT INTO rules VALUES "
                            "('r','Rent','Bills','legacy','2026-12-01',100,0)")
        with self.assertRaises(sqlite3.IntegrityError), self.db:
            entry(self.db, paise=100)
            self.db.execute("UPDATE rules SET paise=0 WHERE id='r'")
        self.assertEqual(self.db.execute("SELECT count(*) FROM entries").fetchone(), (0,))
        self.assertEqual(self.db.execute("SELECT next_date,paise FROM rules").fetchone(),
                         ("2026-12-01", 100))

    def test_v1_upgrade_sql_preserves_ledger_and_preferences(self):
        with sqlite3.connect(":memory:") as old:
            old.execute("PRAGMA foreign_keys=ON")
            schema = next(s for s in FRESH if s.startswith("CREATE TABLE entries"))
            # Reconstruct a v1 fixture from current schema minus its later column.
            old.execute(schema.split(",account_id", 1)[0] + ")")
            old.execute(next(s for s in FRESH if s.startswith("CREATE TABLE preferences")))
            old.execute("INSERT INTO preferences VALUES ('dark','1')")
            old.execute("INSERT INTO entries(title,category,date,paise,income) "
                        "VALUES ('Tea','Food','2026-12-01',101,0)")
            run_sql(old, V2)
            old.execute("INSERT INTO accounts VALUES (?, ?, ?, ?)", LEGACY)
            run_sql(old, UPGRADE)
            run_sql(old, V3)
            run_sql(old, V4)
            self.assertEqual(old.execute("SELECT paise,account_id,receipt_ref FROM entries")
                             .fetchone(), (101, "legacy", None))
            self.assertEqual(old.execute("SELECT value FROM preferences").fetchone(), ("1",))
            self.assertEqual(old.execute("PRAGMA integrity_check").fetchone(), ("ok",))
            # v1 ALTER TABLE did not add a declarative account foreign key.
            self.assertEqual(old.execute("PRAGMA foreign_key_list(entries)").fetchall(), [])


if __name__ == "__main__":
    unittest.main(verbosity=2)
