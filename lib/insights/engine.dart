import 'dart:math' as math;

import '../models/period.dart';
import 'insight_def.dart';

/// Reserved `sourceFieldId` meaning "the entry's own primary amount": the
/// number the tracker is driven by (its primary number module).
const String kAmountField = '_amount';

/// Reserved `timeFieldId` for circularTime: the time of day the entry ends.
/// Null means the time it starts.
const String kEndTime = '_end';

/// A tracker-agnostic view of one entry, built in
/// lib/aggregation/entry_views.dart.
class EntryView {
  const EntryView({
    required this.id,
    required this.start,
    this.end,
    this.running = false,
    this.onEnd = false,
    this.amount,
    this.fields = const {},
    this.note,
    this.paused = Duration.zero,
  });

  final String id;

  /// How long a timer was paused between [start] and [end]: not part of its
  /// length.
  final Duration paused;
  final DateTime start;
  final DateTime? end; // timed entries that have ended; null otherwise
  final bool running;

  /// The tracker counts an entry whole on the day it ends (sleep belongs to
  /// the day you wake up), not split by overlap.
  final bool onEnd;
  final double? amount; // the tracker's primary amount for this entry, if any
  final Map<String, Object?> fields;
  final String? note;

  /// The moment the entry belongs to, for buckets and days: its end when
  /// [onEnd] and it has ended, otherwise its start.
  DateTime get moment => (onEnd && end != null) ? end! : start;

  /// When this entry "happened" for since-last purposes: a finished entry's
  /// end, otherwise its start.
  DateTime get lastMoment => end ?? start;
}

class BucketValue {
  const BucketValue({required this.start, required this.end, required this.value, required this.count});

  final DateTime start;
  final DateTime end;
  final double? value; // null = no data in this bucket (not zero)
  final int count;
}

class CircularResult {
  const CircularResult({required this.meanMinutes, required this.sdMinutes, required this.n});

  final double meanMinutes; // 0..1440
  final double sdMinutes;
  final int n;
}

class DayPoint {
  const DayPoint(this.day, this.value);

  final DateTime day;
  final double value;
}

class RatioResult {
  const RatioResult({required this.overall, required this.matching, required this.total, required this.byGroup});

  final double? overall; // 0..1
  final int matching;
  final int total;
  final Map<String, double> byGroup;
}

// ---------------------------------------------------------------- buckets

(DateTime, DateTime) bucketBounds(DateTime date, Bucket bucket) {
  final unit = switch (bucket) {
    Bucket.day => PeriodUnit.day,
    Bucket.week => PeriodUnit.week,
    Bucket.month => PeriodUnit.month,
  };
  return calendarPeriodBounds(date: date, unit: unit, length: 1, customAnchor: date);
}

// ---------------------------------------------------------------- filtering & values

/// A value as the labels it holds: a Choice saves a list of picks (the
/// second model), anything else is one value.
List<Object> _values(Object? v) => v == null ? const [] : (v is List ? [for (final x in v) ?x] : [v]);

/// An entry passes a filter when any value it holds for the field is one of
/// the filter's.
bool _passes(EntryView e, List<InsightFilter> filters) {
  for (final f in filters) {
    if (!_values(e.fields[f.fieldId]).any(f.anyOf.contains)) return false;
  }
  return true;
}

List<EntryView> applyFilters(Iterable<EntryView> entries, List<InsightFilter> filters) =>
    entries.where((e) => _passes(e, filters)).toList();

double _hours(Duration d) => d.inMicroseconds / Duration.microsecondsPerHour;

/// The entry's numeric value under [d]'s source, or null if it has none.
/// Duration is the entry's length in hours, and for a running timer counts up to [now].
double? sourceValue(EntryView e, InsightDef d, DateTime now) {
  switch (d.sourceKind) {
    case SourceKind.count:
      return 1;
    case SourceKind.duration:
      final end = e.end ?? (e.running ? now : null);
      if (end == null) return null;
      final d = end.difference(e.start) - e.paused;
      return _hours(d.isNegative ? Duration.zero : d);
    case SourceKind.field:
      if (d.sourceFieldId == kAmountField) return e.amount;
      final v = e.fields[d.sourceFieldId];
      return v is num ? v.toDouble() : null;
    case SourceKind.ordinal:
      // Several picks score their sum.
      final scores = [for (final v in _values(e.fields[d.sourceFieldId])) ?d.ordinal[v.toString()]];
      return scores.isEmpty ? null : scores.fold<double>(0, (a, b) => a + b);
    case SourceKind.product:
      final a = e.fields[d.sourceFieldId];
      final b = e.fields[d.secondFieldId];
      return (a is num && b is num) ? a.toDouble() * b.toDouble() : null;
  }
}

