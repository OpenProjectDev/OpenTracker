// lib/shared/ui/split_chip.dart
// A chip in parts (the owner, 2026-10-27): its parts a little apart, square
// where they meet and round only at the chip's own ends, so they read as
// parts of one chip, everywhere in the app. Progress bars aren't chips:
// their segments stand apart, each with rounded corners.

import 'package:flutter/material.dart';

/// The gap between a chip's parts.
const double kPartGap = 2;

/// Corners of [radius], or, with [squareBottom], round only on top: a part
/// with another part of its chip [kPartGap] below it (an entry sheet's
/// module over its description).
BorderRadius chipCorners(double radius, {bool squareBottom = false, bool squareTop = false}) => squareTop
    ? (squareBottom
        ? BorderRadius.zero
        : BorderRadius.vertical(bottom: Radius.circular(radius)))
    : (squareBottom
        ? BorderRadius.vertical(top: Radius.circular(radius))
        : BorderRadius.circular(radius));

/// [parts] side by side (each paints its own tone; sized by the caller:
/// Expanded, a width), [kPartGap] apart; the chip's outer corners round
/// ([radius]), the ones where parts meet square. Each part as tall as the
/// tallest, or [height].
class SplitChip extends StatelessWidget {
  const SplitChip({
    super.key,
    required this.parts,
    this.radius = 12,
    this.height,
    this.squareBottom = false,
    this.squareTop = false,
  });

  final List<Widget> parts;
  final double radius;
  final double? height;

  /// Square at the bottom: another part of the chip sits under it.
  final bool squareBottom;

  /// Square at the top: another part of the chip sits above it (a column of
  /// chips joined, an entry tile's nested values).
  final bool squareTop;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const SizedBox(width: kPartGap),
          parts[i],
        ],
      ],
    );
    return ClipRRect(
      borderRadius: chipCorners(radius, squareBottom: squareBottom, squareTop: squareTop),
      child: height == null
          ? IntrinsicHeight(child: row)
          : SizedBox(height: height, child: row),
    );
  }
}
