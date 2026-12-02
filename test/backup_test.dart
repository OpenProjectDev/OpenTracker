import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/data/app_database.dart';
import 'package:opentracker/data/backup.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/numeric_aggregation.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/settings/backup_section.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Tracker weight({int lastModified = 1, String name = 'Weight'}) => Tracker(
      id: 't1',
      name: name,
      modules: const [
        ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number, unit: 'kg', aggregation: NumericAggregation.latest),
      ],
      colorValue: 1,
      createdAt: 1,
      lastModified: lastModified,
    );

TrackerEntry reading(String id, double value, {int lastModified = 1, String trackerId = 't1'}) =>
    TrackerEntry(id: id, trackerId: trackerId, start: 1000, values: {'kg': value}, lastModified: lastModified);

void main() {
  sqfliteFfiInit();

  late Database db;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await runMigrations(db);
  });

  tearDown(() => db.close());

  Future<int> count(String table) async => (await db.query(table)).length;

  Future<Map<String, Object?>> valuesOf(String id) async =>
      TrackerEntry.fromMap((await db.query('entries', where: 'id = ?', whereArgs: [id])).single).values;

  /// Through text and back, the way a real file goes.
  Future<BackupData> roundTrip() async => BackupData.parse((await collectBackup(db)).encode());

  test('every table the schema has is backed up', () async {
    final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata'");
    expect(tables.map((r) => r['name']).toSet(), {...kBackupTables});
  });

  test('a backup restores every column of a rich tracker and its entries', () async {
    const tracker = Tracker(
      id: 'c1',
      name: 'Rich',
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
    const ended = TrackerEntry(id: 'e1', trackerId: 'c1', start: 1, endedAt: 2, values: {'a': 1.5, 'note.a': 'heavy', 'c': ['x', 'y'], 'y': true}, note: 'n', lastModified: 3);
    const running = TrackerEntry(id: 'e2', trackerId: 'c1', start: 5, running: true, values: {}, lastModified: 3);
    await db.insert('trackers', tracker.toMap());
    await db.insert('entries', ended.toMap());
    await db.insert('entries', running.toMap());
    final before = {'t': await db.query('trackers'), 'e': await db.query('entries')};

    final backup = await roundTrip();
    expect(backup.trackerCount, 1);
    expect(backup.entryCount, 2);
    await db.delete('trackers');
    await db.delete('entries');
    await restoreBackup(db, backup, merge: false);

    expect({'t': await db.query('trackers'), 'e': await db.query('entries')}, before);
    final back = Tracker.fromMap((await db.query('trackers')).single);
    expect(back.moduleById('a')!.unit, 'kg');
    expect(back.moduleById('c')!.choices.first, const ChoiceOption('x', weight: 1.5));
    expect(back.wholeOnEndDay, isTrue);
    expect(back.icon, 'bed');
    expect(back.schedule, tracker.schedule);
    final e1 = TrackerEntry.fromMap((await db.query('entries', where: 'id = ?', whereArgs: ['e1'])).single);
    expect(e1.picks('c'), ['x', 'y']);
    expect(e1.values[noteKey('a')], 'heavy');
  });

  test('replace removes what the file does not have, and leaves parts the file lacks', () async {
    await db.insert('trackers', weight().toMap());
    await db.insert('entries', reading('old', 1).toMap());

    // A file with entries only: its trackers part is missing, so the app's stay.
    final file = BackupData(tables: {
      'entries': [reading('new', 2).toMap()],
    });
    await restoreBackup(db, file, merge: false);

    expect((await db.query('entries')).single['id'], 'new');
    expect(await count('trackers'), 1);
  });

  test('merge keeps both sides, and the newer copy of a row wins', () async {
    await db.insert('trackers', weight(lastModified: 5, name: 'Mine').toMap());
    await db.insert('entries', reading('only-mine', 1).toMap());
    await db.insert('entries', reading('both', 10, lastModified: 1).toMap());

    final file = BackupData(tables: {
      'trackers': [weight(lastModified: 2, name: 'Older in the file').toMap()],
      'entries': [
        reading('only-file', 2).toMap(),
        reading('both', 20, lastModified: 9).toMap(),
      ],
    });
    await restoreBackup(db, file, merge: true);

    expect((await db.query('trackers')).single['name'], 'Mine');
    expect(await count('entries'), 3);
    expect(await valuesOf('only-mine'), {'kg': 1.0});
    expect(await valuesOf('only-file'), {'kg': 2.0});
    expect(await valuesOf('both'), {'kg': 20.0});
  });

  test('a bad row changes nothing, on replace or merge', () async {
    await db.insert('trackers', weight().toMap());
    await db.insert('entries', reading('keep', 1).toMap());
    final bad = BackupData(tables: {
      'entries': [
        reading('fine', 2).toMap(),
        {'id': 'broken', 'tracker_id': 't1'}, // missing required columns
      ],
    });
    for (final merge in [false, true]) {
      await expectLater(restoreBackup(db, bad, merge: merge), throwsA(isA<DatabaseException>()));
      expect((await db.query('entries')).single['id'], 'keep');
    }
  });

  test('a column from another version is ignored, not fatal', () async {
    final row = {...reading('a', 1).toMap(), 'from_the_future': 'x'};
    await restoreBackup(db, BackupData(tables: {'entries': [row]}), merge: false);
    expect(await count('entries'), 1);
  });

  group('a file that is not a sound backup is refused before anything happens', () {
    void refused(String why, String text, [String? message]) => test(why, () {
          expect(
            () => BackupData.parse(text),
            throwsA(isA<BackupFormatException>().having((e) => e.message, 'message', message ?? isNotEmpty)),
          );
        });

    refused('not JSON', 'hello');
    refused('JSON, but not ours', '{"a":1}');
    refused('another app', jsonEncode({'app': 'OpenFinances', 'format': kBackupFormat, 'tables': {}}));
    refused('no format', jsonEncode({'app': 'OpenTracker', 'tables': {}}));
    refused('from a newer app', jsonEncode({'app': 'OpenTracker', 'format': kBackupFormat + 1, 'tables': {}}),
        'This backup came from a newer version of the app');
    refused(
      'from before modular trackers (format 1)',
      jsonEncode({
        'app': 'OpenTracker',
        'format': 1,
        'tables': {
          'numeric_trackers': [
            {'id': 'x', 'name': 'Weight'}
          ]
        },
      }),
      'This backup came from an older version of the app, before the current trackers',
    );
    refused(
      'from the first modular model (format 2)',
      jsonEncode({
        'app': 'OpenTracker',
        'format': 2,
        'tables': {
          'trackers': [
            {'id': 'x', 'name': 'Weight', 'target_min': 1, 'presets_json': '[]'}
          ]
        },
      }),
      'This backup came from an older version of the app, before the current trackers',
    );
    refused('no tables', jsonEncode({'app': 'OpenTracker', 'format': kBackupFormat}));
    refused('a table that is not a list', jsonEncode({'app': 'OpenTracker', 'format': kBackupFormat, 'tables': {'trackers': 3}}));
    refused('a row without an id',
        jsonEncode({'app': 'OpenTracker', 'format': kBackupFormat, 'tables': {'trackers': [{'name': 'x'}]}}));
  });

  test('a backup says it is format 7 (attachments); format 3, before pauses and Flags, and format 5, before the Journal, still read', () async {
    expect(kBackupFormat, 7);
    expect(jsonDecode((await collectBackup(db)).encode())['format'], 7);
    final old = BackupData.parse(jsonEncode({
      'app': 'OpenTracker',
      'format': 3,
      'tables': {
        'entries': [
          {'id': 'e', 'tracker_id': 't', 'start': 1, 'values_json': '{}', 'last_modified': 1}
        ],
      },
    }));
    expect(old.entryCount, 1);
    // Format 5 has no journal: it reads, and the app's own notes are untouched.
    final five = BackupData.parse(jsonEncode({
      'app': 'OpenTracker',
      'format': 5,
      'tables': {'trackers': [], 'entries': []},
    }));
    expect(five.tables.containsKey('journal'), isFalse);
    await db.insert('journal', {'id': 'n', 'at': 5, 'text': 'kept', 'tracker_ids': '[]', 'created_at': 5, 'last_modified': 5});
    await restoreBackup(db, five, merge: false);
    expect((await db.query('journal')).single['text'], 'kept');
  });

  test('the Journal travels with a backup: replaced when the file has it, merged by last_modified', () async {
    await db.insert('journal', {'id': 'a', 'at': 1, 'text': 'old', 'tracker_ids': '["t"]', 'created_at': 1, 'last_modified': 1});
    final data = await collectBackup(db);
    expect(data.tables['journal']!.single['text'], 'old');
    final parsed = BackupData.parse(data.encode());
    await db.delete('journal');
    await restoreBackup(db, parsed, merge: false);
    expect((await db.query('journal')).single['text'], 'old');
    // A newer copy in the app wins a merge; an older one loses.
    await db.update('journal', {'text': 'newer', 'last_modified': 9}, where: 'id = ?', whereArgs: ['a']);
    await restoreBackup(db, parsed, merge: true);
    expect((await db.query('journal')).single['text'], 'newer');
    await db.update('journal', {'last_modified': 0}, where: 'id = ?', whereArgs: ['a']);
    await restoreBackup(db, parsed, merge: true);
    expect((await db.query('journal')).single['text'], 'old');
  });

  test('prefs travel with the backup', () async {
    final text = (await collectBackup(db, prefs: {'settings.calendar': 'gregorian'})).encode();
    expect(BackupData.parse(text).prefs['settings.calendar'], 'gregorian');
  });

  test('the file is named for today in the chosen calendar', () {
    final day = DateTime(2026, 11, 5);
    expect(backupFileName(day, AppCalendar.gregorian), 'OpenTracker-20261105.json');
    expect(backupFileName(day, AppCalendar.jalali), 'OpenTracker-14050814.json');
  });
}
