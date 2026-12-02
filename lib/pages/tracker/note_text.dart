// lib/pages/tracker/note_text.dart
// An entry's notes on its tile: each line its own paragraph, anchored by the
// letters it starts with (a line starting in Persian starts at the right, the
// next starting in English at the left). Not justified: it stretched the gaps
// between words too far (developer, 2026-12-01).

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show Bidi;

import '../../shared/ui/ink_text.dart';

/// The lines of [notes] (each note's own lines too), the empty ones dropped.
List<String> noteParagraphs(Iterable<String> notes) => [
  for (final n in notes)
    for (final line in n.split(RegExp(r'\r?\n')))
      if (line.trim().isNotEmpty) line.trim(),
];

/// The direction [line] reads in: its first strong letter's, else [fallback]
/// (a line of digits or marks only follows the app).
TextDirection lineDirection(String line, TextDirection fallback) {
  if (Bidi.startsWithRtl(line)) return TextDirection.rtl;
  if (Bidi.startsWithLtr(line)) return TextDirection.ltr;
  return fallback;
}

class NoteText extends StatelessWidget {
  const NoteText(this.paragraphs, {super.key, required this.style, required this.fallback});

  final List<String> paragraphs;
  final TextStyle style;

  /// The app's own direction, for a line with no letters.
  final TextDirection fallback;

  /// The air between two paragraphs.
  static const double gap = 3;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, p) in paragraphs.indexed) ...[
        if (i > 0) const SizedBox(height: gap),
        InkText(p, key: ValueKey('noteLine_$i'), style: style, textAlign: TextAlign.start, textDirection: lineDirection(p, fallback)),
      ],
    ],
  );
}
