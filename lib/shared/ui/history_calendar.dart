// lib/shared/ui/history_calendar.dart
// A month (or any period) of days in the heatmap's tones, ported from
// OpenFinances's History calendar (lib/features/expenses/day_strip.dart),
// kept as close to it as possible. Home's Calendar section shows the current
// month with each day toned by how many entries it has.
//
// From the original: the period's weeks in the heatmap's tones (the same
// cells, Monday to Sunday, Saturday to Friday in the Jalali calendar, the
// letters over them), whole or folded to one week. Folding is a movement,
// not a cut: the weeks slide up together until the chosen one stands where
// a folded week does, the others fading as they go; opening plays it back.
// Folded, a swipe snaps to the next week (a gap between weeks, as between
// days). The day gone to has a thin frame round it that slides to the next
// one picked; a tap on another day goes there. A handle under it switches
// whole / week.

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart' as s;

import 'package:opentracker/l10n/generated/app_localizations.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/shared/calendar_text.dart';
import 'package:opentracker/shared/digits.dart';
import 'package:opentracker/shared/ui/arrowhead_cut.dart';
import 'package:opentracker/shared/ui/chevron_mark.dart';
import 'package:opentracker/shared/ui/fold_section.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/scroll_hint.dart';
import 'package:opentracker/shared/ui/surfaces.dart';

// heatBuckets and heatBucket: copied unchanged from OpenFinances's
// lib/features/stats/statistics_page.dart (OpenTracker has no heatmap page).

/// The heatmap's five tones of [base], lightest (least) to darkest (most);
/// History's day strip uses them too.
List<Color> heatBuckets(Color base, Brightness brightness) {
  final hsl = HSLColor.fromColor(base);
  final l = hsl.lightness;
  final steps = brightness == Brightness.dark
      ? <double>[l * 1.22, l * 1.04, l * 0.88, l * 0.74, l * 0.60]
      : <double>[l * 1.30, l * 1.12, l * 0.95, l * 0.80, l * 0.66];
  return steps
      .map((nl) => hsl.withLightness(nl.clamp(0.05, 0.92)).toColor())
      .toList();
}

/// Which of the five tones [v] takes against the biggest day [maxV] (0: no
/// tone, nothing that day).
int heatBucket(int v, int maxV) {
  if (v <= 0 || maxV == 0) return 0;
  return ((v / maxV) * 5).clamp(1, 5).toInt();
}


/// A hand on the calendar's fold (developer, 2026-11-18: a grab on the line,
/// a swipe of the list, shown live): while [open] is set (0 folded to a week,
/// 1 the whole month) the calendar stands there, moving with the finger; set
/// back to null it goes to its [HistoryCalendar.whole] state. [range]: how far
/// a finger goes for the whole change, written by the calendar.
class CalendarFold extends ChangeNotifier {
  double? _open;
  double range = 260;

  double? get open => _open;

  set open(double? v) {
    if (v == _open) return;
    _open = v;
    notifyListeners();
  }
}

class HistoryCalendar extends StatefulWidget {
  const HistoryCalendar({
    super.key,
    required this.from,
    required this.to,
    required this.values,
    required this.pickable,
    required this.selected,
    required this.onPick,
    required this.whole,
    required this.onToggle,
    required this.calendar,
    required this.faDigits,
    this.backdrop,
    this.tapEmpty = false,
    this.showHandle = true,
    this.marked,
    this.padding = EdgeInsets.zero,
    this.onSwipe,
    this.fold,
  });

  /// A hand on the fold, live (null: none).
  final CalendarFold? fold;

  /// Room round the calendar that still belongs to it: a drag there moves
  /// it as a drag on its days does (developer, 2026-11-11: the whole
  /// calendar part, not only the days).
  final EdgeInsets padding;

  /// The whole period shown: a sideways swipe asks for the next period (1)
  /// or the one before (-1), as the month bar's arrows do (developer,
  /// 2026-11-11). Folded, a swipe turns the weeks.
  final ValueChanged<int>? onSwipe;

  /// The days marked instead of toned by the heatmap (developer,
  /// 2026-11-10: a heatmap says little here): plain tiles, a day with no
  /// entries greyed out and that is the whole mark (developer, 2026-11-17: no
  /// theme-colored edge any more).
  final Set<DateTime>? marked;

  /// A day with nothing listed can be picked too (still faded): Home's
  /// calendar says "No logs on this day" (developer, 2026-11-10). Off, as
  /// OpenFinances has it.
  final bool tapEmpty;

