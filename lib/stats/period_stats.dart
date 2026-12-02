import '../models/period.dart';

/// Caps how many completed periods/days feed into history + success rate, so
/// a tracker that's existed for years doesn't force an unbounded backward
/// walk — a recent-window rate is also arguably more useful than an
/// all-time one for a currently-relevant "did I keep this up" fact.
const int maxPeriodHistoryWindow = 200;

/// One bucketed window (a calendar period, or a rolling window ending on a
/// given day) with however much was accumulated inside it: a count of
/// entries, their summed hours, or a number module's aggregate.
class PeriodAmountStat {
  final DateTime start;
  final DateTime end; // exclusive
  final num amount;
  final bool inProgress; // true if `end` is still in the future relative to "now"

  const PeriodAmountStat({
    required this.start,
    required this.end,
    required this.amount,
    required this.inProgress,
  });
}

class PeriodGoalStats {
  final PeriodAmountStat currentPeriod;
  final bool? currentPeriodMeetsGoal; // null when the tracker has no min/max set
  final int currentStreak;
  final double? successRate; // fraction 0..1 of elapsed periods meeting goal; null with no goal
  final List<PeriodAmountStat> recentPeriods; // oldest first

  const PeriodGoalStats({
    required this.currentPeriod,
    required this.currentPeriodMeetsGoal,
    required this.currentStreak,
    required this.successRate,
    required this.recentPeriods,
  });
}

/// The engine behind a tracker's "goal within a recurring period". Ported and generalized from Habitet's `getCurrentStreak`/
/// `getSuccessPercentage` (lib/models/habit.dart in the deprecated app):
/// walk backward one period at a time, an in-progress period only *extends*
/// a streak (never breaks it, since it hasn't finished yet), a completed
/// period missing the goal breaks it.
///
/// [amountInWindow] computes what the tracker totals for an arbitrary window
/// (a count of entries, a summed duration, ...); everything else (bucketing,
/// streak walking, success rate) is the same whatever drives it.
PeriodGoalStats computePeriodGoalStats({
  required PeriodUnit periodUnit,
  required int periodLength,
  required PeriodBasis periodBasis,
  required DateTime createdAt,
  required num Function(DateTime start, DateTime end) amountInWindow,
  required bool? Function(num amount) meetsGoal,
  DateTime? now,
}) {
  final nowDt = now ?? DateTime.now();
  if (periodBasis == PeriodBasis.calendar) {
    return _computeCalendarStats(
      periodUnit: periodUnit,
      periodLength: periodLength,
      createdAt: createdAt,
      amountInWindow: amountInWindow,
      meetsGoal: meetsGoal,
      now: nowDt,
    );
  }
  return _computeRollingStats(
    periodUnit: periodUnit,
    periodLength: periodLength,
    createdAt: createdAt,
    amountInWindow: amountInWindow,
    meetsGoal: meetsGoal,
    now: nowDt,
  );
}

PeriodGoalStats _computeCalendarStats({
  required PeriodUnit periodUnit,
  required int periodLength,
  required DateTime createdAt,
  required num Function(DateTime start, DateTime end) amountInWindow,
  required bool? Function(num amount) meetsGoal,
  required DateTime now,
}) {
  (DateTime, DateTime) boundsFor(DateTime date) => calendarPeriodBounds(
        date: date,
        unit: periodUnit,
        length: periodLength,
        customAnchor: createdAt,
      );

  final (curStart, curEnd) = boundsFor(now);
  final curAmount = amountInWindow(curStart, curEnd);
  final current = PeriodAmountStat(
    start: curStart,
    end: curEnd,
    amount: curAmount,
    inProgress: now.isBefore(curEnd),
  );
  final createdAtDate = dateOnly(createdAt);

  int streak = 0;
  if (current.inProgress && meetsGoal(curAmount) == true) streak++;

  var periodStart = curStart;
  int guard = 0;
  while (periodStart.isAfter(createdAtDate) && guard < maxPeriodHistoryWindow) {
    guard++;
    final (pStart, pEnd) = boundsFor(addDays(periodStart, -1));
    final amount = amountInWindow(pStart, pEnd);
    if (meetsGoal(amount) != true) break;
    streak++;
    periodStart = pStart;
  }

  final history = <PeriodAmountStat>[];
  int metCount = 0;
  int totalCount = 0;
  var histStart = curStart;
  while (histStart.isAfter(createdAtDate) && totalCount < maxPeriodHistoryWindow) {
    final (pStart, pEnd) = boundsFor(addDays(histStart, -1));
    final amount = amountInWindow(pStart, pEnd);
    history.add(PeriodAmountStat(start: pStart, end: pEnd, amount: amount, inProgress: false));
    totalCount++;
    if (meetsGoal(amount) == true) metCount++;
    histStart = pStart;
  }

  final recent = [...history.reversed, current];

  return PeriodGoalStats(
    currentPeriod: current,
    currentPeriodMeetsGoal: meetsGoal(curAmount),
    currentStreak: streak,
    successRate: (meetsGoal(0) == null || totalCount == 0) ? null : metCount / totalCount,
    recentPeriods: recent.length > 12 ? recent.sublist(recent.length - 12) : recent,
  );
}

PeriodGoalStats _computeRollingStats({
  required PeriodUnit periodUnit,
  required int periodLength,
  required DateTime createdAt,
  required num Function(DateTime start, DateTime end) amountInWindow,
  required bool? Function(num amount) meetsGoal,
  required DateTime now,
}) {
  // In calendar days: a window of N days holds N days across a clock change.
  final windowDays = periodLengthInDays(periodUnit, periodLength);
  final createdAtDate = dateOnly(createdAt);

  PeriodAmountStat windowEndingAt(DateTime end) {
    final start = addDays(end, -windowDays);
    return PeriodAmountStat(
      start: start,
      end: end,
      amount: amountInWindow(start, end),
      inProgress: false,
    );
  }

  final current = PeriodAmountStat(
    start: addDays(now, -windowDays),
    end: now,
    amount: amountInWindow(addDays(now, -windowDays), now),
    inProgress: true,
  );

  int streak = 0;
  if (meetsGoal(current.amount) == true) streak++;

  var day = dateOnly(now);
  int guard = 0;
  while (day.isAfter(createdAtDate) && guard < maxPeriodHistoryWindow) {
    guard++;
    final stat = windowEndingAt(day);
    if (meetsGoal(stat.amount) != true) break;
    streak++;
    day = addDays(day, -1);
  }

  final recent = <PeriodAmountStat>[current];
  int metCount = meetsGoal(current.amount) == true ? 1 : 0;
  int totalCount = 1;
  var d = dateOnly(now);
  while (d.isAfter(createdAtDate) && totalCount < maxPeriodHistoryWindow) {
    final stat = windowEndingAt(d);
    recent.add(stat);
    totalCount++;
    if (meetsGoal(stat.amount) == true) metCount++;
    d = addDays(d, -1);
  }

  final ordered = recent.reversed.toList();

  return PeriodGoalStats(
    currentPeriod: current,
    currentPeriodMeetsGoal: meetsGoal(current.amount),
    currentStreak: streak,
    successRate: (meetsGoal(0) == null) ? null : metCount / totalCount,
    recentPeriods: ordered.length > 12 ? ordered.sublist(ordered.length - 12) : ordered,
  );
}
