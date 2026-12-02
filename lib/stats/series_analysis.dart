// What Statistics says about a series beyond its amounts (developer,
// 2026-11-30): the days that weigh in an average, a span against the one
// before, and its patterns (weekdays, time of day, gaps). Plain numbers only
// (P3).

import '../aggregation/tracker_ref.dart';
import '../models/period.dart';
import 'stat_series.dart';

DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

/// A span for each day from [first] to [last], both included.
List<(DateTime, DateTime)> daySpans(DateTime first, DateTime last) => [
      for (var d = _date(first); !d.isAfter(last); d = addDays(d, 1)) (d, addDays(d, 1)),
    ];

/// The days from [first] to [last] that weigh in an average of [s], each with
/// its amount. A count's every day does, a day with nothing being 0. An
/// amount's (a sleep, a water) only the days it was recorded on: a day without
/// one wasn't necessarily a day of none. A reading's only the days with one.
Map<DateTime, double> averagedDays(
    StatSeries s, List<TrackerRef> refs, DateTime first, DateTime last, DateTime now) {
  final days = daySpans(first, last);
  if (days.isEmpty) return const {};
  final values = seriesValues(s, refs, days, now: now);
  if (s.kind == SeriesKind.count) return {for (var i = 0; i < days.length; i++) days[i].$1: values[i] ?? 0};
  // An amount recorded as 0 holds nothing to draw, but it was recorded.
  final recorded = s.kind == SeriesKind.sum
      ? {for (final c in countedBy(s, refs, now: now)) _date(c.at)}
      : const <DateTime>{};
  return {
    for (var i = 0; i < days.length; i++)
      if (values[i] != null || recorded.contains(days[i].$1)) days[i].$1: values[i] ?? 0,
  };
}

/// The first day [s] counts anything on (null: never).
DateTime? seriesFirstDay(StatSeries s, List<TrackerRef> refs, {DateTime? now}) {
  final reach = seriesReach([s], refs, now: now);
  return reach == null ? null : _date(reach.$1);
}

/// The span holding [day] and the one before it. While it is still going (it
/// holds [today] and is longer than a day) and amounts are totals ([sameDays]),
/// the one before is taken only as far as the same day: [soFar].
({(DateTime, DateTime) current, (DateTime, DateTime) before, bool soFar}) comparedSpans(
    StatSpan span, DateTime day, DateTime today,
    {bool sameDays = true}) {
  final current = spanBounds(span, day);
  var before = spanBounds(span, addDays(current.$1, -1));
  final going = !today.isBefore(current.$1) && today.isBefore(current.$2);
  final soFar = sameDays && going && span != StatSpan.day;
  if (soFar) {
    final end = addDays(before.$1, daysBetween(current.$1, today) + 1);
    if (end.isBefore(before.$2)) before = (before.$1, end);
  }
  return (current: current, before: before, soFar: soFar);
}

/// How far back patterns and relations look.
const int kPatternDays = 90;

/// [s] on each weekday (Monday first, as [DateTime.weekday]), over the last
/// [days] whole days it was in use (null: every one): its average on such a day
/// ([averagedDays]; null: none).
List<double?> weekdayPattern(StatSeries s, List<TrackerRef> refs, {DateTime? now, int? days = kPatternDays}) {
  final at = now ?? DateTime.now();
  final today = _date(at);
  final first = seriesFirstDay(s, refs, now: at);
  if (first == null || !first.isBefore(today)) return List.filled(7, null);
  var from = days == null ? first : addDays(today, -days);
  if (from.isBefore(first)) from = first;
  final values = averagedDays(s, refs, from, addDays(today, -1), at);
  final sums = List<double>.filled(7, 0);
  final counts = List<int>.filled(7, 0);
  for (var d = from; d.isBefore(today); d = addDays(d, 1)) {
    final v = values[d];
    if (v == null) continue;
    sums[d.weekday - 1] += v;
    counts[d.weekday - 1]++;
  }
  return [for (var i = 0; i < 7; i++) counts[i] == 0 ? null : sums[i] / counts[i]];
}

/// Whether [m] is a Duration with a start of its own (not one an option holds).
bool _ownStart(StatSeries s) {
  final m = s.module;
  return m != null && m.isDuration && !s.ref!.tracker.isNested(m.id);
}

/// Whether [s]'s entries hold a time of day: its tracker keeps one, or it is a
/// Duration with a start of its own.
bool seriesHasTimes(StatSeries s, List<TrackerRef> refs) =>
    _ownStart(s) || (s.ref == null ? refs : [s.ref!]).any((r) => r.tracker.withTime);

/// How many of [s]'s entries began in each hour of the day (0 to 23) over the
/// last [days] days (null: ever).
List<int> hourPattern(StatSeries s, List<TrackerRef> refs, {DateTime? now, int? days = kPatternDays}) {
  final at = now ?? DateTime.now();
  final from = days == null ? null : addDays(_date(at), -days);
  final hours = List<int>.filled(24, 0);
  final own = _ownStart(s);
  for (final c in countedBy(s, refs, now: at)) {
    if (!own && !c.tracker.withTime) continue;
    // A start only a length placed isn't a time of day anyone recorded.
    if (own && !c.entry.chosenEnds(s.module!).start) continue;
    // A Duration's own start, else the entry's own time.
    final start = own ? c.entry.spanOf(s.module!).startDateTime : c.entry.moment(onEnd: false);
    if (from != null && start.isBefore(from) || start.isAfter(at)) continue;
    hours[start.hour]++;
  }
  return hours;
}

/// When [s] last counted something, and how far apart its days are: the usual
/// (middle) gap and the longest, in days (null: fewer than two days).
typedef Gaps = ({DateTime last, int? usual, int? longest});

/// Over the last [days] days up to now (null: everything). Null: nothing
/// there.
Gaps? gapPattern(StatSeries s, List<TrackerRef> refs, {DateTime? now, int? days}) {
  final at = now ?? DateTime.now();
  final from = days == null ? null : addDays(_date(at), -days);
  DateTime? last;
  final held = <DateTime>{};
  for (final c in countedBy(s, refs, now: at)) {
    if (c.at.isAfter(at) || from != null && c.at.isBefore(from)) continue;
    held.add(_date(c.at));
    if (last == null || c.at.isAfter(last)) last = c.at;
  }
  if (last == null) return null;
  final sorted = held.toList()..sort();
  final gaps = [for (var i = 1; i < sorted.length; i++) daysBetween(sorted[i - 1], sorted[i])]..sort();
  return (
    last: last,
    usual: gaps.isEmpty ? null : gaps[(gaps.length - 1) ~/ 2],
    longest: gaps.isEmpty ? null : gaps.last,
  );
}
