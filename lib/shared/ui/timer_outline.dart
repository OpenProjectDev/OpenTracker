// A running timer's mark round the chip with its time (developer,
// 2026-11-10; round the time, not the tracker's name, since 2026-11-11): a
// thin line running round the chip's edge while it runs; paused, it slows to
// a stop as it turns orange, and resumed, it speeds up from rest as it turns
// back; done or discarded, it closes into a full border that turns green or
// red, then fades away. On Home's running row (the time and play/pause) and
// on the entry's tile (its live length).

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import 'package:opentracker/app/theme.dart';
import 'package:opentracker/shared/ui/app_notice.dart' show kSuccessGreen;

/// The paused timer's orange.
const Color kPausedOrange = Color(0xFFFB8C00);

enum TimerMark {
  /// Not a timer, or one long ended: nothing.
  none,
  running,
  paused,

  /// Just ended: a green border that fades.
  done,

  /// Just discarded: a red border that fades.
  discarded,
}

class TimerOutline extends StatefulWidget {
  const TimerOutline({
    super.key,
    required this.mark,
    required this.child,
    this.radius = 10,
    this.width = 2,
  });

  /// What the timer is doing. Going from running or paused to [TimerMark.none]
  /// plays [TimerMark.done] (an entry whose timer ended elsewhere).
  final TimerMark mark;
  final Widget child;

  /// The chip's corners, and the line's thickness.
  final double radius, width;

  /// How long a lap takes, and how long the end takes (closing, the color,
  /// the fade).
  static const lap = Duration(milliseconds: 1800);
  static const end = Duration(milliseconds: 1300);

  /// How long pausing takes the line to rest (and orange), and resuming
  /// back to its pace (and the theme color).
  static const ease = Duration(milliseconds: 700);

  /// Whether the running line goes round (tests turn it off: a loop never
  /// lets a widget test settle). It also stands still when the system asks
  /// for no animations.
  static bool loops = true;

  @override
  State<TimerOutline> createState() => _TimerOutlineState();
}

class _TimerOutlineState extends State<TimerOutline> with TickerProviderStateMixin {
  /// Where the line is on its lap (0 to 1), moved on each frame by
  /// [_speed]: it can slow to a stop and start again, not only jump.
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<double> _pos = ValueNotifier(0);
  Duration? _last;

  /// The color's fade, and with it the speed's change: pausing, the line
  /// slows to rest as it turns orange; resuming, it speeds up from rest as
  /// it turns back (developer, 2026-11-11).
  late final _tint = AnimationController(vsync: this, duration: TimerOutline.ease);
  late final _end = AnimationController(vsync: this, duration: TimerOutline.end);

  /// The line's color fading from [_from] to [_to] ([_tint]), and its speed
  /// (laps per [TimerOutline.lap]) from [_speedFrom] to [_speedTo].
  Color? _from, _to;
  double _speedFrom = 0, _speedTo = 0;
  TimerMark _shown = TimerMark.none;

  bool _started = false;

  /// The speed now: linear in time, so the line eases to rest and out of it.
  double get _speed => _speedFrom + (_speedTo - _speedFrom) * _tint.value;

  bool get _moves => TimerOutline.loops && !MediaQuery.disableAnimationsOf(context);

  void _tick(Duration elapsed) {
    final last = _last;
    _last = elapsed;
    if (last != null) {
      final dt = (elapsed - last).inMicroseconds / TimerOutline.lap.inMicroseconds;
      _pos.value = (_pos.value + dt * _speed) % 1;
    }
    // At rest for good: nothing to move until it runs again.
    if (_speedTo == 0 && !_tint.isAnimating) _halt();
  }

  void _halt() {
    if (_ticker.isActive) _ticker.stop();
    _last = null;
  }

  void _run() {
    if (!_moves || _ticker.isActive) return;
    _last = null;
    _ticker.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _show(widget.mark, first: true);
  }

  @override
  void didUpdateWidget(TimerOutline old) {
    super.didUpdateWidget(old);
    if (old.mark != widget.mark) _show(widget.mark);
  }

  bool get _live => _shown == TimerMark.running || _shown == TimerMark.paused;

  void _show(TimerMark mark, {bool first = false}) {
    final scheme = Theme.of(context).colorScheme;
    // A timer that stopped somewhere else ended: done.
    if (mark == TimerMark.none && _live) mark = TimerMark.done;
    final color = Color.lerp(_from, _to, _tint.value) ?? scheme.primary;
    final speed = _speed;
    switch (mark) {
      case TimerMark.none:
        _halt();
        _end.value = 0;
      case TimerMark.running:
        _end.value = 0;
        _fadeTo(first ? scheme.primary : color, scheme.primary, first ? 1 : speed, 1);
        _run();
      case TimerMark.paused:
        _end.value = 0;
        _fadeTo(first ? kPausedOrange : color, kPausedOrange, first ? 0 : speed, 0);
        if (!first && speed > 0) _run();
      case TimerMark.done || TimerMark.discarded:
        // Only an ending seen happening shows: a tile built for an entry
        // that ended long ago has nothing.
        if (!_live) break;
        _halt();
        _speedFrom = _speedTo = 0;
        _fadeTo(color, mark == TimerMark.done ? kSuccessGreen : kStrongRed, 0, 0);
        _end.forward(from: 0);
    }
    _shown = mark;
  }

  void _fadeTo(Color from, Color to, double speedFrom, double speedTo) {
    _from = from;
    _to = to;
    _speedFrom = speedFrom;
    _speedTo = speedTo;
    _tint.forward(from: from == to && speedFrom == speedTo ? 1 : 0);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _pos.dispose();
    _tint.dispose();
    _end.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: _OutlinePainter(
          state: this,
          repaint: Listenable.merge([_pos, _tint, _end]),
        ),
        child: widget.child,
      );
}

class _OutlinePainter extends CustomPainter {
  _OutlinePainter({required this.state, required super.repaint});

  final _TimerOutlineState state;

  @override
  void paint(Canvas canvas, Size size) {
    final mark = state._shown;
    if (mark == TimerMark.none) return;
    final ending = mark == TimerMark.done || mark == TimerMark.discarded;
    final e = state._end.value;
    if (ending && (e == 0 || e >= 1)) return;
    final w = state.widget.width;
    final color = Color.lerp(state._from, state._to, Curves.easeOut.transform(state._tint.value))!;
    // Ending: the line grows round the whole chip, then fades.
    final opacity = !ending ? 1.0 : (e < .6 ? 1.0 : 1 - (e - .6) / .4);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: color.a * opacity.clamp(0.0, 1.0));
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(w / 2), Radius.circular(state.widget.radius - w / 2));
    final path = Path()..addRRect(rrect);
    final metric = path.computeMetrics().first;
    final total = metric.length;
    const share = .22;
    final len = !ending ? total * share : total * (share + (1 - share) * Curves.easeOut.transform((e / .3).clamp(0.0, 1.0)));
    if (len >= total - .5) {
      canvas.drawRRect(rrect, paint);
      return;
    }
    final start = state._pos.value * total;
    final stop = start + len;
    canvas.drawPath(metric.extractPath(start, stop.clamp(0, total)), paint);
    if (stop > total) canvas.drawPath(metric.extractPath(0, stop - total), paint);
  }

  @override
  bool shouldRepaint(_OutlinePainter old) => true;
}
