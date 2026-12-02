// lib/pages/journal/note_format.dart
// A Journal note's lines (developer, 2026-12-01: checkboxes, dotted lines,
// numbered lines, headers and time stamps, nothing else). A note stays plain
// text, so backups and exports read as they are written; what starts a line
// says what it is:
//   "☐ " / "☑ "   a checkbox, unticked / ticked
//   "• "           a dotted line
//   "12. "         a numbered line
//   "[14:05] "     a time stamp
//   "# "           a header
// A mark written with a color of its own (its tool's at the time) carries it
// after its sign, as eight digits, the RGB value: "☐{#13959168} ", and so
// "•{#…} ", "12.{#…} ", "[14:05]{#…} ", "#{#…} " (none: the theme color).
// Digits only: a hexadecimal letter in it set a Persian line's direction left
// to right. Notes written
// before the tools had colors hold a place, 1 to 6, among six colors
// ("☐{3} "), still read. On the page the
// mark's characters are never drawn: a widget stands in their place
// ([NoteTextController.marker]), so no phone's font turns a box into an
// emoji. A mark is one thing to the person: the caret never stops inside it,
// and erasing any of it erases all of it.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart' show readableOn;

enum LineKind { box, bullet, number, time, header }

const String kBoxOff = '☐', kBoxOn = '☑', kBullet = '•';

/// The wide space older notes indented lines with: it may stand before a mark.
const String kIndent = '\u2003';

/// The six colors a note written before the tools had colors of their own
/// names by its place, from 1: never reorder them.
const List<int> kPlacedColors = [0xFFD50000, 0xFFF4511E, 0xFFF6BF26, 0xFF0B8043, 0xFF0BA5A4, 0xFF8E24AA];

/// What starts a line.
@immutable
class LineMark {
  const LineMark({
    required this.kind,
    this.indent = 0,
    this.length = 0,
    this.color = 0,
    this.checked = false,
    this.number = 1,
    this.hour = 0,
    this.minute = 0,
  });

  final LineKind kind;

  /// The characters of the line before the mark, and the mark's own (its
  /// space included).
  final int indent, length;

  /// 0: the theme color; else an opaque color (ARGB, so never 0).
  final int color;
  final bool checked;
  final int number, hour, minute;

  /// Where the line's words start.
  int get end => indent + length;

  LineMark copyWith({int? color, bool? checked, int? number, int? hour, int? minute}) => LineMark(
        kind: kind,
        indent: indent,
        length: length,
        color: color ?? this.color,
        checked: checked ?? this.checked,
        number: number ?? this.number,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );

  /// The mark as the note keeps it.
  String get text {
    final tag = color == 0 ? '' : '{#${'${color & 0xFFFFFF}'.padLeft(8, '0')}}';
    String two(int n) => n.toString().padLeft(2, '0');
    return switch (kind) {
      LineKind.box => '${checked ? kBoxOn : kBoxOff}$tag ',
      LineKind.bullet => '$kBullet$tag ',
      LineKind.number => '$number.$tag ',
      LineKind.time => '[${two(hour)}:${two(minute)}]$tag ',
      LineKind.header => '#$tag ',
    };
  }
}

// A box or a bullet whose space is gone (a note typed before 2026-12-01) is
// still one.
const String _tag = r'(?:\{(#[0-9]{8}|[1-9])\})?';

final RegExp _mark = RegExp('^($kIndent*)'
    '(?:([☐☑•])$_tag ?'
    '|([0-9]{1,3})\\.$_tag '
    '|\\[([01][0-9]|2[0-3]):([0-5][0-9])\\]$_tag '
    '|(#)$_tag )');

