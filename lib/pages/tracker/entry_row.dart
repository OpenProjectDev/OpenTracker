// One entry as a tile, after OpenFinances's history rows (developer,
// 2026-11-10): on its first row the tracker, its icon on a chip and its name
// as plain text (in every log, also one filtered to a tracker; developer,
// 2026-11-17), then the time and the date as plain text, the date last; under
// them what it holds: values two to a row, each a cell with its title over
// its value, or alone in a row, a titled one a cut chip; its notes last. A
// Choice whose options hold modules shows each picked option as a column of
// joined rows, the option first, then what it holds; what a held Choice
// holds sits in columns inset under it, a level at a time. A tile is
// viewing only: no checks (a check says "a tap turns this off"). A tap or a
// swipe from the end edits it; a swipe from the start deletes it, after
// asking.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../insights/insight_widgets.dart' show LiveBuilder;
import '../../l10n/generated/app_localizations.dart';
import '../../models/module.dart' show ModuleDef, ModuleType, noteKey;
import '../../models/period.dart' show daysBetween;
import '../../models/tracker.dart';
import '../../models/tracker_entry.dart';
import '../../providers/settings_provider.dart';
import '../../providers/trackers_provider.dart';
import '../../shared/calendar_text.dart';
import '../../shared/haptics.dart';
import '../../shared/ui/icon_picker_page.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/justified_chips.dart';
import '../../shared/ui/number_chip.dart';
import '../../shared/ui/split_chip.dart';
import '../../shared/ui/surfaces.dart';
import '../../shared/ui/swipe_row.dart';
import '../../shared/ui/timer_outline.dart';
import '../../app/theme.dart' show kStrongRed, OpenTrackerTextOnStrong;
import '../../shared/ui/app_icons.dart';
import 'blank_timer.dart';
import 'entry_sheet.dart';
import 'note_text.dart';
import 'tracker_text.dart';

const double _kRowRadius = 14;

/// A chip's height, and the gap between chips.
const double kLogChip = 34, kLogChipGap = 6;

/// A tile's padding on every side: the same from the edges all round
/// (developer, 2026-11-17).
const double kTilePad = 16;

/// How far a nested column is inset from the one it hangs under.
const double _kNestInset = 16;

/// A chip's words from its sides.
const double _kPad = 12;

const _textStyle = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600);

/// A value's title: a label, a size under its value.
const _titleStyle = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600);
const _valueStyle = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700);

/// The tracker's name on a tile, a step bigger than the chips' words
/// (developer, 2026-11-17), and its icon.
const _nameStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
const double _kNameGap = 8;

/// When the entry was, as its words: the date's numbers in the person's
/// order, "08/03/2026", then the time when the tracker keeps it (developer,
/// 2026-11-10: today's entries say their date too; 2026-11-17: plain text,
/// no chip).
List<String> entryWhenParts(BuildContext context, Tracker t, TrackerEntry e) {
  final at = e.moment(onEnd: t.wholeOnEndDay);
  final cal = context.read<SettingsProvider>().calendar;
  return [
    [for (final (part, _) in dayWithYearParts(at, cal, isFaUi(context))) part].join('/'),
    if (t.withTime) context.time(at),
  ];
}

/// The width a tile's content has on this screen (the page's and the
/// section's gutters and the tile's padding off the sides).
double tileRowWidth(BuildContext context) => MediaQuery.sizeOf(context).width - 2 * (12 + 11 + kTilePad);

/// Whether [name] sits whole beside the widest date and time a tile can show
/// on this screen, so the date never has to go under it (developer,
/// 2026-11-18): the editor stops a name at the longest that fits, measured
/// with the widest digits. A name saved on a wider screen, or read in larger
/// type, still falls back to the date under the name.
bool trackerNameFits(BuildContext context, String name) {
  final when = inkTextWidth(context, context.digits('88/88/8888'), _textStyle) +
      inkTextWidth(context, context.digits('88:88'), _textStyle) +
      2 +
      kLogChipGap +
      2;
  return kLogChip + _kNameGap + inkTextWidth(context, name, _nameStyle) + 1 + kLogChipGap + when <= tileRowWidth(context);
}

