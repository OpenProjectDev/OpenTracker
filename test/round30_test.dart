// Round 30 (developer, 2026-11-17): the open calendar folds when the list is
// scrolled and when its line is swiped up (down opens it); its ring follows
// the day at the top of the list; the ghost bars (on the end side, a bar each
// way, the smallest unit a tracker shows); a thread down the nested columns;
// numbers on a Choice's options (in the sheet always, on a tile when more
// than one is picked).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/entry_row.dart';
import 'package:opentracker/shared/ui/history_calendar.dart';
import 'package:opentracker/shared/ui/number_chip.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

Tracker _flag(String id, {bool withTime = false}) => Tracker(
      id: id,
      name: id,
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      withTime: withTime,
      modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
    );

TrackerEntry _entry(String id, String tracker, DateTime at) => TrackerEntry(
      id: id,
      trackerId: tracker,
      start: at.millisecondsSinceEpoch,
      values: const {},
      lastModified: 1,
      createdAt: at.millisecondsSinceEpoch,
    );

bool _whole(WidgetTester t) => t.widget<HistoryCalendar>(find.byType(HistoryCalendar)).whole;

void main() {
  setUp(() {
    appDay.value = null;
  });

  testWidgets('the line: a swipe down opens the month, a swipe up folds it; a scroll of the list folds it too', (tester) async {
    useTallViewport(tester, height: 1500);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('w'));
    final now = DateTime.now();
    for (var i = 0; i < 14; i++) {
      await repo.addEntry(_entry('e$i', 'w', DateTime(now.year, now.month, now.day - i, 12)));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    expect(_whole(tester), isFalse);

    await tester.fling(_key('calendarBand'), const Offset(0, 120), 1500);
    await tester.pumpAndSettle();
    expect(_whole(tester), isTrue, reason: 'a swipe down on the line opens the month');
    await tester.fling(_key('calendarBand'), const Offset(0, -120), 1500);
    await tester.pumpAndSettle();
    expect(_whole(tester), isFalse, reason: 'a swipe up folds it');

    // Open again; scrolling the list folds it.
    await tester.fling(_key('calendarBand'), const Offset(0, 120), 1500);
    await tester.pumpAndSettle();
    expect(_whole(tester), isTrue);
    final before = tester.getRect(_key('entry_e0')).top;
    await tester.fling(find.byType(CustomScrollView).first, const Offset(0, -150), 1500);
    await tester.pumpAndSettle();
    expect(_whole(tester), isFalse, reason: 'a swipe on the list folds the month');
    // The calendar folded, so the list below it has moved up by what the
    // calendar gave back, and not by the swipe: the first entry is still
    // the first, at the top of the list.
    expect(appDay.value, isNull, reason: 'the list did not scroll');
    expect(tester.getRect(_key('entry_e0')).top, lessThanOrEqualTo(before));
    expect(tester.getRect(_key('entry_e0')).top, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets("the calendar's ring follows the day at the top of the list as it scrolls", (tester) async {
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('w'));
    final now = DateTime.now();
    for (var i = 0; i < 12; i++) {
      await repo.addEntry(_entry('e$i', 'w', DateTime(now.year, now.month, now.day - i, 12)));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    expect(appDay.value, isNull, reason: 'before any scroll, no ring');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    final day = appDay.value;
    expect(day, isNotNull);
    expect(day!.isBefore(DateTime(now.year, now.month, now.day)), isTrue, reason: 'an older day is at the top now');
    expect(tester.widget<HistoryCalendar>(find.byType(HistoryCalendar)).selected, day);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ghost bars: on the end side, a bar each way; a day-only tracker starts at a day', (tester) async {
    useTallViewport(tester, height: 4000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('d')); // only the day
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await repo.addEntry(_entry('a', 'd', today.add(const Duration(hours: 20))));
    await repo.addEntry(_entry('b', 'd', today.add(const Duration(hours: 9)))); // the same day: no bar
    await repo.addEntry(_entry('c', 'd', DateTime(now.year, now.month, now.day - 3, 12)));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await openTrackerLog(tester, 'd');

    expect(_key('ghostGap'), findsOneWidget, reason: 'a and b share a day: nothing between them');
    expect(find.text('3 days'), findsOneWidget);
    final gap = _key('ghostGap');
    final tileB = tester.getRect(find.ancestor(of: _key('entry_b'), matching: find.byType(EntryRow)).first);
    final tileC = tester.getRect(find.ancestor(of: _key('entry_c'), matching: find.byType(EntryRow)).first);
    final bars = find.descendant(
        of: gap, matching: find.byWidgetPredicate((w) => w is Container && w.constraints?.maxWidth == GhostGap.barWidth));
    expect(bars, findsNWidgets(2), reason: 'a bar to the tile above and one to the tile under');
    final label = tester.getRect(find.descendant(of: gap, matching: _key('ghostLabel')));
    expect(label.right, closeTo(tileB.right, .5), reason: 'the label ends where the tiles end');
    // The bars touch the tiles and stand a gap off the label (2026-11-18),
    // and the label is their color.
    expect(tester.getRect(bars.first).top - tileB.bottom, closeTo(0, .5));
    expect(label.top - tester.getRect(bars.first).bottom, closeTo(GhostGap.labelGap, .5));
    expect(tester.getRect(bars.last).top - label.bottom, closeTo(GhostGap.labelGap, .5));
    expect(tileC.top - tester.getRect(bars.last).bottom, closeTo(0, .5));
    // The bars are the tiles' color; the label is a soft tint, not grey.
    final barColor = (tester.widget<Container>(bars.first)).color;
    final tileColor = ((tester.widget<Container>(find.descendant(of: find.ancestor(of: _key('entry_b'), matching: find.byType(EntryRow)).first, matching: find.byType(Container)).first)).decoration as BoxDecoration).color;
    expect(barColor, tileColor);
    final labelBox = tester.widget<Container>(_key('ghostLabel')).decoration as BoxDecoration;
    expect(labelBox.color, isNot(barColor));
    expect(labelBox.color!.a, lessThan(.3), reason: 'see-through');
    expect(label.height, kLogChip, reason: 'as tall as the data chips');
    expect(tester.getRect(bars.first).width, GhostGap.barWidth);
    expect(GhostGap.barWidth, greaterThan(2.4), reason: 'thicker than before');
  });

  testWidgets('every ghost label in a list is as wide as the widest', (tester) async {
    useTallViewport(tester, height: 4000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('t', withTime: true));
    final now = DateTime.now();
    await repo.addEntry(_entry('a', 't', now));
    await repo.addEntry(_entry('b', 't', now.subtract(const Duration(minutes: 45))));
    await repo.addEntry(_entry('c', 't', now.subtract(const Duration(hours: 3, minutes: 45))));
    await repo.addEntry(_entry('d', 't', now.subtract(const Duration(days: 40))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await openTrackerLog(tester, 't');
    final labels = find.byKey(const ValueKey('ghostLabel'));
    expect(labels, findsNWidgets(3));
    final widths = [for (var i = 0; i < 3; i++) tester.getSize(labels.at(i)).width];
    expect(widths[1], widths[0]);
    expect(widths[2], widths[0]);
    // The widest text is "45 minutes".
    expect(widths[0], greaterThan(60));
    for (var i = 0; i < 3; i++) {
      expect(tester.getRect(labels.at(i)).right, closeTo(788, .5), reason: 'the tiles end at the page gutter');
    }
  });

  testWidgets('a tracker that keeps the time shows down to minutes between its entries', (tester) async {
    useTallViewport(tester, height: 3000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('t', withTime: true));
    final now = DateTime.now();
    await repo.addEntry(_entry('a', 't', now));
    await repo.addEntry(_entry('b', 't', now.subtract(const Duration(minutes: 45))));
    await repo.addEntry(_entry('c', 't', now.subtract(const Duration(minutes: 45, seconds: 20))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await openTrackerLog(tester, 't');
    expect(find.text('45 minutes'), findsOneWidget);
    expect(_key('ghostGap'), findsOneWidget, reason: 'under a minute: nothing');
  });

  testWidgets("a Choice's options are numbered in the sheet; on a tile only when more than one is picked", (tester) async {
    useTallViewport(tester, height: 4000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(const Tracker(id: 'tea', name: 'Tea', colorValue: 0xFF2196F3, createdAt: 0, lastModified: 0, modules: [
      ModuleDef(id: 'w', name: 'With', type: ModuleType.choice, multiSelect: true, choices: [
        ChoiceOption('Honey'),
        ChoiceOption('Sugar'),
        ChoiceOption('Lemon'),
      ]),
    ]));
    final now = DateTime.now();
    await repo.addEntry(TrackerEntry(
        id: 'one', trackerId: 'tea', start: now.millisecondsSinceEpoch, values: const {'w': ['Sugar']}, lastModified: 1));
    await repo.addEntry(TrackerEntry(
        id: 'two',
        trackerId: 'tea',
        start: now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch,
        values: const {'w': ['Honey', 'Lemon']},
        lastModified: 1));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();

    final one = find.ancestor(of: _key('entry_one'), matching: find.byType(EntryRow)).first;
    final two = find.ancestor(of: _key('entry_two'), matching: find.byType(EntryRow)).first;
    expect(find.descendant(of: one, matching: find.byType(NumberChip)), findsNothing, reason: 'one pick: no number');
    // Two picks: each with its place among the options, 1 and 3.
    expect(find.descendant(of: two, matching: find.byType(NumberChip)), findsNWidgets(2));
    expect(find.descendant(of: two, matching: find.text('1')), findsOneWidget);
    expect(find.descendant(of: two, matching: find.text('3')), findsOneWidget);

    // In the sheet, every option has its number.
    await tester.tap(_key('entry_one'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      expect(find.descendant(of: _key('choice_w_$i'), matching: find.byType(NumberChip)), findsOneWidget);
      expect(find.descendant(of: _key('choice_w_$i'), matching: find.text('${i + 1}')), findsOneWidget);
    }
  });

  testWidgets('what a held Choice holds hangs under it on a thread', (tester) async {
    useTallViewport(tester, height: 4000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(const Tracker(id: 'gym', name: 'Gym', colorValue: 0xFF2196F3, createdAt: 0, lastModified: 0, modules: [
      ModuleDef(id: 'k', name: '', type: ModuleType.choice, choices: [
        ChoiceOption('Workout', modules: [
          ModuleDef(id: 'moves', name: 'Exercises', type: ModuleType.choice, choices: [
            ChoiceOption('Situps', modules: [ModuleDef(id: 'sr', name: 'Reps', type: ModuleType.number)]),
            ChoiceOption('Pushups'),
          ]),
        ]),
        ChoiceOption('Walk'),
      ]),
    ]));
    final now = DateTime.now();
    await repo.addEntry(TrackerEntry(
      id: 'e',
      trackerId: 'gym',
      start: now.millisecondsSinceEpoch,
      values: const {'k': 'Workout', 'moves': 'Situps', 'sr': 20.0},
      lastModified: 1,
    ));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    final threads = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_BranchPainter');
    expect(threads, findsOneWidget);
    // The nested column is inset a level from the parent's.
    expect(tester.getRect(_key('pick_moves_Situps')).left - tester.getRect(_key('pick_k_Workout')).left, 16);
    expect(tester.takeException(), isNull);
  });

  testWidgets('two options are numbered too', (tester) async {
    useTallViewport(tester, height: 3000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(const Tracker(id: 'q', name: 'Q', colorValue: 0xFF2196F3, createdAt: 0, lastModified: 0, modules: [
      ModuleDef(id: 'w', name: 'Where', type: ModuleType.choice, multiSelect: true, choices: [ChoiceOption('Home'), ChoiceOption('Work')]),
    ]));
    final now = DateTime.now();
    await repo.addEntry(TrackerEntry(
        id: 'e', trackerId: 'q', start: now.millisecondsSinceEpoch, values: const {'w': ['Home', 'Work']}, lastModified: 1));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    final tile = find.ancestor(of: _key('entry_e'), matching: find.byType(EntryRow)).first;
    expect(find.descendant(of: tile, matching: find.byType(NumberChip)), findsNWidgets(2));
    await tester.tap(_key('entry_e'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: _key('choice_w_0'), matching: find.byType(NumberChip)), findsOneWidget);
    expect(find.descendant(of: _key('choice_w_1'), matching: find.byType(NumberChip)), findsOneWidget);
  });
}
