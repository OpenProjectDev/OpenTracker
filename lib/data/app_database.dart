import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Schema changes are numbered migrations. `onCreate` runs every migration in
/// order (a brand-new install); `onUpgrade` runs only the ones newer than
/// what's on disk. `onCreate` only fires for a database file that doesn't exist
/// yet, so a change without its own number here silently never reaches an
/// existing install.
final Map<int, Future<void> Function(Database db)> _migrations = {
  1: _migrationV1FixedTypes,
  2: _migrationV2Modules,
  3: _migrationV3TrackerSettings,
  4: _migrationV4TrackerDescription,
  5: _migrationV5EntryCreatedAt,
  6: _migrationV6EntryPause,
  7: _migrationV7Spending,
  8: _migrationV8Journal,
  9: _migrationV9JournalAttachments,
  10: _migrationV10DropSpending,
};

/// The five fixed tracker types, one pair of tables each. Gone since version 2;
/// the names stay so version 2 can drop them from installs that have them.
const legacyV1Tables = [
  'frequency_trackers',
  'frequency_log_entries',
  'duration_trackers',
  'duration_log_entries',
  'boolean_trackers',
  'boolean_log_entries',
  'numeric_trackers',
  'numeric_log_entries',
  'custom_trackers',
  'custom_log_entries',
];

/// Version 1 was the five fixed types. A new install skips straight to the
/// modular schema in version 2, so there is nothing to build here.
Future<void> _migrationV1FixedTypes(Database db) async {}

/// The version a fresh database opens at.
int get schemaVersion => _migrations.keys.reduce((a, b) => a > b ? a : b);

/// The whole schema: a tracker is a title plus its modules (`modules_json`),
/// and an entry keeps its own start, an optional end, whether its timer is
/// running, and the values of its other modules (`values_json`).
///
/// It replaces the fixed types: their tables are dropped, not converted,
/// because no install holds real tracker data from that model.
Future<void> _migrationV2Modules(Database db) async {
  for (final t in legacyV1Tables) {
    await db.execute('DROP TABLE IF EXISTS $t');
  }
  await db.execute('''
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
  ''');
  await db.execute('''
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
  ''');
  await db.execute('CREATE INDEX idx_entries_tracker ON entries(tracker_id, start)');
}

/// The second tracker model (developer, 2026-11-08): a tracker gains an
/// icon, whether entries keep the hour, and a note; its goal, period, presets
/// and insights go (goals now belong to each module, and the schedule is new).
/// SQLite can't drop columns everywhere, so the table is rebuilt, keeping
/// each tracker's identity, modules (read tolerantly: kinds that no longer
/// exist are dropped) and order. The first model's phased schedules have no
/// counterpart and are dropped. Entries don't change.
Future<void> _migrationV3TrackerSettings(Database db) async {
  await db.execute('''
    CREATE TABLE trackers_v3 (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      color_value INTEGER NOT NULL,
      icon TEXT,
      with_time INTEGER NOT NULL DEFAULT 0,
      note_enabled INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      modules_json TEXT NOT NULL,
      schedule_json TEXT,
      last_modified INTEGER NOT NULL,
      pinned INTEGER NOT NULL DEFAULT 0,
      sort_order INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await db.execute('''
    INSERT INTO trackers_v3 (id, name, color_value, created_at, modules_json, last_modified, pinned, sort_order)
    SELECT id, name, color_value, created_at, modules_json, last_modified, pinned, sort_order FROM trackers
  ''');
  await db.execute('DROP TABLE trackers');
  await db.execute('ALTER TABLE trackers_v3 RENAME TO trackers');
}

/// A tracker's description, the person's own words on what it tracks
/// (developer, 2026-11-08). A module's lives in `modules_json`.
Future<void> _migrationV4TrackerDescription(Database db) async {
  await db.execute('ALTER TABLE trackers ADD COLUMN description TEXT');
}

/// When an entry was added (developer, 2026-11-10: suggestions learn when
/// the person adds to each tracker, which a backdated entry's own time
/// doesn't say). Entries already there take their last change.
Future<void> _migrationV5EntryCreatedAt(Database db) async {
  await db.execute('ALTER TABLE entries ADD COLUMN created_at INTEGER');
  await db.execute('UPDATE entries SET created_at = last_modified');
}

/// A timer can pause (developer, 2026-11-10: play/pause on Home's running
/// timer): when it was paused, while it is, and how long it has been paused
/// in all, which its length leaves out.
Future<void> _migrationV6EntryPause(Database db) async {
  await db.execute('ALTER TABLE entries ADD COLUMN paused_at INTEGER');
  await db.execute('ALTER TABLE entries ADD COLUMN paused_ms INTEGER NOT NULL DEFAULT 0');
}

/// A table for expenses and incomes copied from OpenFinances, gone since
/// version 10.
Future<void> _migrationV7Spending(Database db) async {
  await db.execute('''
    CREATE TABLE spending (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      kind TEXT NOT NULL,
      at INTEGER NOT NULL,
      category TEXT,
      amount INTEGER NOT NULL,
      currency TEXT NOT NULL
    )
  ''');
  await db.execute('CREATE INDEX idx_spending_at ON spending(at)');
}

/// The Journal (developer, 2026-11-19): notes of their own, a moment, text
/// and the trackers they are tagged to (a JSON list of ids). Part of
/// OpenTracker's backups (backup format 6), so it has `last_modified` for a
/// merge.
Future<void> _migrationV8Journal(Database db) async {
  await db.execute('''
    CREATE TABLE journal (
      id TEXT PRIMARY KEY,
      at INTEGER NOT NULL,
      text TEXT NOT NULL,
      tracker_ids TEXT NOT NULL DEFAULT '[]',
      created_at INTEGER NOT NULL,
      last_modified INTEGER NOT NULL
    )
  ''');
  await db.execute('CREATE INDEX idx_journal_at ON journal(at)');
}

/// A Journal note's photos and files (developer, 2026-11-30): a JSON list
/// naming them; the files are in the app's folder. In backups with the files
/// themselves (backup format 7).
Future<void> _migrationV9JournalAttachments(Database db) async {
  await db.execute("ALTER TABLE journal ADD COLUMN attachments TEXT NOT NULL DEFAULT '[]'");
}

/// The OpenFinances link is gone (developer, 2026-12-01): what was copied from
/// it goes too.
Future<void> _migrationV10DropSpending(Database db) async {
  await db.execute('DROP TABLE IF EXISTS spending');
}

/// Runs every migration after [from] up to [to] (default: the latest), in
/// order. Public so tests can build the real schema, or an older one, on a
/// real SQLite.
Future<void> runMigrations(Database db, {int from = 0, int? to}) async {
  final versions = _migrations.keys.toList()..sort();
  for (final v in versions) {
    if (v > from && (to == null || v <= to)) await _migrations[v]!(db);
  }
}

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Future<Database>? _openFuture;

  /// Memoized so concurrent first-time callers (the providers call this
  /// during app startup, roughly simultaneously) await the *same*
  /// `_open()` call instead of each independently starting their own —
  /// `_db ??= await _open()` looks equivalent but isn't atomic: every caller
  /// that reads `_db` as null before the first `_open()` await resolves
  /// starts its own redundant open.
  Future<Database> get database => _openFuture ??= _open();

  Future<Database> _open() async {
    final dir = await getApplicationSupportDirectory();
    final path = p.join(dir.path, 'opentracker.db');
    return openDatabase(
      path,
      version: schemaVersion,
      onCreate: (db, version) => runMigrations(db),
      onUpgrade: (db, oldVersion, newVersion) => runMigrations(db, from: oldVersion),
    );
  }
}