/// A tracker's icon and name at their own size.
double trackerTitleWidth(BuildContext context, Tracker t) =>
    kLogChip + _kNameGap + inkTextWidth(context, t.name, _nameStyle) + 1;

/// A value's title part at its own width.
double titlePartWidth(BuildContext context, String title) => inkTextWidth(context, title, _titleStyle) + 2 * _kPad + 1;

/// The width the titles' parts take in every tile of a list (developer,
/// 2026-11-10: one width down the list, as wide as the widest title needs;
/// the values take the rest).
class LogChipWidths {
  const LogChipWidths({this.title});

  final double? title;

  static const none = LogChipWidths();

  /// For [items].
  static LogChipWidths of(BuildContext context, List<(Tracker, TrackerEntry)> items) {
    double widest(Iterable<double> ws) => ws.fold(0.0, (a, b) => a > b ? a : b);
    final l = AppLocalizations.of(context)!;
    final trackers = {for (final (t, _) in items) t.id: t};
    return LogChipWidths(
      title: widest([
        for (final t in trackers.values) ...[
          // The length's title: the Duration's name, default or custom.
          if (t.durationModule != null) titlePartWidth(context, moduleName(l, t.durationModule!)),
          for (final m in t.valueModules)
            if (lineTitle(l, m) case final title?) titlePartWidth(context, title),
        ],
      ]),
    );
  }
}

/// A tracker on a tile: its icon in its color on a chip, then its name, plain.
class TrackerTitle extends StatelessWidget {
  const TrackerTitle({super.key, required this.tracker});

  final Tracker tracker;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      // The icon on a square with rounded corners, one size on every tile
      // (developer, 2026-11-17).
      Container(
        width: kLogChip,
        height: kLogChip,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: context.raisedBy(3), borderRadius: BorderRadius.circular(10)),
        child: TrackerIcon(tracker.iconName, size: 20, color: Color(tracker.colorValue)),
      ),
      const SizedBox(width: _kNameGap),
      Flexible(child: InkText(tracker.name, style: _nameStyle)),
    ],
  );
}

/// The time between two entries of one tracker, as ghost bars (OpenFinances's
/// word for faint background objects; developer, 2026-11-17): a bar down from
/// the tile above to a small label, and another from it to the tile under,
/// on the right of the screen with the label's edge on the tiles' right edge,
/// the bars the tiles' own color, touching the tiles and standing [labelGap]
/// off the label, which is a soft tint of the theme color (developer,
/// 2026-11-18). Only the biggest unit
/// (months, days, hours or minutes), and nothing under the smallest the
/// tracker shows: a minute, or for one that keeps only the day, a day; then
/// just the usual gap ([empty]). [width]: every label in a list one width,
/// the widest's ([ghostLabelWidth]).
class GhostGap extends StatelessWidget {
  const GhostGap({super.key, required this.gap, required this.daysOnly, required this.empty, this.width});

  final Duration gap;
  final bool daysOnly;

  /// The gap between the tiles when there is nothing to say.
  final double empty;
  final double? width;

  /// A bar's thickness and length, and the label's padding and height (a
  /// data chip's). The bars touch the tiles and stand [labelGap] off the
  /// label, which is their color (developer, 2026-11-18).
  static const double barWidth = 4, _bar = 26, _pad = 18, _label = kLogChip, labelGap = 4;

  static const _labelStyle = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600);

  /// A label's own width for [text].
  static double labelWidth(BuildContext context, String text) =>
      inkTextWidth(context, text, _labelStyle) + 2 * _pad + 1;

  @override
  Widget build(BuildContext context) {
    final text = context.biggestUnit(gap, daysOnly: daysOnly);
    if (text.isEmpty) return SizedBox(height: empty);
    final scheme = Theme.of(context).colorScheme;
    // The bars are the tiles' own color, so they read as reaching out of the
    // tiles; the label is a soft tint of the theme color, its words in the
    // theme's ink (developer, 2026-11-18: no grey; the bars the tiles' color).
    final bars = context.raised;
    final label = scheme.primary.withValues(alpha: .13);
    // Sharp ends, touching the tiles.
    Widget bar() => Container(width: barWidth, height: _bar, color: bars);
    return Align(
      key: const ValueKey('ghostGap'),
      // Always on the right of the screen, whatever the language.
      alignment: Alignment.centerRight,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          bar(),
          const SizedBox(height: labelGap),
          Container(
            key: const ValueKey('ghostLabel'),
            width: width,
            height: _label,
            padding: const EdgeInsets.symmetric(horizontal: _pad),
            decoration: BoxDecoration(color: label, borderRadius: BorderRadius.circular(10)),
            child: Center(
              widthFactor: width == null ? 1 : null,
              child: InkText(text, style: _labelStyle.copyWith(color: context.primaryInk)),
            ),
          ),
          const SizedBox(height: labelGap),
          bar(),
        ],
      ),
    );
  }
}

