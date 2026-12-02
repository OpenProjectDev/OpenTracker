// What the speed audits fixed, as contracts: no build copies every entry again
// (2026-11-18); a goal reads its entries once and a hidden page isn't rebuilt
// (2026-12-01); a chart builds the dates in view alone.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/statistics/heat_section.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/series_chart.dart';
import 'package:opentracker/stats/module_periods.dart';
import 'package:opentracker/stats/tracker_stats.dart';
import 'package:provider/provider.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

void main() {
  test('entriesFor hands out the same read-only list until the entries change', () async {
    final provider = TrackersProvider(repository: FakeTrackerRepository());
    await provider.load();
    final t = await provider.createTracker(
        name: 'W', colorValue: 0xFF2196F3, modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)]);
    final a = provider.entriesFor(t.id);
    expect(identical(a, provider.entriesFor(t.id)), isTrue, reason: 'a build does not copy the entries');
    expect(() => a.add(TrackerEntry(id: 'x', trackerId: t.id, start: 0, values: const {}, lastModified: 0)),
        throwsUnsupportedError);

    await provider.addEntry(t.id, values: const {}, start: DateTime.now());
    final b = provider.entriesFor(t.id);
    expect(identical(a, b), isFalse, reason: 'changed: a new list, so a cache can tell');
    expect(b, hasLength(1));
    expect(a, isEmpty, reason: 'the one handed out before is not changed under whoever holds it');

    await provider.deleteEntry(t.id, b.single.id);
    expect(provider.entriesFor(t.id), isEmpty);
    expect(provider.entriesFor('nobody'), isEmpty);
  });

  test("a goal's amounts are what its entries add up to, span by span", () {
    final r = math.Random(7);
    final today = DateTime(2026, 12, 1);
    const modules = [
      ModuleDef(id: 'n', name: 'N', type: ModuleType.number, goalMin: 5, goalBasis: GoalBasis.perSpan),
      ModuleDef(id: 'd', name: 'D', type: ModuleType.duration, goalMin: 1, goalBasis: GoalBasis.perSpan),
      ModuleDef(id: 'y', name: 'Y', type: ModuleType.yesNo, goalMin: 1, goalBasis: GoalBasis.perSpan),
    ];
    for (final calendar in AppCalendar.values) {
      activeCalendar = calendar;
      for (final unit in [PeriodUnit.day, PeriodUnit.week, PeriodUnit.month]) {
        for (final basis in PeriodBasis.values) {
          final t = Tracker(
              id: 't',
              name: 'T',
              colorValue: 0xFF2196F3,
              createdAt: addDays(today, -200).millisecondsSinceEpoch,
              lastModified: 0,
              modules: modules,
              schedule: TrackerSchedule(unit: unit, basis: basis));
          final entries = [
            for (var i = 0; i < 300; i++)
              () {
                final at = addDays(today, -r.nextInt(200)).add(Duration(minutes: r.nextInt(1440)));
                return TrackerEntry(
                    id: '$i',
                    trackerId: 't',
                    start: at.millisecondsSinceEpoch,
                    endedAt: at.add(Duration(minutes: r.nextInt(200))).millisecondsSinceEpoch,
                    values: {if (r.nextBool()) 'n': r.nextInt(9).toDouble(), if (r.nextBool()) 'y': r.nextBool()},
                    lastModified: 0);
              }(),
          ];
          final now = today.add(const Duration(hours: 20));
          for (final m in modules) {
            final goal = computeModuleGoal(tracker: t, module: m, entries: entries, now: now);
            for (final p in goal.span!.recentPeriods) {
              final whole = moduleAmount(t, m, entries, (p.start, p.end), now: now) ?? 0;
              expect(p.amount, closeTo(whole, 1e-9), reason: '$calendar $unit $basis ${m.id} ${p.start}');
            }
          }
        }
      }
    }
    activeCalendar = AppCalendar.gregorian;
  });

  testWidgets('a page that is not showing is not rebuilt, and catches up when it shows', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final provider = tester.element(find.byType(MainPage)).read<TrackersProvider>();
    final t = await provider.createTracker(
        name: 'W', colorValue: 0xFF2196F3, modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)]);
    await goToTab(tester, kStatisticsTab);
    await goToTab(tester, kHomeTab);
    await provider.addEntry(t.id, values: const {});
    await tester.pumpAndSettle();
    final heats = find.byType(HeatSection, skipOffstage: false);
    expect(tester.widget<HeatSection>(heats).refs.single.entries, isEmpty, reason: 'left as it was while hidden');
    await goToTab(tester, kStatisticsTab);
    expect(tester.widget<HeatSection>(find.byType(HeatSection)).refs.single.entries, hasLength(1));
  });

  testWidgets('a chart holding hundreds of days builds the dates in view alone', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SeriesChart(
          lines: [
            ChartLine(
                id: 'a',
                color: Colors.blue,
                values: [for (var i = 0; i < 400; i++) i % 7 + 1.0],
                mark: ChartMark.bar,
                reading: false,
                whole: true,
                axis: (v) => '$v',
                amount: (v) => '$v'),
          ],
          labels: [for (var i = 0; i < 400; i++) 'd$i'],
          titleOf: (i) => 'd$i',
          selected: 399,
          now: 399,
          hintId: 'probe',
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final dates = find.textContaining(RegExp(r'^d\d+$'), skipOffstage: false);
    expect(dates, findsWidgets);
    expect(dates.evaluate().length, lessThan(40));
    expect(find.text('d399'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
