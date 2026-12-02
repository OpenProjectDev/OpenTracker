import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/data/app_database.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/numeric_aggregation.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The trackers table of schema version 2 (the first modular model), as its
/// migration built it.
const _v2Trackers = '''
  CREATE TABLE trackers (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    color_value INTEGER NOT NULL,
    created_at INTEGER NOT NULL,
    modules_json TEXT NOT NULL,
    primary_module_id TEXT,
    primary_source TEXT,
    aggregation TEXT NOT NULL,
    period_unit TEXT NOT NULL,
    period_length INTEGER NOT NULL,
    period_basis TEXT NOT NULL,
    target_min REAL,
    target_max REAL,
    presets_json TEXT NOT NULL DEFAULT '[]',
    insights_json TEXT NOT NULL DEFAULT '[]',
    schedule_json TEXT,
    last_modified INTEGER NOT NULL,
    pinned INTEGER NOT NULL DEFAULT 0,
    sort_order INTEGER NOT NULL DEFAULT 0
  )
''';

const _v2Entries = '''
  CREATE TABLE entries (
    id TEXT PRIMARY KEY,
    tracker_id TEXT NOT NULL,
    start INTEGER NOT NULL,
    ended_at INTEGER,
    running INTEGER NOT NULL DEFAULT 0,
    values_json TEXT NOT NULL,
    note TEXT,
    last_modified INTEGER NOT NULL
  )
''';

