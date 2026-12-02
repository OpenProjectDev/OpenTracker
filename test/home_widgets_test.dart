// Home (developer, 2026-11-17): the calendar pinned at the very top, folded
// to its week; under it, with three trackers or more, a row of tracker chips
// to filter by; then one list of every entry newest first, as OpenFinances's
// History, with what's being timed as live entries at its head. No clock, no
// dates box, no suggestions, no sections.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/app/app_bottom_bar.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/shared/ui/timer_outline.dart';
import 'package:opentracker/pages/tracker/tracker_text.dart';
import 'package:opentracker/pages/tracker/entry_row.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/shared/ui/history_calendar.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/period_picker.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/calendar_text.dart';
import 'package:opentracker/shared/digits.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

/// Home's calendar opened from the square after today's date.
Future<void> _openCalendar(WidgetTester tester) async {
  if (_key('home.calendar').evaluate().isNotEmpty) return;
  await tester.tap(_key('homeCalendarButton'));
  await tester.pumpAndSettle();
}

Tracker _flag(String id, String name) => Tracker(
      id: id,
      name: name,
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
    );

TrackerEntry _entry(String id, String tracker, DateTime at) => TrackerEntry(
      id: id,
      trackerId: tracker,
      start: at.millisecondsSinceEpoch,
      values: const {},
      lastModified: at.millisecondsSinceEpoch,
      createdAt: at.millisecondsSinceEpoch,
    );

