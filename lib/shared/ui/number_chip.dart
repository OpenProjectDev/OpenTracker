// lib/shared/ui/number_chip.dart
// A simple number on a small rounded square (a squircle): an option's place
// among a Choice's options, at the start of its chip in the entry sheet and,
// when more than one option is picked, in its view on a tile (developer,
// 2026-11-17).

import 'package:flutter/material.dart';

import 'package:opentracker/shared/calendar_text.dart' show isFaUi, uiDigits;
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/surfaces.dart';

class NumberChip extends StatelessWidget {
  const NumberChip({super.key, required this.number, this.tone = 3});

  final int number;

  /// How many steps above its surface it sits (`raisedBy`).
  final double tone;

  static const double size = 22;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: context.raisedBy(tone), borderRadius: BorderRadius.circular(7)),
        child: InkText(
          uiDigits('$number', isFaUi(context)),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
        ),
      );
}