/// How long between [newer] and [older], two entries of [t] (the one above
/// the other in a list, newest first): a tracker that keeps only the day
/// counts whole days between the dates.
Duration ghostGapOf(Tracker t, TrackerEntry newer, TrackerEntry older) {
  final a = newer.moment(onEnd: t.wholeOnEndDay), b = older.moment(onEnd: t.wholeOnEndDay);
  return t.withTime
      ? a.difference(b)
      : DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(b.year, b.month, b.day));
}

/// The ghost bars between [newer] and [older], two entries of [t].
Widget ghostBetween(Tracker t, TrackerEntry newer, TrackerEntry older, {required double empty, double? width}) =>
    GhostGap(gap: ghostGapOf(t, newer, older), daysOnly: !t.withTime, empty: empty, width: width);

/// The width of the widest ghost label between [items] (newest first): every
/// label in the list is that wide (developer, 2026-11-17).
double ghostLabelWidth(BuildContext context, List<(Tracker, TrackerEntry)> items) {
  // Thousands of entries, a few dozen different labels: each kind (a unit and
  // a count) is formatted and measured once (audit 2026-11-18).
  final widths = <int, double>{};
  var widest = 0.0;
  for (var i = 0; i + 1 < items.length; i++) {
    final (t, e) = items[i];
    final gap = ghostGapOf(t, e, items[i + 1].$2);
    final daysOnly = !t.withTime;
    final int kind;
    if (gap.inDays >= 30) {
      kind = 1000000 + gap.inDays ~/ 30;
    } else if (gap.inDays >= 1) {
      kind = 2000000 + gap.inDays;
    } else if (daysOnly) {
      continue;
    } else if (gap.inHours >= 1) {
      kind = 3000000 + gap.inHours;
    } else if (gap.inMinutes >= 1) {
      kind = 4000000 + gap.inMinutes;
    } else {
      continue;
    }
    final w = widths[kind] ??= GhostGap.labelWidth(context, context.biggestUnit(gap, daysOnly: daysOnly));
    if (w > widest) widest = w;
  }
  return widest;
}

/// The thread to one nested column (developer, 2026-11-17, Reddit's; sharp
/// and touching what it connects, in the chips' own color, 2026-11-18): a line
/// down the parent's start edge, and from it a branch across the inset to the
/// nested title chip's vertical middle ([middle] down from the top); the last
/// one turns the corner, the others carry the line on. Sharp ends and
/// corners, drawn as one stroke (round caps overlapped at each seam as a
/// dot).
class _BranchPainter extends CustomPainter {
  const _BranchPainter({required this.color, required this.middle, required this.last, required this.rtl});

  final Color color;
  final double middle;
  final bool last, rtl;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 3.0;
    final x = w / 2;
    final path = Path()
      ..moveTo(x, 0)
      ..lineTo(x, last ? middle : size.height);
    if (!last) path.moveTo(x, middle);
    path.lineTo(size.width, middle);
    if (rtl) {
      canvas
        ..save()
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.butt
        ..strokeJoin = StrokeJoin.miter,
    );
    if (rtl) canvas.restore();
  }

  @override
  bool shouldRepaint(_BranchPainter old) =>
      old.color != color || old.middle != middle || old.last != last || old.rtl != rtl;
}

/// One row of an entry's values: an option picked (its label), a value with
/// its title, a value alone, or a Choice's title alone.
class _Line {
  const _Line.pick(this.text, {this.number}) : title = null, picked = true, head = false, valueWidget = null;
  const _Line.value(this.title, this.text, {this.valueWidget, this.number}) : picked = false, head = false;
  const _Line.head(this.title) : text = '', picked = false, head = true, valueWidget = null, number = null;

