// lib/pages/statistics/series_text.dart
// How a series reads on Statistics: its name, its amounts, its axis numbers
// and its color.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/module.dart';
import '../../stats/stat_series.dart';
import '../tracker/tracker_text.dart';

/// "All trackers", "Water" (its entries, and the module that is one with them,
/// [namedBy]), "Water · Amount" (developer, 2026-12-01: no "Entries").
String seriesLabel(BuildContext context, StatSeries s) {
  final l = AppLocalizations.of(context)!;
  final r = s.ref;
  if (r == null) return l.statsAllEntries;
  final m = s.module;
  if (s.option case final o?) {
    // The module's name too, where another Choice of the tracker has the option.
    final twice = r.tracker.tree.where((n) => n.module.id != m!.id && n.module.choices.any((c) => c.label == o)).isNotEmpty;
    return '${isolated(r.name)} · ${twice ? '${isolated(valueTitle(r.tracker, m!) ?? moduleName(l, m))} · ' : ''}${isolated(o)}';
  }
  if (m == null || namedBy(r.tracker)?.id == m.id) return isolated(r.name);
  // Each side in its own direction.
  return '${isolated(r.name)} · ${isolated(valueTitle(r.tracker, m) ?? moduleName(l, m))}';
}

/// [v] of [s] in full: a Number with its unit, a Duration in its format, else
/// a plain number.
String seriesAmount(BuildContext context, StatSeries s, double v) {
  final m = s.module;
  if (m != null && s.kind != SeriesKind.count && (m.type == ModuleType.number || m.type == ModuleType.duration)) {
    return isolated(context.goalAmount(m, v));
  }
  // An average has a long tail: two places say enough.
  return context.number(double.parse(v.toStringAsFixed(2)));
}

/// An axis number of [s]: a Duration as its format has it, else up to three
/// digits that count (1.5k, 12.5k).
String seriesAxis(BuildContext context, StatSeries s, double v) {
  final m = s.module;
  if (m != null && m.type == ModuleType.duration) {
    return switch (m.format) {
      GoalUnit.hours => context.digits(shortNumber(v)),
      GoalUnit.minutes => context.digits(shortNumber(v * 60)),
      GoalUnit.hoursMinutes => context.durationClock((v * 60).round()),
    };
  }
  return context.digits(shortNumber(v));
}

/// An axis number: up to three significant digits (1.5k, 12.5k).
String shortNumber(double v) {
  final a = v.abs();
  String trim(double x) {
    final y = x.abs();
    final t = y >= 100 ? x.toStringAsFixed(0) : (y >= 10 ? x.toStringAsFixed(1) : x.toStringAsFixed(2));
    return t.contains('.') ? t.replaceFirst(RegExp(r'\.?0+$'), '') : t;
  }

  if (a >= 1e6) return '${trim(v / 1e6)}M';
  if (a >= 1e3) return '${trim(v / 1e3)}k';
  return trim(v);
}

/// [s]'s own color: its tracker's, the theme's for every entry.
Color seriesColor(BuildContext context, StatSeries s) {
  final r = s.ref;
  return r == null ? Theme.of(context).colorScheme.primary : Color(r.tracker.colorValue);
}

/// How far apart two colors look (a weighted distance in RGB, 0 to about 765).
double colorDistance(Color a, Color b) {
  final red = (a.r + b.r) * 255 / 2;
  final dr = (a.r - b.r) * 255, dg = (a.g - b.g) * 255, db = (a.b - b.b) * 255;
  return math.sqrt((2 + red / 256) * dr * dr + 4 * dg * dg + (2 + (255 - red) / 256) * db * db);
}

/// Two colors this far apart or further are told apart.
const double kColorsApart = 110;

/// How far a series' color stands from what it's drawn on, at least.
const double _kVisible = 1.8;

/// The colors series of [own] colors are drawn in together on [surface]: each
/// its own (developer, 2026-11-30: "the tracker's own color as much as
/// possible"). One too close to a series before it (two modules of a tracker,
/// two trackers of one color) takes a lighter or darker shade of its own; one
/// that wouldn't show on the surface is shaded until it does.
List<Color> distinctColors(List<Color> own, Color surface) {
  final out = <Color>[];
  double room(Color c) => out.fold<double>(double.infinity, (m, o) => math.min(m, colorDistance(c, o)));
  for (final base in own) {
    final shown = readableOn(base, surface, minContrast: _kVisible);
    if (room(shown) >= kColorsApart) {
      out.add(shown);
      continue;
    }
    final hsl = HSLColor.fromColor(shown);
    // Its lightnesses, the nearest to its own first; then paler ones, for a
    // color that runs out of those.
    final lightnesses = [for (var i = 3; i <= 24; i++) i / 25]
      ..sort((x, y) => (x - hsl.lightness).abs().compareTo((y - hsl.lightness).abs()));
    var best = shown;
    for (final c in [
      for (final saturation in const [1.0, .35])
        for (final lightness in lightnesses)
          hsl.withSaturation(hsl.saturation * saturation).withLightness(lightness).toColor(),
    ]) {
      if (contrastOf(c, surface) < _kVisible || room(c) <= room(best)) continue;
      best = c;
      if (room(best) >= kColorsApart) break;
    }
    out.add(best);
  }
  return out;
}

/// The colors of [series] on a chart, in their order.
List<Color> seriesColors(BuildContext context, List<StatSeries> series) =>
    distinctColors([for (final s in series) seriesColor(context, s)], Theme.of(context).colorScheme.surface);
