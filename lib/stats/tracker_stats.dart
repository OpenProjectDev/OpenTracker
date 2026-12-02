import '../models/module.dart';
import '../models/numeric_aggregation.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import 'period_stats.dart';

typedef TrackerStats = PeriodGoalStats;

bool _inWindow(DateTime t, DateTime start, DateTime end) => !t.isBefore(start) && t.isBefore(end);

/// Items in the order of their moments, those of one moment in the order they
/// were added (so "latest" is the one added last), so a window's are found by
/// its bounds instead of reading them all (audit 2026-12-01: a daily goal
/// read every entry for every day of its history, seconds on each change).
class _Timeline<T> {
  /// [items]: each with its moment and when it was added.
  _Timeline(Iterable<(DateTime, int, T)> items) {
    final sorted = [for (final (at, added, item) in items) (at.microsecondsSinceEpoch, added, item)]
      ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    _at = [for (final x in sorted) x.$1];
    _items = [for (final x in sorted) x.$3];
  }

  late final List<int> _at;
  late final List<T> _items;

  /// The place of the first at or after [moment].
  int _from(int moment) {
    var low = 0, high = _at.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_at[mid] < moment) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  /// Those from [start] up to [end] (not it).
  Iterable<T> within(DateTime start, DateTime end) {
    final a = _from(start.microsecondsSinceEpoch), b = _from(end.microsecondsSinceEpoch);
    return b <= a ? const Iterable.empty() : _items.getRange(a, b);
  }
}

/// Each entry's hours (its pauses left out) at the moment it counts: its start,
/// or with [onEnd] its end. A running one counts up to [now].
_Timeline<double> _hours(List<TrackerEntry> entries, DateTime now, bool onEnd) => _Timeline([
      for (final e in entries)
        if (_micros(e, now) case final part?) (onEnd ? part.$2 : e.startDateTime, e.createdAt, part.$1),
    ]);

/// An entry's active microseconds and its end (null: no length).
(double, DateTime)? _micros(TrackerEntry e, DateTime now) {
  final eStart = e.startDateTime;
  final eEnd = e.endedAtDateTime ??
      (e.paused ? DateTime.fromMillisecondsSinceEpoch(e.pausedAt!) : (e.running ? now : null));
  if (eEnd == null) return null;
  final whole = eEnd.difference(eStart).inMicroseconds;
  if (whole <= 0) return null;
  final active = e.pausedMs <= 0 ? 1.0 : ((whole - e.pausedMs * 1000) / whole).clamp(0.0, 1.0);
  return (whole * active, eEnd);
}

double _sumHours(Iterable<double> micros) =>
    micros.fold<double>(0, (a, b) => a + b) / Duration.microsecondsPerHour;

/// Hours of the entries inside the window, each entry whole in the window
/// that holds its start, or with [onEnd] its end (a running one: up to now,
/// in the window that holds now); never split across days (developer,
/// 2026-11-14). A running one counts up to now, a paused one up to its
/// pause. A timer's pauses aren't part of it: each part of its span
/// counts the share of it that wasn't paused (as the insights engine does).
num hoursInWindow(List<TrackerEntry> entries, DateTime start, DateTime end, DateTime now, bool onEnd) {
  var micros = 0.0;
  for (final e in entries) {
    final part = _micros(e, now);
    if (part != null && _inWindow(onEnd ? part.$2 : e.startDateTime, start, end)) micros += part.$1;
  }
  return micros / Duration.microsecondsPerHour;
}

/// The tracker's overall number per span: its first Number module, else its
/// hours, else its entries (misses left out). No goal: goals are per module
/// ([computeModuleGoal]).
TrackerStats? computeTrackerStats({
  required Tracker tracker,
  required List<TrackerEntry> entries,
  DateTime? now,
}) {
  if (!tracker.hasStats) return null;
  final nowDt = now ?? DateTime.now();
  final onEnd = tracker.wholeOnEndDay;

  num Function(DateTime, DateTime) amountInWindow;
  final primaryModuleId = tracker.primaryModule?.id;
  if (primaryModuleId != null) {
    final values = _Timeline([
      for (final e in entries)
        if (e.primaryValue(primaryModuleId) case final v?) (e.moment(onEnd: onEnd), e.createdAt, v),
    ]);
    amountInWindow = (s, e) => aggregate(tracker.aggregation, values.within(s, e).toList());
  } else if (tracker.primarySource == PrimarySource.duration) {
    final m = tracker.primary!;
    final hours = _hours([for (final e in entries) e.spanOf(m)], nowDt, m.wholeOnEndDay);
    amountInWindow = (s, e) => _sumHours(hours.within(s, e));
  } else {
    final done = _Timeline([
      for (final e in entries)
        if (!tracker.isMiss(e.values)) (e.moment(onEnd: onEnd), e.createdAt, e),
    ]);
    amountInWindow = (s, e) => done.within(s, e).length;
  }

  return computePeriodGoalStats(
    periodUnit: tracker.periodUnit,
    periodLength: tracker.periodLength,
    periodBasis: tracker.periodBasis,
    createdAt: DateTime.fromMillisecondsSinceEpoch(tracker.createdAt),
    amountInWindow: amountInWindow,
    // The overall number has no goal: goals belong to modules.
    meetsGoal: (_) => null,
    now: nowDt,
  );
}