/// What starts [line], or null for plain words.
LineMark? lineMark(String line) {
  final m = _mark.firstMatch(line);
  if (m == null) return null;
  final indent = m[1]!.length;
  final length = m.end - indent;
  int color(String? s) {
    if (s == null) return 0;
    if (s.startsWith('#')) return 0xFF000000 | (int.parse(s.substring(1)) & 0xFFFFFF);
    final place = int.parse(s);
    return place <= kPlacedColors.length ? kPlacedColors[place - 1] : 0;
  }
  final sign = m[2];
  if (sign != null) {
    return LineMark(
      kind: sign == kBullet ? LineKind.bullet : LineKind.box,
      checked: sign == kBoxOn,
      color: color(m[3]),
      indent: indent,
      length: length,
    );
  }
  if (m[4] != null) {
    return LineMark(
        kind: LineKind.number, number: int.parse(m[4]!), color: color(m[5]), indent: indent, length: length);
  }
  if (m[6] != null) {
    return LineMark(
        kind: LineKind.time,
        hour: int.parse(m[6]!),
        minute: int.parse(m[7]!),
        color: color(m[8]),
        indent: indent,
        length: length);
  }
  return LineMark(kind: LineKind.header, color: color(m[10]), indent: indent, length: length);
}

/// Where the line holding [offset] starts and ends in [text].
(int, int) lineAt(String text, int offset) {
  final at = offset.clamp(0, text.length);
  final start = at == 0 ? 0 : text.lastIndexOf('\n', at - 1) + 1;
  final end = text.indexOf('\n', at);
  return (start, end < 0 ? text.length : end);
}

TextSelection _selection(TextEditingValue v) =>
    v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);

/// [value] with [from]..[to] replaced by [text]; a caret in or at the ends of
/// that stretch goes after the new text, one past it moves with it.
TextEditingValue _replace(TextEditingValue value, int from, int to, String text) {
  final s = _selection(value);
  int moved(int at) {
    if (at < from) return at;
    if (at <= to) return from + text.length;
    return at + text.length - (to - from);
  }

  return TextEditingValue(
    text: value.text.replaceRange(from, to, text),
    selection: TextSelection(baseOffset: moved(s.baseOffset), extentOffset: moved(s.extentOffset)),
  );
}

/// The line starting at [start] given [mark] in place of what starts it
/// (null: plain).
TextEditingValue _setMark(TextEditingValue value, int start, LineMark? mark) {
  final (_, end) = lineAt(value.text, start);
  final old = lineMark(value.text.substring(start, end));
  var from = start + (old?.indent ?? 0);
  if (old == null) {
    // After an indent, if the line has one.
    while (from < end && value.text[from] == kIndent) {
      from++;
    }
  }
  return _replace(value, from, from + (old?.length ?? 0), mark?.text ?? '');
}

/// The starts of the lines the selection touches.
List<int> _starts(TextEditingValue value) {
  final s = _selection(value);
  final out = <int>[];
  var at = lineAt(value.text, s.start).$1;
  while (true) {
    out.add(at);
    final end = lineAt(value.text, at).$2;
    if (end >= s.end || end >= value.text.length) return out;
    at = end + 1;
  }
}

LineMark? _markAt(String text, int start) {
  final (s, e) = lineAt(text, start);
  return lineMark(text.substring(s, e));
}

/// The numbered line above the one starting at [start], if it is one.
LineMark? _numberAbove(String text, int start) {
  if (start == 0) return null;
  final above = _markAt(text, lineAt(text, start - 1).$1);
  return above?.kind == LineKind.number ? above : null;
}

/// The numbered lines from the one at [start] that counted on one by one from
/// [was], each moved by [by]. A list's numbers change only with the list (a
/// line added to it or taken from it), and only those that were counting:
/// a number typed by hand stays as typed (developer, 2026-12-01).
TextEditingValue _countOn(TextEditingValue value, int start, {required int was, required int by}) {
  if (by == 0 || start >= value.text.length) return value;
  var out = value;
  var at = start;
  var expected = was;
  final indent = _markAt(out.text, at)?.indent;
  while (true) {
    final mark = _markAt(out.text, at);
    if (mark == null || mark.kind != LineKind.number || mark.indent != indent || mark.number != expected) return out;
    final next = mark.number + by;
    if (next < 0 || next > 999) return out;
    out = _setMark(out, at, mark.copyWith(number: next));
    expected++;
    final end = lineAt(out.text, at).$2;
    if (end >= out.text.length) return out;
    at = end + 1;
  }
}

