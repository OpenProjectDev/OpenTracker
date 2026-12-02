// lib/providers/journal_provider.dart
// The Journal's notes, loaded at start (a personal volume), newest moment
// first. Adding, editing and deleting; a note is a record of its own (a copy
// of an entry's note, never linked to it). A note's tags to trackers that are
// gone are dropped when it is shown or next saved ([tagsOf]). A note holds
// words, photos and files, any of them; with none left it is deleted, and its
// files with it.

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/journal_files.dart';
import '../data/journal_repository.dart';
import '../data/temp_files.dart';
import '../models/journal_note.dart';

class JournalProvider extends ChangeNotifier {
  JournalProvider({JournalRepository? repository, JournalFiles? files, Future<void> Function()? clearCopies})
      : _repository = repository ?? JournalRepository(),
        files = files ?? JournalFiles.instance,
        _clearCopies = clearCopies ?? clearTemporaryFiles;

  final JournalRepository _repository;

  /// Where notes' photos and files are kept.
  final JournalFiles files;

  /// The copies handed to other apps, deleted with what they copy.
  final Future<void> Function() _clearCopies;
  static const _uuid = Uuid();

  List<JournalNote> _notes = const [];

  /// Newest moment first.
  List<JournalNote> get notes => _notes;

  Future<void> load() async {
    _notes = await _repository.getAll();
    notifyListeners();
  }

  static List<JournalNote> _sorted(Iterable<JournalNote> notes) =>
      [...notes]..sort((a, b) {
          final byAt = b.at.compareTo(a.at);
          return byAt != 0 ? byAt : b.createdAt.compareTo(a.createdAt);
        });

  /// The note [id] names, if there still is one.
  JournalNote? byId(String id) => _notes.where((n) => n.id == id).firstOrNull;

  /// A new note. Text that is only space, with nothing attached, adds nothing
  /// (null).
  Future<JournalNote?> add({
    required String text,
    DateTime? at,
    List<String> trackerIds = const [],
    List<JournalAttachment> attachments = const [],
  }) async {
    final body = noteBody(text);
    if (body.isEmpty && attachments.isEmpty) return null;
    final now = DateTime.now().millisecondsSinceEpoch;
    final note = JournalNote(
      id: _uuid.v4(),
      at: (at ?? DateTime.now()).millisecondsSinceEpoch,
      text: clipNote(body),
      trackerIds: [...{...trackerIds}],
      attachments: attachments,
      createdAt: now,
      lastModified: now,
    );
    await _repository.upsert(note);
    _notes = _sorted([..._notes, note]);
    notifyListeners();
    return note;
  }

  /// Saves an edited note; emptied of text, with nothing attached, it is
  /// deleted instead.
  Future<void> save(JournalNote note) async {
    final body = noteBody(note.text);
    if (body.isEmpty && note.attachments.isEmpty) return delete(note.id);
    final next = note.copyWith(
      text: clipNote(body),
      lastModified: DateTime.now().millisecondsSinceEpoch,
    );
    await _repository.upsert(next);
    _notes = _sorted([for (final n in _notes) n.id == next.id ? next : n]);
    notifyListeners();
  }

  Future<void> delete(String id) async {
    final gone = byId(id);
    await _repository.delete(id);
    _notes = [for (final n in _notes) if (n.id != id) n];
    notifyListeners();
    final attached = gone?.attachments ?? const <JournalAttachment>[];
    for (final a in attached) {
      await files.delete(a.file);
    }
    // A copy shared to another app goes too.
    if (attached.isNotEmpty) await _clearCopies();
  }

  /// [file] taken off note [id], and deleted.
  Future<void> removeAttachment(String id, String file) async {
    final note = byId(id);
    if (note == null) return;
    await save(note.copyWith(attachments: [for (final a in note.attachments) if (a.file != file) a]));
    await files.delete(file);
    await _clearCopies();
  }

  /// [note]'s tags that are still trackers, from the ids that exist.
  List<String> tagsOf(JournalNote note, Set<String> existing) => [
        for (final id in note.trackerIds)
          if (existing.contains(id)) id,
      ];
}
