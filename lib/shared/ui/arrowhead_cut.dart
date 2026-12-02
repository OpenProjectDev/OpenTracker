// lib/shared/ui/arrowhead_cut.dart
// The arrowhead-shaped cut: a band shaped like an arrowhead, cut out of a
// tile's background so what lies behind the tile shows through it. Between
// two parts of a chip it runs the chip's full height ([ArrowCutChip]); on a
// tile it stands where an arrow would (developer, 2026-11-16: "instead of
// using chevrons in the calendar part just add cuts to the backgrounds in the
// shape of arrow heads where the chevrons are").

import 'package:flutter/material.dart';

/// The cut's band, [gap] wide along the way it points: its middle line runs
/// from the back, [depth] behind [tip], to [tip] and back again, its two
/// ends [span] apart across. [pointing] is on the canvas (left / right
/// already resolved for the reading's direction).
Path arrowheadCut({
  required Offset tip,
  required AxisDirection pointing,
  required double depth,
  required double span,
  required double gap,
}) {
  final g = gap / 2, s = span / 2;
  // u: along the way it points (0 at the tip), v: across it.
  Offset at(double u, double v) => switch (pointing) {
        AxisDirection.right => tip + Offset(u, v),
        AxisDirection.left => tip + Offset(-u, v),
        AxisDirection.down => tip + Offset(v, u),
        AxisDirection.up => tip + Offset(v, -u),
      };
  final points = [
    at(-depth - g, -s),
    at(-g, 0),
    at(-depth - g, s),
    at(-depth + g, s),
    at(g, 0),
    at(-depth + g, -s),
  ];
  return Path()..addPolygon(points, true);
}

/// One arrowhead cut on a tile: centered [offset] from [anchor] (a point of
/// the tile), pointing [pointing]; [faded]: the arrow can't be used now, so
/// the cut is faint (as a disabled arrow was drawn at 0.3).
@immutable
class ArrowheadHole {
  const ArrowheadHole({
    required this.anchor,
    this.offset = Offset.zero,
    required this.pointing,
    this.span = 0,
    required this.depth,
    this.gap = kArrowheadGap,
    this.faded = false,
    this.fullSpan = false,
  });

  final Alignment anchor;
  final Offset offset;
  final AxisDirection pointing;
  final double span, depth, gap;
  final bool faded;

  /// Its ends reach the tile's edges across the way it points (the tile's
  /// height for a cut that points sideways, its width for one that points
  /// up or down), [span] ignored: edge to edge (developer, 2026-11-17).
  final bool fullSpan;

  /// Its band on a tile of [size], the band's box centered on its place.
  Path pathIn(Size size) {
    final center = anchor.alongSize(size) + offset;
    // The band reaches [gap] / 2 past the tip and as far behind the back:
    // its box's middle is [depth] / 2 behind the tip.
    final half = depth / 2;
    final tip = center +
        switch (pointing) {
          AxisDirection.right => Offset(half, 0),
          AxisDirection.left => Offset(-half, 0),
          AxisDirection.down => Offset(0, half),
          AxisDirection.up => Offset(0, -half),
        };
    final across = !fullSpan
        ? span
        : (pointing == AxisDirection.left || pointing == AxisDirection.right ? size.height : size.width);
    return arrowheadCut(tip: tip, pointing: pointing, depth: depth, span: across, gap: gap);
  }

  @override
  bool operator ==(Object other) =>
      other is ArrowheadHole &&
      other.anchor == anchor &&
      other.offset == offset &&
      other.pointing == pointing &&
      other.span == span &&
      other.depth == depth &&
      other.gap == gap &&
      other.faded == faded &&
      other.fullSpan == fullSpan;

  @override
  int get hashCode => Object.hash(anchor, offset, pointing, span, depth, gap, faded, fullSpan);
}

/// The band's width along the way it points, for a cut on a tile: across
/// the arms it comes to about 1.8, as [ArrowCutChip]'s cut does.
const double kArrowheadGap = 3;

/// A tile's background in [color] with [holes] cut out of it: what is
/// behind the tile shows through them. [radius]: its corners.
class ArrowCutTilePainter extends CustomPainter {
  const ArrowCutTilePainter({required this.color, required this.holes, this.radius = BorderRadius.zero});

  final Color color;
  final BorderRadius radius;
  final List<ArrowheadHole> holes;

  @override
  void paint(Canvas canvas, Size size) {
    final tile = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(radius.toRRect(Offset.zero & size));
    for (final h in holes) {
      tile.addPath(h.pathIn(size), Offset.zero);
    }
    canvas.drawPath(tile, Paint()..color = color);
    // A faded cut: mostly filled back in.
    for (final h in holes) {
      if (h.faded) {
        canvas.drawPath(h.pathIn(size), Paint()..color = color.withValues(alpha: color.a * .7));
      }
    }
  }

  @override
  bool shouldRepaint(ArrowCutTilePainter old) =>
      old.color != color || old.radius != radius || !_sameHoles(old.holes, holes);

  static bool _sameHoles(List<ArrowheadHole> a, List<ArrowheadHole> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
