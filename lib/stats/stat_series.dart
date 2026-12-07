// What Statistics draws (developer, 2026-11-30: "individual modules within
// trackers that can be chosen within a dropdown"): a series is every entry, one
// tracker's entries, or one module's amount; its values are worked out span by
// span (days, weeks, months or years of the person's calendar).

import 'package:shamsi_date/shamsi_date.dart';

import '../aggregation/tracker_ref.dart';
import '../models/module.dart';
import '../models/numeric_aggregation.dart';
import '../models/period.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import 'module_periods.dart';

/// How long a span of a chart is.
enum StatSpan { day, week, month, year }

/// What a series' amounts are, which says how it's drawn:
/// - [count]: how many entries (points on the graph);
/// - [sum]: an amount that adds up over a span, nothing being nothing (an
///   area from zero);
/// - [measure]: a reading, such as a weight or a score, that a span takes the
///   latest, average, lowest or highest of; a span without one says nothing
///   about it (an area through the readings, its axis not from zero).
enum SeriesKind { count, sum, measure }

/// One thing to draw. [ref] null: every tracker's entries; [module] null: a
/// tracker's entries; [option] (a Choice module's option, by its label): the
/// entries that picked it (developer, 2026-12-06: "Weed - Mr X", not a lump
/// of all its options).
class StatSeries {
  const StatSeries({this.ref, this.module, this.option});

  final TrackerRef? ref;
  final ModuleDef? module;
  final String? option;

  /// Kept in the settings: renames don't lose a pick.
  String get id => ref == null
      ? allId
      : module == null
          ? 'e:${ref!.id}'
          : option != null
              ? 'o:${ref!.id}:${module!.id}:$option'
              : 'm:${ref!.id}:${module!.id}';

  static const String allId = 'all';

  SeriesKind get kind {
    final m = module;
    if (m == null || option != null) return SeriesKind.count;
    SeriesKind combined() => m.aggregation == NumericAggregation.sum ? SeriesKind.sum : SeriesKind.measure;
    return switch (m.type) {
      ModuleType.duration => SeriesKind.sum,
      ModuleType.number => combined(),
      ModuleType.choice => m.choices.any((c) => c.weight != null) ? combined() : SeriesKind.count,
      ModuleType.yesNo || ModuleType.flag => SeriesKind.count,
    };
  }
}

/// Everything that can be drawn: every entry, then each tracker's entries and
/// each of its modules (held ones after what holds them). A tracker whose
/// entries are one with a module ([namedBy]) has that module alone, not both
/// (developer, 2026-12-01).
List<StatSeries> allSeries(List<TrackerRef> refs) => [
      const StatSeries(),
      for (final r in refs) ...[
        if (namedBy(r.tracker) == null) StatSeries(ref: r),
        for (final n in r.tracker.tree) ...[
          if (_hasSeries(r.tracker, n.module)) StatSeries(ref: r, module: n.module),
          // A Choice is its options, one series each.
          if (n.module.type == ModuleType.choice)
            for (final c in n.module.choices) StatSeries(ref: r, module: n.module, option: c.label),
        ],
      ],
    ];

/// Whether [m] is a series of its own: a Choice with no scores is only its
/// options (or, where it names the tracker, the tracker's entries).
bool _hasSeries(Tracker t, ModuleDef m) =>
    m.type != ModuleType.choice || m.choices.any((c) => c.weight != null) || namedBy(t)?.id == m.id;

/// The module that counts what the tracker's entries count, and so goes by the
/// tracker's name: its Flag, or, where it is the tracker's only module, a
/// Yes/No or a Choice with no scores.
ModuleDef? namedBy(Tracker t) {
  final flag = t.modules.where((m) => m.isFlag).firstOrNull;
  if (flag != null) return flag;
  if (t.modules.length != 1) return null;
  final m = t.modules.single;
  final counts = m.type == ModuleType.yesNo ||
      m.type == ModuleType.choice && m.choices.every((c) => c.weight == null);
  return counts ? m : null;
}

