// lib/shared/ui/chevron_mark.dart
// A thin chevron with round joints and round ends, drawn (no icon file): the
// calendar's month arrows and its week / month band (developer, 2026-11-17:
// the arrowhead cuts "are not working": "back to chevrons but thin and round
// joints").

import 'package:flutter/material.dart';

/// A chevron pointing [pointing] (left and right already resolved for the
/// reading's direction), [length] along the way it points and [span] across.
class ChevronMark extends StatelessWidget {
  const ChevronMark({
    super.key,
    required this.pointing,
    required this.color,
    this.length = 9,
    this.span = 16,
    this.stroke = 2.2,
  });

  final AxisDirection pointing;
  final Color color;
  final double length, span, stroke;

  bool get _sideways => pointing == AxisDirection.left || pointing == AxisDirection.right;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: _sideways ? Size(length, span) : Size(span, length),
        painter: _ChevronPainter(pointing, color, stroke),
      );
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.pointing, this.color, this.stroke);

  final AxisDirection pointing;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, r = stroke / 2;
    // The ends and the tip kept a half stroke inside the box, so the round
    // joints aren't clipped.
    final (a, b, c) = switch (pointing) {
      AxisDirection.right => (Offset(r, r), Offset(w - r, h / 2), Offset(r, h - r)),
      AxisDirection.left => (Offset(w - r, r), Offset(r, h / 2), Offset(w - r, h - r)),
      AxisDirection.down => (Offset(r, r), Offset(w / 2, h - r), Offset(w - r, r)),
      AxisDirection.up => (Offset(r, h - r), Offset(w / 2, r), Offset(w - r, h - r)),
    };
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter old) =>
      old.pointing != pointing || old.color != color || old.stroke != stroke;
}

/// A short horizontal line with round tips: the calendar band's mark
/// (developer, 2026-11-17: "a line with rounded tips" in place of the
/// chevron).
class LineMark extends StatelessWidget {
  const LineMark({super.key, required this.color, this.length = 28, this.stroke = 3});

  final Color color;
  final double length, stroke;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(length, stroke),
        painter: _LinePainter(color, stroke),
      );
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.color, this.stroke);

  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final r = stroke / 2;
    canvas.drawLine(
      Offset(r, size.height / 2),
      Offset(size.width - r, size.height / 2),
      Paint()
        ..color = color
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.color != color || old.stroke != stroke;
}