  /// The handle under it ([CalendarHandle]); Home draws its own band instead
  /// (developer, 2026-11-10).
  final bool showHandle;

  /// The period's first and last days (local dates).
  final DateTime from, to;

  /// Each day's amount (its tone).
  final Map<DateTime, int> values;

  /// The days with something listed: only they can be gone to.
  final Set<DateTime> pickable;
  final DateTime? selected;
  final ValueChanged<DateTime> onPick;

  /// The whole period (else one week); the handle asks to switch.
  final bool whole;
  final VoidCallback onToggle;
  final AppCalendar calendar;
  final bool faDigits;

  /// What it sits on (a day with nothing listed is faded toward it);
  /// default: the surface here.
  final Color? backdrop;

  /// As Statistics' heatmap: the gap between days (and weeks), the
  /// letters' size, the gap under them, a day number's share of its cell.
  // OpenTracker: 10 apart (OpenFinances's 6), so today's glow isn't cut by
  // the days round it (developer, 2026-11-10).
  static const double gap = 10, labelSize = 12, labelsGap = 14;
  static const double numberScale = .38;

  /// Room above and below the weeks for today's glow (its blur reaches ~9;
  /// taken from the gap under the letters, the rest from the handle's).
  static const double glow = 10;

  /// How far the frame stands out from its day, all round (developer,
  /// 2026-11-11: tighter than half the gap, 5).
  static const double frameOut = 2;

  @override
  State<HistoryCalendar> createState() => _HistoryCalendarState();
}