double? _aggregate(Agg agg, List<double> values) {
  if (agg == Agg.count || agg == Agg.days) return values.length.toDouble();
  if (values.isEmpty) return agg == Agg.sum ? 0 : null;
  switch (agg) {
    case Agg.sum:
      return values.fold<double>(0, (a, b) => a + b);
    case Agg.avg:
      return values.fold<double>(0, (a, b) => a + b) / values.length;
    case Agg.min:
      return values.reduce(math.min);
    case Agg.max:
      return values.reduce(math.max);
    case Agg.count:
    case Agg.days:
      return values.length.toDouble();
  }
}

/// An entry's hours in [start, end): the whole of it in the bucket that holds
/// its start, or with [EntryView.onEnd] its end (a running one: up to now,
/// in the bucket that holds now); never split across days (developer,
/// 2026-11-14).
double _overlapHours(EntryView e, DateTime start, DateTime end, DateTime now) {
  final eEnd = e.end ?? (e.running ? now : e.start);
  final whole = eEnd.difference(e.start);
  // A paused timer's length is less than its span: each part of the span
  // counts that share of it.
  final active = whole <= Duration.zero || e.paused <= Duration.zero
      ? 1.0
      : ((whole - e.paused).inMicroseconds / whole.inMicroseconds).clamp(0.0, 1.0);
  final at = e.onEnd ? eEnd : e.start;
  final inside = !at.isBefore(start) && at.isBefore(end);
  return (!inside || whole.isNegative) ? 0 : _hours(whole) * active;
}

// ---------------------------------------------------------------- series

/// The last [buckets] buckets ending with the one containing [now], oldest first.
List<(DateTime, DateTime)> lastBuckets(Bucket bucket, DateTime now, int buckets) {
  final out = <(DateTime, DateTime)>[];
  var b = bucketBounds(now, bucket);
  out.add(b);
  for (var i = 1; i < buckets; i++) {
    b = bucketBounds(addDays(b.$1, -1), bucket);
    out.add(b);
  }
  return out.reversed.toList();
}

BucketValue _bucketValue(List<EntryView> entries, InsightDef d, DateTime bs, DateTime be, DateTime now) {
  if (d.sourceKind == SourceKind.duration && d.agg == Agg.sum) {
    var total = 0.0;
    var n = 0;
    for (final e in entries) {
      final o = _overlapHours(e, bs, be, now);
      if (o > 0) {
        total += o;
        n++;
      }
    }
    return BucketValue(start: bs, end: be, value: total, count: n);
  }
  final inBucket = entries.where((e) => !e.moment.isBefore(bs) && e.moment.isBefore(be)).toList();
  if (d.agg == Agg.days) {
    final days = {for (final e in inBucket) dateOnly(e.moment)};
    return BucketValue(start: bs, end: be, value: days.length.toDouble(), count: inBucket.length);
  }
  final values = <double>[];
  for (final e in inBucket) {
    final v = sourceValue(e, d, now);
    if (v != null) values.add(v);
  }
  return BucketValue(start: bs, end: be, value: _aggregate(d.agg, values), count: inBucket.length);
}

/// One value per bucket: the count, or the sum/avg/min/max of the source.
List<BucketValue> bucketSeries(List<EntryView> all, InsightDef d, DateTime now, {int buckets = 14}) {
  final entries = applyFilters(all, d.filters);
  return [for (final (bs, be) in lastBuckets(d.bucket, now, buckets)) _bucketValue(entries, d, bs, be, now)];
}

/// The groups an entry falls in: one per value it holds for the field (each
/// of a Choice's picks), or the no-value group.
List<String> _groupKeys(EntryView e, String fieldId) {
  final keys = [
    for (final v in _values(e.fields[fieldId]))
      if (v.toString().trim() case final s when s.isNotEmpty) s,
  ];
  return keys.isEmpty ? const ['—'] : keys;
}

/// [bucketSeries] split by the values of [InsightDef.groupFieldId].
Map<String, List<BucketValue>> groupSeries(List<EntryView> all, InsightDef d, DateTime now, {int buckets = 14}) {
  final entries = applyFilters(all, d.filters);
  final gid = d.groupFieldId;
  if (gid == null) return {};
  final groups = <String, List<EntryView>>{};
  for (final e in entries) {
    for (final k in _groupKeys(e, gid)) {
      groups.putIfAbsent(k, () => []).add(e);
    }
  }
  final windows = lastBuckets(d.bucket, now, buckets);
  return {
    for (final g in groups.entries)
      g.key: [for (final (bs, be) in windows) _bucketValue(g.value, d, bs, be, now)],
  };
}

