// lib/shared/ui/dual_cut_chip.dart
// One of two settings as one chip in two tones with an angled cut
// (developer, 2026-11-14): the option not in use takes just the room its
// words need, in the chip's own tone; the one in use takes the rest, in the
// theme's tint. A tap switches them: the cut slides across and the tones
// fade from one part to the other. Labels are kept short so both fit whole.

import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'package:opentracker/shared/haptics.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/justified_chips.dart' show inkTextWidth;
import 'package:opentracker/shared/ui/segmented_pills.dart';
import 'package:opentracker/shared/ui/split_chip.dart' show kPartGap;
import 'package:opentracker/shared/ui/surfaces.dart';

/// [labels]: (false's, true's), in reading order; [value]: which is in use.
class DualCutChip extends StatelessWidget {
  const DualCutChip({
    super.key,
    required this.labels,
    required this.value,
    required this.onChanged,
    this.height = 50,
    this.radius = 12,
  });

  final (String, String) labels;
  final bool value;
  final ValueChanged<bool> onChanged;
  final double height;
  final double radius;

  /// How far the cut leans: its top and its bottom this far apart.
  static const double slant = 14;

  /// Room each side of a label's words.
  static const double pad = 14;

  static const Duration duration = Duration(milliseconds: 280);

  static const TextStyle style = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final normal = context.raised;
    final tint = SegmentedPills.selectedColor(scheme, normal);
    double need(String s) => inkTextWidth(context, s, style) + 2 * pad + slant / 2 + kPartGap;
    return Semantics(
      button: true,
      toggled: value,
      label: value ? labels.$2 : labels.$1,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.tap(context);
          onChanged(!value);
        },
        child: SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              // The cut's middle, from the start: the first option in use
              // leaves the second just its words' room; the second in use,
              // the first.
              final firstOn = w - need(labels.$2);
              final secondOn = need(labels.$1);
              return TweenAnimationBuilder<double>(
                tween: Tween(end: value ? 1 : 0),
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration,
                curve: Curves.easeInOutCubic,
                builder: (context, t, _) {
                  final cut = lerpDouble(firstOn, secondOn, t)!;
                  final first = Color.lerp(tint, normal, t)!;
                  final second = Color.lerp(normal, tint, t)!;
                  Widget label(String s, double from, double to) => Positioned(
                        left: rtl ? w - to : from,
                        width: to - from,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: InkText(s, maxLines: 1, softWrap: false, style: style.copyWith(color: scheme.onSurface)),
                        ),
                      );
                  return CustomPaint(
                    painter: _CutPainter(cut: cut, rtl: rtl, radius: radius, first: first, second: second),
                    child: Stack(
                      children: [
                        label(labels.$1, 0, cut - slant / 4),
                        label(labels.$2, cut + slant / 4, w),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Two parts of one rounded chip, split by a leaning gap at [cut] (from the
/// start; the start is the right in Persian).
class _CutPainter extends CustomPainter {
  _CutPainter({required this.cut, required this.rtl, required this.radius, required this.first, required this.second});

  final double cut;
  final bool rtl;
  final double radius;
  final Color first;
  final Color second;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    double x(double fromStart) => rtl ? w - fromStart : fromStart;
    const s = DualCutChip.slant / 2, g = kPartGap / 2;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    // The cut leans forward: further on at the top than at the bottom.
    final a = Path()
      ..moveTo(x(0), 0)
      ..lineTo(x(cut + s - g), 0)
      ..lineTo(x(cut - s - g), h)
      ..lineTo(x(0), h)
      ..close();
    final b = Path()
      ..moveTo(x(cut + s + g), 0)
      ..lineTo(x(w), 0)
      ..lineTo(x(w), h)
      ..lineTo(x(cut - s + g), h)
      ..close();
    canvas.drawPath(a, Paint()..color = first);
    canvas.drawPath(b, Paint()..color = second);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CutPainter old) =>
      old.cut != cut || old.rtl != rtl || old.first != first || old.second != second || old.radius != radius;
}
