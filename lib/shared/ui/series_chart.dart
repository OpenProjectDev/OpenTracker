// lib/shared/ui/series_chart.dart
// Statistics' chart of up to three series (developer, 2026-11-30), built on
// OpenFinances's daily chart and period bar chart: the axis numbers, the faint
// line behind each span, the rounded corner of lines, a date chip under every
// span (the app day's tinted), a few spans in view and the rest scrolling,
// resting on whole ones, ONE gap between them, from the left line and at the
// end, the scale fitting what's in view and easing to it, and a touch showing
// that span's amounts.
//  - Areas (amounts), soft-topped, one solid color each, layered with the
//    first series in front; where one passes behind another its edge goes on
//    over what covers it as a thin line of tiny dots (OpenFinances's).
//  - Points (counts): a dot per span, side by side where they'd coincide.
//  - Bars: side by side in their span.
//  - A series' rolling average: a thin line over them all.
// Every series has its own scale (developer, 2026-11-30): its rise or fall
// reads against itself, never against another series. An area or points run
// between its own lows and highs; bars stand on zero, so their heights keep
// their proportions. The axis numbers are the first series' (in its color when
// there are several).

import 'dart:math' as math;
import 'dart:typed_data' show Float32List;
import 'dart:ui' show PointMode, lerpDouble;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import 'hold_tip.dart';
import 'ink_text.dart';
import 'justified_chips.dart' show inkTextWidth;
import 'period_bar_chart.dart' show SnapPhysics, kChartEdge, kChartSideEnd, kChartSideStart;
import 'scroll_hint.dart';
import 'split_chip.dart' show kPartGap;
import 'surfaces.dart';

/// How a series is drawn.
enum ChartMark { area, points, bar }

/// One series on a chart.
class ChartLine {
  const ChartLine({
    required this.id,
    required this.color,
    required this.values,
    required this.mark,
    required this.axis,
    required this.amount,
    this.reading = false,
    this.whole = false,
  });

  final String id;
  final Color color;

  /// Each span's amount, oldest first (null: nothing).
  final List<double?> values;

  final ChartMark mark;

  /// An axis number, short, and an amount in full.
  final String Function(double) axis, amount;

  /// A reading (a weight): spans without one say nothing, so an area runs
  /// through the readings, each marked.
  final bool reading;

  /// A count: its axis never in fractions.
  final bool whole;
}

/// A scale: its bottom, its top and the step between its numbers.
typedef ChartScale = ({double low, double high, double step});

/// A step for about four numbers across [range].
double _step(double range) {
  if (range <= 0) return 1;
  final raw = range / 4;
  final p = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  for (final c in const [1, 2, 5]) {
    if (raw <= c * p * 1.000001) return c * p;
  }
  return 10 * p;
}

/// A scale holding [low] to [high]: from the lowest to the highest, the lowest
/// keeping some height over the bottom, and never under zero for amounts that
/// aren't. [whole]: counts, never in fractions. [fromZero]: from zero to the
/// highest (bars).
ChartScale chartScale(double low, double high, {bool whole = false, bool fromZero = false}) {
  if (fromZero) {
    var step = _step(high);
    if (whole) step = math.max(1, step);
    return (low: 0, high: high <= 0 ? step : (high / step - 1e-9).ceil() * step, step: step);
  }
  var lo = low, hi = high;
  if (hi - lo <= 0) {
    final pad = hi == 0 ? 1.0 : hi.abs() * .02;
    lo -= pad;
    hi += pad;
  }
  var step = _step(hi - lo);
  if (whole) step = math.max(1, step);
  var bottom = (lo / step + 1e-9).floor() * step;
  if (low - bottom < step * .25) bottom -= step;
  if (low >= 0 && bottom < 0) bottom = 0;
  var top = (hi / step - 1e-9).ceil() * step;
  if (top <= bottom) top = bottom + step;
  return (low: bottom, high: top, step: step);
}