/// The lines the selection touches made [kind], or plain again when they all
/// are already. [now]: a time stamp's time. [color]: the new marks' (0: the
/// theme's).
TextEditingValue toggleKind(TextEditingValue value, LineKind kind, {DateTime? now, int color = 0}) {
  final all = _starts(value).every((s) => _markAt(value.text, s)?.kind == kind);
  var out = value;
  // From the last line up, so the earlier starts stay where they are.
  final starts = _starts(value);
  final first = _numberAbove(value.text, starts.first);
  for (var i = starts.length - 1; i >= 0; i--) {
    final old = _markAt(out.text, starts[i]);
    // Numbering lines counts through all of them, those numbered already too.
    if (!all && old?.kind == kind && kind != LineKind.number) continue;
    final next = all
        ? null
        : LineMark(
            kind: kind,
            color: old?.kind == kind ? old!.color : color,
            // Three digits at most: a longer one isn't a mark.
            number: math.min((first?.number ?? 0) + i + 1, 999),
            hour: now?.hour ?? 0,
            minute: now?.minute ?? 0,
          );
    out = _setMark(out, starts[i], next);
  }
  return out;
}

/// The checkbox of the line starting at [start] ticked or unticked.
TextEditingValue toggleBox(TextEditingValue value, int start) {
  final mark = _markAt(value.text, start);
  if (mark?.kind != LineKind.box) return value;
  return _keepSelection(value, _setMark(value, start, mark!.copyWith(checked: !mark.checked)));
}

/// The time stamp of the line starting at [start] at [hour]:[minute].
TextEditingValue setStampTime(TextEditingValue value, int start, int hour, int minute) {
  final mark = _markAt(value.text, start);
  if (mark?.kind != LineKind.time) return value;
  return _keepSelection(value, _setMark(value, start, mark!.copyWith(hour: hour, minute: minute)));
}

/// A change to a mark leaves a page with no caret without one.
TextEditingValue _keepSelection(TextEditingValue before, TextEditingValue after) =>
    before.selection.isValid ? after : after.copyWith(selection: before.selection);

/// The caret's line erased whole, the caret at the end of the line above (the
/// first line: at the end of the one that takes its place).
TextEditingValue eraseLine(TextEditingValue value) {
  final text = value.text;
  final (start, end) = lineAt(text, _selection(value).extentOffset);
  final gone = lineMark(text.substring(start, end));
  final int from, to;
  if (end < text.length) {
    from = start;
    to = end + 1;
  } else {
    from = start == 0 ? 0 : start - 1;
    to = end;
  }
  var out = TextEditingValue(text: text.replaceRange(from, to, ''), selection: const TextSelection.collapsed(offset: 0));
  // The items that counted on from an erased one move up into its place.
  if (gone?.kind == LineKind.number && end < text.length) {
    out = _countOn(out, start, was: gone!.number + 1, by: -1);
  }
  final caret = lineAt(out.text, start == 0 ? 0 : start - 1).$2;
  return out.copyWith(selection: TextSelection.collapsed(offset: caret));
}

/// What typing does to the marks: a mark partly erased, or no longer at its
/// line's start, goes whole; a new line carries a list on (an unticked box,
/// the next number) in its tool's color as it is then, and on an item with no
/// words ends it.
class MarkerEditing extends TextInputFormatter {
  MarkerEditing({this.colorOf});