class _HistoryCalendarState extends State<HistoryCalendar>
    with TickerProviderStateMixin {
  /// The frame's slide from [_frameFrom] (a week and a day, as numbers: it
  /// may be part way) to the day gone to. It only repaints the frame (the
  /// days aren't built again for it).
  late final _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  (double, double)? _frameFrom;

  /// The period's weeks, and each day's week and place in it (worked out
  /// when the period changes, not on every frame).
  late List<List<DateTime?>> _weeks;
  late Map<DateTime, (int, int)> _cells;

  void _layWeeks() {
    _weeks = _weeksOf();
    _cells = {
      for (var r = 0; r < _weeks.length; r++)
        for (var i = 0; i < 7; i++)
          if (_weeks[r][i] != null) _weeks[r][i]!: (r, i),
    };
  }

  /// [day]'s week and place in it (null: not in the period).
  (int, int)? _cellOf(DateTime? day) => day == null ? null : _cells[day];

  /// Where the frame is now, for [selected] as the day it's going to.
  (double, double)? _frameAt(DateTime? selected) {
    final to = _cellOf(selected);
    if (to == null) return null;
    final from = _frameFrom;
    if (from == null) return (to.$1.toDouble(), to.$2.toDouble());
    final v = Curves.easeInOutCubic.transform(_slide.value);
    return (
      lerpDouble(from.$1, to.$1.toDouble(), v)!,
      lerpDouble(from.$2, to.$2.toDouble(), v)!,
    );
  }

  /// 0: whole, 1: folded to [_week]. Its frames move the weeks already
  /// built, they don't build them again.
  late final _fold =
      AnimationController(
        vsync: this,
        duration: kSectionAnim,
        value: widget.whole ? 0 : 1,
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _swipeable();
      });
  late final _foldCurve = CurvedAnimation(
    parent: _fold,
    curve: Curves.easeInOutCubic,
  );

  /// The week shown folded.
  late int _week;

  /// The folded weeks' pages (only once folded: the fold itself is drawn).
  PageController? _pages;

  /// A drag that began beside the days, handed to the weeks' pages; and,
  /// with the whole period shown, how far a swipe has gone.
  Drag? _drag;
  double _swiped = 0;

  void _dragStart(DragStartDetails d) {
    _swiped = 0;
    final pages = _pages;
    if (!widget.whole && _fold.isCompleted && pages != null && pages.hasClients) {
      _drag = pages.position.drag(d, () => _drag = null);
    }
  }

  void _dragUpdate(DragUpdateDetails d) {
    final drag = _drag;
    if (drag != null) {
      drag.update(d);
    } else {
      _swiped += d.primaryDelta ?? 0;
      // The month goes with the finger (and only that far a way).
      if (widget.whole && widget.onSwipe != null && !_mc.isAnimating) _mc.value = _swiped;
    }
  }

  void _dragEnd(DragEndDetails d) {
    final drag = _drag;
    if (drag != null) {
      drag.end(d);
      return;
    }
    final onSwipe = widget.onSwipe;
    if (!widget.whole || onSwipe == null) return;
    final v = d.primaryVelocity ?? 0;
    // Far enough or flicked: out it goes and the other month comes in; else
    // it snaps back (never left half way).
    final far = _swiped.abs() >= _width / 4;
    if (!far && v.abs() < 400) {
      _mc.animateTo(0, duration: const Duration(milliseconds: 160), curve: Curves.easeOut);
      return;
    }
    final toStart = (far ? _swiped : v) < 0;
    _slideDir = toStart ? -1 : 1;
    // As a page turns: dragged toward the reading's start, the next one.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    _mc
        .animateTo(_slideDir * _width * .8, duration: const Duration(milliseconds: 130), curve: Curves.easeIn)
        .then((_) {
      if (!mounted) return;
      onSwipe(toStart != rtl ? 1 : -1);
      // No other month to go to: it comes back.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _slideDir == 0) return;
        _slideDir = 0;
        _mc.animateTo(0, duration: const Duration(milliseconds: 160), curve: Curves.easeOut);
      });
    });
  }

  void _dragCancel() {
    _drag?.cancel();
    _drag = null;
  }

  @override
  void initState() {
    super.initState();
    _layWeeks();
    _week = _weekOf();
    if (!widget.whole) _pages = PageController(initialPage: _week);
    widget.fold?.addListener(_onLive);
  }

  bool _live = false;

  /// The fold held by a hand: the weeks stand where it puts them; let go,
  /// they settle to the state asked for.
  void _onLive() {
    final open = widget.fold?.open;
    if (open != null) {
      if (!_live) {
        _live = true;
        // Leaving the folded week's pages, as opening does.
        final p = _pages;
        if (p != null && p.hasClients) _week = p.page!.round();
        if (p != null) {
          setState(() => _pages = null);
          _later(p);
        }
      }
      // Straight with the finger while it is held, eased once let go.
      _foldCurve.curve = Curves.linear;
      _fold.value = 1 - open;
    } else if (_live) {
      _live = false;
      _foldCurve.curve = Curves.easeInOutCubic;
      _fold.animateTo(widget.whole ? 0 : 1);
    }
  }

  /// The month grid's sideways place while it is swiped to another month, and
  /// the way it went out ([_slideDir]) to come in from the other side.
  late final _mc = AnimationController.unbounded(vsync: this);
  double _slideDir = 0, _width = 300;

  /// 1 = the calendar's first weekday (Saturday in Jalali, else Monday).
  int _weekday(DateTime d) => widget.calendar == AppCalendar.jalali
      ? (d.weekday + 1) % 7 + 1
      : d.weekday;

  /// The period's weeks, each seven days or empty places (before its first
  /// day, after its last), as the heatmap's rows.
  List<List<DateTime?>> _weeksOf() {
    final days = <DateTime>[];
    for (
      var d = DateTime(widget.from.year, widget.from.month, widget.from.day);
      !d.isAfter(widget.to);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      days.add(d);
    }
    if (days.isEmpty) return const [];
    final cells = <DateTime?>[
      for (var i = 1; i < _weekday(days.first); i++) null,
      ...days,
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return [for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7)];
  }

  /// The week with the day gone to (else today's, else the first).
  int _weekOf() {
    final now = DateTime.now();
    for (final d in [
      ?widget.selected,
      DateTime(now.year, now.month, now.day),
    ]) {
      final at = _cells[d];
      if (at != null) return at.$1;
    }
    return 0;
  }

  /// Folded and still: the weeks become pages to swipe.
  void _swipeable() {
    final old = _pages;
    setState(() => _pages = PageController(initialPage: _week));
    _later(old);
  }

  /// A page controller let go of once the frame no longer uses it.
  void _later(PageController? c) {
    if (c != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
    }
  }

  @override
  void didUpdateWidget(HistoryCalendar old) {
    super.didUpdateWidget(old);
    final period =
        old.from != widget.from ||
        old.to != widget.to ||
        old.calendar != widget.calendar;
    if (period) _layWeeks();
    if (old.fold != widget.fold) {
      old.fold?.removeListener(_onLive);
      widget.fold?.addListener(_onLive);
    }
    // A new month after a swipe comes in from the side it didn't go to.
    if (period && _slideDir != 0) {
      _mc.value = -_slideDir * _width * .6;
      _slideDir = 0;
      _mc.animateTo(0, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
    }
    if (old.selected != widget.selected) {
      // The frame slides from where it is (part way, maybe) to the new day;
      // there's none to slide from at first, or in another period. Folded,
      // to a day in another week: it comes in from that week's side as the
      // page turns (the owner, 2026-10-31: it showed, flickered, came back).
      final from = period ? null : _frameAt(old.selected);
      final to = _cellOf(widget.selected);
      if (!widget.whole &&
          _fold.isCompleted &&
          from != null &&
          to != null &&
          from.$1.round() != to.$1) {
        _frameFrom = (to.$1.toDouble(), from.$1 < to.$1 ? -1.0 : 7.0);
      } else {
        _frameFrom = from;
      }
      _slide.forward(from: 0);
    }
    if (old.whole != widget.whole) {
      if (widget.whole) {
        // Opening from the week shown (swiped to, maybe).
        final p = _pages;
        if (p != null && p.hasClients) _week = p.page!.round();
        _pages = null;
        _later(p);
        _fold.reverse();
      } else {
        _week = _weekOf();
        _fold.forward();
      }
    } else if (!widget.whole && (period || old.selected != widget.selected)) {
      final i = _weekOf();
      _week = i;
      final p = _pages;
      if (period) {
        _swipeable();
      } else if (p != null && p.hasClients && p.page?.round() != i) {
        p.animateToPage(
          i,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  void dispose() {
    widget.fold?.removeListener(_onLive);
    _mc.dispose();
    _drag?.cancel();
    _pages?.dispose();
    _slide.dispose();
    _foldCurve.dispose();
    _fold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weeks = _weeks;
    if (weeks.isEmpty) return const SizedBox.shrink();
    final letters = weekdayLetters(widget.calendar, isFaUi(context));
    var maxV = 0;
    for (final v in widget.values.values) {
      if (v > maxV) maxV = v;
    }
    final tones = heatBuckets(scheme.primary, Theme.of(context).brightness);
    final empty = scheme.surfaceContainerHighest;
    final backdrop = widget.backdrop ?? context.surfaceHere;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    const g = HistoryCalendar.gap;
    const glow = HistoryCalendar.glow;
    const headerH = HistoryCalendar.labelSize * 1.6;
    final labelStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontSize: HistoryCalendar.labelSize,
      fontWeight: FontWeight.w700,
    );
    final week = _week.clamp(0, weeks.length - 1);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // The arrows and the band do this for a screen reader: as a scroll
      // action, it merged the band's label into the calendar's.
      excludeFromSemantics: true,
      onHorizontalDragStart: _dragStart,
      onHorizontalDragUpdate: _dragUpdate,
      onHorizontalDragEnd: _dragEnd,
      onHorizontalDragCancel: _dragCancel,
      child: Padding(
        padding: widget.padding,
        child: LayoutBuilder(
      builder: (context, box) {
        // As the heatmap: seven across, the cells as wide as fit.
        final w = box.maxWidth;
        _width = w;
        final c = (w - 6 * g) / 7;
        final pitch = c + g;

        Widget cell(DateTime? d) {
          if (d == null) {
            return Container(
              width: c,
              height: c,
              decoration: BoxDecoration(
                color: empty,
                borderRadius: BorderRadius.circular(5),
              ),
            );
          }
          final v = widget.values[d] ?? 0;
          final b = heatBucket(v, maxV);
          final picked = d == widget.selected;
          final marks = widget.marked;
          final hasMark = marks?.contains(d) ?? false;
          var bg = marks != null || b == 0 ? empty : tones[b - 1];
          var fg = marks != null
              ? (hasMark ? scheme.onSurface : scheme.onSurfaceVariant.withValues(alpha: .55))
              : b == 0
                  ? scheme.onSurfaceVariant.withValues(alpha: .55)
                  : (bg.computeLuminance() < .45
                        ? Colors.white
                        : Colors.black.withValues(alpha: .85));
          // Nothing listed that day: faded, nothing to go to. Its colors
          // are faded (as if seen through), not the cell: an opacity layer
          // per day is drawn apart on every frame (the list's scroll too).
          final pickable = widget.pickable.contains(d);
          var glowAlpha = .6;
          if (!pickable) {
            fg = Color.lerp(backdrop, Color.alphaBlend(fg, bg), .35)!;
            bg = Color.lerp(backdrop, bg, .35)!;
            glowAlpha *= .35;
          }
          final n = widget.calendar == AppCalendar.jalali
              ? s.Jalali.fromDateTime(d).day
              : d.day;
          final square = Container(
            width: c,
            height: c,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(5),
              // Today glows, as in the heatmap.
              boxShadow: d == today
                  ? [
                      BoxShadow(
                        color: Colors.white.withValues(alpha: glowAlpha),
                        blurRadius: 5,
                        spreadRadius: 0,
                      ),
                    ]
                  : null,
            ),
            child: InkText(
              widget.faDigits ? toFaDigits('$n') : '$n',
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(
                fontSize: c * HistoryCalendar.numberScale,
                fontWeight: picked ? FontWeight.w800 : FontWeight.w600,
                color: fg,
              ),
            ),
          );
          final shown = square;
          if (!pickable && !widget.tapEmpty) return shown;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onPick(d),
            child: shown,
          );
        }

        // Each week built once here; the fold and the frame move and paint
        // over them (their own layers), they don't build them again.
        final rows = [
          for (final days in weeks)
            RepaintBoundary(
              child: Row(
                children: [
                  for (var i = 0; i < 7; i++) ...[
                    if (i > 0) const SizedBox(width: g),
                    cell(days[i]),
                  ],
                ],
              ),
            ),
        ];

        // The frame round the day gone to: thin, standing half a gap out.
        Widget frame(Offset? Function() at) => IgnorePointer(
          child: CustomPaint(
            painter: DayFramePainter(
              at: at,
              cell: c,
              pitchX: pitch,
              pitchY: pitch,
              out: HistoryCalendar.frameOut,
              color: scheme.onSurface,
              rtl: rtl,
              repaint: _slide,
            ),
          ),
        );

        Widget grid(double t) {
          if (t >= 1 && _pages != null) {
            // Folded and still: a week a page, a gap between pages (as
            // between days), a swipe snapping to the next.
            return OverflowBox(
              minWidth: w + g,
              maxWidth: w + g,
              // Other weeks to swipe to: it shows that it swipes, until a
              // week has been swiped by hand ([ScrollHint]).
              child: ScrollHint(
                key: ObjectKey(_pages),
                id: ScrollHint.calendarWeeks,
                controller: _pages!,
                child: PageView.builder(
                  controller: _pages,
                  // Not clipped to the week's own height (the frame stands
                  // out above and below it): the weeks' clip round it does
                  // that.
                  clipBehavior: Clip.none,
                  itemCount: weeks.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: g / 2),
                    // The frame in its week (a day in another week: the page
                    // turning there carries it).
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        rows[i],
                        Positioned.fill(
                          child: frame(() {
                            final to = _cellOf(widget.selected);
                            if (to == null || to.$1 != i) return null;
                            final at = _frameAt(widget.selected)!;
                            return Offset(
                              at.$1.round() == i ? at.$2 : to.$2.toDouble(),
                              0,
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          // Whole, or folding: the weeks slide up together until [week]
          // stands on top; the others fade as they go (together: one
          // layer, not one each).
          final fade = math.max(0.0, 1 - 1.6 * t);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (fade > 0)
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: t > 0,
                    child: Opacity(
                      opacity: fade,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          for (var r = 0; r < weeks.length; r++)
                            if (r != week)
                              Positioned(
                                left: 0,
                                right: 0,
                                top: (r - t * week) * pitch,
                                height: c,
                                child: rows[r],
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                top: (week - t * week) * pitch,
                height: c,
                child: rows[week],
              ),
              // Over the weeks, moving with them as they fold.
              Positioned.fill(
                child: frame(() {
                  final at = _frameAt(widget.selected);
                  if (at == null) return null;
                  return Offset(at.$2, at.$1 - _foldCurve.value * week);
                }),
              ),
            ],
          );
        }

        final wholeH = weeks.length * pitch - g;
        widget.fold?.range = wholeH - c;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: headerH,
              child: Row(
                children: [
                  for (var i = 0; i < 7; i++) ...[
                    if (i > 0) const SizedBox(width: g),
                    SizedBox(
                      width: c,
                      child: Center(
                        child: InkText(letters[i], style: labelStyle),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: HistoryCalendar.labelsGap - glow),
            // The weeks, clipped (a week sliding off goes under the
            // letters), with room for today's glow.
            AnimatedBuilder(
              animation: _mc,
              // The month goes with a swipe (fading as it goes), and only
              // then; at rest there is no layer.
              builder: (context, child) => _mc.value == 0
                  ? child!
                  : Transform.translate(
                      offset: Offset(_mc.value, 0),
                      child: Opacity(opacity: (1 - _mc.value.abs() / _width).clamp(.15, 1.0), child: child),
                    ),
              child: AnimatedBuilder(
                animation: _foldCurve,
                builder: (context, _) {
                  final t = _foldCurve.value;
                  return SizedBox(
                    height: lerpDouble(wholeH, c, t)! + 2 * glow,
                    child: ClipRect(
                      clipper: const _SidesOut(HistoryCalendar.frameOut),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: glow),
                        child: grid(t),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (widget.showHandle) CalendarHandle(open: !widget.whole, onTap: widget.onToggle),
          ],
        );
      },
    ),
      ),
    );
  }
}

/// The thin frame round a picked day (History's calendar, Statistics'
/// heatmap): painted on its own, so its slide repaints only itself. [at]:
/// where it is now, in days across (from the start side) and weeks down;
/// null: none.
class DayFramePainter extends CustomPainter {
  DayFramePainter({
    required this.at,
    required this.cell,
    required this.pitchX,
    required this.pitchY,
    required this.out,
    required this.color,
    required this.rtl,
    this.top = 0,
    super.repaint,
  });

  final Offset? Function() at;
  final double cell, pitchX, pitchY, out, top;
  final Color color;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final p = at();
    if (p == null) return;
    final x = p.dx * pitchX;
    final left = rtl ? size.width - x - cell : x;
    final box = Rect.fromLTWH(
      left - out,
      top + p.dy * pitchY - out,
      cell + 2 * out,
      cell + 2 * out,
    ).deflate(.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(5 + out - .5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(DayFramePainter old) => true;
}

/// The bar under History's calendar (the owner, 2026-10-31): a tap opens the
/// whole period ([open]) or folds it to one week. Its mark is a short line
/// with round tips (developer, 2026-11-17), the band thin.
class CalendarHandle extends StatelessWidget {
  const CalendarHandle({super.key, required this.open, required this.onTap, this.color, this.onGrab, this.onMove, this.onRelease});
  final bool open;
  final VoidCallback onTap;

  /// A grab on the band (developer, 2026-11-18, live): [onGrab] when it is
  /// taken, [onMove] with how far down the finger has gone since (up is
  /// negative), [onRelease] with the finger's speed down.
  final VoidCallback? onGrab;
  final ValueChanged<double>? onMove, onRelease;

  /// The band's tone (default: a tile's here).
  final Color? color;

  static const double height = 22;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Semantics(
      button: true,
      label: open ? l.calendarFull : l.calendarWeek,
      child: _Swipe(
        onGrab: onGrab,
        onMove: onMove,
        onRelease: onRelease,
        child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
          painter: ArrowCutTilePainter(
            color: color ?? context.raised,
            holes: const [],
          ),
          child: SizedBox(
            width: double.infinity,
            height: height,
            child: Center(
              child: LineMark(color: Theme.of(context).colorScheme.onSurface),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// A vertical drag on the band, reported live.
class _Swipe extends StatefulWidget {
  const _Swipe({required this.onGrab, required this.onMove, required this.onRelease, required this.child});

  final VoidCallback? onGrab;
  final ValueChanged<double>? onMove, onRelease;
  final Widget child;

  @override
  State<_Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<_Swipe> {
  double _dy = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.onMove == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) {
        _dy = 0;
        widget.onGrab?.call();
      },
      onVerticalDragUpdate: (d) {
        _dy += d.delta.dy;
        widget.onMove!(_dy);
      },
      onVerticalDragEnd: (d) => widget.onRelease?.call(d.primaryVelocity ?? 0),
      onVerticalDragCancel: () => widget.onRelease?.call(0),
      child: widget.child,
    );
  }
}

/// The weeks' clip: their own box, and [out] more at each side (the frame
/// round a day at a side stands that far out; the next week's first day is
/// a whole gap away, so it stays hidden).
class _SidesOut extends CustomClipper<Rect> {
  const _SidesOut(this.out);
  final double out;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-out, 0, size.width + out, size.height);

  @override
  bool shouldReclip(_SidesOut old) => old.out != out;
}