const double _kPlotH = 190, _kTop = 8, _kUnder = 9, _kToChips = 10;
const double _kNumbersW = 50, _kNumbersGap = 10, _kCut = 3;
const double _kGhostW = 2.4, _kAxisW = 3, _kBarR = 4;
const double _kAreaFill = .8, _kDotGap = 2.2, _kDotSize = 1.1;
const double _kPoint = 5, _kPointRing = 7, _kReading = 3, _kReadingRing = 4.5;

/// The least room between spans (OpenFinances's), and what a span of areas and
/// points takes (its chip's width; more in large text).
const double _kGapMin = 12, _kMarkW = 30;
const Duration _kScaleTime = Duration(milliseconds: 420);

/// How far over the plot an amount is drawn at most: one out of view far higher
/// than the scale runs off it anyway, and at its true height drawing the curve
/// took seconds a frame (OpenFinances's).
const double _kHighest = -2 * _kPlotH;

/// Where the spans stand in a viewport [view] wide, from the left line's inner
/// edge: [pitch] apart, the first one's middle [first] along. [bars] side by
/// side in each, each [barW] wide. As OpenFinances's bar chart: the spans in
/// view share it with ONE gap between them, before the first and after the
/// last, so the first is as far from the left line as from the next.
typedef _Stand = ({double pitch, double width, double barW, double first, double group});

_Stand _standFor(int n, double view, int bars, double mark) {
  final barW = bars <= 1 ? 24.0 : (bars == 2 ? 16.0 : 12.0);
  final group = bars > 0 ? bars * barW + (bars - 1) * kPartGap : mark;
  var k = math.max(1, math.min(n, bars > 0 ? 5 : 7));
  while (k > 3 && (view - k * group) / (k + 1) < _kGapMin) {
    k--;
  }
  final gap = math.max(_kGapMin, (view - k * group) / (k + 1));
  final pitch = group + gap;
  return (
    pitch: pitch,
    width: math.max(view, n * pitch + gap),
    barW: barW,
    first: gap + group / 2,
    group: group,
  );
}

class SeriesChart extends StatefulWidget {
  const SeriesChart({
    super.key,
    required this.lines,
    required this.labels,
    required this.titleOf,
    required this.selected,
    required this.now,
    required this.hintId,
  });

  /// The series, the first in front.
  final List<ChartLine> lines;

  /// Each span's date on its chip.
  final List<String> labels;

  /// Span [i]'s date in full, for the tip (worked out when it shows: a chart
  /// holds up to 400).
  final String Function(int i) titleOf;

  /// The span holding the app's day (-1: none): its chip tinted, and the view
  /// opens on it.
  final int selected;

  /// The span holding today: after it nothing is known yet.
  final int now;

  /// Whose "it scrolls" hint this is.
  final String hintId;

  @override
  State<SeriesChart> createState() => _SeriesChartState();
}

