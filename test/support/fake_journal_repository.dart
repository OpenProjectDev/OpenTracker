import 'package:opentracker/data/journal_repository.dart';
import 'package:opentracker/models/journal_note.dart';

/// In-memory stand-in for [JournalRepository] (see fake_tracker_repository.dart).
class FakeJournalRepository implements JournalRepository {
  List<JournalNote> stored = [];

  @override
  Future<List<JournalNote>> getAll() async => [...stored]..sort((a, b) => b.at.compareTo(a.at));

  @override
  Future<void> upsert(JournalNote note) async {
    stored = [for (final n in stored) if (n.id != note.id) n, note];
  }

  @override
  Future<void> delete(String id) async => stored = [for (final n in stored) if (n.id != id) n];
}
