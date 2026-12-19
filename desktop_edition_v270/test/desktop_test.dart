import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sql;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show sqfliteFfiInit, databaseFactoryFfi;
import '../lib/ledger_data.dart';
import '../lib/desktop_policy.dart';
import '../lib/sync_policy.dart';
import '../lib/nocturne_theme.dart';
import '../lib/report_engine.dart';
import 'package:material_ui/material_ui.dart';

const food = Entry(title: 'Lunch', category: 'Food', date: '2026-12-16', paise: 12500, income: false);
const salary = Entry(title: 'Salary', category: 'Salary', date: '2026-12-01', paise: 100000, income: true);
void main() {
  test('search ignores case and surrounding whitespace', () => expect(desktopFilter([food,salary], ' FOOD ', 'All'), [food]));
  test('income and expense filters', () {
    expect(desktopFilter([food,salary], '', 'Income'), [salary]);
    expect(desktopFilter([food,salary], '', 'Expenses'), [food]);
  });
  test('date search', () => expect(desktopFilter([food,salary], '2026-12-16', 'All'), [food]));
  test('empty ledger is eligible for import', () => expect(desktopCanImport(const LedgerSnapshot(entries: [], accounts: [legacyAccount])), isTrue));
  test('existing transactions block replacing import', () => expect(desktopCanImport(const LedgerSnapshot(entries: [food], accounts: [legacyAccount])), isFalse));
  test('existing accounts and opening balance block import', () {
    expect(desktopCanImport(const LedgerSnapshot(entries: [], accounts: [MoneyAccount(defaultAccount, 'Cash','Cash',100)])), isFalse);
  });
  test('month totals preserve integer paise', () { final r = AnalyticsReport.build([food,salary], const ReportPeriod(2026,12)); expect(r.net,87500); });
  test('desktop SQLite ledger saves and reloads in a scratch directory', () async {
    sqfliteFfiInit();
    sql.databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('lifeledger-desktop-test-');
    await sql.databaseFactory.setDatabasesPath(dir.path);
    try {
      final store = LedgerStore();
      await store.open();
      await store.save(food);
      await store.reload();
      expect(store.entries.single.paise, food.paise);
      expect(desktopCanImport(store.snapshot), isFalse);
      await store.setDark(true);
      final reopened = LedgerStore();
      await reopened.open();
      expect(reopened.entries.single.title, 'Lunch');
      expect(reopened.dark, isTrue);
      final original=await syncDigest(await reopened.syncRead(readSyncSnapshot));
      final revision=await SyncRevision.create(LedgerSnapshot(entries:[food,salary],accounts:const [legacyAccount]),null);
      await expectLater(reopened.restoreSnapshot(revision.snapshot,syncRevision:revision.marker,beforeReplace:(_)async{throw const FormatException('stale preview');}),throwsFormatException);
      expect(await reopened.syncMarker(),isNull);
      expect(await syncDigest(await reopened.syncRead(readSyncSnapshot)),original);
      await reopened.restoreSnapshot(revision.snapshot,syncRevision:revision.marker,beforeReplace:(db)async{
        expect(await syncDigest(await readSyncSnapshot(db)),original);
      });
      expect(await reopened.syncMarker(),revision.marker);
      expect(await syncDigest(await reopened.syncRead(readSyncSnapshot)),revision.digest);
      final db = await sql.openDatabase('${dir.path}${Platform.pathSeparator}lifeledger_v1.db');
      await db.close();
      store.dispose(); reopened.dispose();
    } finally {
      await dir.delete(recursive: true);
    }
  });
  test('Aperture dark is pure black and light is light', () {
    expect(Nocturne.theme(true,'field').scaffoldBackgroundColor, const Color(0xFF000000));
    expect(Nocturne.theme(false,'field').brightness, Brightness.light);
  });
}
