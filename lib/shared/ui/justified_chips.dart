// lib/shared/ui/justified_chips.dart
// Chips in rows that each fill the whole width, from OpenFinances's Settings
// (its ignore lists and About's artists): a row takes as many chips as fit
// at their own width, then shares what's left equally among them.

import 'package:flutter/material.dart';

/// Text [s] on one line in [style] (merged over the text style here), the
/// way it lays out: measured once per text, style and scale.
double inkTextWidth(BuildContext context, String s, TextStyle style) {
  final full = DefaultTextStyle.of(context).style.merge(style);
  final scaler = MediaQuery.textScalerOf(context);
  final key = (s, full, scaler, Directionality.of(context));
  final known = _widths[key];
  if (known != null) return known;
  final p = TextPainter(
    text: TextSpan(text: s, style: full),
    textDirection: Directionality.of(context),
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final w = p.width;
  p.dispose();
  if (_widths.length > 4000) _widths.clear();
  return _widths[key] = w;
}

final Map<Object, double> _widths = {};

/// Chips in rows that each fill the whole width: a row takes as many chips
/// as fit at their [natural] widths, then shares what's left equally among
/// them (developer, 2026-11-10: an entry tile's chips fill its width). Each
/// chip [i] is built [width] wide; a chip wider than a row gets the row.
class FillRows extends StatelessWidget {
  const FillRows({super.key, required this.natural, required this.builder, this.gap = 8, this.runGap});

  final List<double> natural;
  final Widget Function(int i, double width) builder;

  /// Between chips in a row, and between rows ([runGap], default [gap]).
  final double gap;
  final double? runGap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final max = c.maxWidth;
        final widths = [for (final w in natural) w.clamp(0.0, max).toDouble()];
        // Rows, greedily.
        final rows = <List<int>>[];
        var used = 0.0;
        for (var i = 0; i < widths.length; i++) {
          final need = widths[i] + (rows.isEmpty || rows.last.isEmpty ? 0 : gap);
          if (rows.isEmpty || used + need > max) {
            rows.add([i]);
            used = widths[i];
          } else {
            rows.last.add(i);
            used += need;
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0) SizedBox(height: runGap ?? gap),
              () {
                final row = rows[r];
                final taken = row.fold(0.0, (s, i) => s + widths[i]) + gap * (row.length - 1);
                // (half a pixel spare: rounding never overflows the row)
                final extra = ((max - taken - .5) / row.length).clamp(0.0, double.infinity);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var k = 0; k < row.length; k++) ...[
                      if (k > 0) SizedBox(width: gap),
                      builder(row[k], widths[row[k]] + extra),
                    ],
                  ],
                );
              }(),
            ],
          ],
        );
      },
    );
  }
}

/// Labels as [FillRows] (Settings' lists, About's artists).
class JustifiedChips extends StatelessWidget {
  const JustifiedChips({super.key, required this.labels, required this.builder});

  final List<String> labels;

  /// Chip [i], [width] wide (text centered).
  final Widget Function(int i, double width) builder;

  static const double height = 34;
  static const double pad = 14; // each side of the text
  static const double gap = 8;
  static const textStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) => FillRows(
        natural: [for (final t in labels) inkTextWidth(context, t, textStyle) + 2 * pad + 1],
        builder: builder,
        gap: gap,
      );
}