  final String? title;
  final String text;
  final bool picked, head;

  /// The option's place among its Choice's, when more than one is picked.
  final int? number;

  /// Instead of [text]: the running length, counting on.
  final Widget? valueWidget;
}

class EntryRow extends StatelessWidget {
  const EntryRow({
    super.key,
    required this.tracker,
    required this.entry,
    this.showTracker = false,
    this.widths = LogChipWidths.none,
  });

  final Tracker tracker;
  final TrackerEntry entry;

  /// A log of more than one tracker: the tracker's icon and name lead the
  /// tile, a filtered log's too.
  final bool showTracker;

  /// The chips' widths in the list it's in.
  final LogChipWidths widths;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final own = tracker.durationModule;
    // The entry's own Duration's length; a separate one's is among the values.
    final length = own == null ? entry.length() : entry.spanOf(own).length();
    final live = entry.running;

    // The tile a step above its section, its chips a step above it, a
    // title's part another (developer, 2026-11-10).
    final chipBg = context.raisedBy(2);
    final nameBg = context.raisedBy(3);
    final rowWidth = tileRowWidth(context);

    // [number]: its chip at the start, the words centered between.
    Widget words(String text, {int? number}) {
      final w = InkText(text, textAlign: TextAlign.center, style: _valueStyle);
      if (number == null) return w;
      return Row(
        children: [
          NumberChip(number: number, tone: 4),
          Expanded(child: w),
          const SizedBox(width: NumberChip.size),
        ],
      );
    }
    // The length: a running timer's counts on.
    Widget lengthText() => live
        ? RepaintBoundary(
            child: LiveBuilder(
              builder: (context, now) =>
                  InkText(context.span(entry.length(now: now)!), key: const ValueKey('entryLength'), style: _valueStyle),
            ),
          )
        : InkText(context.span(length!), key: const ValueKey('entryLength'), style: _valueStyle);