void main() {
  setUp(navTrail.clear);

  testWidgets('one list of every entry, newest first, a wider gap where the day changes; the calendar is pinned above', (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('water', 'Water'));
    await repo.upsertTracker(_flag('tea', 'Tea'));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 0, 30);
    final yesterday = DateTime(now.year, now.month, now.day - 1, 9);
    await repo.addEntry(_entry('a', 'water', yesterday));
    await repo.addEntry(_entry('b', 'tea', today));
    await repo.addEntry(_entry('c', 'water', today.add(const Duration(minutes: 1))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();

    expect(_key('homeEntries'), findsOneWidget);
    expect(_key('home.calendar'), findsOneWidget, reason: 'always there, at the top');
    expect(_key('nowBox'), findsNothing);
    expect(_key('homeCalendarButton'), findsNothing);
    expect(tester.getTopLeft(_key('home.calendar')).dy, lessThan(tester.getTopLeft(_key('entry_c')).dy));
    double top(String id) => tester.getTopLeft(find.descendant(of: _key('homeEntries'), matching: _key('entry_$id'))).dy;
    double bottom(String id) => tester.getBottomLeft(find.descendant(of: _key('homeEntries'), matching: _key('entry_$id'))).dy;
    // c, added last today, before b; then yesterday's a, a wider gap above it.
    expect(top('c'), lessThan(top('b')));
    expect(top('b'), lessThan(top('a')));
    expect((top('a') - bottom('b')) - (top('b') - bottom('c')), 12, reason: 'the day changes');
    expect(tester.takeException(), isNull);
  });

  testWidgets('with no trackers or entries: no sentence, no chips; the calendar is there', (tester) async {
    useTallViewport(tester, height: 5000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    expect(_key('home.calendar'), findsOneWidget);
    expect(find.byType(HistoryCalendar), findsOneWidget);
    expect(_key('noLogsOnDay'), findsNothing);
    expect(_key('homeTrackerChips'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test("a date's day and month are two digits; with no order picked it is the calendar's own", () async {
    expect([for (final (p, _) in dayWithYearParts(DateTime(2026, 3, 8), AppCalendar.gregorian, false)) p], ['2026', '03', '08']);
    // An old "Default" is no pick: Shamsi writes Y/M/D, Gregorian D/M/Y.
    SharedPreferences.setMockInitialValues({'settings.dateOrder': 'standard'});
    final settings = SettingsProvider();
    // The constructor's own load: a second one would race it.
    await settings.ready;
    expect(settings.dateOrder, DateOrder.ymd);
    await settings.setCalendar(AppCalendar.gregorian);
    expect(settings.dateOrder, DateOrder.dmy);
    expect(dayShort(DateTime(2026, 3, 8), AppCalendar.gregorian, false), '8 Mar');
    await settings.setCalendar(AppCalendar.jalali);
    expect(settings.dateOrder, DateOrder.ymd);
    // In words the year is last, the day first.
    expect(dayWithYear(DateTime(2026, 11, 29), AppCalendar.jalali, false), '8 Azar 1405');
    // A pick, also of the one in effect, stays on either calendar, and again after a start.
    await settings.setDateOrder(DateOrder.ymd);
    await settings.setCalendar(AppCalendar.gregorian);
    expect(settings.dateOrder, DateOrder.ymd);
    await settings.load();
    expect(settings.dateOrder, DateOrder.ymd);
    await settings.setDateOrder(DateOrder.mdy);
    expect(dayShort(DateTime(2026, 3, 8), AppCalendar.gregorian, false), 'Mar 8');
    expect(DateOrder.values, [DateOrder.dmy, DateOrder.mdy, DateOrder.ymd]);
  });

  testWidgets('what is being timed is a live entry at the head of the list; Done ends it and opens its sheet',
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('water', 'Water'));
    await repo.addEntry(_entry('a', 'water', DateTime.now().subtract(const Duration(hours: 2))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pump();
    final provider = tester.element(find.byType(MainPage)).read<TrackersProvider>();
    final Tracker t = await provider.createTracker(
      name: 'Focus',
      colorValue: 0xFF2196F3,
      modules: const [ModuleDef(id: 'd', name: 'Duration', type: ModuleType.duration)],
    );
    await provider.startTimer(t.id);
    await tester.pump();
    // An entry tile like the rest, first, its controls where the date is.
    final entryId = provider.runningEntryFor(t.id)!.id;
    final running = _key('entry_$entryId');
    expect(running, findsOneWidget);
    expect(tester.getTopLeft(running).dy, lessThan(tester.getTopLeft(_key('entry_a')).dy));
    expect(find.descendant(of: running, matching: _key('entryWhenDate')), findsNothing, reason: 'no date: controls instead');
    expect(find.descendant(of: running, matching: _key('stop_${t.id}')), findsOneWidget);
    // Its length so far, live, in the entry's own row, no words.
    expect(find.descendant(of: running, matching: _key('entryLength')), findsOneWidget);

    // Paused, it stands still and stays running; play carries it on.
    await tester.tap(_key('pause_${t.id}'));
    await tester.pump();
    expect(provider.runningEntryFor(t.id)!.paused, isTrue);
    await tester.tap(_key('pause_${t.id}'));
    await tester.pump();
    expect(provider.runningEntryFor(t.id)!.paused, isFalse);
    await tester.tap(_key('pause_${t.id}'));
    await tester.pump();

    // Done ends it, at its pause.
    final pausedAt = provider.runningEntryFor(t.id)!.pausedAt;
    await tester.tap(_key('stop_${t.id}'));
    await tester.pumpAndSettle();
    expect(provider.runningEntryFor(t.id), isNull);
    expect(_key('timerControls_$entryId'), findsNothing, reason: 'an ended entry has no controls');
    final ended = provider.entriesFor(t.id).single;
    expect(ended.endedAt, pausedAt);
    expect(ended.pausedAt, isNull);
    // Done opens its entry sheet (developer, 2026-11-14); leaving it keeps
    // the entry.
    expect(_key('saveEntry'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(provider.entriesFor(t.id), hasLength(1));
  });

  testWidgets('the tracker chips (three trackers or more) filter the list; a tap on the picked one brings every entry back',
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('water', 'Water'));
    await repo.upsertTracker(_flag('tea', 'Tea'));
    await repo.upsertTracker(_flag('milk', 'Milk'));
    final now = DateTime.now();
    await repo.addEntry(_entry('a', 'water', DateTime(now.year, now.month, now.day - 3, now.hour, now.minute)));
    await repo.addEntry(_entry('b', 'water', now));
    await repo.addEntry(_entry('c', 'tea', now.subtract(const Duration(minutes: 5))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();

    expect(_key('homeTrackerChips'), findsOneWidget);
    expect(_key('entry_a'), findsOneWidget);
    expect(_key('entry_c'), findsOneWidget);
    // Water: only its entries; its tile no longer names it (the chip does);
    // a Flag's log has the time since its last and each gap.
    await tester.tap(_key('homeChip_water'));
    await tester.pumpAndSettle();
    expect(_key('entry_c'), findsNothing);
    expect(_key('entry_a'), findsOneWidget);
    expect(_key('sinceLast'), findsOneWidget);
    expect(find.text('3 days'), findsOneWidget, reason: 'the ghost bar between its two entries');
    // Again: every tracker.
    await tester.tap(_key('homeChip_water'));
    await tester.pumpAndSettle();
    expect(_key('entry_c'), findsOneWidget);
    expect(_key('sinceLast'), findsNothing);
    // Another chip replaces the filter.
    await tester.tap(_key('homeChip_tea'));
    await tester.pumpAndSettle();
    expect(_key('entry_b'), findsNothing);
    await tester.tap(_key('homeChip_tea'));
    await tester.pumpAndSettle();
    expect(_key('entry_b'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with fewer than three trackers there is no chip row', (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('water', 'Water'));
    await repo.upsertTracker(_flag('tea', 'Tea'));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    expect(_key('homeTrackerChips'), findsNothing);
  });

  testWidgets('a day picked on the calendar scrolls the list to it, filtering nothing; the framed day again goes back to the top',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => appDay.value = null);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('water', 'Water'));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (var i = 0; i < 30; i++) {
      await repo.addEntry(_entry('e$i', 'water', DateTime(today.year, today.month, today.day - i, 12)));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    expect(_key('entry_e0'), findsOneWidget);
    expect(_key('entry_e22'), findsNothing, reason: 'a lazy list: a day far down is not built yet');

    // A far day: the list goes there; nothing was filtered out, today's entry is still above.
    appDay.value = DateTime(today.year, today.month, today.day - 22);
    await tester.pumpAndSettle();
    expect(_key('entry_e22'), findsOneWidget);
    expect(tester.getRect(_key('entry_e22')).top, lessThan(400), reason: 'at the top of the list');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 4000));
    await tester.pumpAndSettle();
    expect(_key('entry_e0'), findsOneWidget, reason: 'every day is still in the list');

    // The framed day again: back to today, the top.
    appDay.value = DateTime(today.year, today.month, today.day - 22);
    await tester.pumpAndSettle();
    final ring = appDay.value;
    tester.widget<HistoryCalendar>(find.byType(HistoryCalendar)).onPick(ring!);
    await tester.pumpAndSettle();
    expect(appDay.value, isNull);
    expect(_key('entry_e0'), findsOneWidget);
    expect(tester.getRect(_key('entry_e0')).top, lessThan(400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the calendar: folded, a drag beside the days turns the week; whole, a swipe goes a month back',
      (tester) async {
    useTallViewport(tester, height: 5000);
    addTearDown(() => appDay.value = null);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('water', 'Water'));
    final now = DateTime.now();
    await repo.addEntry(_entry('a', 'water', now));
    await repo.addEntry(_entry('b', 'water', now.subtract(const Duration(days: 45))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await _openCalendar(tester);

    // Folded: a drag in the calendar's own padding, above the weekdays'
    // letters, moves the weeks as a drag on the days does.
    final pages = tester.widget<PageView>(find.descendant(of: find.byType(HistoryCalendar), matching: find.byType(PageView)));
    final before = pages.controller!.page!.round();
    final cal = tester.getRect(find.byType(HistoryCalendar));
    await tester.dragFrom(cal.topCenter + const Offset(0, 4), Offset(before > 0 ? 500 : -500, 0));
    await tester.pumpAndSettle();
    expect(pages.controller!.page!.round(), before > 0 ? before - 1 : before + 1);

    // Whole: a swipe to the right (English) goes a month back, as the
    // arrow does.
    await tester.tap(_key('calendarBand'));
    await tester.pumpAndSettle();
    final label = tester.widget<PeriodPicker>(_key('calendarMonth')).label;
    await tester.dragFrom(tester.getRect(find.byType(HistoryCalendar)).center, const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<PeriodPicker>(_key('calendarMonth')).label, isNot(label));
    expect(appDay.value, isNotNull);
    expect(appDay.value!.isBefore(DateTime(now.year, now.month, now.day)), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the calendar: any day can be picked; the "+" adds on the day picked',
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('water', 'Water'));
    await repo.upsertTracker(_flag('tea', 'Tea'));
    await repo.addEntry(_entry('a', 'water', DateTime.now()));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    addTearDown(() => appDay.value = null);
    await _openCalendar(tester);

    // Folded to this week at first; the band opens the month.
    await tester.tap(_key('calendarBand'));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    final (from, _) = calendarPeriodBounds(date: now, unit: PeriodUnit.month, length: 1, customAnchor: now);
    final other = DateTime(now.year, now.month, now.day) == from ? addDays(from, 1) : from;
    appDay.value = other;
    await tester.pumpAndSettle();

    await tapAdd(tester);
    await tester.tap(_key('chooseTracker_tea'));
    await tester.pumpAndSettle();
    await tester.tap(_key('saveEntry'));
    await tester.pumpAndSettle();
    final provider = tester.element(find.byType(MainPage)).read<TrackersProvider>();
    final e = provider.entriesFor('tea').single;
    expect(DateUtils.isSameDay(e.startDateTime, other), isTrue);
  });
  testWidgets('the calendar browses months, as OpenFinances its periods; open, a tap elsewhere folds it',
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('water', 'Water'));
    final now = DateTime.now();
    (DateTime, DateTime) monthOf(DateTime d) =>
        calendarPeriodBounds(date: d, unit: PeriodUnit.month, length: 1, customAnchor: d);
    final thisMonth = monthOf(now).$1;
    final lastMonth = monthOf(addDays(thisMonth, -1)).$1;
    final twoBack = monthOf(addDays(lastMonth, -1)).$1;
    final early = addDays(twoBack, 2);
    await repo.addEntry(_entry('a', 'water', now));
    await repo.addEntry(_entry('b', 'water', early.add(const Duration(hours: 9))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    addTearDown(() => appDay.value = null);
    await _openCalendar(tester);
    PeriodPicker bar() => tester.widget<PeriodPicker>(_key('calendarMonth'));
    HistoryCalendar cal() => tester.widget<HistoryCalendar>(find.byType(HistoryCalendar));

    // This month: on into the months to come (developer, 2026-12-01), a coming
    // month's first day; back as far as the first month with an entry.
    expect(bar().canNext, isTrue);
    bar().onNext();
    await tester.pumpAndSettle();
    expect(appDay.value, monthOf(thisMonth).$2);
    bar().onPrev();
    await tester.pumpAndSettle();
    expect(appDay.value, isNull);
    expect(bar().canPrev, isTrue);
    final thisLabel = bar().label;
    bar().onPrev();
    await tester.pumpAndSettle();
    // A month with nothing in it: its last day.
    expect(appDay.value, addDays(thisMonth, -1));
    expect(bar().label, isNot(thisLabel));
    expect(bar().canNext, isTrue);
    bar().onPrev();
    await tester.pumpAndSettle();
    // Its latest day with an entry; the first month: no going back.
    expect(appDay.value, early);
    expect(bar().canPrev, isFalse);
    expect(cal().from, twoBack);

    // The list: from this month back to the first; a tap goes there.
    bar().onOpenList();
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('month_${twoBack.year}_${twoBack.month}_${twoBack.day}')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('month_${thisMonth.year}_${thisMonth.month}_${thisMonth.day}')));
    await tester.pumpAndSettle();
    expect(appDay.value, isNull, reason: 'this month: no day picked');
    expect(bar().label, thisLabel);

    // Open, a tap elsewhere folds it; a tap on it doesn't.
    await tester.tap(_key('calendarBand'));
    await tester.pumpAndSettle();
    expect(cal().whole, isTrue);
    await tester.tap(find.byType(HistoryCalendar));
    await tester.pumpAndSettle();
    expect(cal().whole, isTrue);
    await tester.tapAt(const Offset(400, 3000)); // the page under the calendar
    await tester.pumpAndSettle();
    expect(cal().whole, isFalse);
  });
  testWidgets("an entry's tile: the tracker's name takes the row's room; every date stands at the same edge",
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('teeth', 'Teeth care'));
    await repo.upsertTracker(_flag('w', 'W'));
    final now = DateTime.now();
    await repo.addEntry(_entry('a', 'teeth', now.subtract(const Duration(minutes: 2))));
    await repo.addEntry(_entry('b', 'w', now.subtract(const Duration(minutes: 1))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();

    final latest = _key('homeEntries');
    final names = find.descendant(of: latest, matching: find.text('Teeth care'));
    final short = find.descendant(of: latest, matching: find.text('W'));
    // One line: as tall as a one-letter name.
    expect(tester.getSize(names.first).height, tester.getSize(short.first).height);
    final whens = find.descendant(of: latest, matching: _key('entryWhen'));
    expect(whens, findsNWidgets(2));
    final ends = [for (final e in whens.evaluate()) tester.getRect(find.byWidget(e.widget)).right];
    expect(ends[0], ends[1]);
    expect(tester.takeException(), isNull);
  });
  testWidgets("a log's tiles: values fill each row, first-row chips one width down the list, today dated",
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(Tracker(
      id: 'cf',
      name: 'Caffeine',
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      withTime: true,
      modules: const [
        ModuleDef(id: 'ml', name: 'Amount', type: ModuleType.number, unit: 'ml'),
        ModuleDef(id: 'k', name: 'Kind', type: ModuleType.choice, choices: [ChoiceOption('Tea'), ChoiceOption('Coffee')]),
      ],
    ));
    await repo.upsertTracker(_flag('w', 'W'));
    final now = DateTime.now();
    await repo.addEntry(TrackerEntry(
      id: 'a',
      trackerId: 'cf',
      start: now.subtract(const Duration(minutes: 3)).millisecondsSinceEpoch,
      values: const {'ml': 200.0, 'k': ['Coffee']},
      lastModified: 1,
    ));
    await repo.addEntry(_entry('b', 'w', now.subtract(const Duration(minutes: 1))));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();

    final latest = _key('homeEntries');
    final tiles = find.descendant(of: latest, matching: find.byType(EntryRow));
    expect(tiles, findsNWidgets(2));
    Finder inTile(int i, Finder f) => find.descendant(of: tiles.at(i), matching: f);
    // The tracker is plain text, icon and name, on every tile (no chip); so
    // is the date, whose width is its own.
    for (var i = 0; i < 2; i++) {
      expect(inTile(i, find.byType(TrackerTitle)), findsOneWidget);
    }
    // Today says its date too, one plain chip: the day-only tracker its
    // date, the one that keeps the time its date and, in a chip of its own,
    // the time (developer, 2026-11-14: cut chips for a date only on the Now
    // box).
    final ctx = tester.element(tiles.first);
    List<String> partsIn(int i) => [
          for (final e in find
              .descendant(of: inTile(i, _key('entryWhen')), matching: find.byType(InkText))
              .evaluate())
            (e.widget as InkText).data,
        ];
    final cf = Tracker(id: 'cf', name: '', colorValue: 0, createdAt: 0, lastModified: 0, withTime: true, modules: const []);
    final day = Tracker(id: 'w', name: '', colorValue: 0, createdAt: 0, lastModified: 0, modules: const []);
    expect(partsIn(0), entryWhenParts(ctx, day, _entry('b', 'w', now.subtract(const Duration(minutes: 1)))));
    expect(partsIn(0), hasLength(1));
    expect(partsIn(1), hasLength(2));
    final withTime = entryWhenParts(ctx, cf, _entry('a', 'cf', now.subtract(const Duration(minutes: 3))));
    // The row ends with the date: the time first (developer, 2026-11-17).
    expect(partsIn(1), withTime.reversed.toList());
    expect(withTime.last, ctx.time(now.subtract(const Duration(minutes: 3))));
    // Two values that fit half a row share a row, each a cell with its title
    // over its value, a part gap apart, the pair as wide as the tile's inner
    // width (developer, 2026-11-17).
    final caffeine = find.ancestor(of: find.text('Caffeine'), matching: find.byType(EntryRow)).first;
    final tile = tester.getRect(find.descendant(of: caffeine, matching: find.byType(Container)).first);
    Rect cellOf(String title) => tester.getRect(
        find.ancestor(of: find.descendant(of: caffeine, matching: find.text(title)), matching: find.byType(ClipRRect)).first);
    final amount = cellOf('Amount'), kind = cellOf('Kind');
    expect(amount.top, kind.top);
    expect(kind.left - amount.right, 2);
    expect(amount.width, closeTo(kind.width, 1));
    expect(amount.left - tile.left, kTilePad, reason: 'the same from the edges as from the top');
    expect(tile.right - kind.right, closeTo(kTilePad, 1));
    final amountTitle = tester.getRect(find.descendant(of: caffeine, matching: find.text('Amount')));
    final amountValue = tester.getRect(find.descendant(of: caffeine, matching: find.textContaining('200')));
    expect(amountTitle.bottom, lessThanOrEqualTo(amountValue.top), reason: 'the title over its value');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long list is one page that scrolls, built as it comes into view', (tester) async {
    useTallViewport(tester, height: 1600);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('water', 'Water'));
    final now = DateTime.now();
    for (var i = 0; i < 200; i++) {
      await repo.addEntry(_entry('e$i', 'water', now.subtract(Duration(hours: 3 * i + 1))));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    // No inner scroller: the page's own, and the rows lazy.
    expect(find.byKey(const ValueKey('logList')), findsNothing);
    final built = find.byType(EntryRow).evaluate().length;
    expect(built, lessThan(200));
    await tester.scrollUntilVisible(_key('entry_e150'), 600,
        scrollable: find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first);
    expect(_key('entry_e150'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets("a running timer: Discard asks first; its row shows the time so far and the mark",
      (tester) async {
    useTallViewport(tester, height: 5000);
    await tester.pumpWidget(testApp());
    await tester.pump();
    final provider = tester.element(find.byType(MainPage)).read<TrackersProvider>();
    final Tracker t = await provider.createTracker(
      name: 'Focus',
      colorValue: 0xFF2196F3,
      modules: const [ModuleDef(id: 'd', name: 'Duration', type: ModuleType.duration)],
    );
    await provider.startTimer(t.id);
    await tester.pumpAndSettle();
    TimerOutline outline(Finder f) => tester.widget<TimerOutline>(f);
    final entryId = provider.runningEntryFor(t.id)!.id;
    final rowMark = _key('outline_$entryId');
    expect(outline(rowMark).mark, TimerMark.running);
    // Its row is the only place it shows: no second, Running, tile in the list.
    expect(find.text('Running'), findsNothing);
    await tester.tap(_key('pause_${t.id}'));
    await tester.pump();
    expect(outline(rowMark).mark, TimerMark.paused);

    // Discard asks; Cancel keeps it.
    await tester.tap(_key('discard_${t.id}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(provider.runningEntryFor(t.id), isNotNull);
    // Delete: the mark closes red, then the entry goes, not kept.
    await tester.tap(_key('discard_${t.id}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(provider.runningEntryFor(t.id), isNull);
    expect(provider.entriesFor(t.id), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets("the calendar's days: a day with entries is listed once and has no colored edge",
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('water', 'Water'));
    await repo.upsertTracker(Tracker(
      id: 'tea',
      name: 'Tea',
      colorValue: 0xFFE91E63,
      createdAt: 0,
      lastModified: 0,
      modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
    ));
    final now = DateTime.now();
    await repo.addEntry(_entry('a', 'water', now));
    await repo.addEntry(_entry('b', 'water', now.subtract(const Duration(minutes: 1))));
    await repo.addEntry(_entry('c', 'tea', now));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await _openCalendar(tester);
    final cal = tester.widget<HistoryCalendar>(find.byType(HistoryCalendar));
    final today = DateTime(now.year, now.month, now.day);
    // Marked once, however many trackers; a day without entries is not.
    expect(cal.marked, {today});
    // No theme-colored edge: a day with entries has no mark of its own.
    expect(find.byKey(ValueKey('dayMark_${today.year}_${today.month}_${today.day}')), findsNothing);
  });

  testWidgets("the chooser's sort row: last added first at first; by name, either way", (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    final names = ['Kiwi', 'Apple', 'Mango', 'Fig', 'Lime', 'Date', 'Pear', 'Plum', 'Grape', 'Banana'];
    for (final (i, n) in names.indexed) {
      await repo.upsertTracker(_flag('t$i', n));
    }
    final now = DateTime.now();
    for (var k = 0; k < 3; k++) {
      await repo.addEntry(_entry('p$k', 't6', now.subtract(Duration(days: 40 + k))));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await tapAdd(tester);
    final settings = tester.element(find.byType(MainPage)).read<SettingsProvider>();
    List<String> order() => [
          for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('chooseTracker_')).evaluate())
            (e.widget.key as ValueKey<String>).value.substring('chooseTracker_'.length),
        ];
    // At first, last added, most recent first (developer, 2026-11-11):
    // Pear, the one with entries, on top, the rest in their own order (by
    // name here: they share a place).
    expect(settings.chooserSort, 'lastAdded:desc');
    expect(find.byKey(const ValueKey('chooserSortField')), findsOneWidget);
    expect(find.byKey(const ValueKey('chooserSortWay')), findsOneWidget);
    final rest = [for (final n in [...names]..sort()) if (n != 'Pear') 't${names.indexOf(n)}'];
    expect(order(), ['t6', ...rest]);
    await settings.setChooserSort('custom');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chooserSortWay')), findsNothing, reason: 'custom has no way');
    await settings.setChooserSort('name:asc');
    await tester.pumpAndSettle();
    final sorted = [for (final id in order()) names[int.parse(id.substring(1))]];
    expect(sorted, [...sorted]..sort());
    await tester.tap(find.byKey(const ValueKey('chooserSortWay')));
    await tester.pumpAndSettle();
    expect(settings.chooserSort, 'name:desc');
    final down = [for (final id in order()) names[int.parse(id.substring(1))]];
    expect(down, [...down]..sort((a, b) => b.compareTo(a)));
  });
}