// ---------------------------------------------------------------- since / last

EntryView? latestEntry(List<EntryView> all, List<InsightFilter> filters) {
  EntryView? best;
  for (final e in applyFilters(all, filters)) {
    if (best == null || e.lastMoment.isAfter(best.lastMoment) || e.running) best = e;
  }
  return best;
}

/// Time since the most recent matching entry finished (zero while one is running).
Duration? sinceLast(List<EntryView> all, List<InsightFilter> filters, DateTime now) {
  final e = latestEntry(all, filters);
  if (e == null) return null;
  if (e.running) return Duration.zero;
  final d = now.difference(e.lastMoment);
  return d.isNegative ? Duration.zero : d;
}

// ---------------------------------------------------------------- time of day

/// Entry counts by hour of day (24 bins), by start time.
List<int> timeOfDayHistogram(List<EntryView> all, List<InsightFilter> filters) {
  final bins = List<int>.filled(24, 0);
  for (final e in applyFilters(all, filters)) {
    bins[e.start.hour]++;
  }
  return bins;
}

/// Mean of a value per hour of day (e.g. average dB by hour), null for empty hours.
List<double?> hourlyAverage(List<EntryView> all, InsightDef d, DateTime now) {
  final sums = List<double>.filled(24, 0);
  final counts = List<int>.filled(24, 0);
  for (final e in applyFilters(all, d.filters)) {
    final v = sourceValue(e, d, now);
    if (v == null) continue;
    sums[e.start.hour] += v;
    counts[e.start.hour]++;
  }
  return [for (var h = 0; h < 24; h++) counts[h] == 0 ? null : sums[h] / counts[h]];
}

double _minutesOfDay(DateTime t) => t.hour * 60.0 + t.minute + t.second / 60.0;

/// Circular mean and standard deviation of times of day — the right way to
/// average bedtimes that straddle midnight (23:30 and 00:30 average to 00:00,
/// not 12:00). The SD is `sqrt(-2 ln R)` mapped back to minutes.
CircularResult? circularStats(Iterable<double> minutesOfDay) {
  final list = minutesOfDay.toList();
  if (list.isEmpty) return null;
  var s = 0.0;
  var c = 0.0;
  for (final m in list) {
    final a = m / 1440 * 2 * math.pi;
    s += math.sin(a);
    c += math.cos(a);
  }
  s /= list.length;
  c /= list.length;
  final r = math.sqrt(s * s + c * c).clamp(1e-12, 1.0);
  var mean = math.atan2(s, c) / (2 * math.pi) * 1440;
  if (mean < 0) mean += 1440;
  final sd = math.sqrt(-2 * math.log(r)) / (2 * math.pi) * 1440;
  return CircularResult(meanMinutes: mean, sdMinutes: sd, n: list.length);
}

/// Times of day the insight looks at: when each entry starts, or with
/// [kEndTime] when it ends (entries that haven't ended are left out).
List<double> timesOfDay(List<EntryView> all, InsightDef d) {
  final out = <double>[];
  for (final e in applyFilters(all, d.filters)) {
    if (d.timeFieldId == kEndTime) {
      if (e.end != null) out.add(_minutesOfDay(e.end!));
    } else {
      out.add(_minutesOfDay(e.start));
    }
  }
  return out;
}

/// Per calendar day, the first (or last) entry's time of day — e.g. when the
/// first work session started each day. Oldest first.
List<DayPoint> dailyFirstLast(List<EntryView> all, InsightDef d, {int days = 60}) {
  final byDay = <DateTime, double>{};
  for (final e in applyFilters(all, d.filters)) {
    final day = dateOnly(e.start);
    final m = _minutesOfDay(e.start);
    final cur = byDay[day];
    if (cur == null || (d.last ? m > cur : m < cur)) byDay[day] = m;
  }
  final points = [for (final e in byDay.entries) DayPoint(e.key, e.value)]..sort((a, b) => a.day.compareTo(b.day));
  return points.length > days ? points.sublist(points.length - days) : points;
}

// ---------------------------------------------------------------- ratio / distinct / gap / trend

