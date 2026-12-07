// Statistics in sections (developer, 2026-11-30): the heatmap calendar, the
// graph of up to three series and the bars of up to three, and the maths under
// them.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/aggregation/tracker_ref.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/app/theme.dart' show contrastOf;
import 'package:opentracker/pages/statistics/series_text.dart' show colorDistance, distinctColors;
import 'package:opentracker/shared/ui/surfaces.dart' show SectionTitleBand;
import 'package:opentracker/stats/series_analysis.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/numeric_aggregation.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/tracker_text.dart' show isolated;
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/shared/ui/heat_calendar.dart';
import 'package:opentracker/shared/ui/scroll_hint.dart';
import 'package:opentracker/shared/ui/segmented_pills.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/series_chart.dart';
import 'package:opentracker/stats/module_periods.dart';
import 'package:opentracker/stats/series_relations.dart';
import 'package:opentracker/stats/stat_series.dart';
import 'package:provider/provider.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

/// A module's series as its dropdown names it.
String _label(String tracker, String module) => '${isolated(tracker)} · ${isolated(module)}';
String _flag(String tracker) => isolated(tracker);

const _water = ModuleDef(id: 'ml', name: 'Amount', type: ModuleType.number, unit: 'ml', primary: true);
const _weight =
    ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number, unit: 'kg', aggregation: NumericAggregation.latest);
const _teeth = ModuleDef(id: 'f', name: '', type: ModuleType.flag);
const _fast = ModuleDef(id: 'y', name: 'Fasted', type: ModuleType.yesNo);
const _sleep = ModuleDef(id: 's', name: 'Sleep', type: ModuleType.duration, wholeOnEndDay: true);
const _nap = ModuleDef(id: 'n', name: 'Nap', type: ModuleType.duration, separate: true);
const _mood = ModuleDef(id: 'm', name: 'Mood', type: ModuleType.choice, aggregation: NumericAggregation.average, choices: [
  ChoiceOption('Low', weight: 1),
  ChoiceOption('High', weight: 5),
]);
const _gym = ModuleDef(id: 'c', name: 'Kind', type: ModuleType.choice, choices: [
  ChoiceOption('Run', modules: [ModuleDef(id: 'held', name: 'Length', type: ModuleType.duration)]),
  ChoiceOption('Lift'),
]);

Tracker _tracker(String id, String name, List<ModuleDef> modules, {int order = 0}) => Tracker(
    id: id,
    name: name,
    colorValue: 0xFF2196F3,
    createdAt: 0,
    lastModified: 0,
    sortOrder: order,
    withTime: true,
    modules: modules);

TrackerEntry _entry(String id, String tracker, DateTime at, Map<String, Object?> values, {DateTime? end}) =>
    TrackerEntry(
        id: id,
        trackerId: tracker,
        start: at.millisecondsSinceEpoch,
        endedAt: end?.millisecondsSinceEpoch,
        values: values,
        lastModified: 1);

/// Random entries of every kind over the days before [today].
List<TrackerRef> _random(DateTime today, {int seed = 3, int days = 120}) {
  final r = math.Random(seed);
  final all = _tracker('a', 'All', const [_sleep, _nap, _water, _weight, _teeth, _fast, _mood, _gym]);
  final entries = <TrackerEntry>[];
  for (var i = 0; i < 400; i++) {
    final day = addDays(today, -r.nextInt(days));
    final at = day.add(Duration(hours: r.nextInt(24), minutes: r.nextInt(60)));
    final nap = at.add(Duration(minutes: r.nextInt(300)));
    entries.add(_entry('e$i', 'a', at, {
      if (r.nextBool()) 'ml': r.nextInt(500).toDouble(),
      if (r.nextInt(4) == 0) 'kg': 70 + r.nextInt(30) / 10,
      if (r.nextBool()) 'y': r.nextBool(),
      if (r.nextBool()) 'm': [r.nextBool() ? 'Low' : 'High'],
      if (r.nextBool()) ...{'c': ['Run'], 'held': r.nextInt(90)},
      if (r.nextInt(3) == 0) ...{
        'n': 20.0 + r.nextInt(60),
        spanKey('n'): {'from': nap.millisecondsSinceEpoch, 'to': nap.add(const Duration(minutes: 30)).millisecondsSinceEpoch},
      },
    }, end: r.nextBool() ? at.add(Duration(minutes: r.nextInt(600))) : null));
  }
  return [TrackerRef(tracker: all, entries: entries)];
}