class _SeriesChartState extends State<SeriesChart> with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();

  /// The span held (-1: none), and the one whose tip shows.
  final _touch = ValueNotifier<(int, int)>((-1, -1));
  Offset? _downAt;

  late final AnimationController _ease = AnimationController(vsync: this, duration: _kScaleTime, value: 1);
  /// A scale per line, in the lines' order.
  List<ChartScale> _from = const [], _to = const [];

  _Stand? _stand;
  double _view = 0;
  Object? _placedFor;
  bool _placed = false;

  int get _count => widget.labels.length;
  int get _bars => widget.lines.where((l) => l.mark == ChartMark.bar).length;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_retarget);
  }

  @override
  void didUpdateWidget(SeriesChart old) {
    super.didUpdateWidget(old);
    final same = old.selected == widget.selected &&
        old.labels.length == widget.labels.length &&
        old.lines.length == widget.lines.length &&
        [
          for (var i = 0; i < old.lines.length; i++)
            old.lines[i].id == widget.lines[i].id && listEquals(old.lines[i].values, widget.lines[i].values),
        ].every((x) => x);
    if (same) return;
    _touch.value = (-1, -1);
    // Other spans or series: placed anew, their scale at once.
    WidgetsBinding.instance.addPostFrameCallback((_) => _place());
  }

  @override
  void dispose() {
    _scroll.dispose();
    _touch.dispose();
    _ease.dispose();
    super.dispose();
  }

  /// Span [i]'s middle, in the scrolled content.
  double _xOf(int i) => _kAxisW + _stand!.first + _stand!.pitch * i;

  /// Each line's scale for the spans in view ([all]: every span).
  List<ChartScale> _scales({required bool all}) {
    final off = _scroll.hasClients ? _scroll.offset : 0.0;
    final out = <ChartScale>[];
    for (final (k, l) in widget.lines.indexed) {
      (double, double)? reach(bool everything) {
        double? lo, hi;
        for (var i = 0; i < _count; i++) {
          if (!everything && _stand != null) {
            final x = _xOf(i) - off;
            if (x < 0 || x > _view + _kAxisW) continue;
          }
          final v = l.values[i];
          if (v == null) continue;
          if (lo == null || v < lo) lo = v;
          if (hi == null || v > hi) hi = v;
        }
        return lo == null ? null : (lo, hi!);
      }

      var found = reach(all);
      // Nothing in view: the scale stays where it is (OpenFinances's: falling
      // to nothing froze its chart), or fits every span.
      if (found == null && !all && k < _to.length) {
        out.add(_to[k]);
        continue;
      }
      found ??= reach(true);
      final (low, high) = found ?? (0.0, 0.0);
      out.add(chartScale(low, high, whole: l.whole, fromZero: l.mark == ChartMark.bar));
    }
    return out;
  }

  /// Line [k]'s scale as it stands now, on its way.
  ChartScale _scaleNow(int k) {
    final to = k < _to.length ? _to[k] : (low: 0.0, high: 1.0, step: 1.0);
    if (k >= _from.length || _ease.value >= 1) return to;
    final from = _from[k];
    final t = Curves.easeOutCubic.transform(_ease.value);
    return (low: lerpDouble(from.low, to.low, t)!, high: lerpDouble(from.high, to.high, t)!, step: to.step);
  }

  void _retarget() {
    if (!mounted || !_placed) return;
    final next = _scales(all: false);
    if (listEquals(next, _to)) return;
    _from = [for (var k = 0; k < next.length; k++) _scaleNow(k)];
    _to = next;
    if (MediaQuery.disableAnimationsOf(context)) {
      _ease.value = 1;
      setState(() {});
    } else {
      setState(() {});
      _ease.forward(from: 0);
    }
  }

  /// The view on the app day's span, in the middle (else the newest, at the
  /// end), resting on whole spans.
  double _placeOffset() {
    final st = _stand!;
    final max = math.max(0.0, st.width - _view);
    final i = widget.selected;
    if (i < 0) return max;
    final target = st.first + st.pitch * i - _view / 2;
    return ((target / st.pitch).round() * st.pitch).clamp(0.0, max);
  }

  void _place() {
    if (!mounted || !_scroll.hasClients || _stand == null) return;
    _scroll.jumpTo(_placeOffset().clamp(0.0, _scroll.position.maxScrollExtent));
    var next = _scales(all: false);
    _from = const [];
    _to = next;
    _ease.value = 1;
    setState(() => _placed = true);
  }

  void _lift() => _touch.value = (-1, _touch.value.$2);

  /// The chips of the spans in view and a view's width either side: a chart
  /// holds up to 400 spans, and all their chips were built on every change
  /// (audit 2026-12-01).
  Widget _chips(double chipW, double top, double height, Color tint) => Positioned.fill(
        child: AnimatedBuilder(
          animation: _scroll,
          builder: (context, _) {
            final st = _stand!;
            final off = _scroll.hasClients && _placed ? _scroll.offset : _placeOffset();
            int at(double x) => ((x - _kAxisW - st.first) / st.pitch).floor().clamp(0, math.max(0, _count - 1));
            final from = at(off - _view), to = at(off + 2 * _view) + 1;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = from; i <= to && i < _count; i++)
                  Positioned(
                    key: ValueKey(i),
                    left: _xOf(i) - chipW / 2,
                    width: chipW,
                    top: top,
                    height: height,
                    child: _SpanChip(text: widget.labels[i], selected: i == widget.selected, color: tint),
                  ),
              ],
            );
          },
        ),
      );

  double _textWidth(String text, TextStyle? style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final w = tp.width;
    tp.dispose();
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.bodySmall;
    final ghost = (small?.color ?? scheme.onSurfaceVariant).withValues(alpha: .4);
    final chipStyle = small?.copyWith(fontSize: 12);
    // Each label measured once and kept (inkTextWidth), not on every build.
    final chipH = widget.labels.fold(0.0, (w, t) => math.max(w, inkTextWidth(context, t, chipStyle ?? const TextStyle()))) + 20;
    // Large text: a chip as wide as its line, the axis numbers' boxes as tall
    // as theirs and their column as wide as the widest.
    final scaler = MediaQuery.textScalerOf(context);
    final chipMax = math.max(_kMarkW, (scaler.scale(12) * 1.45).ceilToDouble());
    final numberH = math.max(16.0, (scaler.scale(small?.fontSize ?? 12) * 1.5).ceilToDouble());
    const bottom = _kTop + _kPlotH;
    final bottomLineY = (bottom + _kUnder).floorToDouble() + _kAxisW / 2;
    final chipsTop = bottomLineY + _kAxisW / 2 + _kToChips;
    final contentH = chipsTop + chipH;
    final lines = widget.lines;
    final first = lines.isEmpty ? null : lines.first;
    final severalScales = lines.length > 1;
    // Before it is placed, the scale of everything.
    if (!_placed || _to.length != lines.length) {
      _to = _scales(all: true);
      _from = const [];
    }

    var numbersW = _kNumbersW;
    if (first != null) {
      final to = _to.first;
      for (var v = to.low, k = 0; v <= to.high + to.step * .001 && k < 12; v += to.step, k++) {
        final style = small?.copyWith(fontWeight: severalScales ? FontWeight.w700 : null);
        numbersW = math.max(numbersW, math.min(96, _textWidth(first.axis(v), style) + 4));
      }
    }

    Widget numbers() => AnimatedBuilder(
          animation: _ease,
          builder: (context, _) {
            if (first == null) return SizedBox(width: numbersW);
            final s = _scaleNow(0);
            final ticks = [
              for (var v = s.low; v <= s.high + s.step * .001; v += s.step) v,
            ];
            final style = small?.copyWith(
              color: severalScales ? first.color : null,
              fontWeight: severalScales ? FontWeight.w700 : null,
            );
            return SizedBox(
              width: numbersW,
              child: Stack(
                children: [
                  for (final v in ticks.take(12))
                    Positioned(
                      top: _kTop + _kPlotH * (1 - (v - s.low) / (s.high - s.low)) - numberH / 2,
                      left: 0,
                      right: 0,
                      height: numberH,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: InkText(first.axis(v), style: style),
                      ),
                    ),
                ],
              ),
            );
          },
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(kChartSideStart, kChartEdge, kChartSideEnd, kChartEdge),
      child: Directionality(
        // The chart reads left to right, as every chart here.
        textDirection: TextDirection.ltr,
        child: SizedBox(
          height: contentH,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              numbers(),
              const SizedBox(width: _kNumbersGap),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    _view = box.maxWidth - _kAxisW;
                    final st = _stand = _standFor(_count, _view, _bars, chipMax);
                    final placing = (_count, box.maxWidth, _bars);
                    if (_placedFor != placing) {
                      _placedFor = placing;
                      WidgetsBinding.instance.addPostFrameCallback((_) => _place());
                    }
                    final chipW = math.max(20.0, math.min(st.pitch - 8, chipMax));
                    // How far a chip sticks out past its span's bars: the
                    // clip comes in that far, or the neighbors' chips would
                    // show as slivers at the ends (OpenFinances's).
                    final over = math.max(0.0, (chipW - st.group) / 2);
                    int spanAt(double x) => ((x - _kAxisW - st.first) / st.pitch).round().clamp(0, _count - 1);
                    final content = SizedBox(
                      width: _kAxisW + st.width,
                      height: contentH,
                      child: Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (e) {
                          _downAt = e.localPosition;
                          final i = spanAt(e.localPosition.dx);
                          _touch.value = (i, i);
                        },
                        // Moving on is a scroll (of the chart or the page).
                        onPointerMove: (e) {
                          final from = _downAt;
                          if (from != null && (e.localPosition - from).distance > 12) {
                            _downAt = null;
                            _lift();
                          }
                        },
                        onPointerUp: (_) => _lift(),
                        onPointerCancel: (_) => _lift(),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  key: const ValueKey('seriesPlot'),
                                  painter: _SeriesPainter(
                                    repaint: _ease,
                                    lines: lines,
                                    count: _count,
                                    now: widget.now,
                                    pitch: st.pitch,
                                    first: st.first,
                                    barW: st.barW,
                                    scaleOf: _scaleNow,
                                    ghost: ghost,
                                    surface: context.surfaceHere,
                                  ),
                                ),
                              ),
                            ),
                            _chips(chipW, chipsTop, chipH, scheme.primary),
                          ],
                        ),
                      ),
                    );
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ScrollHint(
                          id: widget.hintId,
                          controller: _scroll,
                          child: ClipRect(
                            clipper: _InsideAxis(over),
                            child: SingleChildScrollView(
                              controller: _scroll,
                              scrollDirection: Axis.horizontal,
                              physics: SnapPhysics(st.pitch),
                              child: content,
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(painter: _AxisPainter(color: ghost, bottom: bottomLineY)),
                          ),
                        ),
                        ValueListenableBuilder<(int, int)>(
                          valueListenable: _touch,
                          builder: (context, touch, _) {
                            final (held, shown) = touch;
                            if (shown < 0 || shown >= _count) return const SizedBox.shrink();
                            final rows = [
                              for (final l in lines)
                                if (l.values[shown] case final v?) (l.color, l.amount(v)),
                            ];
                            if (rows.isEmpty) return const SizedBox.shrink();
                            return AnimatedBuilder(
                              animation: _scroll,
                              builder: (context, _) => _Tip(
                                shown: held >= 0,
                                x: _xOf(shown) - (_scroll.hasClients ? _scroll.offset : 0),
                                width: box.maxWidth,
                                title: widget.titleOf(shown),
                                rows: rows,
                              ),
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where a top's curve is between the points [p] and [q], [t] of the way along
/// it: level at each, easing between.
double _curveX(Offset p, Offset q, double t) => p.dx + (q.dx - p.dx) * t * (1.5 - 1.5 * t + t * t);
double _curveY(Offset p, Offset q, double t) => p.dy + (q.dy - p.dy) * t * t * (3 - 2 * t);

/// The height of the top along [points] at [x] (null: not over it).
double? _topAt(List<Offset> points, double x) {
  if (x < points.first.dx || x > points.last.dx) return null;
  var lo = 0, hi = points.length - 1;
  if (hi == 0) return points.first.dy;
  while (hi - lo > 1) {
    final mid = (lo + hi) >> 1;
    if (points[mid].dx <= x) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  final p = points[lo], q = points[hi];
  final u = (x - p.dx) / (q.dx - p.dx);
  var t = u;
  for (var k = 0; k < 3; k++) {
    t -= (t * (1.5 - 1.5 * t + t * t) - u) / (1.5 - 3 * t + 3 * t * t);
  }
  return _curveY(p, q, t);
}

/// The edges of [runs] drawn as tiny dots, nearly a thin line, in [color],
/// wherever one of [covers] stands over them: an area's edge where it passes
/// behind another (OpenFinances's, worked out here: through the canvas it cost
/// too much for every frame the scale eases).
void _paintEdgeDots(Canvas canvas, List<List<Offset>> runs, List<List<Offset>> covers, Color color) {
  bool covered(double x, double y) {
    for (final cover in covers) {
      final top = _topAt(cover, x);
      if (top != null && y >= top) return true;
    }
    return false;
  }

  final dots = <double>[];
  for (final points in runs) {
    var prevX = points.first.dx, prevY = points.first.dy;
    var left = 0.0;
    for (var k = 0; k + 1 < points.length; k++) {
      final p = points[k], q = points[k + 1];
      final length = (q.dx - p.dx).abs() + (q.dy - p.dy).abs();
      final steps = math.max(1, (length / (_kDotGap / 2)).ceil());
      for (var i = 1; i <= steps; i++) {
        final t = i / steps;
        final x = _curveX(p, q, t), y = _curveY(p, q, t);
        final dx = x - prevX, dy = y - prevY;
        final moved = math.sqrt(dx * dx + dy * dy);
        left -= moved;
        prevX = x;
        prevY = y;
        if (left > 0 || moved == 0) continue;
        final back = -left / moved;
        final dotX = x - dx * back, dotY = y - dy * back;
        left += _kDotGap;
        if (dotY >= 0 && covered(dotX, dotY)) {
          dots
            ..add(dotX)
            ..add(dotY);
        }
      }
    }
  }
  if (dots.isEmpty) return;
  canvas.drawRawPoints(
    PointMode.points,
    Float32List.fromList(dots),
    Paint()
      ..color = color
      ..strokeWidth = _kDotSize
      ..strokeCap = StrokeCap.round,
  );
}

class _SeriesPainter extends CustomPainter {
  _SeriesPainter({
    required Listenable repaint,
    required this.lines,
    required this.count,
    required this.now,
    required this.pitch,
    required this.first,
    required this.barW,
    required this.scaleOf,
    required this.ghost,
    required this.surface,
  }) : super(repaint: repaint);

  final List<ChartLine> lines;
  final int count, now;
  final double pitch, first, barW;
  final ChartScale Function(int line) scaleOf;
  final Color ghost, surface;

  static const double _bottom = _kTop + _kPlotH;

  double _x(int i) => _kAxisW + first + pitch * i;

  /// Where [v] of [l] stands: never under the bottom (a span out of view may
  /// be lower than the scale).
  double _y(ChartLine l, double v) {
    final s = scaleOf(lines.indexOf(l));
    final y = _kTop + _kPlotH * (1 - (v - s.low) / (s.high - s.low));
    return math.min(_bottom, math.max(_kHighest, y));
  }

  /// Span [i]'s bar [j] of [n]: its left edge.
  double _barLeft(int i, int j, int n) => _x(i) - (n * barW + (n - 1) * kPartGap) / 2 + j * (barW + kPartGap);

  bool _has(ChartLine l, int i) {
    final v = l.values[i];
    return v != null && (l.reading || v > 0);
  }

  /// An area's runs, each its points along the top. A reading's runs through
  /// every reading. An amount's breaks where there is nothing, easing down
  /// halfway to such a span (not past the ends or into what isn't known yet),
  /// and a span alone eases down both ways.
  List<List<Offset>> _runs(ChartLine l) {
    final half = pitch / 2;
    if (l.reading) {
      final points = [for (var i = 0; i < count; i++) if (_has(l, i)) Offset(_x(i), _y(l, l.values[i]!))];
      if (points.length == 1) {
        final p = points.single;
        return [
          [Offset(p.dx - half, _bottom), p, Offset(p.dx + half, _bottom)],
        ];
      }
      return points.isEmpty ? const [] : [points];
    }
    bool nothingAt(int k) => k >= 0 && k < count && k <= now && !_has(l, k);
    final out = <List<Offset>>[];
    var i = 0;
    while (i < count) {
      if (!_has(l, i)) {
        i++;
        continue;
      }
      var end = i;
      while (end + 1 < count && _has(l, end + 1)) {
        end++;
      }
      final alone = i == end;
      out.add([
        if (alone || nothingAt(i - 1)) Offset(_x(i) - half, _bottom),
        for (var k = i; k <= end; k++) Offset(_x(k), _y(l, l.values[k]!)),
        if (alone || nothingAt(end + 1)) Offset(_x(end) + half, _bottom),
      ]);
      i = end + 1;
    }
    return out;
  }

  Path _area(List<Offset> points) {
    final path = Path()
      ..moveTo(points.first.dx, _bottom)
      ..lineTo(points.first.dx, points.first.dy);
    for (var k = 0; k + 1 < points.length; k++) {
      final p = points[k], q = points[k + 1];
      final h = (q.dx - p.dx) / 2;
      path.cubicTo(p.dx + h, p.dy, q.dx - h, q.dy, q.dx, q.dy);
    }
    return path
      ..lineTo(points.last.dx, _bottom)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (count == 0) return;
    canvas.clipRect(Rect.fromLTRB(0, 0, size.width, _bottom + 1));
    final areas = [for (final l in lines) if (l.mark == ChartMark.area) (l, _runs(l))];
    final bars = [for (final l in lines) if (l.mark == ChartMark.bar) l];
    final points = [for (final l in lines) if (l.mark == ChartMark.points) l];

    // Behind everything, each span's faint line, cut at the first scale's
    // numbers and stopping where an area or a bar stands.
    if (lines.isNotEmpty) {
      final s = scaleOf(0);
      final cuts = [
        for (var v = s.low + s.step; v <= s.high + s.step * .001; v += s.step)
          _kTop + _kPlotH * (1 - (v - s.low) / (s.high - s.low)),
      ]..sort();
      final track = Paint()
        ..color = ghost
        ..strokeWidth = _kGhostW
        ..strokeCap = StrokeCap.round;
      void line(double x, double end) {
        var from = _kTop;
        for (final y in cuts.take(12)) {
          if (from >= end) break;
          final to = math.min(y - _kCut, end);
          if (to - from > 2) canvas.drawLine(Offset(x, from + 1), Offset(x, to - 1), track);
          from = y + _kCut;
        }
        if (end - from > 2) canvas.drawLine(Offset(x, from + 1), Offset(x, end), track);
      }

      for (var i = 0; i < count; i++) {
        if (bars.isNotEmpty) {
          for (var j = 0; j < bars.length; j++) {
            final v = bars[j].values[i];
            final end = v == null || v <= 0 ? _bottom : math.min(_y(bars[j], v), _bottom - 2);
            line(_barLeft(i, j, bars.length) + barW / 2, end);
          }
        } else {
          var end = _bottom;
          for (final (l, _) in areas) {
            if (_has(l, i)) end = math.min(end, _y(l, l.values[i]!));
          }
          line(_x(i), end);
        }
      }
    }

    // Areas back to front: the first series in front.
    final back = areas.reversed.toList();
    for (final (l, runs) in back) {
      final fill = Paint()..color = Color.alphaBlend(l.color.withValues(alpha: _kAreaFill), surface);
      for (final run in runs) {
        canvas.drawPath(_area(run), fill);
      }
    }
    for (var k = 0; k + 1 < back.length; k++) {
      final (l, runs) = back[k];
      _paintEdgeDots(canvas, runs, [for (final (_, front) in back.sublist(k + 1)) ...front], l.color);
    }
    // A reading's own spans marked: between them the area is only its shape.
    for (final (l, _) in back) {
      if (!l.reading) continue;
      for (var i = 0; i < count; i++) {
        if (!_has(l, i)) continue;
        final at = Offset(_x(i), _y(l, l.values[i]!));
        canvas.drawCircle(at, _kReadingRing, Paint()..color = surface);
        canvas.drawCircle(at, _kReading, Paint()..color = l.color);
      }
    }

    for (var j = 0; j < bars.length; j++) {
      final paint = Paint()..color = bars[j].color;
      for (var i = 0; i < count; i++) {
        final v = bars[j].values[i];
        if (v == null || v <= 0) continue;
        final left = _barLeft(i, j, bars.length);
        final top = math.min(_y(bars[j], v), _bottom - 2);
        canvas.drawRRect(RRect.fromLTRBR(left, top, left + barW, _bottom, const Radius.circular(_kBarR)), paint);
      }
    }

    // Points over the areas; those that would cover one another side by side.
    for (var i = 0; i < count; i++) {
      final here = [
        for (final l in points)
          if (_has(l, i)) (l.color, _y(l, l.values[i]!)),
      ];
      final done = <int>{};
      for (var a = 0; a < here.length; a++) {
        if (done.contains(a)) continue;
        final group = [
          a,
          for (var b = a + 1; b < here.length; b++)
            if (!done.contains(b) && (here[b].$2 - here[a].$2).abs() < 2 * _kPoint + 1) b,
        ];
        done.addAll(group);
        for (final (k, g) in group.indexed) {
          // A dot at the very top or bottom stays whole.
          final at = Offset(
            _x(i) + (k - (group.length - 1) / 2) * (2 * _kPoint + 2),
            here[g].$2.clamp(_kPointRing, _bottom - _kPoint),
          );
          canvas.drawCircle(at, _kPointRing, Paint()..color = surface);
          canvas.drawCircle(at, _kPoint, Paint()..color = here[g].$1);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_SeriesPainter old) => true;
}

/// A span's date upright in a chip; the app day's tinted.
class _SpanChip extends StatelessWidget {
  const _SpanChip({required this.text, required this.selected, required this.color});

  final String text;
  final bool selected;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? color.withValues(alpha: .22) : context.raised,
        borderRadius: BorderRadius.circular(8),
      ),
      child: RotatedBox(
        quarterTurns: 3,
        child: InkText(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: selected ? scheme.onSurface : null,
                fontWeight: selected ? FontWeight.w700 : null,
              ),
        ),
      ),
    );
  }
}

/// A span's amounts, each by its series' color, beside the span on the side
/// with more room, fading out after the lift.
class _Tip extends StatelessWidget {
  const _Tip({required this.shown, required this.x, required this.width, required this.title, required this.rows});

  final bool shown;
  final double x, width;
  final String title;

  /// Each line's color and amount.
  final List<(Color, String)> rows;

  static const double _w = 150;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        );
    final beside = x < width / 2 ? x + 12 : x - 12 - _w;
    final left = beside.clamp(0.0, math.max(0.0, width - _w)).toDouble();
    return Positioned(
      left: left,
      width: _w,
      top: -8,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: shown ? kTipFadeIn : kTipFadeOut,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: context.raisedBy(3), borderRadius: BorderRadius.circular(8)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkText(title, textAlign: TextAlign.center, style: style),
                for (final (color, text) in rows)
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: InkText(text, textAlign: TextAlign.end, style: style)),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The scrolled spans' clip: from the left line's inner edge on, and [over]
/// further in at both ends.
class _InsideAxis extends CustomClipper<Rect> {
  const _InsideAxis(this.over);

  final double over;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(_kAxisW + over, -40, size.width - over, size.height);

  @override
  bool shouldReclip(_InsideAxis old) => old.over != over;
}

/// The left line and the bottom line, one weight, round-ended, the corner
/// rounded.
class _AxisPainter extends CustomPainter {
  _AxisPainter({required this.color, required this.bottom});

  final Color color;
  final double bottom;

  @override
  void paint(Canvas canvas, Size size) {
    const w = _kAxisW, r = 10.0;
    const x = w / 2;
    canvas.drawPath(
      Path()
        ..moveTo(x, _kTop - 2)
        ..lineTo(x, bottom - r)
        ..quadraticBezierTo(x, bottom, x + r, bottom)
        ..lineTo(size.width - w / 2, bottom),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_AxisPainter old) => old.color != color || old.bottom != bottom;
}
