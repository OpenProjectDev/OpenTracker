// lib/pages/statistics/series_dropdown.dart
// Statistics' picker of a series (developer, 2026-11-30: each item's icon and
// color, "like OpenFinances's category dropdown"): the button in the picked
// series' color with its tracker's icon, and each row of the menu in its own.
// No chevron; where the pick can be put back, a reset stands at the button's
// end (developer, 2026-12-01).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart' show onColor;
import '../../l10n/generated/app_localizations.dart';
import '../../shared/haptics.dart';
import '../../shared/ui/app_icons.dart';
import '../../shared/ui/icon_picker_page.dart' show TrackerIcon;
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/joined_menu.dart';
import '../../shared/ui/surfaces.dart';
import '../../stats/stat_series.dart';
import 'series_text.dart';

/// A row's height: room for a name on two lines, more in large text.
double seriesRowHeight(BuildContext context) =>
    math.max(48, MediaQuery.textScalerOf(context).scale(13) * 2.3 + 12);

class SeriesDropdown extends StatelessWidget {
  const SeriesDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.color,
    this.onReset,
  });

  /// The picked series (null: none yet, the button offers to add one).
  final StatSeries? value;

  /// What can be picked.
  final List<StatSeries> options;

  /// A series picked.
  final ValueChanged<StatSeries> onChanged;

  /// The button's color where a chart draws the series in a shade of its own.
  final Color? color;

  /// The button's reset: the pick taken out, or put back to what it was to
  /// begin with (null: nothing to put back).
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final here = value;
    final others = [
      for (final s in options)
        if (s.id != here?.id) s,
    ];
    final height = seriesRowHeight(context);
    final style = Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, fontWeight: FontWeight.w600, height: 1.15);

    // The tracker's icon at the start, the name in the middle, and as much
    // room at the end (the reset's on the button).
    Widget face(StatSeries? s, String text, Color ink, {Widget? end}) => Row(
          children: [
            const SizedBox(width: 12),
            SizedBox(
              width: 20,
              child: s?.ref == null ? null : TrackerIcon(s!.ref!.tracker.iconName, size: 18, color: ink),
            ),
            const SizedBox(width: 8),
            Expanded(child: InkText(text, maxLines: 2, textAlign: TextAlign.center, style: style.copyWith(color: ink))),
            SizedBox(width: 40, height: height, child: end),
          ],
        );

    Widget row(Color bg, Widget child, VoidCallback tap) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: Container(height: height, color: bg, child: child),
        );

    final fill = here == null ? context.raised : color ?? seriesColor(context, here);
    final ink = here == null ? scheme.onSurface : onColor(fill);
    return JoinedMenu(
      rowCount: others.length,
      rowHeight: height,
      background: context.raisedBy(2),
      rows: (close) => [
        for (final s in others)
          row(seriesColor(context, s), face(s, seriesLabel(context, s), onColor(seriesColor(context, s))), () {
            close();
            onChanged(s);
          }),
      ],
      button: (context, radius, toggle) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: toggle,
        child: Container(
          height: height,
          decoration: BoxDecoration(color: fill, borderRadius: radius),
          child: face(
            here,
            here == null ? l.statsAddData : seriesLabel(context, here),
            ink,
            end: onReset == null
                ? null
                : Semantics(
                    button: true,
                    label: l.statsReset,
                    child: GestureDetector(
                      key: const ValueKey('seriesReset'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        Haptics.tap(context);
                        onReset!();
                      },
                      child: Center(child: ImageIcon(AppIcons.undo, size: 17, color: ink)),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// A series' mark in a table: its tracker's icon in [color], a dot for every
/// entry.
class SeriesMark extends StatelessWidget {
  const SeriesMark(this.series, {super.key, required this.color});

  final StatSeries series;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        label: seriesLabel(context, series),
        child: SizedBox.square(
          dimension: 18,
          child: series.ref == null
              ? Center(
                  child: Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)))
              : TrackerIcon(series.ref!.tracker.iconName, size: 18, color: color),
        ),
      );
}
