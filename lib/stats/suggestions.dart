// Which trackers the person is likely to add to now, from when they usually
// add to each (developer, 2026-11-10: sleep every morning, weight on Tuesday
// mornings; both suggested on a Tuesday morning, only weight once sleep is
// in). Plain counting, on the device, nothing learned or sent anywhere.
//
// What counts is when an entry was added (`TrackerEntry.createdAt`), not its
// own time: last night's sleep is added in the morning.
//
// For each tracker, the adds within [kSuggestWindow] of this time of day:
// per day over the last [kSuggestDays] days, and on this weekday over the
// last [kSuggestWeeks] weeks; the larger rate is what's expected now. Less
// what was already added in the window so far today, and, for a tracker
// added to at most about once a day, anything added today at all. Suggested
// while at least half an entry is still expected, the most expected first,
// and only once a pattern has [kSuggestMinAdds] adds behind it.

import '../models/period.dart' show daysBetween;
import '../models/tracker.dart';
import '../models/tracker_entry.dart';

/// How far either side of the time of day an add counts.
const Duration kSuggestWindow = Duration(minutes: 90);

/// Days looked back for a daily habit.
const int kSuggestDays = 28;

/// Weeks looked back for a weekly one.
const int kSuggestWeeks = 8;

/// Adds a pattern needs before it suggests anything.
const int kSuggestMinAdds = 4;

/// At most this many suggested at once.
const int kSuggestMax = 3;

/// The trackers to suggest at [now], most expected first. [skip]: trackers
/// not to suggest (a running timer, a span already filled).
List<Tracker> suggestTrackers(
  List<Tracker> trackers,
  List<TrackerEntry> Function(String trackerId) entriesFor, {
  required DateTime now,
  bool Function(Tracker t)? skip,
}) {
  final scored = <(Tracker, double)>[];
  for (final t in trackers) {
    if (skip?.call(t) ?? false) continue;
    final left = expectedNowMs([for (final e in entriesFor(t.id)) e.createdAt], now);
    if (left >= .5) scored.add((t, left));
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final (t, _) in scored.take(kSuggestMax)) t];
}

/// How many more adds are expected around [now], from the times [adds] were
/// made: 0 with too little behind it.
double expectedNow(List<DateTime> adds, DateTime now) =>
    expectedNowMs([for (final a in adds) a.millisecondsSinceEpoch], now);

/// [expectedNow] from the adds' epoch milliseconds. Counted on a sorted
/// list by binary search, not by making dates: with a thousand entries the
/// old way took a quarter second on every change, in a debug build
/// (developer, 2026-11-11: a timer's pause stuttered).
double expectedNowMs(List<int> adds, DateTime now) {
  if (adds.isEmpty) return 0;
  final sorted = [...adds]..sort();
  // How many adds fall from [lo] to [hi], both included.
  int count(int lo, int hi) => hi < lo ? 0 : _firstAbove(sorted, hi) - _firstAtLeast(sorted, lo);

  final first = DateTime.fromMillisecondsSinceEpoch(sorted.first);
  final today = DateTime(now.year, now.month, now.day);
  final firstDay = DateTime(first.year, first.month, first.day);
  // Whole days it has been in use before today.
  // Calendar days, whatever the clock does in between (audit 2026-11-10).
  final daysUsed = daysBetween(firstDay, today);
  if (daysUsed < 1) return 0;

  final window = kSuggestWindow.inMilliseconds;
  // This time of day, [back] calendar days ago.
  int at(int back) => DateTime(now.year, now.month, now.day - back, now.hour, now.minute).millisecondsSinceEpoch;
  int around(int t) => count(t - window, t + window);

  final days = daysUsed < kSuggestDays ? daysUsed : kSuggestDays;
  var daily = 0;
  for (var d = 1; d <= days; d++) {
    daily += around(at(d));
  }
  final weeks = (daysUsed ~/ 7) < kSuggestWeeks ? daysUsed ~/ 7 : kSuggestWeeks;
  var weekly = 0;
  for (var w = 1; w <= weeks; w++) {
    weekly += around(at(7 * w));
  }
  final dailyRate = daily >= kSuggestMinAdds ? daily / days : 0.0;
  final weeklyRate = weeks > 0 && weekly >= kSuggestMinAdds ? weekly / weeks : 0.0;
  final expected = dailyRate > weeklyRate ? dailyRate : weeklyRate;
  if (expected == 0) return 0;

  // Already added: in the window so far today; and for something added at
  // most about once a day, at any time today (sleep added at six still
  // counts at eight).
  final nowMs = now.millisecondsSinceEpoch;
  final todayMs = today.millisecondsSinceEpoch;
  final inWindow = count(nowMs - window, nowMs);
  final addsToday = count(todayMs, nowMs);
  final recentStart = DateTime(now.year, now.month, now.day - days).millisecondsSinceEpoch;
  final perDay = count(recentStart, todayMs - 1) / days;
  if (perDay <= 1.2 && addsToday > 0) return 0;
  final left = expected - inWindow;
  return left > 0 ? left : 0;
}

/// The first index in [sorted] holding [v] or more.
int _firstAtLeast(List<int> sorted, int v) {
  var lo = 0, hi = sorted.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (sorted[mid] < v) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}

/// The first index in [sorted] holding more than [v].
int _firstAbove(List<int> sorted, int v) {
  var lo = 0, hi = sorted.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (sorted[mid] <= v) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}
