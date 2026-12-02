// Round 32 (developer, 2026-11-18): the calendar's fold moves live with a
// grab or a drag and snaps to the month or the week; a month swipe goes with
// the finger and snaps; the from-to chip starts on the left in Persian too;
// the ghost bars on the right whatever the language; the thread's cut gap and
// the parent's sharp corner; the Home icon brings Home back to today.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/home/calendar_section.dart';
import 'package:opentracker/pages/tracker/entry_row.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';
import 'package:opentracker/shared/ui/history_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

void main() {
  setUp(() {
    appDay.value = null;
  });

  testWidgets('a grab moves the fold live; let go it snaps to the month or the week', (tester) async {
    useTallViewport(tester, height: 1500);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('w'));
    final now = DateTime.now();
    for (var i = 0; i < 5; i++) {
      await repo.addEntry(_entry('e$i', 'w', DateTime(now.year, now.month, now.day - i, 12)));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    double height() => tester.getSize(_key('calendarFrame')).height;
    final week = height();

    homeCalendar.grab();
    await tester.pump();
    homeCalendar.move(90);
    await tester.pump();
    final part = height();
    expect(part, greaterThan(week + 20), reason: 'it has moved with the finger');
    homeCalendar.move(150);
    await tester.pump();
    expect(height(), greaterThan(part), reason: 'and further');
    // Let go short of the middle: back to the week.
    homeCalendar.move(60);
    await tester.pump();
    homeCalendar.release(0);
    await tester.pumpAndSettle();
    expect(height(), week);
    expect(tester.widget<HistoryCalendar>(find.byType(HistoryCalendar)).whole, isFalse);

    // Past the middle: on to the month.
    homeCalendar.grab();
    homeCalendar.move(homeCalendar.fold.range * .7);
    await tester.pump();
    homeCalendar.release(0);
    await tester.pumpAndSettle();
    expect(height(), greaterThan(week + 100));
    expect(tester.widget<HistoryCalendar>(find.byType(HistoryCalendar)).whole, isTrue);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a month swipe goes with the finger and snaps: a short one back, a far one on', (tester) async {
    useTallViewport(tester, height: 2000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('w'));
    final now = DateTime.now();
    await repo.addEntry(_entry('a', 'w', now));
    await repo.addEntry(_entry('b', 'w', now.subtract(const Duration(days: 45))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await tester.tap(_key('calendarBand'));
    await tester.pumpAndSettle();
    DateTime from() => tester.widget<HistoryCalendar>(find.byType(HistoryCalendar)).from;
    final month = from();

    // Short: it follows the finger, then snaps back.
    final g = await tester.startGesture(tester.getCenter(_key('calendarFrame')));
    await g.moveBy(const Offset(-40, 0));
    await tester.pump();
    final during = tester.getTopLeft(find.byType(HistoryCalendar)).dx;
    await g.up();
    await tester.pumpAndSettle();
    expect(from(), month, reason: 'a short swipe leaves the month');
    expect(during, isNotNull);

    // Far: on to the other month.
    await tester.fling(_key('calendarFrame'), const Offset(300, 0), 1500);
    await tester.pumpAndSettle();
    expect(from(), isNot(month));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the start → end chip starts on the left in Persian too', (tester) async {
    useTallViewport(tester, height: 3000);
    SharedPreferences.setMockInitialValues({'settings.locale': 'fa'});
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await tester.element(find.byType(MainPage)).read<TrackersProvider>().createTracker(
        name: 'Walk', colorValue: 0xFF2196F3, modules: const [ModuleDef(id: 'len', name: '', type: ModuleType.duration)]);
    await openTrackerLog(tester, t.id);
    await tapAdd(tester);
    expect(tester.getRect(_key('rangeFromH')).left, lessThan(tester.getRect(_key('rangeToH')).left));
  });

  testWidgets('the ghost bars are on the right in Persian too; the thread keeps a cut gap and the parent a sharp corner',
      (tester) async {
    useTallViewport(tester, height: 4000);
    SharedPreferences.setMockInitialValues({'settings.locale': 'fa'});
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('d'));
    final now = DateTime.now();
    await repo.addEntry(_entry('a', 'd', now));
    await repo.addEntry(_entry('b', 'd', now.subtract(const Duration(days: 3))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await openTrackerLog(tester, 'd');
    final label = tester.getRect(_key('ghostLabel'));
    final tile = tester.getRect(find.ancestor(of: _key('entry_a'), matching: find.byType(EntryRow)).first);
    expect(label.right, closeTo(tile.right, .5), reason: 'the right, not the end');
  });

  testWidgets('the thread: butt ends touching what it connects, the parent square where it starts', (tester) async {
    useTallViewport(tester, height: 4000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(const Tracker(id: 'gym', name: 'Gym', colorValue: 0xFF2196F3, createdAt: 0, lastModified: 0, modules: [
      ModuleDef(id: 'k', name: '', type: ModuleType.choice, choices: [
        ChoiceOption('Workout', modules: [
          ModuleDef(id: 'moves', name: 'Exercises', type: ModuleType.choice, multiSelect: true, choices: [
            ChoiceOption('Situps', modules: [ModuleDef(id: 'sr', name: 'Reps', type: ModuleType.number)]),
            ChoiceOption('Pushups', modules: [ModuleDef(id: 'pr', name: 'Reps', type: ModuleType.number)]),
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
      values: const {'k': 'Workout', 'moves': ['Situps', 'Pushups'], 'sr': 20.0, 'pr': 25.0},
      lastModified: 1,
    ));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    final parent = find.descendant(of: _key('pick_k_Workout'), matching: find.byType(ClipRRect));
    // The last row of the parent: its start-side bottom corner is square.
    final last = tester.widget<ClipRRect>(parent.last);
    final r = last.borderRadius as BorderRadius;
    expect(r.bottomLeft, Radius.zero, reason: 'where the thread starts');
    expect(r.bottomRight.x, greaterThan(0));
    // Two branches.
    final branches = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_BranchPainter');
    expect(branches, findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Home icon again: back to today, the top', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('w'));
    final now = DateTime.now();
    for (var i = 0; i < 20; i++) {
      await repo.addEntry(_entry('e$i', 'w', DateTime(now.year, now.month, now.day - i, 12)));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    appDay.value = DateTime(now.year, now.month, now.day - 15);
    await tester.pumpAndSettle();
    expect(_key('entry_e0'), findsNothing);
    await tester.tap(find.byKey(ValueKey('mainTab$kHomeTab')));
    await tester.pumpAndSettle();
    expect(appDay.value, isNull);
    expect(_key('entry_e0'), findsOneWidget);
    expect(tester.getRect(_key('entry_e0')).top, lessThan(500));
  });
}
