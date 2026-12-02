// A regression guard (audit 2026-11-10), from when this went wrong: a timer's paused time is left out of its length (entry
// tiles, the insights engine, the export) but not out of the hours that
// Statistics, per-span goals and the tracker's overall number use
// (hoursInWindow in lib/stats/tracker_stats.dart).

import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/stats/module_periods.dart';
import 'package:opentracker/stats/tracker_stats.dart';

const _dur = ModuleDef(id: 'd', name: 'Time', type: ModuleType.duration, goalMin: 1.5, goalBasis: GoalBasis.perSpan);

final _tracker = Tracker(
  id: 't',
  name: 'Focus',
  colorValue: 0xFF2196F3,
  createdAt: DateTime(2026, 11, 1).millisecondsSinceEpoch,
  lastModified: 0,
  modules: const [_dur],
  schedule: const TrackerSchedule(),
);

int _ms(DateTime d) => d.millisecondsSinceEpoch;

void main() {
  setUp(() => activeCalendar = AppCalendar.gregorian);
  final now = DateTime(2026, 11, 10, 12);
  final day = (DateTime(2026, 11, 10), DateTime(2026, 11, 11));

  test('an ended timer paused for an hour: 1 h long, but its day counts 2 h', () {
    final e = TrackerEntry(
      id: 'a',
      trackerId: 't',
      start: _ms(DateTime(2026, 11, 10, 8)),
      endedAt: _ms(DateTime(2026, 11, 10, 10)),
      values: const {},
      lastModified: 0,
      pausedMs: const Duration(hours: 1).inMilliseconds,
    );
    expect(e.length(), const Duration(hours: 1), reason: 'the entry itself is right');
    final h = moduleAmount(_tracker, _dur, [e], day, now: now);
    expect(h, 1.0, reason: 'Statistics should show 1 h for the day');
  });

  test('a timer paused since 08:30: 0.5 h long, yet its day keeps growing to now', () {
    final e = TrackerEntry(
      id: 'b',
      trackerId: 't',
      start: _ms(DateTime(2026, 11, 10, 8)),
      running: true,
      pausedAt: _ms(DateTime(2026, 11, 10, 8, 30)),
      values: const {},
      lastModified: 0,
    );
    expect(e.length(now: now), const Duration(minutes: 30));
    expect(hoursInWindow([e], day.$1, day.$2, now, false), 0.5);
  });

  test('a per-span goal of 1.5 h is met by 1 h of real time plus a 1 h pause', () {
    final e = TrackerEntry(
      id: 'c',
      trackerId: 't',
      start: _ms(DateTime(2026, 11, 10, 8)),
      endedAt: _ms(DateTime(2026, 11, 10, 10)),
      values: const {},
      lastModified: 0,
      pausedMs: const Duration(hours: 1).inMilliseconds,
    );
    final g = computeModuleGoal(tracker: _tracker, module: _dur, entries: [e], now: now);
    expect(g.span!.currentPeriod.amount, 1.0);
    expect(g.span!.currentPeriodMeetsGoal, isFalse, reason: "1 h of 1.5 h");
  });
}
