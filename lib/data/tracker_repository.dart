import 'package:sqflite/sqflite.dart';

import 'app_database.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';

/// Local CRUD for trackers and their entries. Deleting removes the rows for good.
class TrackerRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  Future<List<Tracker>> getTrackers() async {
    final db = await _db;
    final rows = await db.query(
      'trackers',
      orderBy: 'sort_order ASC, name COLLATE NOCASE ASC',
    );
    return rows.map(Tracker.fromMap).toList();
  }

  Future<void> upsertTracker(Tracker tracker) async {
    final db = await _db;
    await db.insert(
      'trackers',
      tracker.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteTracker(String id) async {
    final db = await _db;
    await db.delete(
      'trackers',
      where: 'id = ?',
      whereArgs: [id],
    );
    await db.delete(
      'entries',
      where: 'tracker_id = ?',
      whereArgs: [id],
    );
  }

  Future<List<TrackerEntry>> getEntriesForTracker(String trackerId) async {
    final db = await _db;
    final rows = await db.query(
      'entries',
      where: 'tracker_id = ?',
      whereArgs: [trackerId],
      orderBy: 'start ASC',
    );
    return rows.map(TrackerEntry.fromMap).toList();
  }

  Future<void> addEntry(TrackerEntry entry) async {
    final db = await _db;
    await db.insert(
      'entries',
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteEntry(String id) async {
    final db = await _db;
    await db.delete(
      'entries',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
