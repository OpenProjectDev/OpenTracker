// lib/models/journal_note.dart
// A Journal note (developer, 2026-11-19): plain text with a moment, and the
// trackers it is about (any number, none). A note is its own record: one sent
// to the Journal from an entry is a copy, and the two never change each other
// (the trackers' integrity first, the Journal second). No title or folder.
// Its text is plain, with marks at lines' starts
// (lib/pages/journal/note_format.dart); it may hold photos and files
// (developer, 2026-11-30).

import 'dart:convert';

import 'package:flutter/widgets.dart' show StringCharacters;

/// The most a note may hold, in characters.
const int kMaxNoteLength = 4000;

/// [text] cut to what a note may hold, by characters as the field counts them:
/// never through an emoji or a letter and its mark (a cut by code units left
/// half a pair, which can't be shown).
String clipNote(String text) =>
    text.length <= kMaxNoteLength ? text : text.characters.take(kMaxNoteLength).toString();

/// [text] as a note keeps it: no blank lines before or after, nothing at all
/// for only space. An indent on the first line stays, and so does the space
/// after a last line's mark with no words, which makes it one (audit
/// 2026-11-30).
String noteBody(String text) {
  if (text.trim().isEmpty) return '';
  // An indent is em spaces (note_format.dart): plain spaces at the start go.
  final led = text.replaceFirst(RegExp(r'^(?:[^\S\n]*\n)+'), '').replaceFirst(RegExp(r'^[ \t]+'), '');
  final body = led.trimRight();
  // A "#" or "42." typed with no space is the person's words, not a mark.
  return _bareMark.hasMatch(body) && led.startsWith(' ', body.length) ? '$body ' : body;
}

final RegExp _bareMark = RegExp(r'(?:^|\n)[^\S\n]*'
    r'(?:[☐☑•]|\d{1,3}\.|\[\d\d:\d\d\]|#)(?:\{(?:#\d{8}|\d)\})?$');

/// A photo or file a note holds. [file] is its name in the app's folder
/// (lib/data/journal_files.dart), [name] what the person knows it by.
class JournalAttachment {
  const JournalAttachment({required this.file, required this.name, required this.image, required this.size});

  final String file;
  final String name;
  final bool image;
  final int size;

  /// A file name of the app's own making: nothing that leaves its folder.
  static final RegExp fileName = RegExp(r'^[A-Za-z0-9_-]{1,64}(\.[A-Za-z0-9]{1,10})?$');

  Map<String, Object?> toJson() => {'file': file, 'name': name, 'image': image, 'size': size};

  static JournalAttachment? fromJson(Object? json) {
    if (json is! Map) return null;
    final file = json['file'];
    if (file is! String || !fileName.hasMatch(file)) return null;
    final name = json['name'];
    final size = json['size'];
    return JournalAttachment(
      file: file,
      name: name is String && name.isNotEmpty ? name : file,
      image: json['image'] == true,
      size: size is num ? size.toInt() : 0,
    );
  }

  /// The attachments in a row's `attachments` cell; a damaged list is none.
  static List<JournalAttachment> decode(Object? raw) {
    if (raw is! String || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      return list is List ? [for (final a in list) ?fromJson(a)] : const [];
    } on FormatException {
      return const [];
    }
  }
}

class JournalNote {
  const JournalNote({
    required this.id,
    required this.at,
    required this.text,
    this.trackerIds = const [],
    this.attachments = const [],
    required this.createdAt,
    required this.lastModified,
  });

  final String id;

  /// When the note is about, epoch ms (as every entry's moment is).
  final int at;
  final String text;

  /// The trackers it is tagged to, by id.
  final List<String> trackerIds;

  /// Its photos and files, in the order added.
  final List<JournalAttachment> attachments;
  final int createdAt;
  final int lastModified;

  DateTime get moment => DateTime.fromMillisecondsSinceEpoch(at);

  JournalNote copyWith(
          {int? at, String? text, List<String>? trackerIds, List<JournalAttachment>? attachments, int? lastModified}) =>
      JournalNote(
        id: id,
        at: at ?? this.at,
        text: text ?? this.text,
        trackerIds: trackerIds ?? this.trackerIds,
        attachments: attachments ?? this.attachments,
        createdAt: createdAt,
        lastModified: lastModified ?? this.lastModified,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'at': at,
        'text': text,
        'tracker_ids': jsonEncode(trackerIds),
        'attachments': jsonEncode([for (final a in attachments) a.toJson()]),
        'created_at': createdAt,
        'last_modified': lastModified,
      };

  /// A note from a row (the database's, or a backup's); null for one that is
  /// not a note (no id or text, or a moment `DateTime` can't hold).
  static JournalNote? fromMap(Map<String, Object?> m) {
    final id = m['id'];
    final at = m['at'];
    final text = m['text'];
    if (id is! String || id.isEmpty || at is! num || !at.isFinite || at.abs() > 8640000000000000 || text is! String) {
      return null;
    }
    final ids = <String>[];
    final raw = m['tracker_ids'];
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) ids.addAll(decoded.whereType<String>());
      } on FormatException {
        // A damaged tag list is no tags; the text stays.
      }
    }
    final created = m['created_at'];
    final modified = m['last_modified'];
    return JournalNote(
      id: id,
      at: at.toInt(),
      text: text,
      trackerIds: ids,
      attachments: JournalAttachment.decode(m['attachments']),
      createdAt: created is num ? created.toInt() : at.toInt(),
      lastModified: modified is num ? modified.toInt() : at.toInt(),
    );
  }
}