/// [allSeries] by the id kept in the settings: a tracker's entries, picked
/// before they were one with a module, are that module.
Map<String, StatSeries> seriesById(List<TrackerRef> refs) {
  final out = {for (final s in allSeries(refs)) s.id: s};
  for (final r in refs) {
    if (namedBy(r.tracker) case final m?) {
      out[StatSeries(ref: r).id] = StatSeries(ref: r, module: m);
    }
    // A pick made before a Choice was only its options: the tracker's entries.
    for (final n in r.tracker.tree) {
      if (!_hasSeries(r.tracker, n.module)) {
        out.putIfAbsent(StatSeries(ref: r, module: n.module).id, () => StatSeries(ref: r, module: namedBy(r.tracker)));
      }
    }
  }
  return out;
}

/// The series a chart starts with: the first tracker's main amount.
String defaultSeriesId(List<TrackerRef> refs) {
  if (refs.isEmpty) return StatSeries.allId;
  final r = refs.first;
  final m = r.tracker.primary;
  return StatSeries(ref: r, module: m).id;
}

/// When [e] is filed for [s]: the day its amount counts on (null: it holds
/// none yet, such as a Duration with no length).
DateTime? filedAt(Tracker t, ModuleDef? m, TrackerEntry e, DateTime now) {
  if (m != null && m.isDuration && !t.isNested(m.id)) {
    final span = e.spanOf(m);
    final end = span.endedAtDateTime ??
        (span.paused ? DateTime.fromMillisecondsSinceEpoch(span.pausedAt!) : (span.running ? now : null));
    if (end == null) return null;
    return m.wholeOnEndDay ? end : span.startDateTime;
  }
  return e.moment(onEnd: t.wholeOnEndDay);
}

/// [e]'s own part of [s] (null: none of it): a Duration's hours, a value, or 1
/// where entries are what's counted (a recorded miss isn't).
double? entryPart(Tracker t, StatSeries s, TrackerEntry e) {
  final m = s.module;
  if (m == null) return t.isMiss(e.values) ? null : 1;
  if (s.option != null) return e.picks(m.id).contains(s.option) ? 1 : null;
  if (m.isDuration && !t.isNested(m.id)) {
    final length = e.spanOf(m).length();
    return length == null ? null : length.inSeconds / 3600;
  }
  if (m.isDuration) {
    final v = e.values[m.id];
    return v is num ? v / 60 : null;
  }
  if (m.type == ModuleType.choice && s.kind == SeriesKind.count) return e.picks(m.id).isEmpty ? null : 1;
  final v = e.amountOf(m);
  return s.kind == SeriesKind.count && v == 0 ? null : v?.toDouble();
}

/// One entry counted by a series: its tracker, the entry, the moment it counts
/// at and its part.
typedef Counted = ({Tracker tracker, TrackerEntry entry, DateTime at, double part});

/// Every entry [s] counts, in no order.
Iterable<Counted> countedBy(StatSeries s, List<TrackerRef> refs, {DateTime? now}) sync* {
  final at = now ?? DateTime.now();
  for (final r in s.ref == null ? refs : [s.ref!]) {
    for (final e in r.entries) {
      final filed = filedAt(r.tracker, s.module, e, at);
      if (filed == null) continue;
      final part = entryPart(r.tracker, s, e);
      if (part != null) yield (tracker: r.tracker, entry: e, at: filed, part: part);
    }
  }
}

/// The span holding [at], by its place in [spans] (contiguous, oldest first);
/// -1: outside them all.
int spanIndex(List<(DateTime, DateTime)> spans, DateTime at) {
  var lo = 0, hi = spans.length - 1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (at.isBefore(spans[mid].$1)) {
      hi = mid - 1;
    } else if (!at.isBefore(spans[mid].$2)) {
      lo = mid + 1;
    } else {
      return mid;
    }
  }
  return -1;
}