/// One module's goal over a tracker's entries.
///
/// Judged per span (the module says so and the schedule is on), [span]
/// holds the per-span stats (the
/// current span, whether it meets the goal, the streak and success rate):
/// a span's amount is its entries' amounts combined by the module's
/// aggregation (a Yes/No counts its target answers, a Flag its entries; a Duration sums its
/// hours, split across spans by overlap). Judged per entry, [latest] is the last
/// entry's amount, [latestMeets] whether it meets the goal, and
/// [successRate] the share of entries that do, both up to the end of the day
/// read as of: an entry dated ahead isn't the latest yet.
class ModuleGoal {
  const ModuleGoal({required this.module, this.span, this.latest, this.latestMeets, this.successRate});

  final ModuleDef module;
  final PeriodGoalStats? span;
  final double? latest;
  final bool? latestMeets;
  final double? successRate;
}

ModuleGoal computeModuleGoal({
  required Tracker tracker,
  required ModuleDef module,
  required List<TrackerEntry> entries,
  DateTime? now,
  DateTime? clock,
}) {
  final nowDt = now ?? DateTime.now();
  // What running time counts up to: [now], unless the goal is read as of
  // another day while the clock stays where it is.
  final until = clock ?? nowDt;
  final onEnd = tracker.wholeOnEndDay;
  final sorted = [...entries]..sort((a, b) {
      final byMoment = a.moment(onEnd: onEnd).compareTo(b.moment(onEnd: onEnd));
      return byMoment != 0 ? byMoment : a.createdAt.compareTo(b.createdAt);
    });
  final schedule = tracker.schedule;

  if (schedule == null || !tracker.judgedPerSpan(module)) {
    final tomorrow = DateTime(nowDt.year, nowDt.month, nowDt.day + 1);
    // A Duration's goal goes by that Duration's own day.
    DateTime filed(TrackerEntry e) =>
        module.isDuration ? e.spanOf(module).moment(onEnd: module.wholeOnEndDay) : e.moment(onEnd: onEnd);
    final amounts = [
      for (final e in sorted)
        if (filed(e).isBefore(tomorrow)) ?e.amountOf(module, now: until),
    ];
    final judged = module.hasGoal ? amounts.where((a) => module.meets(a)!).length : 0;
    return ModuleGoal(
      module: module,
      latest: amounts.lastOrNull,
      latestMeets: amounts.isEmpty ? null : module.meets(amounts.last),
      successRate: module.hasGoal && amounts.isNotEmpty ? judged / amounts.length : null,
    );
  }

  final num Function(DateTime, DateTime) amountInWindow;
  if (module.isDuration) {
    final hours = _hours([for (final e in sorted) e.spanOf(module)], until, module.wholeOnEndDay);
    amountInWindow = (s, e) => _sumHours(hours.within(s, e));
  } else {
    final amounts = _Timeline([
      for (final e in sorted)
        if (e.amountOf(module, now: until) case final a?) (e.moment(onEnd: onEnd), e.createdAt, a),
    ]);
    // A Yes/No's span counts its target answers, a Flag's its entries.
    final counted = module.type == ModuleType.yesNo || module.isFlag;
    amountInWindow = (s, e) {
      final window = amounts.within(s, e);
      return counted
          ? window.fold<double>(0, (sum, a) => sum + a)
          : aggregate(module.aggregation, window.toList());
    };
  }

  return ModuleGoal(
    module: module,
    span: computePeriodGoalStats(
      periodUnit: schedule.unit,
      periodLength: schedule.length,
      periodBasis: schedule.basis,
      createdAt: DateTime.fromMillisecondsSinceEpoch(tracker.createdAt),
      amountInWindow: amountInWindow,
      meetsGoal: module.meets,
      now: nowDt,
    ),
  );
}
