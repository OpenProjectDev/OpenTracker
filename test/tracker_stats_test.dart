// The period engine. computeTrackerStats: a tracker's overall number per
// span (its first Number module, else its hours, else its entries), with no
// goal. computeModuleGoal: one module's goal, judged per span when the
// tracker has a schedule (a Yes/No counts its target answers, a Number or
// Duration combines by its aggregation, a Choice sums its picks' weights)
// and per entry when it has none.
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/numeric_aggregation.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/stats/tracker_stats.dart';

const _done = ModuleDef(id: 'y', name: 'Done', type: ModuleType.yesNo);
const _duration = ModuleDef(id: 'dur', name: 'Duration', type: ModuleType.duration);
const _value = ModuleDef(id: 'v', name: 'Weight', type: ModuleType.number, unit: 'kg', aggregation: NumericAggregation.latest);
const _mood = ModuleDef(
  id: 'm',
  name: 'Mood',
  type: ModuleType.choice,
  choices: [ChoiceOption('Good', weight: 2), ChoiceOption('Fine', weight: 1), ChoiceOption('Low')],
);

const _weekly = TrackerSchedule(unit: PeriodUnit.week);
const _daily = TrackerSchedule(unit: PeriodUnit.day);

Tracker _tracker({
  required DateTime createdAt,
  List<ModuleDef> modules = const [_done],
  TrackerSchedule? schedule,
}) =>
    Tracker(
      id: 't1',
      name: 'Test',
      colorValue: 0xFF000000,
      createdAt: createdAt.millisecondsSinceEpoch,
      modules: modules,
      schedule: schedule,
      lastModified: createdAt.millisecondsSinceEpoch,
    );

TrackerEntry _entry(DateTime at, {DateTime? end, bool running = false, double? value, Map<String, Object?>? values}) =>
    TrackerEntry(
      id: 'e-${at.microsecondsSinceEpoch}-${end?.millisecondsSinceEpoch}-$value-$values',
      trackerId: 't1',
      start: at.millisecondsSinceEpoch,
      endedAt: end?.millisecondsSinceEpoch,
      running: running,
      values: values ?? {'v': ?value},
      lastModified: at.millisecondsSinceEpoch,
    );

/// A Yes/No answered with [yes].
TrackerEntry _answer(DateTime at, {bool yes = true}) => _entry(at, values: {'y': yes});

TrackerEntry _picked(DateTime at, List<String> picks) => _entry(at, values: {'m': picks});

Tracker _timed({required DateTime createdAt, bool wholeOnEndDay = false, TrackerSchedule? schedule}) =>
    _tracker(createdAt: createdAt, modules: [_duration.copyWith(wholeOnEndDay: wholeOnEndDay)], schedule: schedule);

Tracker _measured({required DateTime createdAt, NumericAggregation aggregation = NumericAggregation.latest}) =>
    _tracker(createdAt: createdAt, modules: [_value.copyWith(aggregation: aggregation)]);

/// [m]'s goal on [t]: per span when [t] has a schedule, as the editor sets it.
ModuleGoal _goal(Tracker t, ModuleDef m, List<TrackerEntry> entries, DateTime now) => computeModuleGoal(
    tracker: t,
    module: t.schedule == null ? m : m.copyWith(goalBasis: GoalBasis.perSpan),
    entries: entries,
    now: now);

