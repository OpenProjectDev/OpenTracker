// Relation checks between picked series (developer, 2026-11-30: "next day, with
// and without, and the like"; two to four picked): the first is what's
// measured, each other one splits its days. Over whole days only (today isn't
// over yet).

import '../aggregation/tracker_ref.dart';
import '../models/period.dart';
import 'correlation.dart';
import 'series_analysis.dart';
import 'stat_series.dart';

/// The measured series' average over some days (null: no such day).
typedef Group = ({double? average, int days});

/// Its days split in two: [on] (with the other, or the other higher than its
/// middle) and [off] (without it, or lower).
typedef Sides = ({Group on, Group off});

/// How the measured series goes with [other] (null: with all of the others
/// together, against none of them): the same day and the day after, and
/// Pearson's r for each (null: too few days, or one never varies).
typedef RelationCheck = ({
  StatSeries? other,
  Sides same,
  Sides next,
  double? rSame,
  double? rNext,
});

/// [subject] against each of [others], then against all of them together when
/// there are several, over the last [days] whole days (null: every one) from
/// the day both had started.
///
/// A count or an amount splits days into with and without it. A reading (a
/// weight) splits the days that have one into higher and lower than its middle
/// value. The averages and r take the days that weigh in an average
/// ([averagedDays]): every day of a count, only the recorded ones of the rest.
List<RelationCheck> relationChecks(StatSeries subject, List<StatSeries> others, List<TrackerRef> refs,
    {DateTime? now, int? days = kPatternDays}) {
  final at = now ?? DateTime.now();
  final today = DateTime(at.year, at.month, at.day);
  final yesterday = addDays(today, -1);
  // Where the frame begins: that far back, or the first thing any of them
  // holds.
  var from = days == null ? yesterday : addDays(today, -days);
  if (days == null) {
    for (final s in [subject, ...others]) {
      final first = seriesFirstDay(s, refs, now: at);
      if (first != null && first.isBefore(from)) from = first;
    }
  }
  final spans = daySpans(from, yesterday);
  final n = spans.length;

  // Where a series begins among the days: its tracker's creation or its first
  // entry, whichever is earlier (a backdated entry counts).
  int startOf(StatSeries s) {
    var first = seriesFirstDay(s, refs, now: at);
    final created = s.ref?.createdAt;
    if (created != null && (first == null || created.isBefore(first))) first = created;
    if (first == null) return n;
    final i = daysBetween(spans.first.$1, first);
    return i < 0 ? 0 : (i > n ? n : i);
  }

  // Each day's value (null: unknown, an amount's or a reading's day without).
  List<double?> valuesOf(StatSeries s) {
    final known = averagedDays(s, refs, spans.first.$1, spans.last.$1, at);
    return [for (final (day, _) in spans) known[day]];
  }

  // Whether each day is on [s]'s side (null: unknown).
  List<bool?> sidesOf(StatSeries s, List<double?> values, int start) {
    if (s.kind != SeriesKind.measure) return [for (final v in values) v != null && v > 0];
    final there = [for (final v in values.skip(start)) ?v]..sort();
    if (there.isEmpty) return List.filled(values.length, null);
    final middle = there[(there.length - 1) ~/ 2];
    // Nothing above the middle (most days are the highest value): the middle
    // counts as higher.
    final above = there.last > middle;
    return [for (final v in values) v == null ? null : (above ? v > middle : v >= middle)];
  }

  final measured = valuesOf(subject);
  final own = startOf(subject);

  Sides split(List<bool?> side, int start, int shift) {
    final on = <double>[], off = <double>[];
    for (var d = start; d + shift < n; d++) {
      final y = measured[d + shift];
      final s = side[d];
      if (y == null || s == null) continue;
      (s ? on : off).add(y);
    }
    Group group(List<double> v) =>
        (average: v.isEmpty ? null : v.fold<double>(0, (a, b) => a + b) / v.length, days: v.length);
    return (on: group(on), off: group(off));
  }

  double? r(List<double?> other, int start, int shift) {
    final x = <double>[], y = <double>[];
    for (var d = start; d + shift < n; d++) {
      final a = other[d], b = measured[d + shift];
      if (a == null || b == null) continue;
      x.add(a);
      y.add(b);
    }
    return x.length < 2 ? null : pearsonCorrelation(x, y);
  }

  final out = <RelationCheck>[];
  final sides = <List<bool?>>[];
  var latest = own;
  for (final other in others) {
    final values = valuesOf(other);
    final begins = startOf(other);
    final start = begins > own ? begins : own;
    if (start > latest) latest = start;
    final side = sidesOf(other, values, start);
    sides.add(side);
    out.add((
      other: other,
      same: split(side, start, 0),
      next: split(side, start, 1),
      rSame: r(values, start, 0),
      rNext: r(values, start, 1),
    ));
  }
  if (others.length > 1) {
    // True: every one on; false: every one off; else the day counts in neither.
    final all = [
      for (var d = 0; d < n; d++)
        sides.every((s) => s[d] == true) ? true : (sides.every((s) => s[d] == false) ? false : null),
    ];
    out.add((
      other: null,
      same: split(all, latest, 0),
      next: split(all, latest, 1),
      rSame: null,
      rNext: null,
    ));
  }
  return out;
}
