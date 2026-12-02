// Days are calendar days, not 24-hour steps: across a clock change a day is
// 23 or 25 hours, and 24-hour arithmetic lands on the wrong day. From
// an earlier audit.
//
// Tehran has had no clock change since 2022, but the time zone database
// keeps its old rules: clocks went forward at 00:00 on 2021-03-22 and back
// at the end of 2021-09-21. On a machine in Tehran's zone these dates
// exercise the change; anywhere without one in 2021 they still pass.

import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/insights/engine.dart';
import 'package:opentracker/insights/insight_def.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/entry_sheet.dart';
import 'package:opentracker/stats/period_stats.dart';

void main() {
  tearDown(() => activeCalendar = AppCalendar.gregorian);

  test('addDays moves calendar days at the same time of day', () {
    expect(addDays(DateTime(2021, 3, 21, 9, 30), 1), DateTime(2021, 3, 22, 9, 30));
    expect(addDays(DateTime(2021, 3, 23), -1), DateTime(2021, 3, 22));
    expect(addDays(DateTime(2021, 9, 22), -1), DateTime(2021, 9, 21));
    expect(daysBetween(DateTime(2021, 3, 1), DateTime(2021, 4, 1)), 31);
  });

  test('fixed daily spans: the walk back keeps every day across the spring change', () {
    final days = [for (var d = 10; d <= 25; d++) DateTime(2021, 3, d)];
    final stats = computePeriodGoalStats(
      periodUnit: PeriodUnit.day,
      periodLength: 1,
      periodBasis: PeriodBasis.calendar,
      createdAt: DateTime(2021, 3, 10),
      amountInWindow: (s, e) => days.where((t) => !t.isBefore(s) && t.isBefore(e)).length,
      meetsGoal: (a) => a >= 1,
      now: DateTime(2021, 3, 25, 12),
    );
    expect(stats.recentPeriods.map((p) => p.start.day), containsAllInOrder([20, 21, 22, 23, 24, 25]));
    // 16 days, all met: today and the 15 before it.
    expect(stats.currentStreak, 16);
  });

  test('rolling weeks hold 7 days each across the fall change', () {
    final days = [for (var d = 1; d <= 30; d++) DateTime(2021, 9, d)];
    final stats = computePeriodGoalStats(
      periodUnit: PeriodUnit.week,
      periodLength: 1,
      periodBasis: PeriodBasis.rolling,
      createdAt: DateTime(2021, 9, 1),
      amountInWindow: (s, e) => days.where((t) => !t.isBefore(s) && t.isBefore(e)).length,
      meetsGoal: (a) => a >= 7,
      now: DateTime(2021, 9, 26, 12),
    );
    expect([for (final p in stats.recentPeriods) if (!p.inProgress && p.amount != 7) p.start], isEmpty);
  });

  test('one entry per rolling week: the entry 6 days back is this span\'s', () {
    const done = ModuleDef(id: 'y', name: 'Done', type: ModuleType.yesNo);
    final t = Tracker(
      id: 't',
      name: 'T',
      colorValue: 0,
      createdAt: DateTime(2021, 9, 1).millisecondsSinceEpoch,
      modules: const [done],
      schedule: const TrackerSchedule(unit: PeriodUnit.week, basis: PeriodBasis.rolling, onePerSpan: true),
      lastModified: 0,
    );
    final e = TrackerEntry(
        id: 'e', trackerId: 't', start: DateTime(2021, 9, 18).millisecondsSinceEpoch, values: const {'y': true}, lastModified: 0);
    expect(entryInCurrentSpan(t, [e], now: DateTime(2021, 9, 24, 10)), isNotNull);
  });

  test("an insight's daily buckets follow each other across the spring change", () {
    final buckets = lastBuckets(Bucket.day, DateTime(2021, 3, 24, 12), 5);
    expect(buckets.map((b) => b.$1.day), [20, 21, 22, 23, 24]);
  });

  test('Jalali months before Farvardin 1380 (2001-03-21)', () {
    activeCalendar = AppCalendar.jalali;
    // Esfand 1379: 2001-02-19 to 2001-03-21.
    expect(
      calendarPeriodBounds(date: DateTime(2001, 2, 25), unit: PeriodUnit.month, length: 1, customAnchor: DateTime(2001)),
      (DateTime(2001, 2, 19), DateTime(2001, 3, 21)),
    );
    final d = DateTime(2000, 1, 1);
    final (s, e) = calendarPeriodBounds(date: d, unit: PeriodUnit.month, length: 3, customAnchor: d);
    expect(!d.isBefore(s) && d.isBefore(e), isTrue);
  });

  test('a span length is read within 1 to 999', () {
    expect(TrackerSchedule.fromJson({'unit': 'day', 'length': 200000000})!.length, kMaxSpanLength);
    expect(TrackerSchedule.fromJson({'unit': 'week', 'length': 0})!.length, 1);
  });
}