void main() {
  final today = DateTime(2026, 11, 29);

  group('the maths', () {
    test("a series' amount per span is the module's amount for it, whatever the module", () {
      for (final calendar in AppCalendar.values) {
        activeCalendar = calendar;
        final refs = _random(today);
        for (final span in StatSpan.values) {
          final spans = spansBetween(span, addDays(today, -120), today);
          for (final s in allSeries(refs)) {
            final m = s.module;
            // An option's series is its own count: see the next test.
            if (m == null || s.option != null) continue;
            final values = seriesValues(s, refs, spans, now: today.add(const Duration(hours: 23)));
            for (var i = 0; i < spans.length; i++) {
              var whole = moduleAmount(refs.single.tracker, m, refs.single.entries, spans[i],
                  now: today.add(const Duration(hours: 23)));
              if (whole == 0 && s.kind != SeriesKind.measure) whole = null;
              if (whole == null) {
                expect(values[i], isNull, reason: '$calendar $span ${m.id} $i');
              } else {
                expect(values[i], closeTo(whole, 1e-9), reason: '$calendar $span ${m.id} $i');
              }
            }
          }
        }
      }
      activeCalendar = AppCalendar.gregorian;
    });

    test("a Choice is one series per option, counting the entries that picked it; with no scores it has none of its own", () {
      activeCalendar = AppCalendar.gregorian;
      const who = ModuleDef(
        id: 'w',
        name: 'Who',
        type: ModuleType.choice,
        choices: [ChoiceOption('Mr X'), ChoiceOption('Mr Y'), ChoiceOption('Mr Z')],
        multiSelect: true,
      );
      final weed = _tracker('wd', 'Weed', const [who, _fast]);
      final refs = [
        TrackerRef(tracker: weed, entries: [
          _entry('1', 'wd', today.add(const Duration(hours: 8)), {'w': ['Mr X', 'Mr Y'], 'y': true}),
          _entry('2', 'wd', today.add(const Duration(hours: 9)), {'w': ['Mr X'], 'y': true}),
          _entry('3', 'wd', addDays(today, -1).add(const Duration(hours: 9)), {'w': ['Mr Z'], 'y': true}),
        ]),
      ];
      final all = allSeries(refs);
      expect([for (final s in all) if (s.ref != null && s.module?.id == 'w' && s.option == null) s], isEmpty,
          reason: "the Choice's own series would only repeat the tracker's entries");
      final options = {for (final s in all) if (s.option != null) s.option!: s};
      expect(options.keys, ['Mr X', 'Mr Y', 'Mr Z']);
      final spans = [(addDays(today, -1), today), (today, addDays(today, 1))];
      expect(seriesValues(options['Mr X']!, refs, spans), [null, 2]);
      expect(seriesValues(options['Mr Y']!, refs, spans), [null, 1]);
      expect(seriesValues(options['Mr Z']!, refs, spans), [1, null]);
      expect([for (final c in countedBy(options['Mr X']!, refs)) c.entry.id]..sort(), ['1', '2']);
      // A pick kept from before the Choice was only its options: the tracker's entries.
      expect(seriesById(refs)[const StatSeries().id], isNotNull);
      expect(seriesById(refs)['m:wd:w']?.ref, isNotNull);
    });

    test('entries are counted by the day they are filed, misses left out', () {
      activeCalendar = AppCalendar.gregorian;
      final teeth = _tracker('t', 'Teeth', const [_fast]);
      final refs = [
        TrackerRef(tracker: teeth, entries: [
          _entry('1', 't', today.add(const Duration(hours: 8)), {'y': true}),
          _entry('2', 't', today.add(const Duration(hours: 9)), {'y': false}),
        ]),
      ];
      final spans = [(addDays(today, -1), today), (today, addDays(today, 1))];
      expect(seriesValues(const StatSeries(), refs, spans), [null, 1]);
      expect(seriesValues(StatSeries(ref: refs.single), refs, spans), [null, 1]);
    });

    test('spans: contiguous, at least five, capped, ending with the last day, in both calendars', () {
      for (final calendar in AppCalendar.values) {
        activeCalendar = calendar;
        for (final span in StatSpan.values) {
          for (final back in [0, 3, 40, 800, 20000]) {
            final spans = spansBetween(span, addDays(today, -back), today);
            final reason = '$calendar $span $back';
            expect(spans.length, inInclusiveRange(5, maxSpans(span)), reason: reason);
            expect(spanIndex(spans, today), spans.length - 1, reason: reason);
            for (var i = 1; i < spans.length; i++) {
              expect(spans[i].$1, spans[i - 1].$2, reason: reason);
            }
            if (spans.length < maxSpans(span)) {
              expect(spans.first.$1.isAfter(addDays(today, -back)), isFalse, reason: reason);
            }
          }
        }
      }
      activeCalendar = AppCalendar.jalali;
      // 1 Farvardin 1405.
      expect(spanBounds(StatSpan.year, today), (DateTime(2026, 3, 21), DateTime(2027, 3, 21)));
      activeCalendar = AppCalendar.gregorian;
      expect(spanBounds(StatSpan.year, today), (DateTime(2026), DateTime(2027)));
    });

    test('kinds', () {
      final t = _tracker('a', 'A', const [_sleep, _nap, _water, _weight, _teeth, _fast, _mood, _gym]);
      final r = TrackerRef(tracker: t, entries: const []);
      StatSeries of(ModuleDef m) => StatSeries(ref: r, module: m);
      expect([for (final m in [_sleep, _water, _weight, _teeth, _fast, _mood, _gym]) of(m).kind], [
        SeriesKind.sum,
        SeriesKind.sum,
        SeriesKind.measure,
        SeriesKind.count,
        SeriesKind.count,
        SeriesKind.measure,
        SeriesKind.count,
      ]);
    });

    test('a scale runs from near its lowest to its highest, never under zero, whole for counts', () {
      final wide = chartScale(2, 87);
      expect(wide.low, 0);
      expect(wide.high, greaterThanOrEqualTo(87));
      expect(chartScale(1, 1, whole: true), (low: 0.0, high: 2.0, step: 1.0));
      expect(chartScale(0, 0), (low: 0.0, high: 1.0, step: .5));
      for (final (low, high) in [(70.2, 72.9), (1800.0, 2400.0), (6.5, 8.25)]) {
        final scale = chartScale(low, high);
        // The lowest keeps some height; the bottom is far from zero.
        expect(low - scale.low, greaterThanOrEqualTo(scale.step * .25), reason: '$low');
        expect(scale.low, greaterThan(low / 2), reason: '$low');
        expect(scale.high, greaterThanOrEqualTo(high), reason: '$high');
      }
      final one = chartScale(52, 52);
      expect(one.low, lessThan(52));
      expect(one.high, greaterThan(52));
      // Bars stand on zero.
      expect(chartScale(1800, 2400, fromZero: true).low, 0);
      expect(chartScale(1800, 2400, fromZero: true).high, greaterThanOrEqualTo(2400));
      expect(chartScale(0, 0, fromZero: true), (low: 0.0, high: 1.0, step: 1.0));
    });

    test('colors: a tracker keeps its own; the same color again is shaded apart', () {
      const surface = Color(0xFF1E1F21);
      const blue = Color(0xFF2196F3), pink = Color(0xFFE91E8C);
      expect(distinctColors(const [blue, pink], surface), const [blue, pink]);
      for (final own in [blue, const Color(0xFF000000), const Color(0xFFFFFFFF), const Color(0xFF9E9E9E)]) {
        for (final on in [surface, const Color(0xFFF8F9FF)]) {
          final shown = distinctColors([own, own, own, own], on);
          for (var i = 0; i < shown.length; i++) {
            expect(contrastOf(shown[i], on), greaterThanOrEqualTo(1.7), reason: '$own on $on: $i');
            for (var j = 0; j < i; j++) {
              expect(colorDistance(shown[i], shown[j]), greaterThan(60), reason: '$own on $on: $i $j');
            }
          }
        }
      }
    });

    TrackerRef ref(String id, List<ModuleDef> modules, List<TrackerEntry> entries, {int age = 400}) => TrackerRef(
        tracker: Tracker(
            id: id,
            name: id,
            colorValue: 0xFF2196F3,
            createdAt: addDays(today, -age).millisecondsSinceEpoch,
            lastModified: 0,
            withTime: true,
            modules: modules),
        entries: entries);
    TrackerEntry at(String tracker, int ago, Map<String, Object?> values, {int hour = 9}) =>
        _entry('$tracker$ago.$hour', tracker, addDays(today, -ago).add(Duration(hours: hour)), values);
    final noon = today.add(const Duration(hours: 12));

    test('the span before: whole, or to the same day while this one is going', () {
      activeCalendar = AppCalendar.gregorian;
      final going = comparedSpans(StatSpan.month, today, today);
      expect(going.soFar, isTrue);
      expect(going.current, (DateTime(2026, 11), DateTime(2026, 12)));
      expect(going.before, (DateTime(2026, 10), DateTime(2026, 10, 30)));
      final past = comparedSpans(StatSpan.month, DateTime(2026, 9, 5), today);
      expect((past.soFar, past.before), (false, (DateTime(2026, 8), DateTime(2026, 9))));
      final average = comparedSpans(StatSpan.month, today, today, sameDays: false);
      expect((average.soFar, average.before), (false, (DateTime(2026, 10), DateTime(2026, 11))));
      expect(comparedSpans(StatSpan.day, today, today).soFar, isFalse);
      // A shorter month before a longer one: never past its end.
      final march = comparedSpans(StatSpan.month, DateTime(2026, 3, 31), DateTime(2026, 3, 31));
      expect(march.before, (DateTime(2026, 2), DateTime(2026, 3)));
    });

    test('relations: with and without, and the next day, over whole days', () {
      activeCalendar = AppCalendar.gregorian;
      // A workout every third day of the last thirty (one today, left out);
      // the mood is High the day after one and Low otherwise.
      final workout = ref('g', const [_teeth],
          [for (var i = 3; i <= 30; i += 3) at('g', i, const {}), at('g', 0, const {})],
          age: 30);
      final mood = ref('m', const [_mood], [
        for (var i = 0; i <= 30; i++)
          at('m', i, {
            'm': [i % 3 == 2 ? 'High' : 'Low']
          }),
      ], age: 30);
      final check = relationChecks(StatSeries(ref: mood, module: _mood), [StatSeries(ref: workout, module: _teeth)],
          [mood, workout],
          now: noon).single;
      expect(check.same.on, (average: 1.0, days: 10));
      expect(check.same.off, (average: 3.0, days: 20));
      expect(check.next.on, (average: 5.0, days: 10));
      expect(check.next.off, (average: 1.0, days: 19));
      expect(check.rNext, closeTo(1, 1e-9));
      expect(check.rSame, lessThan(0));
    });

    test('relations: a reading splits into higher and lower; several others also all against none', () {
      activeCalendar = AppCalendar.gregorian;
      final a = ref('a', const [_water], [
        for (var i = 1; i <= 8; i++) at('a', i, {'ml': i <= 4 ? 100.0 : 10.0})
      ], age: 8);
      final b = ref('b', const [_weight], [
        for (var i = 1; i <= 8; i++) at('b', i, {'kg': i <= 4 ? 80.0 : 70.0})
      ], age: 8);
      final c = ref('c', const [_teeth], [for (var i = 1; i <= 8; i += 2) at('c', i, const {})], age: 8);
      final checks = relationChecks(StatSeries(ref: a, module: _water),
          [StatSeries(ref: b, module: _weight), StatSeries(ref: c, module: _teeth)], [a, b, c],
          now: noon);
      expect(checks, hasLength(3));
      expect(checks[0].same, (on: (average: 100.0, days: 4), off: (average: 10.0, days: 4)));
      expect(checks[2].other, isNull);
      // All: heavier and a flag (days 1 and 3). None: lighter and no flag (6 and 8).
      expect(checks[2].same, (on: (average: 100.0, days: 2), off: (average: 10.0, days: 2)));
    });

    test('patterns: weekdays, hours and gaps', () {
      activeCalendar = AppCalendar.gregorian;
      // Sundays the 29th (today), 22nd and 15th; Wednesday the 18th.
      final w = ref('w', const [_water], [
        at('w', 0, {'ml': 999.0}),
        at('w', 7, {'ml': 100.0}, hour: 7),
        at('w', 11, {'ml': 60.0}, hour: 22),
        at('w', 14, {'ml': 300.0}),
      ]);
      final series = StatSeries(ref: w, module: _water);
      final week = weekdayPattern(series, [w], now: noon);
      expect(week[DateTime.sunday - 1], 200, reason: 'today is not over');
      expect(week[DateTime.wednesday - 1], 60, reason: 'the Wednesday with none says nothing');
      expect(week[DateTime.monday - 1], isNull);
      final counted = weekdayPattern(StatSeries(ref: w), [w], now: noon);
      expect(counted[DateTime.wednesday - 1], .5, reason: 'a count: one over two Wednesdays');
      expect(counted[DateTime.monday - 1], 0);
      final hours = hourPattern(series, [w], now: noon);
      expect((hours[7], hours[9], hours[22]), (1, 2, 1));
      expect(gapPattern(series, [w], now: noon), (last: today.add(const Duration(hours: 9)), usual: 4, longest: 7));
      expect(gapPattern(StatSeries(ref: w, module: _weight), [w], now: noon), isNull);
    });
  });

  group('the page', () {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);

    Future<void> open(WidgetTester tester) async {
      useTallViewport(tester, height: 6000);
      final repo = FakeTrackerRepository();
      await repo.upsertTracker(_tracker('w', 'Water', const [_water]));
      await repo.upsertTracker(_tracker('b', 'Body', const [_weight], order: 1));
      await repo.upsertTracker(_tracker('t', 'Teeth', const [_teeth], order: 2));
      for (var i = 0; i < 40; i++) {
        final at = addDays(day, -i).add(const Duration(hours: 9));
        await repo.addEntry(_entry('w$i', 'w', at, {'ml': 200.0 + i}));
        if (i % 3 == 0) await repo.addEntry(_entry('b$i', 'b', at, {'kg': 70.0 + i / 10}));
        if (i.isEven) await repo.addEntry(_entry('t$i', 't', at, const {}));
      }
      await tester.pumpWidget(testApp(repository: repo));
      await tester.pumpAndSettle();
      await goToTab(tester, kStatisticsTab);
    }

    SettingsProvider settings(WidgetTester tester) =>
        tester.element(find.byType(MainPage, skipOffstage: false)).read<SettingsProvider>();

    SeriesChart chart(WidgetTester tester, String section) => tester
        .widget<SeriesChart>(find.descendant(of: _key('stats.$section'), matching: find.byType(SeriesChart)));

    Future<void> reset(WidgetTester tester, String dropdown) async {
      final button = find.descendant(of: _key(dropdown), matching: _key('seriesReset'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<void> choose(WidgetTester tester, String dropdown, String label) async {
      await tester.ensureVisible(_key(dropdown));
      await tester.pumpAndSettle();
      await tester.tap(_key(dropdown));
      await tester.pumpAndSettle();
      // A row of the open menu (the same words stand on other dropdowns).
      final menu = find.byWidgetPredicate((w) => w is HintedScroll && w.id == ScrollHint.menu);
      final row = find.descendant(of: menu, matching: find.text(label));
      await tester.scrollUntilVisible(row, 72, scrollable: find.descendant(of: menu, matching: find.byType(Scrollable)));
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    testWidgets('no tracker has an item for its entries beside its name', (tester) async {
      await open(tester);
      await tester.ensureVisible(_key('graphSeries_0'));
      await tester.pumpAndSettle();
      await tester.tap(_key('graphSeries_0'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Entries'), findsNothing);
      expect(find.textContaining('entries'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets("a flagged tracker is one item, its name alone; every entry together is the calendar's",
        (tester) async {
      await open(tester);
      Finder rows(String label) => find.descendant(
          of: find.byWidgetPredicate((w) => w is HintedScroll && w.id == ScrollHint.menu), matching: find.text(label));
      await tester.ensureVisible(_key('graphSeries_0'));
      await tester.pumpAndSettle();
      await tester.tap(_key('graphSeries_0'));
      await tester.pumpAndSettle();
      expect(rows('All entries'), findsNothing);
      expect(rows(_label('Teeth', 'Entries')), findsNothing);
      expect(rows(_label('Teeth', 'Flag')), findsNothing);
      await tester.scrollUntilVisible(rows(_flag('Teeth')), 72,
          scrollable: find.descendant(
              of: find.byWidgetPredicate((w) => w is HintedScroll && w.id == ScrollHint.menu),
              matching: find.byType(Scrollable)));
      expect(rows(_flag('Teeth')), findsOneWidget);
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      // Picks kept from before: the entries are the Flag, every entry is none.
      await settings(tester).setStatsPicks('graph', ['all', 'e:t', 'm:t:f']);
      await tester.pumpAndSettle();
      expect([for (final l in chart(tester, 'graph').lines) l.id], ['m:t:f']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the calendar: toned for a module only, no day total, a day picked is the app day', (tester) async {
      await open(tester);
      HeatCalendar heat() => tester.widget<HeatCalendar>(find.byType(HeatCalendar));
      expect(heat().selected, day);
      // Every entry to begin with.
      expect(heat().toned, isFalse);
      expect(_key('heatEntry_w0'), findsOneWidget);
      expect(_key('heatEntry_t0'), findsOneWidget);
      expect(find.descendant(of: _key('heatSeries'), matching: _key('seriesReset')), findsNothing);
      await choose(tester, 'heatSeries', _label('Water', 'Amount'));
      expect(settings(tester).statsPicks('calendar'), ['m:w:ml']);
      await reset(tester, 'heatSeries');
      expect(settings(tester).statsPicks('calendar'), ['all']);
      await choose(tester, 'heatSeries', _label('Water', 'Amount'));
      expect(_key('heatEntry_t0'), findsNothing);
      expect(heat().toned, isTrue);
      expect(_key('heatTotal'), findsNothing);
      await choose(tester, 'heatSeries', _flag('Water'));
      expect(heat().toned, isFalse, reason: "a tracker's entries aren't a module");
      await choose(tester, 'heatSeries', _label('Water', 'Amount'));

      // Another day of the month, if it has one before today; else a month back.
      // The month is the calendar's own (Jalali here): it can begin in the
      // month before, so compare with its bounds, not the Gregorian month
      // (it failed from the 2nd to the 21st of every month).
      var other = addDays(day, -1);
      if (other.isBefore(heat().from) || other.isAfter(heat().to)) {
        await tester.tap(_key('heatMonth'), warnIfMissed: false);
        await tester.pumpAndSettle();
        appDay.value = other;
        await tester.pumpAndSettle();
      } else {
        await tester.tap(_key('heat_${other.year}_${other.month}_${other.day}'));
        await tester.pumpAndSettle();
      }
      expect(appDay.value, other);
      expect(heat().selected, other);
      expect(_key('heatEntry_w1'), findsOneWidget);
      // Tapped again: back to today.
      await tester.tap(_key('heat_${other.year}_${other.month}_${other.day}'));
      await tester.pumpAndSettle();
      expect(appDay.value, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the calendar: any day can be picked, an empty one past or before the first entry too', (tester) async {
      DateTime? picked;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: HeatCalendar(
            from: DateTime(2026, 5, 1),
            to: DateTime(2026, 5, 31),
            values: {DateTime(2026, 5, 20): 2},
            calendar: AppCalendar.gregorian,
            amount: (v) => '$v',
            activeFrom: DateTime(2026, 5, 20),
            onPick: (d) => picked = d,
          ),
        ),
      ));
      // Before the first entry, empty; and after it, empty.
      await tester.tap(_key('heat_2026_5_3'));
      expect(picked, DateTime(2026, 5, 3));
      await tester.tap(_key('heat_2026_5_27'));
      expect(picked, DateTime(2026, 5, 27));
    });

    testWidgets('the graph: up to three series, amounts as areas and counts as points; days, months, years',
        (tester) async {
      await open(tester);
      var lines = chart(tester, 'graph').lines;
      expect([for (final l in lines) (l.id, l.mark)], [('m:w:ml', ChartMark.area)]);
      expect(_key('graphSeries_1'), findsOneWidget);
      expect(_key('graphSeries_2'), findsNothing);

      await choose(tester, 'graphSeries_1', _label('Body', 'Weight'));
      await choose(tester, 'graphSeries_2', _flag('Teeth'));
      lines = chart(tester, 'graph').lines;
      expect([for (final l in lines) (l.id, l.mark, l.reading)], [
        ('m:w:ml', ChartMark.area, false),
        ('m:b:kg', ChartMark.area, true),
        ('m:t:f', ChartMark.points, false),
      ]);
      expect({for (final l in lines) l.color}, hasLength(3));
      expect(_key('graphSeries_3'), findsNothing, reason: 'three at most');

      final daily = chart(tester, 'graph');
      expect(daily.labels.length, 40);
      expect(daily.selected, 39);
      await tester.tap(find.descendant(of: _key('graphSpan'), matching: find.text('Month')));
      await tester.pumpAndSettle();
      expect(chart(tester, 'graph').labels.length, 5, reason: 'at least five');
      await tester.tap(find.descendant(of: _key('graphSpan'), matching: find.text('Year')));
      await tester.pumpAndSettle();
      expect(settings(tester).statsPicks('graphSpan'), ['year']);

      await reset(tester, 'graphSeries_0');
      expect([for (final l in chart(tester, 'graph').lines) l.id], ['m:b:kg', 'm:t:f']);
      await reset(tester, 'graphSeries_1');
      await reset(tester, 'graphSeries_0');
      expect(find.descendant(of: _key('graphSeries_0'), matching: _key('seriesReset')), findsNothing,
          reason: 'nothing to take out');
      expect(find.descendant(of: _key('stats.graph'), matching: find.byType(SeriesChart)), findsNothing);
      expect(_key('graphSeries_0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the bars: side by side, their own picks and spans; a touch tells the amounts', (tester) async {
      await open(tester);
      var bars = chart(tester, 'bars');
      expect([for (final l in bars.lines) l.mark], [ChartMark.bar]);
      expect(find.descendant(of: _key('barsSpan'), matching: find.text('Week')), findsOneWidget);
      await choose(tester, 'barsSeries_1', _flag('Water'));
      bars = chart(tester, 'bars');
      expect([for (final l in bars.lines) (l.id, l.mark)], [('m:w:ml', ChartMark.bar), ('e:w', ChartMark.bar)]);
      // The graph keeps its own.
      expect(chart(tester, 'graph').lines, hasLength(1));
      final plot = find.descendant(of: _key('stats.bars'), matching: _key('seriesPlot'));
      await tester.ensureVisible(plot);
      await tester.pumpAndSettle();
      final box = tester.getRect(find.descendant(of: _key('stats.bars'), matching: find.byType(SeriesChart)));
      final g = await tester.startGesture(Offset(box.right - 40, box.top + 120));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('ml'), findsWidgets);
      await g.up();
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a chart has its spans and no second row; under it the span before', (tester) async {
      await open(tester);
      // No averages (developer, 2026-12-01).
      for (final chartKey in ['graph', 'bars']) {
        expect(find.descendant(of: _key('stats.$chartKey'), matching: find.byType(SegmentedPills<int>)), findsNothing);
        expect(find.descendant(of: _key('stats.$chartKey'), matching: find.byType(SegmentedPills<bool>)), findsNothing);
      }
      // Today's 200 against yesterday's 201.
      expect(find.descendant(of: _key('graphCompare'), matching: find.textContaining('−')), findsOneWidget);
      await tester.tap(find.descendant(of: _key('graphSpan'), matching: find.text('Month')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: _key('stats.graph'), matching: find.byType(SegmentedPills<bool>)), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets("patterns: a Yes/No's and a Choice's answers, in a span or ever", (tester) async {
      useTallViewport(tester, height: 6000);
      final repo = FakeTrackerRepository();
      await repo.upsertTracker(_tracker('g', 'Gym', const [_fast, _gym]));
      for (var i = 0; i < 4; i++) {
        // Two today, two over a year ago.
        final at = addDays(day, i < 2 ? 0 : -400).add(Duration(hours: i));
        await repo.addEntry(_entry('g$i', 'g', at, {'y': i != 1, 'c': [i == 3 ? 'Lift' : 'Run']}));
      }
      await tester.pumpWidget(testApp(repository: repo));
      await tester.pumpAndSettle();
      await goToTab(tester, kStatisticsTab);
      await tester.tap(find.text('Patterns'));
      await tester.pumpAndSettle();
      Finder count(String key, String n) => find.descendant(of: _key(key), matching: find.text(n));
      expect(count('answer_y_yes', '1'), findsOneWidget);
      expect(count('answer_y_no', '1'), findsOneWidget);
      expect(_key('answer_c_0'), findsNothing);
      // One time frame for the whole section, said once (developer,
      // 2026-12-01).
      expect(find.descendant(of: _key('stats.patterns'), matching: find.textContaining('Last 90')), findsNothing);
      await tester.tap(find.descendant(of: _key('patternsFrame'), matching: find.text('1 year')));
      await tester.pumpAndSettle();
      expect(count('answer_y_yes', '1'), findsOneWidget, reason: 'over a year ago is outside');
      await tester.tap(find.descendant(of: _key('patternsFrame'), matching: find.text('All')));
      await tester.pumpAndSettle();
      expect(count('answer_y_yes', '3'), findsOneWidget);
      // A tracker's entries: every one of its answers, each under its name.
      await choose(tester, 'patternsSeries', _flag('Gym'));
      expect(count('answer_c_0', '3'), findsOneWidget);
      expect(count('answer_c_1', '1'), findsOneWidget);
      expect(_key('answers_c'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('relations: two to four picked; patterns of one; no tracker chips', (tester) async {
      await open(tester);
      expect(_key('statsTrackers'), findsNothing);
      await tester.tap(find.text('Relations'));
      await tester.pumpAndSettle();
      // Two empty dropdowns, nothing under them.
      expect(_key('relationsSeries_1'), findsOneWidget);
      expect(_key('relationsSeries_2'), findsNothing);
      expect(find.descendant(of: _key('stats.relations'), matching: find.text('Add data')), findsNWidgets(2));
      // Each says what it is for.
      expect(find.text('Look at'), findsOneWidget);
      expect(find.text('Compare with'), findsOneWidget);
      // The second filled first stays the second.
      await choose(tester, 'relationsSeries_1', _label('Body', 'Weight'));
      expect(settings(tester).statsPicks('relations'), ['', 'm:b:kg']);
      expect(_key('relation_m:b:kg'), findsNothing);
      await choose(tester, 'relationsSeries_0', _label('Water', 'Amount'));
      expect(_key('relation_m:b:kg'), findsOneWidget);
      // Each pair of bars with its sentence; with too few days, neither, and
      // that is said (developer, 2026-12-01).
      for (final block in _key('none_m:b:kg').evaluate().isEmpty ? ['same', 'next'] : <String>[]) {
        final none = _key('${block}_none_m:b:kg');
        if (none.evaluate().isNotEmpty) {
          expect(find.descendant(of: none, matching: find.text('Not enough data')), findsOneWidget);
          expect(_key('${block}_on_m:b:kg'), findsNothing);
          expect(_key('${block}_says_m:b:kg'), findsNothing);
        } else {
          expect(tester.widget<InkText>(_key('${block}_says_m:b:kg')).data,
              matches(RegExp(r'(more|less) .*higher|No difference')));
          expect(find.descendant(of: _key('${block}_on_m:b:kg'), matching: find.textContaining('higher')),
              findsOneWidget);
        }
      }
      // Its own time frame, as the other sections.
      await tester.tap(find.descendant(of: _key('relationsFrame'), matching: find.text('All')));
      await tester.pumpAndSettle();
      expect(settings(tester).statsPicks('relationsFrame'), ['0']);
      expect(find.textContaining('Last 90'), findsNothing);
      expect(_key('relation_all'), findsNothing);
      await choose(tester, 'relationsSeries_2', _flag('Teeth'));
      expect(_key('relation_m:t:f'), findsOneWidget);
      expect(_key('relation_all'), findsOneWidget);
      await choose(tester, 'relationsSeries_3', _flag('Water'));
      expect(_key('relationsSeries_4'), findsNothing, reason: 'four at most');
      expect(settings(tester).statsPicks('relations'), ['m:w:ml', 'm:b:kg', 'm:t:f', 'e:w']);
      // One taken out leaves its dropdown empty, where it was.
      await reset(tester, 'relationsSeries_1');
      expect(settings(tester).statsPicks('relations'), ['m:w:ml', '', 'm:t:f', 'e:w']);
      expect(_key('relation_m:b:kg'), findsNothing);
      expect(_key('relation_m:t:f'), findsOneWidget);

      await tester.tap(find.text('Patterns'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 7; i++) {
        expect(_key('patternWeekday_$i'), findsOneWidget);
      }
      expect(_key('patternSince'), findsOneWidget);
      expect(find.descendant(of: _key('stats.patterns'), matching: _key('hourBars')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final locale in ['en', 'fa']) {
      for (final width in [320.0, 412.0]) {
        testWidgets('nothing overflows at $width wide in $locale', (tester) async {
          await open(tester);
          await settings(tester).setLocale(Locale(locale));
          await settings(tester).setStatsPicks('graph', ['m:w:ml', 'm:b:kg', 'm:t:f']);
          await settings(tester).setStatsPicks('bars', ['m:w:ml', 'all', 'm:t:f']);
          await settings(tester).setStatsPicks('relations', ['m:w:ml', 'm:b:kg', 'm:t:f', 'e:w']);
          tester.view.physicalSize = Size(width * tester.view.devicePixelRatio, 12000 * tester.view.devicePixelRatio);
          await tester.pumpAndSettle();
          for (final (section, shows) in [('relations', 'relation_all'), ('patterns', 'patternSince')]) {
            final band = find.descendant(of: _key('stats.$section'), matching: find.byType(SectionTitleBand));
            await tester.ensureVisible(band);
            await tester.pumpAndSettle();
            await tester.tap(band);
            await tester.pumpAndSettle();
            expect(_key(shows), findsOneWidget);
            expect(tester.takeException(), isNull, reason: section);
          }
          for (final span in StatSpan.values) {
            await settings(tester).setStatsPicks('graphSpan', [span.name]);
            await settings(tester).setStatsPicks('barsSpan', [span.name]);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '$span');
          }
        });
      }
    }
  });
}
