import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/journal_note.dart' show JournalAttachment;
import 'journal_files.dart';

/// The format this build writes. A file with a higher number came from a newer
/// app, and restoring it could lose what this build doesn't understand. Format
/// 1 held the five fixed tracker types, before trackers became modular; format
/// 2 the first modular model, whose trackers table had other columns (a
/// tracker-wide goal, period, presets, insights). Both are refused. Format 3
/// is today's tables before a timer could pause and a module be a Flag;
/// it restores as it is (the new columns take their defaults). Format 4
/// adds both, so a build that knows only 3 refuses it rather than dropping
/// pauses and Flags (audit 2026-11-10). Format 5 adds modules held by a
/// Choice's options and the primary mark (in the modules' JSON), so a
/// build that knows only 4 refuses it rather than dropping them on its
/// next save (audit 2026-11-13); 3 and 4 restore as they are. Format 6 adds
/// the Journal's table (2026-11-19), so a build that knows only 5 refuses it
/// rather than dropping the notes; 3, 4 and 5 restore as they are (the
/// journal they lack stays as it is in the app). Format 7 adds the photos and
/// files notes hold (under `files`, each by its name, in base64) and several
/// Durations per tracker (2026-11-30), so a build that knows only 6 refuses
/// it rather than dropping them; older ones restore as they are.
const int kBackupFormat = 7;

/// The oldest format this build restores.
const int kOldestBackupFormat = 3;

/// Every table with user data. A new table is backed up by listing it here;
/// a new column on one of these is backed up with no change at all.
const List<String> kBackupTables = [
  'trackers',
  'entries',
  'journal',
];

/// What's wrong with a file, in words for the person holding it.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A backup, read whole and checked. Holding one means the file is sound:
/// nothing in the app changes until [restoreBackup] runs.
class BackupData {
  const BackupData({required this.tables, this.prefs = const {}, this.files = const {}});

  final Map<String, List<Map<String, Object?>>> tables;
  final Map<String, Object?> prefs;

  /// The notes' photos and files, by their names, in base64.
  final Map<String, String> files;

  int get trackerCount => tables['trackers']?.length ?? 0;
  int get entryCount => tables['entries']?.length ?? 0;

  Map<String, Object?> toJson() => {
        'app': 'OpenTracker',
        'format': kBackupFormat,
        'tables': tables,
        'prefs': prefs,
        if (files.isNotEmpty) 'files': files,
      };

  String encode() => const JsonEncoder.withIndent(' ').convert(toJson());

  /// Reads and checks a whole file. Throws [BackupFormatException] if it can't
  /// be restored, before anything has been touched.
  factory BackupData.parse(String text) {
    final Object? root;
    try {
      root = jsonDecode(text);
    } on FormatException {
      throw const BackupFormatException('This file is not a backup');
    }
    return BackupData.fromRoot(root);
  }

  /// Checks a backup already read into [toJson]'s shape (from JSON, or from
  /// an Excel file's sheets): the same checks whatever it was read from.
  factory BackupData.fromRoot(Object? root) {
    if (root is! Map || root['app'] != 'OpenTracker') {
      throw const BackupFormatException('This file is not an OpenTracker backup');
    }
    final format = root['format'];
    if (format is! int) throw const BackupFormatException('This backup has no format number');
    if (format > kBackupFormat) {
      throw const BackupFormatException('This backup came from a newer version of the app');
    }
    if (format < kOldestBackupFormat) {
      throw const BackupFormatException(
          'This backup came from an older version of the app, before the current trackers');
    }
    final rawTables = root['tables'];
    if (rawTables is! Map) throw const BackupFormatException('This backup has no data');

    final tables = <String, List<Map<String, Object?>>>{};
    for (final name in kBackupTables) {
      final rows = rawTables[name];
      if (rows == null) continue; // a part the file lacks stays as it is in the app
      if (rows is! List) throw BackupFormatException('This backup is damaged: $name');
      final parsed = <Map<String, Object?>>[];
      for (final row in rows) {
        if (row is! Map || row['id'] is! String) throw BackupFormatException('This backup is damaged: $name');
        parsed.add(row.cast<String, Object?>());
      }
      tables[name] = parsed;
    }
    final prefs = root['prefs'];
    final rawFiles = root['files'];
    final files = <String, String>{};
    if (rawFiles != null) {
      if (rawFiles is! Map) throw const BackupFormatException('This backup is damaged: files');
      for (final MapEntry(:key, :value) in rawFiles.entries) {
        // Only names of the app's own making, and text that decodes: checked
        // here, before anything is touched.
        if (key is! String || !JournalAttachment.fileName.hasMatch(key) || value is! String) {
          throw const BackupFormatException('This backup is damaged: files');
        }
        try {
          base64Decode(value);
        } on FormatException {
          throw const BackupFormatException('This backup is damaged: files');
        }
        files[key] = value;
      }
    }
    return BackupData(
        tables: tables, prefs: prefs is Map ? prefs.cast<String, Object?>() : const {}, files: files);
  }
}

