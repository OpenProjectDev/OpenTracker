// lib/shared/ui/heat_calendar.dart
// Statistics' heatmap calendar (developer, 2026-11-30: "like the one
// OpenFinances has"), ported from its JalaliAwareHeatmap
// (lib/features/stats/statistics_page.dart), kept as close to it as possible:
// a period as a month calendar, each day toned by its amount against the
// period's biggest, today glowing, the day picked in a thin frame that slides
// to the next one, and the day's amount in a tip from the touch. With no tone
// (developer, 2026-11-30: only a module's amount is toned) a day only says
// whether it holds anything, as Home's calendar does.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart' as s;

import '../../models/period.dart';
import '../calendar_text.dart';
import 'history_calendar.dart' show DayFramePainter, heatBuckets;
import 'hold_tip.dart';
import 'ink_text.dart';
import 'surfaces.dart';

class HeatCalendar extends StatefulWidget {
  const HeatCalendar({
    super.key,
    required this.from,
    required this.to,
    required this.values,
    required this.calendar,
    required this.amount,
    this.floating = false,
    this.toned = true,
    this.color,
    this.selected,
    this.onPick,
    this.activeFrom,
  });

  /// The period's first and last days.
  final DateTime from, to;

  /// Each day's amount (local midnight; absent: nothing).
  final Map<DateTime, double> values;
  final AppCalendar calendar;

  /// A day's amount as the tip writes it.
  final String Function(double) amount;

  /// Readings (a weight): toned from the period's lowest to its highest
  /// rather than from nothing.
  final bool floating;

  /// Whether days are toned by their amounts (and a touch tells it); else one
  /// with something is plain and one without greyed.
  final bool toned;

  /// The tones' color (the theme's when none).
  final Color? color;

  /// The day picked (framed), and a tap on a day: one with something, or the
  /// one framed.
  final DateTime? selected;
  final ValueChanged<DateTime>? onPick;

  /// The first day with anything: days before it are faded.
  final DateTime? activeFrom;

  static const double gap = 6, labelsGap = 14, labelSize = 12, numberScale = .38;

  /// Which of the five tones [v] takes, from [low] to [high] (0: none).
  static int tone(double? v, double low, double high, {bool floating = false}) {
    if (v == null || (!floating && v <= 0)) return 0;
    if (!floating) return high <= 0 ? 0 : (v / high * 5).ceil().clamp(1, 5);
    return high <= low ? 3 : (1 + (v - low) / (high - low) * 4).round().clamp(1, 5);
  }

  @override
  State<HeatCalendar> createState() => _HeatCalendarState();
}

class _HeatCalendarState extends State<HeatCalendar> with SingleTickerProviderStateMixin {
  bool _tipVisible = false;
  String _tipText = '';
  Offset? _tipDown;
  DateTime _tipShownAt = DateTime(0);
  Timer? _tipHide;
  double _tipLeft = 0, _tipTop = 0;

  void _hideTip() {
    _tipDown = null;
    _tipHide?.cancel();
    final left = kTipFadeIn - DateTime.now().difference(_tipShownAt);
    void hide() {
      if (mounted) setState(() => _tipVisible = false);
    }

    if (left > Duration.zero) {
      _tipHide = Timer(left, hide);
    } else {
      hide();
    }
  }

  late final _slide = AnimationController(vsync: this, duration: const Duration(milliseconds: 280), value: 1);
  Offset? _frameFrom;

  Offset? _frameAt(Offset? to) {
    if (to == null) return null;
    final from = _frameFrom;
    if (from == null) return to;
    return Offset.lerp(from, to, Curves.easeInOutCubic.transform(_slide.value));
  }

  /// 1 = the calendar's first weekday (Saturday in Jalali, else Monday).
  int _weekday(DateTime d) => widget.calendar == AppCalendar.jalali ? (d.weekday + 1) % 7 + 1 : d.weekday;