void main() {
  sqfliteFfiInit();

  late Database db;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await runMigrations(db);
  });

  tearDown(() => db.close());

  Future<List<String>> columns(Database d, String table) async =>
      (await d.rawQuery('PRAGMA table_info($table)')).map((r) => r['name'] as String).toList();

  /// Every column with its type, nullability, default and key, in order.
  Future<List<String>> shape(Database d, String table) async => [
        for (final r in await d.rawQuery('PRAGMA table_info($table)'))
          '${r['name']} ${r['type']} ${r['notnull']} ${r['dflt_value']} ${r['pk']}',
      ];

  Future<Set<String>> tables(Database d) async =>
      (await d.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'"))
          .map((r) => r['name'] as String)
          .toSet();

  Future<Set<String>> indexes(Database d) async =>
      (await d.rawQuery("SELECT name FROM sqlite_master WHERE type = 'index' AND name NOT LIKE 'sqlite_%'"))
          .map((r) => r['name'] as String)
          .toSet();

  Future<Database> another() async {
    final d = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(d.close);
    return d;
  }

  test('a new database is the modular tables and the Journal, at version 10, with the second model tracker columns', () async {
    expect(await tables(db), {'trackers', 'entries', 'journal'});
    expect(schemaVersion, 10);
    expect(await columns(db, 'journal'), ['id', 'at', 'text', 'tracker_ids', 'created_at', 'last_modified', 'attachments']);
    expect(await columns(db, 'entries'), containsAll(['created_at', 'paused_at', 'paused_ms']));
    expect(await columns(db, 'trackers'), [
      'id',
      'name',
      'color_value',
      'icon',
      'with_time',
      'note_enabled',
      'created_at',
      'modules_json',
      'schedule_json',
      'last_modified',
      'pinned',
      'sort_order',
      'description',
    ]);
  });

  test('a version 9 database loses the copy of OpenFinances spending, and nothing else', () async {
    final old = await another();
    await runMigrations(old, to: 9);
    await old.insert('spending', {'kind': 'expense', 'at': 1, 'amount': 5, 'currency': 'IRT'});
    await runMigrations(old, from: 9);
    expect(await tables(old), {'trackers', 'entries', 'journal'});
  });

  test('a version 8 Journal gains attachments; its notes read with none', () async {
    final old = await another();
    await runMigrations(old, to: 8);
    await old.insert('journal', {'id': 'n', 'at': 5, 'text': 'x', 'tracker_ids': '[]', 'created_at': 5, 'last_modified': 5});
    await runMigrations(old, from: 8);
    expect(await columns(old, 'journal'), await columns(db, 'journal'));
    final row = (await old.query('journal')).single;
    expect(row['attachments'], '[]');
    expect(row['text'], 'x');
  });

  test('a version 5 database gains the pause; its entries read as never paused, and a pause round-trips', () async {
    final old = await another();
    await runMigrations(old, to: 5);
    await old.insert('entries', {'id': 'e1', 'tracker_id': 't1', 'start': 5, 'values_json': '{}', 'last_modified': 9});
    await runMigrations(old, from: 5);
    expect(await columns(old, 'entries'), await columns(db, 'entries'));
    final e = TrackerEntry.fromMap((await old.query('entries')).single);
    expect(e.pausedAt, isNull);
    expect(e.pausedMs, 0);
    final paused = e.copyWith(running: true, pausedAt: 1000, pausedMs: 300);
    await old.update('entries', paused.toMap(), where: 'id = ?', whereArgs: ['e1']);
    final back = TrackerEntry.fromMap((await old.query('entries')).single);
    expect(back.paused, isTrue);
    // Up to the pause, less the time paused before it.
    expect(back.length(now: DateTime.fromMillisecondsSinceEpoch(99999)), const Duration(milliseconds: 1000 - 5 - 300));
  });

  test('a version 4 database gains when each entry was added, from its last change', () async {
    final old = await another();
    await runMigrations(old, to: 4);
    await old.insert('trackers', {
      'id': 't1',
      'name': 'Weight',
      'color_value': 1,
      'created_at': 1,
      'modules_json': '[{"id":"kg","name":"Kg","type":"number"}]',
      'last_modified': 1,
    });
    await old.insert('entries', {'id': 'e1', 'tracker_id': 't1', 'start': 5, 'values_json': '{}', 'last_modified': 9});
    await runMigrations(old, from: 4);
    expect(await columns(old, 'entries'), await columns(db, 'entries'));
    expect(TrackerEntry.fromMap((await old.query('entries')).single).createdAt, 9);
  });

  test('a version 3 database gains the description column, and its trackers read with none', () async {
    final old = await another();
    await runMigrations(old, to: 3);
    await old.insert('trackers', {
      'id': 't1',
      'name': 'Weight',
      'color_value': 1,
      'created_at': 1,
      'modules_json': '[{"id":"kg","name":"Kg","type":"number"}]',
      'last_modified': 1,
    });
    await runMigrations(old, from: 3);
    expect(await columns(old, 'trackers'), await columns(db, 'trackers'));
    final t = Tracker.fromMap((await old.query('trackers')).single);
    expect(t.name, 'Weight');
    expect(t.description, '');
    expect(t.modules.single.description, '');
    expect(t.modules.single.goalUnit, isNull, reason: 'the app default');
  });

  test('a version 1 database with the fixed-type tables upgrades to the modular tables', () async {
    final old = await another();
    for (final t in legacyV1Tables) {
      await old.execute('CREATE TABLE $t (id TEXT PRIMARY KEY)');
    }
    await runMigrations(old, from: 1);
    expect(await tables(old), {'trackers', 'entries', 'journal'});
    await old.insert('trackers', {
      'id': 't',
      'name': 'n',
      'color_value': 0,
      'created_at': 0,
      'modules_json': '[]',
      'last_modified': 0,
    });
    expect(await old.query('trackers'), hasLength(1));
  });

  group('migration 3 upgrades a version 2 database', () {
    late Database old;
    // A Text module and a phased schedule: both gone in the second model.
    final modulesJson = jsonEncode([
      {'id': 'kg', 'name': 'Weight', 'type': 'number', 'unit': 'kg', 'required': true},
      {'id': 'c', 'name': 'Where', 'type': 'choice', 'choices': ['Home', 'Away'], 'allowNewChoices': false},
      {'id': 'x', 'name': 'Note', 'type': 'text'},
    ]);

    setUp(() async {
      old = await another();
      await old.execute(_v2Trackers);
      await old.execute(_v2Entries);
      await old.execute('CREATE INDEX idx_entries_tracker ON entries(tracker_id, start)');
      await old.insert('trackers', {
        'id': 't1',
        'name': 'Weight',
        'color_value': 0xFF2196F3,
        'created_at': 7,
        'modules_json': modulesJson,
        'primary_module_id': 'kg',
        'primary_source': null,
        'aggregation': 'latest',
        'period_unit': 'week',
        'period_length': 1,
        'period_basis': 'calendar',
        'target_min': 60.0,
        'target_max': 80.0,
        'presets_json': '[{"name":"p","values":{"c":"Home"}}]',
        'insights_json': '[{"id":"i","kind":"trend","title":"t"}]',
        'schedule_json': '{"startMs":5,"phases":[{"everyDays":1}]}',
        'last_modified': 9,
        'pinned': 1,
        'sort_order': 3,
      });
      await old.insert('trackers', {
        'id': 't2',
        'name': 'Walks',
        'color_value': 1,
        'created_at': 8,
        'modules_json': jsonEncode([
          {'id': 'd', 'name': 'Duration', 'type': 'duration'},
        ]),
        'aggregation': 'sum',
        'period_unit': 'day',
        'period_length': 1,
        'period_basis': 'rolling',
        'last_modified': 10,
      });
      await old.insert('entries', {
        'id': 'e1',
        'tracker_id': 't1',
        'start': 100,
        'values_json': jsonEncode({'kg': 70.5, 'c': 'Home', 'x': 'after lunch'}),
        'note': 'n',
        'last_modified': 100,
      });
      await old.insert('entries', {
        'id': 'e2',
        'tracker_id': 't2',
        'start': 200,
        'ended_at': 300,
        'values_json': '{}',
        'last_modified': 200,
      });
    });

    // Old trackers needn't survive for now (developer, 2026-11-08): only
    // that the old database opens at the new version and what it holds reads.
    test('it opens at the new version, and whatever rows it keeps read without error', () async {
      await runMigrations(old, from: 2);
      expect(await tables(old), {'trackers', 'entries', 'journal'});
      expect(await columns(old, 'trackers'), await columns(db, 'trackers'));
      for (final row in await old.query('trackers')) {
        final t = Tracker.fromMap(row); // a Text module is dropped, not fatal
        expect(t.schedule, isNull, reason: 'a phased schedule has no counterpart');
      }
      for (final row in await old.query('entries')) {
        TrackerEntry.fromMap(row);
      }
      // A tracker written now goes in beside them.
      final fresh = Tracker(id: 'new', name: 'N', colorValue: 1, createdAt: 1, modules: const [], lastModified: 1);
      await old.insert('trackers', fresh.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      expect(Tracker.fromMap((await old.query('trackers', where: 'id = ?', whereArgs: ['new'])).single).name, 'N');
    });

    test('the upgraded database is the same schema as a new one', () async {
      await runMigrations(old, from: 2);
      for (final table in ['trackers', 'entries', 'journal']) {
        expect(await shape(old, table), await shape(db, table), reason: table);
      }
      expect(await indexes(old), await indexes(db));
      expect(await indexes(db), contains('idx_entries_tracker'));
    });
  });

  test('nothing in the schema exists for an account or for sync', () async {
    for (final table in ['trackers', 'entries']) {
      final cols = await columns(db, table);
      expect(cols, isNot(contains('user_id')));
      expect(cols, isNot(contains('deleted')));
      expect(cols, isNot(contains('pending_push')));
    }
  });

  test('a tracker with every part round-trips through its real table', () async {
    final tracker = Tracker(
      id: 't',
      name: 'Sleep',
      colorValue: 5,
      icon: 'bed',
      withTime: true,
      noteEnabled: true,
      createdAt: 7,
      modules: const [
        ModuleDef(id: 'd', name: 'Sleep', type: ModuleType.duration, wholeOnEndDay: true, goalMin: 7, noteEnabled: true),
        ModuleDef(
          id: 'q',
          name: 'Quality',
          type: ModuleType.number,
          unit: '%',
          decimals: 1,
          goalMin: 60,
          goalMax: 100,
          aggregation: NumericAggregation.average,
        ),
        ModuleDef(
          id: 'c',
          name: 'Where',
          type: ModuleType.choice,
          choices: [ChoiceOption('Home', weight: 2), ChoiceOption('Away')],
          multiSelect: true,
          goalMax: 3,
        ),
        ModuleDef(id: 'y', name: 'Rested', type: ModuleType.yesNo, target: false),
      ],
      schedule: const TrackerSchedule(
        unit: PeriodUnit.custom,
        length: 3,
        basis: PeriodBasis.rolling,
        onePerSpan: true,
      ),
      lastModified: 9,
      pinned: true,
      sortOrder: 3,
    );
    await db.insert('trackers', tracker.toMap());
    final row = (await db.query('trackers')).single;
    expect(row, tracker.toMap());
    final back = Tracker.fromMap(row);
    expect(back.modules.map((m) => m.toJson()).toList(), tracker.modules.map((m) => m.toJson()).toList());
    expect(back.icon, 'bed');
    expect(back.withTime, isTrue);
    expect(back.noteEnabled, isTrue);
    expect(back.schedule, tracker.schedule);
    expect(back.isTimed, isTrue);
    expect(back.wholeOnEndDay, isTrue);
    expect(back.primaryModule!.id, 'q');
    expect(back.moduleById('c')!.choices.first.weight, 2);
    expect(back.moduleById('y')!.target, isFalse);
    expect(back.pinned, isTrue);
    expect(back.sortOrder, 3);

    // A tracker with no icon or schedule keeps them null.
    final bare = Tracker(id: 'b', name: 'B', colorValue: 1, createdAt: 1, modules: const [], lastModified: 1);
    await db.insert('trackers', bare.toMap());
    final bareBack = Tracker.fromMap((await db.query('trackers', where: 'id = ?', whereArgs: ['b'])).single);
    expect(bareBack.icon, isNull);
    expect(bareBack.schedule, isNull);
    expect(bareBack.withTime, isFalse);
  });

  test('entries round-trip through their real table: ended, running, with no length, picks and notes', () async {
    const rows = [
      TrackerEntry(id: 'a', trackerId: 't', start: 1, endedAt: 2, values: {'x': 1.0, 'ok': true}, note: 'n', lastModified: 1),
      TrackerEntry(id: 'b', trackerId: 't', start: 3, running: true, values: {}, lastModified: 1),
      TrackerEntry(
          id: 'c', trackerId: 't', start: 4, values: {'w': ['Home', 'Away'], 'note.w': 'both'}, lastModified: 1),
    ];
    for (final e in rows) {
      await db.insert('entries', e.toMap());
    }
    final back = [for (final r in await db.query('entries', orderBy: 'start')) TrackerEntry.fromMap(r)];
    expect([for (final e in back) e.toMap()], [for (final e in rows) e.toMap()]);
    expect(back[0].length(), const Duration(milliseconds: 1));
    expect(back[1].running, isTrue);
    expect(back[1].endedAt, isNull);
    expect(back[2].length(), isNull);
    expect(back[2].picks('w'), ['Home', 'Away']);
    expect(back[2].values[noteKey('w')], 'both');
  });
}
