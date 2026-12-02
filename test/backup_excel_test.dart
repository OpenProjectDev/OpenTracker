// An Excel backup, as OpenFinances writes one: it restores every column of
// every row and every setting with its type, as the JSON one does; a sheet
// per tracker to read sits in front of the sheets a restore reads.

import 'dart:convert';

import 'package:excel/excel.dart' as xls;
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/aggregation/tracker_ref.dart';
import 'package:opentracker/data/app_database.dart';
import 'package:opentracker/data/backup.dart';
import 'package:opentracker/data/backup_excel.dart';
import 'package:opentracker/export/exporter.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/settings/backup_section.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _rich = Tracker(
  id: 'c1',
  name: 'Rich: [a/b]?',
  colorValue: 5,
  icon: 'bed',
  withTime: true,
  noteEnabled: true,
  createdAt: 7,
  modules: [
    ModuleDef(id: 'd', name: 'Duration', type: ModuleType.duration, wholeOnEndDay: true, goalMin: 7),
    ModuleDef(id: 'a', name: 'A', type: ModuleType.number, unit: 'kg', decimals: 1, noteEnabled: true, goalMax: 3),
    ModuleDef(
      id: 'c',
      name: 'C',
      type: ModuleType.choice,
      choices: [ChoiceOption('x', weight: 1.5), ChoiceOption('y')],
      multiSelect: true,
    ),
    ModuleDef(id: 'y', name: 'Y', type: ModuleType.yesNo, target: true),
  ],
  schedule: TrackerSchedule(unit: PeriodUnit.week, onePerSpan: true),
  lastModified: 9,
);
const _ended = TrackerEntry(
    id: 'e1',
    trackerId: 'c1',
    start: 1762900000000,
    endedAt: 1762903600000,
    values: {'a': 1.5, 'note.a': 'heavy', 'c': ['x', 'y'], 'y': true},
    note: 'n, "quoted"',
    lastModified: 3);
const _running = TrackerEntry(id: 'e2', trackerId: 'c1', start: 5, running: true, values: {}, lastModified: 3);