void main() {
  // Gregorian keeps Monday-start weeks, matching the engine's anchor.
  setUp(() => activeCalendar = AppCalendar.gregorian);

  // A Monday, matching the engine's fixed calendar anchor: keeps week/month
  // math in these tests aligned with real period boundaries.
  final aMonday = DateTime(2026, 9, 7);

  group('the overall number (computeTrackerStats)', () {
    test('it has no goal: currentPeriodMeetsGoal and successRate are both null', () {
      for (final t in [
        _tracker(createdAt: aMonday),
        _tracker(createdAt: aMonday, modules: [_done.copyWith(goalMin: 1)], schedule: _weekly),
        _measured(createdAt: aMonday),
      ]) {
        final stats = computeTrackerStats(tracker: t, entries: [_answer(aMonday)], now: aMonday)!;
        expect(stats.currentPeriodMeetsGoal, isNull);
        expect(stats.successRate, isNull);
      }
    });

    test('with no Number or Duration it counts entries, misses left out', () {
      final t = _tracker(createdAt: aMonday);
      expect(t.primarySource, PrimarySource.count);
      final entries = [
        _answer(aMonday.add(const Duration(hours: 8))),
        _answer(aMonday.add(const Duration(hours: 9)), yes: false), // a miss
        _entry(aMonday.add(const Duration(hours: 10))), // left blank: still an entry
      ];
      final stats = computeTrackerStats(tracker: t, entries: entries, now: aMonday.add(const Duration(hours: 12)))!;
      expect(stats.currentPeriod.amount, 2);
    });

    test('without a schedule it is per day; with one, per the schedule\'s span', () {
      final entries = [_entry(aMonday), _entry(aMonday.add(const Duration(days: 1))), _entry(aMonday.add(const Duration(days: 1, hours: 2)))];
      final now = aMonday.add(const Duration(days: 2));
      final daily = computeTrackerStats(tracker: _tracker(createdAt: aMonday), entries: entries, now: now)!;
      expect(daily.currentPeriod.amount, 0, reason: 'nothing today');
      expect(daily.currentPeriod.start, DateTime(2026, 9, 9));
      final weekly = computeTrackerStats(tracker: _tracker(createdAt: aMonday, schedule: _weekly), entries: entries, now: now)!;
      expect(weekly.currentPeriod.amount, 3);
      expect(weekly.currentPeriod.start, aMonday);
    });

    test('rolling basis: a trailing 7-day window counts only entries inside it', () {
      final t = _tracker(
        createdAt: aMonday.subtract(const Duration(days: 10)),
        schedule: const TrackerSchedule(unit: PeriodUnit.week, basis: PeriodBasis.rolling),
      );
      final now = aMonday.add(const Duration(hours: 12));
      final entries = [
        _entry(now.subtract(const Duration(days: 1))),
        _entry(now.subtract(const Duration(days: 6))),
        _entry(now.subtract(const Duration(days: 9))), // outside the window
      ];
      expect(computeTrackerStats(tracker: t, entries: entries, now: now)!.currentPeriod.amount, 2);
    });

    group('total time (hours)', () {
      test('sums several sessions within the same day', () {
        final t = _timed(createdAt: aMonday);
        expect(t.primarySource, PrimarySource.duration);
        final entries = [
          _entry(aMonday.add(const Duration(hours: 1)), end: aMonday.add(const Duration(hours: 1, minutes: 30))),
          _entry(aMonday.add(const Duration(hours: 5)), end: aMonday.add(const Duration(hours: 5, minutes: 45))),
        ];
        final stats = computeTrackerStats(tracker: t, entries: entries, now: aMonday.add(const Duration(hours: 10)))!;
        expect(stats.currentPeriod.amount, closeTo(1.25, 1e-9));
      });

      test('a session spanning a period boundary counts whole on its start day, never split', () {
        final t = _timed(createdAt: aMonday.subtract(const Duration(days: 1)));
        // 23:00 the day before to 01:00 on aMonday: both hours the day before.
        final entries = [_entry(aMonday.subtract(const Duration(hours: 1)), end: aMonday.add(const Duration(hours: 1)))];
        final stats = computeTrackerStats(tracker: t, entries: entries, now: aMonday.add(const Duration(hours: 2)))!;
        expect(stats.currentPeriod.amount, 0);
        expect(stats.recentPeriods[stats.recentPeriods.length - 2].amount, closeTo(2, 1e-9));
      });

      test('counted on the day it ends, the whole span lands on that day', () {
        final t = _timed(createdAt: aMonday.subtract(const Duration(days: 1)), wholeOnEndDay: true);
        // Asleep 23:00 to 07:00: all eight hours belong to the day of waking.
        final entries = [_entry(aMonday.subtract(const Duration(hours: 1)), end: aMonday.add(const Duration(hours: 7)))];
        final stats = computeTrackerStats(tracker: t, entries: entries, now: aMonday.add(const Duration(hours: 8)))!;
        expect(stats.currentPeriod.amount, closeTo(8, 1e-9));
        expect(stats.recentPeriods[stats.recentPeriods.length - 2].amount, 0);
      });

      test('a running timer counts up to now', () {
        final stats = computeTrackerStats(
          tracker: _timed(createdAt: aMonday),
          entries: [_entry(aMonday.add(const Duration(hours: 1)), running: true)],
          now: aMonday.add(const Duration(hours: 1, minutes: 20)),
        )!;
        expect(stats.currentPeriod.amount, closeTo(20 / 60, 1e-9));
      });

      test('an entry with no end that is not running adds no time', () {
        final stats = computeTrackerStats(
          tracker: _timed(createdAt: aMonday),
          entries: [_entry(aMonday.add(const Duration(hours: 1)))],
          now: aMonday.add(const Duration(hours: 5)),
        )!;
        expect(stats.currentPeriod.amount, 0);
      });

      test('rolling basis: the trailing window only counts the overlap inside it', () {
        final t = _timed(
          createdAt: aMonday.subtract(const Duration(days: 10)),
          schedule: const TrackerSchedule(unit: PeriodUnit.day, basis: PeriodBasis.rolling),
        );
        final now = aMonday.add(const Duration(hours: 12));
        final entries = [
          _entry(now.subtract(const Duration(hours: 2)), end: now.subtract(const Duration(hours: 1))),
          _entry(now.subtract(const Duration(days: 2)), end: now.subtract(const Duration(days: 2) - const Duration(minutes: 30))),
        ];
        expect(computeTrackerStats(tracker: t, entries: entries, now: now)!.currentPeriod.amount, closeTo(1, 1e-9));
      });
    });

    group('a Number module, by its own aggregation', () {
      test('the first Number module is the overall number', () {
        final t = _tracker(createdAt: aMonday, modules: [_done, _value, _value.copyWith(name: 'Second')]);
        expect(t.primaryModule!.name, 'Weight');
      });

      test('"latest" picks the chronologically last reading, not the last one logged', () {
        final entries = [
          _entry(aMonday.add(const Duration(hours: 20)), value: 79.5),
          _entry(aMonday.add(const Duration(hours: 8)), value: 80.0), // backdated: logged after, happened before
        ];
        final stats = computeTrackerStats(tracker: _measured(createdAt: aMonday), entries: entries, now: aMonday.add(const Duration(hours: 22)))!;
        expect(stats.currentPeriod.amount, 79.5);
      });

      test('"average" averages all readings in the window', () {
        final t = _measured(createdAt: aMonday, aggregation: NumericAggregation.average);
        final entries = [
          _entry(aMonday.add(const Duration(hours: 8)), value: 10),
          _entry(aMonday.add(const Duration(hours: 12)), value: 20),
          _entry(aMonday.add(const Duration(hours: 16)), value: 30),
        ];
        expect(computeTrackerStats(tracker: t, entries: entries, now: aMonday.add(const Duration(hours: 20)))!.currentPeriod.amount, 20);
      });

      test('"sum" adds up all readings in the window', () {
        final t = _measured(createdAt: aMonday, aggregation: NumericAggregation.sum);
        final entries = [
          _entry(aMonday.add(const Duration(hours: 8)), value: 3000),
          _entry(aMonday.add(const Duration(hours: 16)), value: 4500),
        ];
        expect(computeTrackerStats(tracker: t, entries: entries, now: aMonday.add(const Duration(hours: 20)))!.currentPeriod.amount, 7500);
      });

      test('"max" and "min" pick the extreme reading in the window', () {
        final entries = [
          _entry(aMonday.add(const Duration(hours: 8)), value: 5),
          _entry(aMonday.add(const Duration(hours: 12)), value: 12),
          _entry(aMonday.add(const Duration(hours: 16)), value: 3),
        ];
        final now = aMonday.add(const Duration(hours: 20));
        final max = _measured(createdAt: aMonday, aggregation: NumericAggregation.max);
        final min = _measured(createdAt: aMonday, aggregation: NumericAggregation.min);
        expect(computeTrackerStats(tracker: max, entries: entries, now: now)!.currentPeriod.amount, 12);
        expect(computeTrackerStats(tracker: min, entries: entries, now: now)!.currentPeriod.amount, 3);
      });

      test('a value outside the current period does not affect it, and entries without one are skipped', () {
        final t = _measured(createdAt: aMonday.subtract(const Duration(days: 2)));
        final entries = [
          _entry(aMonday.subtract(const Duration(days: 1)), value: 100), // yesterday
          _entry(aMonday.add(const Duration(hours: 1))), // today, but left blank
        ];
        expect(computeTrackerStats(tracker: t, entries: entries, now: aMonday.add(const Duration(hours: 2)))!.currentPeriod.amount, 0);
      });
    });
  });

  group('spans of several units', () {
    test('fixed two-week spans: each one totals its two weeks, and a streak walks them', () {
      const twoWeeks = TrackerSchedule(unit: PeriodUnit.week, length: 2);
      final done = _done.copyWith(goalMin: 2);
      final start = aMonday.subtract(const Duration(days: 56));
      final t = _tracker(createdAt: start, modules: [done], schedule: twoWeeks);
      final now = aMonday.add(const Duration(days: 3));
      final (curStart, curEnd) = calendarPeriodBounds(date: now, unit: PeriodUnit.week, length: 2, customAnchor: start);
      expect(curEnd.difference(curStart).inDays, 14);
      final prevStart = curStart.subtract(const Duration(days: 14));
      final entries = [
        // The span before: one in each of its weeks, 2 in all.
        _answer(prevStart.add(const Duration(days: 1))),
        _answer(prevStart.add(const Duration(days: 8))),
        // This one: two so far.
        _answer(curStart),
        _answer(curStart.add(const Duration(days: 1))),
      ];
      final g = _goal(t, done, entries, now);
      expect(g.span!.currentPeriod.start, curStart);
      expect(g.span!.currentPeriod.amount, 2);
      expect(g.span!.currentPeriodMeetsGoal, isTrue);
      expect(g.span!.recentPeriods[g.span!.recentPeriods.length - 2].amount, 2);
      expect(g.span!.currentStreak, 2);
    });

    test('rolling two weeks: the 14 days ending now', () {
      const rolling = TrackerSchedule(unit: PeriodUnit.week, length: 2, basis: PeriodBasis.rolling);
      final t = _tracker(createdAt: aMonday.subtract(const Duration(days: 60)), schedule: rolling);
      final now = aMonday.add(const Duration(hours: 12));
      final entries = [
        _answer(now.subtract(const Duration(days: 13))),
        _answer(now.subtract(const Duration(days: 10))),
        _answer(now.subtract(const Duration(days: 15))), // outside
      ];
      final g = _goal(t, _done, entries, now);
      expect(g.span!.currentPeriod.amount, 2);
      expect(now.difference(g.span!.currentPeriod.start).inDays, 14);
    });

    test('fixed quarters: three calendar months', () {
      const quarter = TrackerSchedule(unit: PeriodUnit.month, length: 3);
      final t = _tracker(createdAt: DateTime(2026, 1, 1), schedule: quarter);
      final now = DateTime(2026, 9, 16);
      final entries = [_answer(DateTime(2026, 6, 30)), _answer(DateTime(2026, 7, 1)), _answer(DateTime(2026, 9, 1))];
      final g = _goal(t, _done, entries, now);
      expect(g.span!.currentPeriod.start, DateTime(2026, 7, 1));
      expect(g.span!.currentPeriod.end, DateTime(2026, 10, 1));
      expect(g.span!.currentPeriod.amount, 2);
    });
  });

  group('a module\'s goal per span (schedule on)', () {
    test('no goal: the span has an amount but no verdict, streak or success rate', () {
      final t = _tracker(createdAt: aMonday, schedule: _weekly);
      final g = _goal(t, _done, [_answer(aMonday)], aMonday.add(const Duration(hours: 1)));
      expect(g.span!.currentPeriod.amount, 1);
      expect(g.span!.currentPeriodMeetsGoal, isNull);
      expect(g.span!.successRate, isNull);
      expect(g.span!.currentStreak, 0);
      expect(g.latest, isNull, reason: 'per-entry fields are for no schedule');
    });

    group('Yes/No counts its target answers', () {
      final done = _done.copyWith(goalMin: 3);

      test('the in-progress span meeting a min goal counts toward the streak', () {
        final t = _tracker(createdAt: aMonday, modules: [done], schedule: _weekly);
        final entries = [
          _answer(aMonday),
          _answer(aMonday.add(const Duration(days: 1))),
          _answer(aMonday.add(const Duration(days: 1, hours: 2))),
        ];
        final g = _goal(t, done, entries, aMonday.add(const Duration(days: 2)));
        expect(g.span!.currentPeriod.amount, 3);
        expect(g.span!.currentPeriodMeetsGoal, isTrue);
        expect(g.span!.currentStreak, 1);
      });

      test('an answer other than the target adds nothing; with No as the target, No counts', () {
        final t = _tracker(createdAt: aMonday, modules: [done], schedule: _weekly);
        final entries = [_answer(aMonday), _answer(aMonday.add(const Duration(hours: 1)), yes: false), _entry(aMonday)];
        final now = aMonday.add(const Duration(hours: 2));
        expect(_goal(t, done, entries, now).span!.currentPeriod.amount, 1);
        final no = _done.copyWith(target: false, goalMax: 0);
        final g = _goal(_tracker(createdAt: aMonday, modules: [no], schedule: _weekly), no, entries, now);
        expect(g.span!.currentPeriod.amount, 1);
        expect(g.span!.currentPeriodMeetsGoal, isFalse);
      });

      test('two consecutive completed weeks meeting the goal extend the streak', () {
        final two = _done.copyWith(goalMin: 2);
        final t = _tracker(createdAt: aMonday.subtract(const Duration(days: 21)), modules: [two], schedule: _weekly);
        final w2 = aMonday.subtract(const Duration(days: 14));
        final w1 = aMonday.subtract(const Duration(days: 7));
        final entries = [
          _answer(w2),
          _answer(w2.add(const Duration(days: 1))),
          _answer(w1),
          _answer(w1.add(const Duration(days: 1))),
          // This week (in progress): 1 so far, below the min, but it doesn't break the streak.
          _answer(aMonday),
        ];
        final g = _goal(t, two, entries, aMonday.add(const Duration(days: 1)));
        expect(g.span!.currentPeriodMeetsGoal, isFalse);
        expect(g.span!.currentStreak, 2);
      });

      test('a completed week failing the goal breaks the streak', () {
        final two = _done.copyWith(goalMin: 2);
        final t = _tracker(createdAt: aMonday.subtract(const Duration(days: 21)), modules: [two], schedule: _weekly);
        final w2 = aMonday.subtract(const Duration(days: 14));
        final entries = [
          _answer(w2),
          _answer(w2.add(const Duration(days: 1))),
          // Last week: nothing logged, so it fails.
          _answer(aMonday),
          _answer(aMonday.add(const Duration(days: 1))),
        ];
        final g = _goal(t, two, entries, aMonday.add(const Duration(days: 2)));
        expect(g.span!.currentPeriodMeetsGoal, isTrue);
        expect(g.span!.currentStreak, 1);
        expect(g.span!.successRate, closeTo(1 / 3, 1e-9), reason: 'one of the three completed weeks');
      });

      test('a max-only goal: exceeding it fails, staying under succeeds', () {
        final atMost = _done.copyWith(goalMax: 2);
        final t = _tracker(createdAt: aMonday, modules: [atMost], schedule: _weekly);
        final now = aMonday.add(const Duration(days: 1));
        expect(_goal(t, atMost, [_answer(aMonday)], now).span!.currentPeriodMeetsGoal, isTrue);
        final over = [for (var i = 0; i < 3; i++) _answer(aMonday.add(Duration(minutes: i)))];
        expect(_goal(t, atMost, over, now).span!.currentPeriodMeetsGoal, isFalse);
      });

      test('a max-only goal never causes an unbounded backward walk past creation', () {
        final atMost = _done.copyWith(goalMax: 5);
        final t = _tracker(createdAt: aMonday, modules: [atMost], schedule: _weekly);
        expect(_goal(t, atMost, [], aMonday).span!.currentStreak, 1); // just the in-progress span
      });

      test('rolling basis: a trailing 7-day window counts only entries inside it', () {
        final two = _done.copyWith(goalMin: 2);
        final t = _tracker(
          createdAt: aMonday.subtract(const Duration(days: 10)),
          modules: [two],
          schedule: const TrackerSchedule(unit: PeriodUnit.week, basis: PeriodBasis.rolling),
        );
        final now = aMonday.add(const Duration(hours: 12));
        final entries = [
          _answer(now.subtract(const Duration(days: 1))),
          _answer(now.subtract(const Duration(days: 6))),
          _answer(now.subtract(const Duration(days: 9))), // outside the window
        ];
        final g = _goal(t, two, entries, now);
        expect(g.span!.currentPeriod.amount, 2);
        expect(g.span!.currentPeriodMeetsGoal, isTrue);
      });
    });

    group('Duration sums its hours', () {
      final hour = _duration.copyWith(goalMin: 1);

      test('several sessions in the span', () {
        final t = _tracker(createdAt: aMonday, modules: [hour], schedule: _daily);
        final entries = [
          _entry(aMonday.add(const Duration(hours: 1)), end: aMonday.add(const Duration(hours: 1, minutes: 30))),
          _entry(aMonday.add(const Duration(hours: 5)), end: aMonday.add(const Duration(hours: 5, minutes: 45))),
        ];
        final g = _goal(t, hour, entries, aMonday.add(const Duration(hours: 10)));
        expect(g.span!.currentPeriod.amount, closeTo(1.25, 1e-9));
        expect(g.span!.currentPeriodMeetsGoal, isTrue);
      });

      test('a session crossing midnight counts whole on its start day', () {
        final t = _tracker(createdAt: aMonday.subtract(const Duration(days: 1)), modules: [hour], schedule: _daily);
        final entries = [_entry(aMonday.subtract(const Duration(hours: 1)), end: aMonday.add(const Duration(hours: 1)))];
        final g = _goal(t, hour, entries, aMonday.add(const Duration(hours: 2)));
        expect(g.span!.currentPeriod.amount, 0);
        expect(g.span!.recentPeriods[g.span!.recentPeriods.length - 2].amount, closeTo(2, 1e-9));
      });

      test('streak: a completed day missing the goal breaks it, the in-progress day does not', () {
        final t = _tracker(createdAt: aMonday.subtract(const Duration(days: 3)), modules: [hour], schedule: _daily);
        final dayMinus2 = aMonday.subtract(const Duration(days: 2));
        final entries = [
          _entry(dayMinus2.add(const Duration(hours: 8)), end: dayMinus2.add(const Duration(hours: 9))),
          // Yesterday: nothing. Today so far: 20 minutes.
          _entry(aMonday.add(const Duration(hours: 1)), end: aMonday.add(const Duration(hours: 1, minutes: 20))),
        ];
        final g = _goal(t, hour, entries, aMonday.add(const Duration(hours: 2)));
        expect(g.span!.currentPeriodMeetsGoal, isFalse);
        expect(g.span!.currentStreak, 0);
      });

      test('rolling basis: the trailing window only counts the overlap inside it', () {
        final half = _duration.copyWith(goalMin: 0.5);
        final t = _tracker(
          createdAt: aMonday.subtract(const Duration(days: 10)),
          modules: [half],
          schedule: const TrackerSchedule(unit: PeriodUnit.day, basis: PeriodBasis.rolling),
        );
        final now = aMonday.add(const Duration(hours: 12));
        final entries = [
          _entry(now.subtract(const Duration(hours: 2)), end: now.subtract(const Duration(hours: 1))),
          _entry(now.subtract(const Duration(days: 2)), end: now.subtract(const Duration(days: 2) - const Duration(minutes: 30))),
        ];
        final g = _goal(t, half, entries, now);
        expect(g.span!.currentPeriod.amount, closeTo(1, 1e-9));
        expect(g.span!.currentPeriodMeetsGoal, isTrue);
      });
    });

    group('Number combines by its aggregation', () {
      test('a min and max goal compares against the aggregated value', () {
        final kg = _value.copyWith(goalMin: 60, goalMax: 80);
        final t = _tracker(createdAt: aMonday, modules: [kg], schedule: _daily);
        final entries = [
          _entry(aMonday.add(const Duration(hours: 7)), value: 90),
          _entry(aMonday.add(const Duration(hours: 8)), value: 75), // latest
        ];
        final g = _goal(t, kg, entries, aMonday.add(const Duration(hours: 9)));
        expect(g.span!.currentPeriod.amount, 75);
        expect(g.span!.currentPeriodMeetsGoal, isTrue);
      });

      test('sum (the default) adds the span up', () {
        const steps = ModuleDef(id: 'v', name: 'Steps', type: ModuleType.number, goalMin: 7000);
        final t = _tracker(createdAt: aMonday, modules: [steps], schedule: _daily);
        final entries = [
          _entry(aMonday.add(const Duration(hours: 8)), value: 3000),
          _entry(aMonday.add(const Duration(hours: 16)), value: 4500),
        ];
        final g = _goal(t, steps, entries, aMonday.add(const Duration(hours: 20)));
        expect(g.span!.currentPeriod.amount, 7500);
        expect(g.span!.currentPeriodMeetsGoal, isTrue);
      });

      test('average, max and min', () {
        final entries = [
          _entry(aMonday.add(const Duration(hours: 8)), value: 5),
          _entry(aMonday.add(const Duration(hours: 12)), value: 13),
          _entry(aMonday.add(const Duration(hours: 16)), value: 3),
        ];
        final now = aMonday.add(const Duration(hours: 20));
        num amount(NumericAggregation a) {
          final m = _value.copyWith(aggregation: a, goalMin: 0);
          return _goal(_tracker(createdAt: aMonday, modules: [m], schedule: _daily), m, entries, now).span!.currentPeriod.amount;
        }

        expect(amount(NumericAggregation.average), 7);
        expect(amount(NumericAggregation.max), 13);
        expect(amount(NumericAggregation.min), 3);
      });
    });

    group('Choice sums its picks\' weights', () {
      test('one pick per entry, summed over the span; an option without a weight adds 0', () {
        final mood = _mood.copyWith(goalMin: 4);
        final t = _tracker(createdAt: aMonday, modules: [mood], schedule: _weekly);
        final entries = [
          _picked(aMonday, ['Good']),
          _picked(aMonday.add(const Duration(days: 1)), ['Fine']),
          _picked(aMonday.add(const Duration(days: 2)), ['Low']),
        ];
        final g = _goal(t, mood, entries, aMonday.add(const Duration(days: 3)));
        expect(g.span!.currentPeriod.amount, 3);
        expect(g.span!.currentPeriodMeetsGoal, isFalse);
      });

      test('several picks in one entry add up, and the span combines entries by the aggregation', () {
        final mood = _mood.copyWith(multiSelect: true, aggregation: NumericAggregation.average, goalMin: 2);
        final t = _tracker(createdAt: aMonday, modules: [mood], schedule: _weekly);
        final entries = [
          _picked(aMonday, ['Good', 'Fine']), // 3
          _picked(aMonday.add(const Duration(days: 1)), ['Fine', 'Low']), // 1
          _entry(aMonday.add(const Duration(days: 1))), // nothing picked: not part of the average
        ];
        final g = _goal(t, mood, entries, aMonday.add(const Duration(days: 2)));
        expect(g.span!.currentPeriod.amount, 2);
        expect(g.span!.currentPeriodMeetsGoal, isTrue);
      });
    });
  });

  group('a module\'s goal per entry (no schedule)', () {
    final now = aMonday.add(const Duration(days: 3));

    test('Number: the last entry\'s value, whether it meets the goal, and the share of entries that do', () {
      final kg = _value.copyWith(goalMax: 80);
      final t = _tracker(createdAt: aMonday, modules: [kg]);
      final entries = [
        _entry(aMonday.add(const Duration(days: 2)), value: 78), // the last, though logged first
        _entry(aMonday, value: 85),
        _entry(aMonday.add(const Duration(days: 1)), value: 79),
        _entry(aMonday.add(const Duration(days: 1, hours: 1))), // left blank: not judged
      ];
      final g = _goal(t, kg, entries, now);
      expect(g.span, isNull);
      expect(g.latest, 78);
      expect(g.latestMeets, isTrue);
      expect(g.successRate, closeTo(2 / 3, 1e-9));
    });

    test('Yes/No: 1 for its target answer, 0 for the other', () {
      final done = _done.copyWith(goalMin: 1);
      final t = _tracker(createdAt: aMonday, modules: [done]);
      final entries = [_answer(aMonday), _answer(aMonday.add(const Duration(days: 1)), yes: false)];
      final g = _goal(t, done, entries, now);
      expect(g.latest, 0);
      expect(g.latestMeets, isFalse);
      expect(g.successRate, 0.5);
    });

    test('Duration: each entry\'s hours', () {
      final hour = _duration.copyWith(goalMin: 1);
      final t = _tracker(createdAt: aMonday, modules: [hour]);
      final entries = [
        _entry(aMonday.add(const Duration(hours: 8)), end: aMonday.add(const Duration(hours: 9, minutes: 30))),
        _entry(aMonday.add(const Duration(days: 1)), end: aMonday.add(const Duration(days: 1, minutes: 45))),
        _entry(aMonday.add(const Duration(days: 2))), // no length: not judged
      ];
      final g = _goal(t, hour, entries, now);
      expect(g.latest, closeTo(0.75, 1e-9));
      expect(g.latestMeets, isFalse);
      expect(g.successRate, 0.5);
    });

    test('Choice: one pick\'s weight, or several picks\' summed weights', () {
      final mood = _mood.copyWith(multiSelect: true, goalMin: 2);
      final t = _tracker(createdAt: aMonday, modules: [mood]);
      final g1 = _goal(t, mood, [_picked(aMonday, ['Fine'])], now);
      expect(g1.latest, 1);
      expect(g1.latestMeets, isFalse);
      final g2 = _goal(t, mood, [_picked(aMonday, ['Fine']), _picked(aMonday.add(const Duration(hours: 1)), ['Good', 'Fine'])], now);
      expect(g2.latest, 3);
      expect(g2.latestMeets, isTrue);
      expect(g2.successRate, 0.5);
    });

    test('no goal: the last amount still, but no verdict and no success rate; no entries: nothing', () {
      final t = _tracker(createdAt: aMonday, modules: const [_value]);
      final g = _goal(t, _value, [_entry(aMonday, value: 70)], now);
      expect(g.latest, 70);
      expect(g.latestMeets, isNull);
      expect(g.successRate, isNull);
      final none = _goal(t, _value.copyWith(goalMin: 1), [], now);
      expect(none.latest, isNull);
      expect(none.latestMeets, isNull);
      expect(none.successRate, isNull);
    });
  });
}
