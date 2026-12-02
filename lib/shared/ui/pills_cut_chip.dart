// lib/shared/ui/pills_cut_chip.dart
// A one-of-a-few choice with its name: the name on its own rounded tile, then
// its pills on their own track, 8 apart ("Target | None Yes No" in the
// tracker editor, "Durations | hh mm hh:mm" in Settings). Not a cut chip any
// more (developer, 2026-11-14: a row with a sliding highlight inside it is
// never a cut chip: it didn't look good). The class keeps its name.

import 'package:flutter/material.dart';

import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/segmented_pills.dart';
import 'package:opentracker/shared/ui/surfaces.dart';

class PillsCutChip<T> extends StatelessWidget {
  const PillsCutChip({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.radius = 12,
    this.height = 50,
    this.verticalPadding = 15,
  });

  final String label;
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final double radius;

  /// Null: as tall as its pills.
  final double? height;
  final double verticalPadding;

  /// Between the name's tile and the pills' track.
  static const double gap = 8;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(radius)),
          child: InkText(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(width: gap),
        Expanded(
          child: SegmentedPills<T>(
            radius: radius,
            verticalPadding: verticalPadding,
            options: options,
            selected: selected,
            onChanged: onChanged,
          ),
        ),
      ],
    );
    return height == null ? IntrinsicHeight(child: row) : SizedBox(height: height, child: row);
  }
}