/// Fraction of entries that are "yes" for a yes/no module, or (with none)
/// that match [InsightDef.filters] out of all entries; optionally per group.
RatioResult ratio(List<EntryView> all, InsightDef d) {
  bool? isMatch(EntryView e) {
    if (d.sourceFieldId != null) {
      final v = e.fields[d.sourceFieldId];
      return v is bool ? v : null; // unanswered entries don't count either way
    }
    return _passes(e, d.filters);
  }

  final groups = <String, List<bool>>{};
  var matching = 0;
  var total = 0;
  for (final e in all) {
    final m = isMatch(e);
    if (m == null) continue;
    total++;
    if (m) matching++;
    if (d.groupFieldId != null) {
      for (final k in _groupKeys(e, d.groupFieldId!)) {
        groups.putIfAbsent(k, () => []).add(m);
      }
    }
  }
  return RatioResult(
    overall: total == 0 ? null : matching / total,
    matching: matching,
    total: total,
    byGroup: {for (final g in groups.entries) g.key: g.value.where((x) => x).length / g.value.length},
  );
}

/// Distinct non-empty values of [InsightDef.sourceFieldId] per bucket, by
/// the moment each entry belongs to.
List<BucketValue> distinctSeries(List<EntryView> all, InsightDef d, DateTime now, {int buckets = 12}) {
  final entries = applyFilters(all, d.filters);
  return [
    for (final (bs, be) in lastBuckets(d.bucket, now, buckets))
      () {
        final values = <String>{};
        var n = 0;
        for (final e in entries) {
          if (e.moment.isBefore(bs) || !e.moment.isBefore(be)) continue;
          n++;
          for (final v in _values(e.fields[d.sourceFieldId])) {
            final s = v.toString().trim();
            if (s.isNotEmpty) values.add(s.toLowerCase());
          }
        }
        return BucketValue(start: bs, end: be, value: values.length.toDouble(), count: n);
      }(),
  ];
}

/// Per day, the longest gap (in hours) between consecutive entries, credited
/// to the day the later entry belongs to. Days with fewer than two entries in
/// reach have no gap.
List<DayPoint> longestGapPerDay(List<EntryView> all, InsightDef d, {int days = 30}) {
  final sorted = applyFilters(all, d.filters)..sort((a, b) => a.moment.compareTo(b.moment));
  final byDay = <DateTime, double>{};
  for (var i = 1; i < sorted.length; i++) {
    final gap = _hours(sorted[i].start.difference(sorted[i - 1].lastMoment));
    if (gap < 0) continue;
    final day = dateOnly(sorted[i].moment);
    if (gap > (byDay[day] ?? -1)) byDay[day] = gap;
  }
  final points = [for (final e in byDay.entries) DayPoint(e.key, e.value)]..sort((a, b) => a.day.compareTo(b.day));
  return points.length > days ? points.sublist(points.length - days) : points;
}

/// Every entry's source value over time, at the moment each belongs to,
/// oldest first (a trend line).
List<(DateTime, double)> trend(List<EntryView> all, InsightDef d, DateTime now, {int maxPoints = 200}) {
  final points = <(DateTime, double)>[];
  final sorted = applyFilters(all, d.filters)..sort((a, b) => a.moment.compareTo(b.moment));
  for (final e in sorted) {
    final v = sourceValue(e, d, now);
    if (v != null) points.add((e.moment, v));
  }
  return points.length > maxPoints ? points.sublist(points.length - maxPoints) : points;
}

/// How far the source value moved, per bucket: the bucket's last value minus
/// the last value before the bucket, however long ago that was. Null where
/// either is missing: no entry this bucket, or nothing before it to compare to.
List<BucketValue> changeSeries(List<EntryView> all, InsightDef d, DateTime now, {int buckets = 14}) {
  final points = trend(all, d, now, maxPoints: 1 << 30);
  return [
    for (final (bs, be) in lastBuckets(d.bucket, now, buckets))
      () {
        double? before;
        double? last;
        var n = 0;
        for (final (t, v) in points) {
          if (t.isBefore(bs)) {
            before = v;
          } else if (t.isBefore(be)) {
            last = v;
            n++;
          }
        }
        return BucketValue(start: bs, end: be, value: (before == null || last == null) ? null : last - before, count: n);
      }(),
  ];
}

/// Which calendar day an entry belongs to: the day it ends when its tracker
/// counts entries on their end day (sleep belongs to the day you wake up),
/// otherwise the day it starts.
DateTime entryDay(EntryView e) => dateOnly(e.moment);