  /// The color a new mark of a kind is written in (0: the theme's). A color
  /// picked in the middle of a list is meant for what comes next (developer,
  /// 2026-12-01). Null: the color of the line carried on.
  final int Function(LineKind kind)? colorOf;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final before = oldValue.text, after = newValue.text;
    if (before == after) return newValue;
    final (at, removed, added) = _edit(before, newValue);
    var out = newValue;
    if (removed > 0) {
      out = _guard(before, out, at, removed, added);
      out = _closeUp(before, out, at, removed);
    }
    return _carry(before, out);
  }

  /// Whole lines gone from a list: the items below that counted on from the
  /// last of them count on from the one now above.
  TextEditingValue _closeUp(String before, TextEditingValue value, int at, int removed) {
    final until = at + removed;
    if (!before.substring(at, until).contains('\n')) return value;
    // The first line after what went that is still a line of its own.
    var old = lineAt(before, until).$1;
    final whole = old == until && (at == 0 || before[at - 1] == '\n');
    if (old < until || (old == until && !whole)) old = lineAt(before, until).$2 + 1;
    if (old <= 0 || old >= before.length) return value;
    final mark = _markAt(before, old);
    final above = _numberAbove(before, old);
    if (mark?.kind != LineKind.number || above == null || mark!.number != above.number + 1) return value;
    // Nothing from it on was typed or erased: it has as many lines under it.
    final under = '\n'.allMatches(before.substring(old)).length;
    var now = value.text.length;
    for (var i = 0; i <= under && now >= 0; i++) {
      now = now == 0 ? -1 : value.text.lastIndexOf('\n', now - 1);
    }
    now++;
    if (now <= 0) return value;
    final next = _numberAbove(value.text, now);
    if (next == null || mark.number <= next.number + 1) return value;
    return _countOn(value, now, was: mark.number, by: next.number + 1 - mark.number);
  }

  /// Where the edit was: from where, how much went and how much came.
  static (int, int, int) _edit(String before, TextEditingValue value) {
    final after = value.text;
    // A caret right after what came says which of two equal characters went.
    final caret = value.selection.isValid && value.selection.isCollapsed ? value.selection.start : null;
    var head = 0;
    final most = before.length < after.length ? before.length : after.length;
    final limit = caret == null ? most : (caret < most ? caret : most);
    while (head < limit && before[head] == after[head]) {
      head++;
    }
    var tail = 0;
    while (tail < most - head && before[before.length - 1 - tail] == after[after.length - 1 - tail]) {
      tail++;
    }
    return (head, before.length - head - tail, after.length - head - tail);
  }

  TextEditingValue _guard(String before, TextEditingValue value, int at, int removed, int added) {
    final until = at + removed;
    final broken = <(int, int, LineMark, int)>[];
    var start = 0;
    while (true) {
      final end = lineAt(before, start).$2;
      final mark = lineMark(before.substring(start, end));
      if (mark != null) {
        final from = start + mark.indent, to = from + mark.length;
        final whole = at <= from && until >= to;
        final partly = !whole && at < to && until > from;
        // The line break before it erased: it joined the line above.
        final joined = start > 0 && at <= start - 1 && until > start - 1 && until <= from;
        if (partly || joined) {
          // What is left of it, where it is now.
          final shift = added - removed;
          final keptFrom = from < at ? from : (from >= until ? from + shift : at + added);
          final left = (from < at ? at - from : 0) + (to > until ? to - (until > from ? until : from) : 0);
          final stillStarts = joined &&
              (keptFrom - mark.indent <= 0 || value.text[keptFrom - mark.indent - 1] == '\n');
          if (!stillStarts && left > 0) broken.add((keptFrom, keptFrom + left, mark, start));
        }
      }
      if (end >= before.length) break;
      start = end + 1;
    }
    var out = value;
    for (final (from, to, mark, line) in broken.reversed) {
      if (to > out.text.length) continue;
      out = _replace(out, from, to, '').copyWith(composing: TextRange.empty);
      // A list's first item, or an empty one, gone: the items that counted on
      // from it move into its place.
      if (mark.kind == LineKind.number) {
        final end = lineAt(out.text, from).$2;
        final empty = lineAt(out.text, from).$1 + mark.indent == end;
        if (end < out.text.length && (empty || _numberAbove(before, line) == null)) {
          out = _countOn(out, end + 1, was: mark.number + 1, by: -1);
        }
      }
    }
    return out;
  }

  TextEditingValue _carry(String before, TextEditingValue value) {
    final s = value.selection;
    if (!s.isValid || !s.isCollapsed || s.start == 0) return value;
    final at = s.start;
    final text = value.text;
    // One new line typed, the caret after it.
    int lines(String t) => '\n'.allMatches(t).length;
    if (text[at - 1] != '\n' || lines(text) != lines(before) + 1) return value;
    final (start, end) = lineAt(text, at - 1);
    final line = text.substring(start, end);
    final mark = lineMark(line);
    if (mark == null) return value;
    final rest = text.substring(at, lineAt(text, at).$2);
    if (line.length == mark.end && rest.isEmpty) {
      // Nothing written on it: it becomes a plain line.
      return TextEditingValue(
        text: text.replaceRange(start, at, ''),
        selection: TextSelection.collapsed(offset: start),
      );
    }
    final color = colorOf?.call(mark.kind) ?? mark.color;
    final next = switch (mark.kind) {
      LineKind.box => mark.copyWith(checked: false, color: color),
      LineKind.bullet => mark.copyWith(color: color),
      LineKind.number => mark.copyWith(number: mark.number < 999 ? mark.number + 1 : mark.number, color: color),
      // A header is one line; a time stamp one moment.
      LineKind.time || LineKind.header => null,
    };
    if (next == null) return value;
    final carried = '${line.substring(0, mark.indent)}${next.text}';
    var out = TextEditingValue(
      text: text.replaceRange(at, at, carried),
      selection: TextSelection.collapsed(offset: at + carried.length),
    );
    // The items that counted on from this line make room for the new one.
    if (mark.kind == LineKind.number) {
      final end = lineAt(out.text, out.selection.start).$2;
      if (end < out.text.length) out = _countOn(out, end + 1, was: mark.number + 1, by: 1);
    }
    return out;
  }
}