void main() {
  sqfliteFfiInit();

  late Database db;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await runMigrations(db);
  });

  tearDown(() => db.close());

  const prefs = <String, Object?>{
    'settings.locale': 'fa',
    'settings.hapticsOn': false,
    'settings.seedColor': 0xFF2196F3,
    'settings.scroll.tab0': 120.5,
    'settings.whole': 2.0,
    'settings.scrollLearnedV1': ['menu', 'b'],
    'settings.empty': '',
    'settings.numberText': '0123',
  };

  test('an Excel backup restores every column of every row, and every setting as its type', () async {
    await db.insert('trackers', _rich.toMap());
    await db.insert('entries', _ended.toMap());
    await db.insert('entries', _running.toMap());
    final before = {'t': await db.query('trackers'), 'e': await db.query('entries')};

    final bytes = backupToXlsx(await collectBackup(db, prefs: prefs));
    final back = backupFromXlsx(bytes);
    expect(back.trackerCount, 1);
    expect(back.entryCount, 2);
    expect(back.prefs, prefs);
    for (final MapEntry(:key, :value) in prefs.entries) {
      expect(back.prefs[key].runtimeType, value.runtimeType, reason: key);
    }

    await db.delete('trackers');
    await db.delete('entries');
    await restoreBackup(db, back, merge: false);
    expect({'t': await db.query('trackers'), 'e': await db.query('entries')}, before);
    final e1 = TrackerEntry.fromMap((await db.query('entries', where: 'id = ?', whereArgs: ['e1'])).single);
    expect(e1.picks('c'), ['x', 'y']);
    expect(e1.values[noteKey('a')], 'heavy');
  });

  test('the Journal round-trips through Excel, tags and all', () async {
    await db.insert('journal', {
      'id': 'n1',
      'at': 1700000000000,
      'text': 'Slept badly, then a long walk',
      'tracker_ids': '["t1","t2"]',
      'created_at': 1700000000001,
      'last_modified': 1700000000002,
    });
    final bytes = backupToXlsx(await collectBackup(db), readable: const []);
    final back = backupFromXlsx(bytes);
    final row = back.tables['journal']!.single;
    expect(row['id'], 'n1');
    expect(row['text'], 'Slept badly, then a long walk');
    expect(row['tracker_ids'], '["t1","t2"]');
    expect(row['at'], 1700000000000);
    expect(row['last_modified'], 1700000000002);
  });

  test('a sheet per tracker to read comes first, then the sheets a restore reads', () async {
    await db.insert('trackers', _rich.toMap());
    await db.insert('entries', _ended.toMap());
    final refs = [TrackerRef(tracker: _rich, entries: const [_ended])];
    final bytes = backupToXlsx(await collectBackup(db), readable: buildSheets(refs));
    final book = xls.Excel.decodeBytes(bytes);
    // What Excel can't have in a sheet's name goes.
    expect(book.tables.keys, ['Rich a b', kMetaSheet, 'TRACKERS', 'ENTRIES', 'JOURNAL', kPrefsSheet]);
    final sheet = book.tables['Rich a b']!;
    final head = [for (final c in sheet.rows.first) '${c?.value}'];
    expect(head, [...kSheetLeadColumns, 'A', 'A note', 'C', 'Y', 'note']);
    final row = sheet.rows[1];
    String at(String column) => '${row[head.indexOf(column)]?.value}';
    expect(at('A'), '1.5');
    expect(at('A note'), 'heavy');
    expect(at('C'), 'x, y');
    expect(at('note'), 'n, "quoted"');
    expect(row[head.indexOf('start')]?.value, isA<xls.DateTimeCellValue>());
    expect(at('duration_minutes'), '60');
    // The sheets to read don't get in a restore's way.
    expect(backupFromXlsx(bytes).trackerCount, 1);
  });

  test('an empty app backs up and restores as empty, emptying the app on replace', () async {
    final back = backupFromXlsx(backupToXlsx(await collectBackup(db)));
    expect(back.tables.keys.toSet(), kBackupTables.toSet());
    expect(back.trackerCount, 0);
    await db.insert('trackers', _rich.toMap());
    await restoreBackup(db, back, merge: false);
    expect(await db.query('trackers'), isEmpty);
  });

  test('a file that is not an OpenTracker Excel backup is refused before anything happens', () {
    expect(() => backupFromXlsx(utf8.encode('not a spreadsheet')), throwsA(isA<BackupFormatException>()));
    final other = xls.Excel.createExcel();
    other['EXPENSES'].appendRow([xls.TextCellValue('gid')]);
    expect(() => backupFromXlsx(other.save()!), throwsA(isA<BackupFormatException>()));
  });

  test('sheet names: at most 31 long, each its own, never one a restore reads', () {
    final taken = {'meta', 'trackers', 'entries', 'prefs'};
    expect(sheetName('Trackers', taken), 'Trackers 2');
    final long = sheetName('A tracker with a very long name indeed', taken);
    expect(long.length, lessThanOrEqualTo(31));
    taken.add(long.toLowerCase());
    final again = sheetName('A tracker with a very long name indeed', taken);
    expect(again, isNot(long));
    expect(again.length, lessThanOrEqualTo(31));
    expect(sheetName('/:*', taken), 'Tracker');
    expect(sheetName('آب', taken), 'آب');
    // Excel counts UTF-16 units: an emoji is two, never cut in half.
    final emoji = sheetName('🏃' * 20, taken);
    expect(emoji.length, lessThanOrEqualTo(31));
    expect(emoji, '🏃' * 15);
  });

  test('JSON is plain text and Excel a sheet', () async {
    final data = await collectBackup(db);
    final plain = utf8.decode(await backupBytes(data: data, excel: false));
    expect(BackupData.parse(plain).trackerCount, 0);
    final excel = await backupBytes(data: data, excel: true);
    expect(backupFromXlsx(excel).trackerCount, 0);
  });

  test('the file is named for today in the chosen calendar, as JSON or Excel', () {
    final day = DateTime(2026, 11, 5);
    expect(backupStem(day, AppCalendar.jalali), 'OpenTracker-14050814');
    expect(backupFileName(day, AppCalendar.gregorian, excel: true), 'OpenTracker-20261105.xlsx');
  });
}
