// lib/shared/ui/check_cut_chip.dart
// A setting that is on or off, as a cut chip (developer, 2026-11-17: "make
// the on chips that can be shown as on or off become a cut chip with a theme
// colored checkmark if they are on"): a square part that holds the check
// (empty while off) and the label, two tones, square where they meet.

import 'package:flutter/material.dart';

import 'package:opentracker/app/theme.dart';
import 'package:opentracker/shared/ui/icon_picker_page.dart' show TrackerIcon;
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/number_chip.dart';
import 'package:opentracker/shared/ui/split_chip.dart';
import 'package:opentracker/shared/ui/surfaces.dart';

class CheckCutChip extends StatelessWidget {
  const CheckCutChip({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
    this.radius = 12,
    this.squareBottom = false,
    this.squareTop = false,
    this.height = 50,
    this.number,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final double radius;

  /// Another part sits under it (a description's chip) or over it (the
  /// options of a Choice, joined into one column).
  final bool squareBottom, squareTop;

  /// At least this tall; the check's part is a square this wide.
  final double height;

  /// The option's place among its Choice's, at the start of the chip.
  final int? number;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      checked: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SplitChip(
          radius: radius,
          squareBottom: squareBottom,
          squareTop: squareTop,
          parts: [
            Container(
              width: height,
              constraints: BoxConstraints(minHeight: height),
              color: context.raisedBy(3),
              alignment: Alignment.center,
              child: on ? TrackerIcon('check', size: 18, color: context.primaryInk) : null,
            ),
            Expanded(
              child: Container(
                color: context.raised,
                constraints: BoxConstraints(minHeight: height),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                // A label too long for its share takes a second line: text
                // never shrinks or loses its end (developer, 2026-11-08).
                child: () {
                  final text = InkText(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: scheme.onSurface),
                  );
                  final n = number;
                  if (n == null) return text;
                  // The number at the start, the label centered between.
                  return Row(children: [
                    NumberChip(number: n),
                    Expanded(child: text),
                    const SizedBox(width: NumberChip.size),
                  ]);
                }(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