/// A note's text as it is drawn: each mark a widget in its characters' place,
/// a header larger and bold, a ticked line's words greyed.
class NoteTextController extends TextEditingController {
  NoteTextController({super.text});

  /// The room for the mark of line [line] (counted from 0), the widget that
  /// stands in its characters' place; null: the characters as they are.
  Widget Function(LineMark mark, int line)? marker;

  /// A header's size.
  static const double headerSize = 20;

  @override
  set value(TextEditingValue next) => super.value = _outside(next);

  /// A caret inside a mark goes to the line's words; stepping back into one,
  /// to the end of the line above.
  TextEditingValue _outside(TextEditingValue next) {
    final s = next.selection;
    if (!s.isValid || !s.isCollapsed) return next;
    final (start, end) = lineAt(next.text, s.start);
    final mark = lineMark(next.text.substring(start, end));
    if (mark == null || s.start >= start + mark.end) return next;
    final back = next.text == text &&
        selection.isCollapsed &&
        selection.start == start + mark.end &&
        s.start == start + mark.end - 1 &&
        start > 0;
    return next.copyWith(selection: TextSelection.collapsed(offset: back ? start - 1 : start + mark.end));
  }

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final text = this.text;
    if (text.isEmpty) return TextSpan(style: style, text: text);
    final scheme = Theme.of(context).colorScheme;
    final composing = withComposing && value.isComposingRangeValid ? value.composing : TextRange.empty;
    // Out of sight, still a character: nothing in the text moves.
    const hidden = TextStyle(color: Colors.transparent, fontSize: .01, letterSpacing: 0, wordSpacing: 0);
    final spans = <InlineSpan>[];

    void words(int from, int to, TextStyle? own) {
      if (from >= to) return;
      final a = composing.isValid ? composing.start.clamp(from, to) : to;
      final b = composing.isValid ? composing.end.clamp(from, to) : to;
      void add(int x, int y, TextStyle? s) {
        if (x < y) spans.add(TextSpan(text: text.substring(x, y), style: s));
      }

      add(from, a, own);
      add(a, b, (own ?? const TextStyle()).copyWith(decoration: TextDecoration.underline));
      add(b, to, own);
    }

    var start = 0;
    var index = 0;
    while (true) {
      final end = lineAt(text, start).$2;
      final mark = lineMark(text.substring(start, end));
      var from = start;
      TextStyle? own;
      if (mark != null) {
        final m = start + mark.indent;
        words(start, m, null);
        from = start + mark.end;
        if (mark.kind == LineKind.header) {
          spans.add(TextSpan(text: text.substring(m, from), style: hidden));
          own = TextStyle(
            fontSize: headerSize,
            fontWeight: FontWeight.w800,
            // A header's color is its words'.
            color: mark.color == 0 ? null : readableOn(Color(mark.color), scheme.surface, minContrast: 2.2),
          );
        } else if (marker != null) {
          // The widget stands for the first character, the rest unseen.
          spans.add(WidgetSpan(alignment: PlaceholderAlignment.middle, child: marker!(mark, index)));
          spans.add(TextSpan(text: text.substring(m + 1, from), style: hidden));
        } else {
          words(m, from, null);
        }
        if (mark.kind == LineKind.box && mark.checked) {
          own = TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: .55));
        }
      }
      words(from, end, own);
      if (end >= text.length) break;
      words(end, end + 1, null);
      start = end + 1;
      index++;
    }
    return TextSpan(style: style, children: spans);
  }
}
