import 'package:sqflite/sqflite.dart';

import '../models/journal_note.dart';
import 'app_database.dart';

/// Local CRUD for Journal notes. Deleting removes the row for good.
class JournalRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  /// Every note, newest moment first.
  Future<List<JournalNote>> getAll() async {
    final db = await _db;
    final rows = await db.query('journal', orderBy: 'at DESC, created_at DESC');
    return [for (final r in rows) ?JournalNote.fromMap(r)];
  }

  Future<void> upsert(JournalNote note) async {
    final db = await _db;
    await db.insert('journal', note.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(String id) async {
    final db = await _db;
    await db.delete('journal', where: 'id = ?', whereArgs: [id]);
  }
}
