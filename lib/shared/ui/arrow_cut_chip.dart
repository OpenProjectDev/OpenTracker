// lib/shared/ui/arrow_cut_chip.dart
// Two parts of one chip, from one to the other: the cut between them is an
// arrowhead pointing on, in the reading's direction (developer, 2026-11-14:
// "don't use arrows to show from x to y, use an arrowhead shaped cut").

import 'package:flutter/material.dart';

import 'package:opentracker/shared/ui/arrowhead_cut.dart';
import 'package:opentracker/shared/ui/split_chip.dart' show kPartGap;

/// [from] then [to], each half the chip, the cut pointing from the first to
/// the second (the start is the right in Persian). [squareBottom]: another
/// part sits under it.
class ArrowCutChip extends StatelessWidget {
  const ArrowCutChip({
    super.key,
    required this.from,
    required this.to,
    required this.color,
    this.height = 50,
    this.radius = 12,
    this.squareBottom = false,
  });

  final Widget from;
  final Widget to;
  final Color color;
  final double height;
  final double radius;
  final bool squareBottom;

  /// How far the arrowhead reaches.
  static const double depth = 12;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _ArrowCutPainter(rtl: rtl, color: color, radius: radius, squareBottom: squareBottom),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Expanded(child: from), const SizedBox(width: depth), Expanded(child: to)],
        ),
      ),
    );
  }
}

class _ArrowCutPainter extends CustomPainter {
  _ArrowCutPainter({required this.rtl, required this.color, required this.radius, required this.squareBottom});

  final bool rtl;
  final Color color;
  final double radius;
  final bool squareBottom;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    double x(double fromStart) => rtl ? w - fromStart : fromStart;
    const d = ArrowCutChip.depth;
    // The arrowhead's back, at the first part's end; its tip a depth on.
    final back = (w - d) / 2;
    final r = Radius.circular(radius);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndCorners(Offset.zero & size,
        topLeft: r, topRight: r, bottomLeft: squareBottom ? Radius.zero : r, bottomRight: squareBottom ? Radius.zero : r));
    // The chip less the cut, the chip's whole height ([arrowheadCut], as the
    // calendar's arrows are cut).
    canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addPath(
              arrowheadCut(
                  tip: Offset(x(back + d), h / 2),
                  pointing: rtl ? AxisDirection.left : AxisDirection.right,
                  depth: d,
                  span: h,
                  gap: kPartGap),
              Offset.zero),
        Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArrowCutPainter old) =>
      old.rtl != rtl || old.color != color || old.radius != radius || old.squareBottom != squareBottom;
}