  /// Where [d] sits (column as seen, row), reading [rtl].
  Offset? _cellOf(DateTime? d, bool rtl) {
    if (d == null || d.isBefore(widget.from) || d.isAfter(widget.to)) return null;
    final at = _weekday(widget.from) - 1 + daysBetween(widget.from, d);
    final col = at % 7;
    return Offset((rtl ? 6 - col : col).toDouble(), (at ~/ 7).toDouble());
  }

  @override
  void didUpdateWidget(HeatCalendar old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      final rtl = isFaUi(context);
      // From where it is to the new day (none in another period).
      _frameFrom = old.from == widget.from && old.to == widget.to ? _frameAt(_cellOf(old.selected, rtl)) : null;
      _slide.forward(from: 0);
    }
    if (old.from != widget.from) _tipText = '';
  }

  @override
  void dispose() {
    _tipHide?.cancel();
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Faded days are their colors seen through onto what they sit on.
    final backdrop = context.surfaceHere;
    final fa = isFaUi(context);
    final days = [
      for (var d = widget.from; !d.isAfter(widget.to); d = addDays(d, 1)) d,
    ];
    if (days.isEmpty) return const SizedBox.shrink();
    final leading = _weekday(days.first) - 1;
    final rows = ((leading + days.length) / 7).ceil();
    final cells = <DateTime?>[
      for (var i = 0; i < leading; i++) null,
      ...days,
      for (var i = leading + days.length; i < rows * 7; i++) null,
    ];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final shown = [for (final d in days) ?widget.values[d]];
    final low = shown.isEmpty ? 0.0 : shown.reduce(math.min);
    final high = shown.isEmpty ? 0.0 : shown.reduce(math.max);
    final tones = heatBuckets(widget.color ?? scheme.primary, Theme.of(context).brightness);
    final plain = scheme.surfaceContainerHighest;
    final names = weekdayLetters(widget.calendar, fa);
    final style = Theme.of(context).textTheme.bodySmall;

    return LayoutBuilder(
      builder: (context, box) {
        const g = HeatCalendar.gap;
        final c = (box.maxWidth - 6 * g) / 7;
        final gridW = 7 * c + 6 * g;
        const headerH = HeatCalendar.labelSize * 1.6;
        const top = headerH + HeatCalendar.labelsGap;
        final totalH = top + rows * c + (rows - 1) * g;
        final numberSize = c * HeatCalendar.numberScale;
        double colX(int col) => (fa ? 6 - col : col) * (c + g);

        Widget tile(DateTime? d, int row, int col) {
          Widget square(Color bg, [Widget? child, List<BoxShadow>? glow]) => Container(
                width: c,
                height: c,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(5), boxShadow: glow),
                child: child,
              );
          if (d == null) return square(plain);
          final n = widget.calendar == AppCalendar.jalali ? s.Jalali.fromDateTime(d).day : d.day;
          Widget number(Color color, FontWeight weight) => InkText(
                uiDigits('$n', fa),
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: TextStyle(fontSize: numberSize, fontWeight: weight, color: color),
              );
          final v = widget.values[d];
          final before = widget.activeFrom;
          final b = widget.toned ? HeatCalendar.tone(v, low, high, floating: widget.floating) : 0;
          final holds = widget.toned ? b > 0 : v != null;
          final picked = d == widget.selected;
          final pick = widget.onPick;
          // Any day can be gone to, empty or not, past or to come
          // (developer, 2026-12-06: an empty day is shown empty).
          final pickable = pick != null;
          // Before anything was recorded, and untoned with nothing: faded.
          final nothing = widget.toned ? before != null && d.isBefore(before) : !holds;
          if (nothing && !pickable) {
            return square(
              Color.lerp(backdrop, plain, .35)!,
              number(Color.lerp(backdrop, Color.alphaBlend(scheme.onSurfaceVariant, plain), .35)!, FontWeight.w600),
            );
          }
          final bg = b == 0 ? plain : tones[b - 1];
          final fg = !widget.toned && holds
              ? scheme.onSurface
              : b == 0
              ? scheme.onSurfaceVariant.withValues(alpha: .55)
              : bg.computeLuminance() < .45
                  ? Colors.white
                  : Colors.black.withValues(alpha: .85);
          final cell = square(
            bg,
            number(fg, picked ? FontWeight.w800 : FontWeight.w600),
            // Today's glow kept within half the gap.
            d == today ? [BoxShadow(color: Colors.white.withValues(alpha: .6), blurRadius: g / 2)] : null,
          );

          void showTip() {
            if (b == 0) return;
            final text = widget.amount(v!);
            final w = TextPainter(
              text: TextSpan(text: text, style: style?.copyWith(fontSize: 12, fontWeight: FontWeight.w700)),
              textDirection: TextDirection.ltr,
              textScaler: MediaQuery.textScalerOf(context),
              maxLines: 1,
            )..layout();
            final tipW = w.width + 16;
            w.dispose();
            setState(() {
              _tipText = text;
              _tipLeft = (colX(col) + (c - tipW) / 2).clamp(0.0, math.max(0.0, gridW - tipW));
              _tipTop = math.max(-8.0, top + row * (c + g) - 34);
              _tipVisible = true;
            });
          }

          return Listener(
            onPointerDown: (e) {
              _tipDown = e.position;
              _tipShownAt = DateTime.now();
              _tipHide?.cancel();
              showTip();
            },
            onPointerMove: (e) {
              final at = _tipDown;
              // A scroll.
              if (at != null && (e.position - at).distance > kTouchSlop) _hideTip();
            },
            onPointerUp: (_) => _hideTip(),
            onPointerCancel: (_) => _hideTip(),
            child: GestureDetector(
              key: ValueKey('heat_${d.year}_${d.month}_${d.day}'),
              behavior: HitTestBehavior.opaque,
              onTap: pickable ? () => pick(d) : null,
              child: cell,
            ),
          );
        }

        final labelStyle = style?.copyWith(
          color: scheme.onSurfaceVariant,
          fontSize: HeatCalendar.labelSize,
          fontWeight: FontWeight.w700,
        );

        return Align(
          alignment: Alignment.center,
          child: SizedBox(
            width: gridW,
            height: totalH,
            // Children are placed in left-to-right coordinates.
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var col = 0; col < 7; col++)
                    Positioned(
                      left: colX(col),
                      top: 0,
                      width: c,
                      height: headerH,
                      child: Center(child: InkText(names[col], style: labelStyle)),
                    ),
                  // The days drawn once: the frame and the tip move over them.
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          for (var row = 0; row < rows; row++)
                            for (var col = 0; col < 7; col++)
                              Positioned(
                                left: colX(col),
                                top: top + row * (c + g),
                                child: tile(cells[row * 7 + col], row, col),
                              ),
                        ],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: DayFramePainter(
                          at: () => _frameAt(_cellOf(widget.selected, fa)),
                          cell: c,
                          pitchX: c + g,
                          pitchY: c + g,
                          top: top,
                          out: g / 2,
                          color: scheme.onSurface,
                          rtl: false,
                          repaint: _slide,
                        ),
                      ),
                    ),
                  ),
                  if (_tipText.isNotEmpty)
                    Positioned(
                      left: _tipLeft,
                      top: _tipTop,
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          opacity: _tipVisible ? 1 : 0,
                          duration: _tipVisible ? kTipFadeIn : kTipFadeOut,
                          onEnd: () {
                            if (!_tipVisible && mounted) setState(() => _tipText = '');
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color: context.raisedBy(3),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: InkText(
                              _tipText,
                              style: style?.copyWith(fontWeight: FontWeight.w700, color: scheme.onSurface, fontSize: 12),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