    // A title part: at most two fifths of the row (a longer title wraps),
    // one width down the list ([LogChipWidths.title]).
    double titleWidth(String title) =>
        math.min(math.max(titlePartWidth(context, title), widths.title ?? 0), rowWidth * .4);
    Widget part(Widget child, Color color, {double? width, double minHeight = kLogChip, double vertical = 6}) => Container(
      width: width,
      constraints: BoxConstraints(minHeight: minHeight),
      color: color,
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: _kPad, vertical: vertical),
      child: child,
    );
    // One line across the whole row, two tones, square where they meet: the
    // title the smaller part, the value the rest. An option and a Choice's
    // title are one part in the title's tone.
    List<Widget> partsOf(_Line line) {
      if (line.head) {
        return [Expanded(child: part(InkText(line.title!, textAlign: TextAlign.center, style: _titleStyle), nameBg))];
      }
      if (line.picked) return [Expanded(child: part(words(line.text, number: line.number), nameBg))];
      final title = line.title;
      return [
        if (title != null)
          part(InkText(title, textAlign: TextAlign.center, style: _titleStyle), nameBg, width: titleWidth(title)),
        Expanded(child: part(line.valueWidget ?? words(line.text, number: line.number), chipBg)),
      ];
    }

    // Two values share a row, each a cell with its title over its value
    // (developer, 2026-11-17: option C), when both fit half a row whole
    // (module titles and values are limited so they do); else each takes a
    // row alone. [inset]: how far the column is inset from the tile's edge.
    bool fitsHalf(_Line l, double half) =>
        !l.picked &&
        !l.head &&
        l.valueWidget == null &&
        math.max(
                  l.title == null ? 0.0 : inkTextWidth(context, l.title!, _titleStyle),
                  inkTextWidth(context, l.text, _valueStyle) + (l.number == null ? 0 : 2 * NumberChip.size),
                ) +
                2 * _kPad +
                1 <=
            half;
    List<List<_Line>> rowsOf(List<_Line> lines, {double inset = 0}) {
      final half = (rowWidth - inset - kPartGap) / 2;
      final rows = <List<_Line>>[];
      for (var i = 0; i < lines.length; i++) {
        if (fitsHalf(lines[i], half) && i + 1 < lines.length && fitsHalf(lines[i + 1], half)) {
          rows.add([lines[i], lines[i + 1]]);
          i++;
        } else {
          rows.add([lines[i]]);
        }
      }
      return rows;
    }

    // A chip's corners: round at the ends of a column, square where it meets
    // the next row; [sharpBottomStart]: the bottom corner on the start side
    // is square too, where a thread runs down from it (developer, 2026-11-18).
    final dir = Directionality.of(context);
    BorderRadius corners({required bool top, required bool bottom, bool sharpBottomStart = false}) {
      const r = Radius.circular(10);
      return BorderRadiusDirectional.only(
        topStart: top ? r : Radius.zero,
        topEnd: top ? r : Radius.zero,
        bottomStart: bottom && !sharpBottomStart ? r : Radius.zero,
        bottomEnd: bottom ? r : Radius.zero,
      ).resolve(dir);
    }

    // A cell: its title over its value. Round on its own corners except where
    // it meets the chip above or under it (developer, 2026-11-17: round
    // where the two cells meet each other, square where they meet the parent).
    Widget cell(_Line c, {required bool top, required bool bottom, bool sharpBottomStart = false}) {
      return ClipRRect(
        borderRadius: corners(top: top, bottom: bottom, sharpBottomStart: sharpBottomStart),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (c.title != null) ...[
              part(InkText(c.title!, textAlign: TextAlign.center, style: _titleStyle), nameBg, minHeight: 28, vertical: 5),
              const SizedBox(height: kPartGap),
            ],
            Expanded(child: part(words(c.text, number: c.number), chipBg)),
          ],
        ),
      );
    }

    // One row of a column (or alone): [top] and [bottom] say whether it
    // meets no other row above or under it.
    Widget rowWidget(List<_Line> row, {required bool top, required bool bottom, bool sharpBottomStart = false}) {
      if (row.length == 1) {
        return ClipRRect(
          borderRadius: corners(top: top, bottom: bottom, sharpBottomStart: sharpBottomStart),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, w) in partsOf(row.single).indexed) ...[if (i > 0) const SizedBox(width: kPartGap), w],
              ],
            ),
          ),
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: cell(row[0], top: top, bottom: bottom, sharpBottomStart: sharpBottomStart)),
            const SizedBox(width: kPartGap),
            Expanded(child: cell(row[1], top: top, bottom: bottom)),
          ],
        ),
      );
    }

    // Rows joined into one column of cut chips, square where they meet
    // (developer, 2026-11-17: nested values in one cut chip column).
    Widget column(List<List<_Line>> rows, {Key? key, bool sharpBottomStart = false}) => Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: kPartGap),
          rowWidget(row, top: i == 0, bottom: i == rows.length - 1, sharpBottomStart: sharpBottomStart && i == rows.length - 1),
        ],
      ],
    );

    List<String> picksOf(Object? v) => v is List ? [for (final e in v) '$e'] : (v == null ? const [] : ['$v']);

    // What a module adds: its [lines] for the column it sits in (at [inset])
    // and, for a Choice whose options hold modules, a column of its own per
    // picked option, inset a level under it ([nested], already placed; at
    // the tile's edge for a module of the tile's own: [top]). Several picks
    // are each their own cell or column, never joined with a comma
    // (developer, 2026-11-17).
    ({List<_Line> lines, List<Widget> nested}) contentOf(ModuleDef m, {required double inset, required bool top}) {
      const none = (lines: <_Line>[], nested: <Widget>[]);
      final v = entry.values[m.id];
      if (v == null) return none;
      if (m.type != ModuleType.choice) {
        final text = context.moduleValue(m, v);
        return text.isEmpty ? none : (lines: [_Line.value(lineTitle(l, m), isolated(text))], nested: <Widget>[]);
      }
      final picks = picksOf(v);
      if (picks.isEmpty) return none;
      final title = lineTitle(l, m);
      // An option's place among the options, shown only when more than one
      // is picked (developer, 2026-11-17).
      int? numberOf(String p) {
        if (picks.length < 2 || m.choices.length < 2) return null;
        final i = m.choices.indexWhere((c) => c.label == p);
        return i < 0 ? null : i + 1;
      }

      if (!m.choices.any((o) => o.modules.isNotEmpty)) {
        if (picks.length == 1) return (lines: [_Line.value(title, isolated(picks.single))], nested: <Widget>[]);
        return (
          lines: [
            if (title != null) _Line.head(title),
            for (final p in picks) _Line.value(null, isolated(p), number: numberOf(p)),
          ],
          nested: <Widget>[],
        );
      }
      // A column per pick: the option, then what it holds; what a held
      // Choice holds hangs under it on a thread, inset a level.
      final blockInset = top ? 0.0 : inset + _kNestInset;
      final nested = <Widget>[];
      for (final p in picks) {
        final o = m.choices.where((c) => c.label == p).firstOrNull;
        final inner = <_Line>[];
        final after = <Widget>[];
        if (o != null) {
          for (final c in o.modules) {
            final r = contentOf(c, inset: blockInset, top: false);
            inner.addAll(r.lines);
            after.addAll(r.nested);
          }
        }
        nested.add(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              column([
                [_Line.pick(p, number: numberOf(p))],
                ...rowsOf(inner, inset: blockInset),
              ], key: ValueKey('pick_${m.id}_$p'), sharpBottomStart: after.isNotEmpty),
              // The thread: each nested column hangs off a greyed line down
              // this one's start edge, a branch to its title chip's middle.
              for (final (i, b) in after.indexed)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: _kNestInset,
                        child: CustomPaint(
                          painter: _BranchPainter(
                            color: nameBg,
                            middle: kLogChipGap + kLogChip / 2,
                            last: i == after.length - 1,
                            rtl: Directionality.of(context) == TextDirection.rtl,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(padding: const EdgeInsets.only(top: kLogChipGap), child: b),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      }
      return (lines: [if (title != null) _Line.head(title)], nested: nested);
    }

    final blocks = <Widget>[];
    // A flag set ahead: how many days until it (developer, 2026-12-01),
    // moving on at midnight under an app left open.
    if (tracker.flagModule case final flag?) {
      final day = entry.moment(onEnd: tracker.wholeOnEndDay);
      if (daysBetween(DateTime.now(), day) > 0) {
        blocks.add(
          LiveBuilder(
            every: const Duration(minutes: 1),
            builder: (context, now) {
              final days = daysBetween(now, day);
              if (days <= 0) return const SizedBox.shrink();
              final text = l.daysUntil(days).replaceAllMapped(RegExp(r'\d+'), (m) => context.digits(m[0]!));
              return rowWidget([_Line.value(lineTitle(l, flag), text)], top: true, bottom: true);
            },
          ),
        );
      }
    }
    // Plain values wait here, to share rows two by two until a column or a
    // title comes between them.
    final pending = <_Line>[];
    void flush() {
      for (final row in rowsOf(pending)) {
        blocks.add(rowWidget(row, top: true, bottom: true));
      }
      pending.clear();
    }

    // A running timer's title is the Duration it is timing.
    final timed = live ? tracker.moduleById(entry.values[kTimerKey] as String?) : null;
    final titled = timed ?? own;
    final lengthTitle = titled == null ? l.moduleDuration : moduleName(l, titled);
    if (live) {
      // A running timer's line goes round its length, live, on every tile,
      // the tracker page's too (developer, 2026-11-11: round the time, not
      // the tracker's name): on a row of its own.
      blocks.add(
        TimerOutline(
          key: ValueKey('outline_${entry.id}'),
          mark: entry.paused ? TimerMark.paused : TimerMark.running,
          child: rowWidget([_Line.value(lengthTitle, '', valueWidget: lengthText())], top: true, bottom: true),
        ),
      );
    } else if (length != null) {
      pending.add(_Line.value(lengthTitle, context.span(length)));
    }
    // The primary module's first (developer, 2026-11-11).
    for (final m in tracker.primaryFirst([
      for (final m in tracker.modules)
        if (!m.isFlag && (!m.isDuration || m.separate)) m,
    ])) {
      final r = contentOf(m, inset: 0, top: true);
      if (r.nested.isEmpty && !r.lines.any((x) => x.head)) {
        pending.addAll(r.lines);
        continue;
      }
      // A title, or columns under it: apart from the plain values.
      flush();
      if (r.lines.isNotEmpty) blocks.add(column(rowsOf(r.lines)));
      blocks.addAll(r.nested);
    }
    flush();
    // The entry's note, then each module's.
    final note = noteParagraphs([
      entry.note ?? '',
      for (final m in tracker.valueModules)
        if (m.noteEnabled) '${entry.values[noteKey(m.id)] ?? ''}',
    ]);

    // When it was: the time (when the tracker keeps it) and the date, plain
    // text on the far side, the row ending with the date (developer,
    // 2026-11-17).
    Widget whenText() {
      final parts = entryWhenParts(context, tracker, entry);
      return Directionality(
        textDirection: uiTextDirection(isFaUi(context)),
        child: Row(
          key: const ValueKey('entryWhen'),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (parts.length > 1) ...[
              InkText(parts[1], key: const ValueKey('entryWhenTime'), style: _textStyle),
              const SizedBox(width: kLogChipGap + 2),
            ],
            InkText(parts[0], key: const ValueKey('entryWhenDate'), style: _textStyle),
          ],
        ),
      );
    }

    // An ongoing timer has no date to show: its controls take the date's
    // place on the far side (developer, 2026-11-17: "exactly an entry chip
    // ... controls within that chip, instead of the date chip").
    Widget timerControls() => TimerControls(
      key: ValueKey('timerControls_${entry.id}'),
      paused: entry.paused,
      pauseKey: 'pause_${tracker.id}',
      doneKey: 'stop_${tracker.id}',
      discardKey: 'discard_${tracker.id}',
      onPause: () => context.read<TrackersProvider>().togglePause(tracker.id),
      onDone: () => finishTimer(context, tracker.id),
      onDiscard: () async {
        final provider = context.read<TrackersProvider>();
        final ok = await confirmDeleteSheet(context, title: l.discardTimer, message: l.discardTimerMessage);
        if (ok) await provider.deleteEntry(tracker.id, entry.id);
      },
    );
    Widget farChip() => live ? timerControls() : whenText();

    // Whether the tracker's name, on one line, fits beside the date in the
    // tile (the screen less the page's gutters, the section's and the tile's
    // padding, as the title parts measure it).
    final whenWidth = live
        ? TimerControls.width
        : entryWhenParts(
                context,
                tracker,
                entry,
              ).fold<double>(0, (a, p) => a + inkTextWidth(context, p, _textStyle) + 1) +
              (tracker.withTime ? kLogChipGap + 2 : 0);
    final nameAbove = showTracker && trackerTitleWidth(context, tracker) + kLogChipGap + whenWidth > rowWidth;

    void edit() => showEntrySheet(context, trackerId: tracker.id, existing: entry);

    return SwipeRow.editDelete(
      context: context,
      dismissKey: ValueKey('entry_${entry.id}'),
      radius: _kRowRadius,
      confirmDelete: () => confirmDeleteSheet(context, title: l.deleteEntry, message: l.deleteEntryMessage),
      onDelete: () => context.read<TrackersProvider>().deleteEntry(tracker.id, entry.id),
      onEdit: edit,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: edit,
        child: Container(
          decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(_kRowRadius)),
          padding: const EdgeInsets.all(kTilePad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (nameAbove) ...[
                // The name can't sit whole beside the date: it takes the row,
                // the date under it on the far side, never a word broken
                // (2026-11-11: «Masturbatio|n» beside the date's cut chip).
                if (showTracker) TrackerTitle(tracker: tracker),
                const SizedBox(height: kLogChipGap),
                Align(alignment: AlignmentDirectional.centerEnd, child: farChip()),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // The tracker at the start, the date on the far side
                    // (developer, 2026-11-10). The start takes all the room
                    // the date leaves: a Flexible beside a Spacer got half of
                    // it, so names wrapped early and the date drifted in from
                    // its edge.
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: showTracker ? TrackerTitle(tracker: tracker) : const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(width: kLogChipGap),
                    farChip(),
                  ],
                ),
              for (final (i, b) in blocks.indexed) ...[SizedBox(height: i == 0 ? 12 : kLogChipGap), b],
              if (note.isNotEmpty) ...[
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: NoteText(
                    note,
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                    fallback: uiTextDirection(isFaUi(context)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A Flag tracker's time since its last entry, live, as a cut chip across
/// the top of its log (developer, 2026-11-10: "days since" is what a Flag
/// is for; full width, each part given half of what's beyond its words).
/// Nothing without entries.
class SinceLastRow extends StatelessWidget {
  const SinceLastRow({super.key, required this.tracker, required this.entries});

  final Tracker tracker;
  final List<TrackerEntry> entries;

  static const _labelStyle = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
  static const _timeStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w800);

  @override
  Widget build(BuildContext context) {
    // Those set ahead haven't come yet: the last is the latest that has.
    final today = DateTime.now();
    final past = [
      for (final e in entries)
        if (daysBetween(today, e.moment(onEnd: tracker.wholeOnEndDay)) <= 0) e.moment(onEnd: tracker.wholeOnEndDay),
    ];
    if (past.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final last = past.reduce((a, b) => a.isAfter(b) ? a : b);
    final chipBg = scheme.surfaceContainerHighest;
    return RepaintBoundary(
      child: LiveBuilder(
        builder: (context, now) {
          final time = context.elapsed(now.difference(last));
          final lw = inkTextWidth(context, l.sinceLastEntry, _labelStyle) + 29;
          final tw = inkTextWidth(context, time, _timeStyle) + 29;
          return FillRows(
            natural: [lw + kPartGap + tw],
            builder: (_, width) {
              final extra = width - lw - tw - kPartGap;
              return SizedBox(
                width: width,
                child: SplitChip(
                  key: const ValueKey('sinceLast'),
                  radius: 12,
                  height: 44,
                  parts: [
                    Container(
                      width: extra >= 0 ? lw + extra / 2 : null,
                      color: Color.alphaBlend(scheme.onSurface.withValues(alpha: .05), chipBg),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: InkText(l.sinceLastEntry, style: _labelStyle),
                    ),
                    Expanded(
                      child: Container(
                        color: chipBg,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: InkText(time, style: _timeStyle),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// An ongoing timer's controls, one chip of three parts: pause or carry on,
/// Done (the theme color: it ends the timer and opens its entry sheet) and
/// Discard (red, asking first). The pause shows at once, before the saved
/// entry says the same (developer, 2026-11-11: the running line started
/// easing a frame late otherwise).
class TimerControls extends StatefulWidget {
  const TimerControls({
    super.key,
    required this.paused,
    required this.onPause,
    required this.onDone,
    required this.onDiscard,
    required this.pauseKey,
    required this.doneKey,
    required this.discardKey,
  });

  final bool paused;
  final VoidCallback onPause, onDone, onDiscard;
  final String pauseKey, doneKey, discardKey;

  /// Each part a square a little wider than the chips are tall.
  static const double part = kLogChip + 6;
  static const double width = 3 * part + 2 * kPartGap;

  @override
  State<TimerControls> createState() => _TimerControlsState();
}

class _TimerControlsState extends State<TimerControls> {
  bool? _pausing;

  @override
  void didUpdateWidget(TimerControls old) {
    super.didUpdateWidget(old);
    if (_pausing == widget.paused) _pausing = null;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final paused = _pausing ?? widget.paused;
    Widget square(String key, String label, Widget icon, Color bg, VoidCallback onTap) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.tap(context);
          onTap();
        },
        child: Container(
          width: TimerControls.part,
          constraints: const BoxConstraints(minHeight: kLogChip),
          alignment: Alignment.center,
          color: bg,
          child: icon,
        ),
      ),
    );
    return SplitChip(
      radius: 10,
      parts: [
        square(
          widget.pauseKey,
          paused ? l.resumeTimer : l.pauseTimer,
          TrackerIcon(paused ? 'play' : 'pause', size: 16, color: scheme.onSurface),
          context.raisedBy(3),
          () {
            setState(() => _pausing = !paused);
            widget.onPause();
          },
        ),
        square(
          widget.doneKey,
          l.timerDone,
          TrackerIcon('check', size: 16, color: context.textOnStrong),
          scheme.primary,
          widget.onDone,
        ),
        square(
          widget.discardKey,
          l.discardTimer,
          const ImageIcon(AppIcons.trash, size: 16, color: Colors.white),
          kStrongRed,
          widget.onDiscard,
        ),
      ],
    );
  }
}
