// lib/shared/ui/tips.dart
// A tip asked for with a tap on an info square (Settings > Data's Android
// backup): OpenFinances's tips' card, a small card by what it's about, the
// page left as it is, a little point toward it; any touch sends it away and
// goes on to the page as usual. Only the asked-for tip is ported (OpenTracker
// has no tour of tips).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:opentracker/app/theme.dart';
import 'package:opentracker/shared/ui/ink_text.dart';

/// The tip showing now (one at a time).
OverlayEntry? _showing;

/// A tip asked for with a tap (an info square, [target] its context): [text]
/// on the tips' card by it, never remembered. Any touch sends it away, so a
/// second tap on the square only closes it.
void showTipBy(BuildContext target, String text) {
  if (_showing != null) return; // this touch is sending that one away
  final box = target.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return;
  final at = box.localToGlobal(Offset.zero) & box.size;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _TipCard(
      text: text,
      at: [at],
      onGone: () {
        if (entry.mounted) entry.remove();
        if (_showing == entry) _showing = null;
      },
    ),
  );
  _showing = entry;
  Overlay.of(target, rootOverlay: true).insert(entry);
}

/// The tip, by [at] (where it points): over it or under it, on the side with
/// room, a little point toward each; touches go through to the page and send
/// it away.
class _TipCard extends StatefulWidget {
  const _TipCard({required this.text, required this.at, required this.onGone});
  final String text;
  final List<Rect> at;
  final VoidCallback onGone;

  @override
  State<_TipCard> createState() => _TipCardState();
}

class _TipCardState extends State<_TipCard> with SingleTickerProviderStateMixin {
  late final _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))..forward();
  bool _leaving = false;

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    await _fade.reverse();
    if (mounted) widget.onGone();
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(
            child: Listener(behavior: HitTestBehavior.translucent, onPointerDown: (_) => _leave()),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Semantics(
                liveRegion: true,
                label: widget.text,
                child: FadeTransition(
                  opacity: _fade,
                  // The theme's text for what's in it (above any Material,
                  // text comes out in the app's error style).
                  child: Material(type: MaterialType.transparency, child: Builder(builder: _parts)),
                ),
              ),
            ),
          ),
        ],
      );

  Widget _parts(BuildContext context) {
    const side = 16.0, pointH = 9.0, pointW = 18.0, gap = 2.0;
    const padX = 14.0, padY = 10.0;
    // Solid: a deeper shade of the theme's color (in the color itself the
    // card melted into what's that color).
    final primary = HSLColor.fromColor(Theme.of(context).colorScheme.primary);
    final color = primary
        .withLightness(primary.lightness > .3 ? primary.lightness * .62 : primary.lightness + .25)
        .toColor();
    final style = TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w500, color: onColor(color));
    final screen = MediaQuery.sizeOf(context);

    final widest = math.min(screen.width - 2 * side, 320.0);
    final (lines, textW) = _balanced(context, style, widest - 2 * padX);
    final width = textW + 2 * padX;

    final card = SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: padX, vertical: padY),
          child: InkText(lines, textAlign: TextAlign.center, style: style),
        ),
      ),
    );

    if (widget.at.isEmpty) return Center(child: card);
    final at = widget.at.reduce((a, b) => a.expandToInclude(b));
    // Under it when it's in the top half, else over it; a point toward each.
    final below = at.center.dy < screen.height / 2;
    final left = (at.center.dx - width / 2).clamp(side, math.max(side, screen.width - side - width)).toDouble();
    return Stack(
      children: [
        for (final target in widget.at)
          Positioned(
            left: (target.center.dx - pointW / 2)
                .clamp(left + 12, math.max(left + 12, left + width - 12 - pointW))
                .toDouble(),
            width: pointW,
            height: pointH + 1,
            top: below ? at.bottom + gap : at.top - gap - pointH - 1,
            child: CustomPaint(painter: _Point(color: color, up: below)),
          ),
        Positioned(
          left: left,
          top: below ? at.bottom + gap + pointH : null,
          bottom: below ? null : screen.height - at.top + gap + pointH,
          child: card,
        ),
      ],
    );
  }

  /// The tip's text in as many lines as it needs at [most], those lines
  /// evened out (no word or two left alone on the last), with no line ending
  /// in a mark ([tipLines]); and how wide that is.
  (String, double) _balanced(BuildContext context, TextStyle style, double most) {
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      textWidthBasis: TextWidthBasis.longestLine,
    );
    int linesAt(double w) {
      painter.layout(maxWidth: w);
      return painter.computeLineMetrics().length;
    }

    final count = linesAt(most);
    var low = 0.0, high = most;
    for (var i = 0; i < 10; i++) {
      final mid = (low + high) / 2;
      if (linesAt(mid) == count) {
        high = mid;
      } else {
        low = mid;
      }
    }
    painter.layout(maxWidth: high);
    final lines = <String>[];
    for (var at = 0; at < widget.text.length;) {
      final line = painter.getLineBoundary(TextPosition(offset: at));
      if (line.end <= at) break;
      lines.add(widget.text.substring(line.start, line.end));
      at = line.end;
    }
    final shown = tipLines(lines);
    painter
      ..text = TextSpan(text: shown, style: DefaultTextStyle.of(context).style.merge(style))
      ..layout();
    final width = painter.width.ceilToDouble() + 2;
    painter.dispose();
    return (shown, math.min(width, most));
  }
}

/// [lines] as one text, none ending in a period, a comma or the like, in
/// either language (only between words on a line).
String tipLines(Iterable<String> lines) =>
    lines.map((l) => l.trim().replaceFirst(RegExp(r'[.,;:،؛]+$'), '')).join('\n');

/// The card's little point, toward its target, its tip rounded.
class _Point extends CustomPainter {
  const _Point({required this.color, required this.up});
  final Color color;
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, mid = w / 2;
    // [f]: how far from the tip, as a share of the height.
    double y(double f) => up ? f * h : h - f * h;
    const round = .3;
    canvas.drawPath(
      Path()
        ..moveTo(0, y(1))
        ..lineTo(mid - mid * round, y(round))
        ..quadraticBezierTo(mid, y(0), mid + mid * round, y(round))
        ..lineTo(w, y(1))
        ..close(),
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_Point old) => old.color != color || old.up != up;
}