/// The names of the files the notes in [rows] hold.
Set<String> _filesOf(List<Map<String, Object?>> rows) => {
      for (final r in rows)
        for (final a in JournalAttachment.decode(r['attachments'])) a.file,
    };

/// Everything in the database, every column of every row, and the notes'
/// files (from [files]; one that is gone is left out).
Future<BackupData> collectBackup(Database db, {Map<String, Object?> prefs = const {}, JournalFiles? files}) async {
  final tables = <String, List<Map<String, Object?>>>{};
  for (final name in kBackupTables) {
    tables[name] = await db.query(name);
  }
  final attached = <String, String>{};
  if (files != null) {
    for (final name in _filesOf(tables['journal'] ?? const [])) {
      final bytes = await files.read(name);
      if (bytes != null) attached[name] = base64Encode(bytes);
    }
  }
  return BackupData(tables: tables, prefs: prefs, files: attached);
}

/// True when the app already holds trackers, so restoring has a choice to ask.
Future<bool> databaseHasData(Database db) async {
  for (final name in kBackupTables) {
    if ((await db.query(name, limit: 1)).isNotEmpty) return true;
  }
  return false;
}

/// Writes [data] in one transaction: any failure, such as a row missing a
/// required column, leaves the app exactly as it was.
///
/// Replacing empties each table the file holds, then fills it. Merging keeps
/// both sides: of two copies of a row, the newer `last_modified` wins.
///
/// The notes' files are written first (a failure leaves the notes as they
/// were). After a replace of the notes, files none of them holds go; else,
/// failed or not, those this restore wrote and no note holds go (audit
/// 2026-11-30: a merge brought deleted files back, and a bad file left its own
/// behind). A column a file's row lacks keeps what the phone's row has (an
/// older format's note would otherwise drop its attachments).
Future<void> restoreBackup(Database db, BackupData data, {required bool merge, JournalFiles? files}) async {
  final written = <String>[];
  var done = false;
  try {
    if (files != null) {
      for (final MapEntry(:key, :value) in data.files.entries) {
        written.add(key);
        await files.write(key, base64Decode(value));
      }
    }
    await _restoreTables(db, data, merge: merge);
    done = true;
  } finally {
    final replaced = done && !merge && data.tables.containsKey('journal');
    if (files != null && (replaced || written.isNotEmpty)) {
      final used = _filesOf(await db.query('journal'));
      if (replaced) {
        await files.keepOnly(used);
      } else {
        for (final name in written) {
          if (!used.contains(name)) await files.delete(name);
        }
      }
    }
  }
}

Future<void> _restoreTables(Database db, BackupData data, {required bool merge}) async {
  await db.transaction((txn) async {
    for (final MapEntry(key: table, value: rows) in data.tables.entries) {
      final columns = {
        for (final c in await txn.rawQuery('PRAGMA table_info($table)')) c['name'] as String,
      };
      if (!merge) await txn.delete(table);
      // The rows go in as one batch, not one awaited call each (audit
      // 2026-11-18: 3,500 entries took half a minute on the emulator).
      final batch = txn.batch();
      for (final row in rows) {
        // A column from another version of the app that this schema lacks.
        final known = {
          for (final e in row.entries)
            if (columns.contains(e.key)) e.key: e.value,
        };
        var kept = const <String, Object?>{};
        if (merge) {
          final mine = await txn.query(table, where: 'id = ?', whereArgs: [row['id']]);
          if (mine.isNotEmpty) {
            if ((mine.single['last_modified'] as int) >= ((row['last_modified'] as num?) ?? 0)) continue;
            kept = mine.single;
          }
        }
        batch.insert(table, {...kept, ...known}, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    }
  });
}