/// [s]'s amount in each of [spans] (contiguous, oldest first); null where
/// there is nothing. One pass over the entries: each is handed only to the
/// span it counts on.
List<double?> seriesValues(StatSeries s, List<TrackerRef> refs, List<(DateTime, DateTime)> spans, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final m = s.module;
  if (m == null) {
    final counts = List<int>.filled(spans.length, 0);
    for (final r in s.ref == null ? refs : [s.ref!]) {
      for (final e in r.entries) {
        // A recorded miss isn't a count.
        if (r.tracker.isMiss(e.values)) continue;
        final i = spanIndex(spans, e.moment(onEnd: r.tracker.wholeOnEndDay));
        if (i >= 0) counts[i]++;
      }
    }
    return [for (final c in counts) c == 0 ? null : c.toDouble()];
  }
  final t = s.ref!.tracker;
  if (s.option != null) {
    final counts = List<int>.filled(spans.length, 0);
    for (final e in s.ref!.entries) {
      if (!e.picks(m.id).contains(s.option)) continue;
      final i = spanIndex(spans, e.moment(onEnd: t.wholeOnEndDay));
      if (i >= 0) counts[i]++;
    }
    return [for (final c in counts) c == 0 ? null : c.toDouble()];
  }
  final held = List<List<TrackerEntry>?>.filled(spans.length, null);
  for (final e in s.ref!.entries) {
    final filed = filedAt(t, m, e, at);
    if (filed == null) continue;
    final i = spanIndex(spans, filed);
    if (i >= 0) (held[i] ??= []).add(e);
  }
  return [
    for (var i = 0; i < spans.length; i++)
      () {
        final entries = held[i];
        if (entries == null) return null;
        final v = moduleAmount(t, m, entries, spans[i], now: at);
        // For a count or a sum, nothing is nothing; a reading of 0 is one.
        return v == 0 && s.kind != SeriesKind.measure ? null : v;
      }(),
  ];
}

DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

/// The span of [span]'s length holding [d]: its start and its end (exclusive),
/// in the person's calendar.
(DateTime, DateTime) spanBounds(StatSpan span, DateTime d) {
  PeriodUnit? unit = switch (span) {
    StatSpan.day => PeriodUnit.day,
    StatSpan.week => PeriodUnit.week,
    StatSpan.month => PeriodUnit.month,
    StatSpan.year => null,
  };
  if (unit != null) return calendarPeriodBounds(date: d, unit: unit, length: 1, customAnchor: d);
  if (activeCalendar == AppCalendar.jalali) {
    final y = Jalali.fromDateTime(d).year;
    return (_date(Jalali(y).toDateTime()), _date(Jalali(y + 1).toDateTime()));
  }
  return (DateTime(d.year), DateTime(d.year + 1));
}

/// The most spans a chart holds: over a year of days, five years of months.
int maxSpans(StatSpan span) => switch (span) {
      StatSpan.day => 400,
      StatSpan.week => 160,
      StatSpan.month => 60,
      StatSpan.year => 20,
    };

/// The spans from the one holding [first] to the one holding [last], oldest
/// first: at least [min] (empty earlier ones make them up), at most
/// [maxSpans], always ending with [last]'s.
List<(DateTime, DateTime)> spansBetween(StatSpan span, DateTime first, DateTime last, {int min = 5}) {
  final out = <(DateTime, DateTime)>[spanBounds(span, last)];
  while (out.length < maxSpans(span) && (out.length < min || out.last.$1.isAfter(first))) {
    out.add(spanBounds(span, addDays(out.last.$1, -1)));
  }
  return out.reversed.toList();
}

/// The first and the latest moments [series] count anything on (null: never).
(DateTime, DateTime)? seriesReach(List<StatSeries> series, List<TrackerRef> refs, {DateTime? now}) {
  final at = now ?? DateTime.now();
  DateTime? first, last;
  for (final s in series) {
    for (final r in s.ref == null ? refs : [s.ref!]) {
      for (final e in r.entries) {
        final filed = filedAt(r.tracker, s.module, e, at);
        if (filed == null) continue;
        if (first == null || filed.isBefore(first)) first = filed;
        if (last == null || filed.isAfter(last)) last = filed;
      }
    }
  }
  return first == null ? null : (first, last!);
}
