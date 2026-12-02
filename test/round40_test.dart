// The developer's round of 2026-12-01, outside the Journal and the keyboard:
// the endless list's cost, flags set ahead, days to come, Back to the
// trackers page, the text menu's language and the theme-colored cursor.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/entry_row.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/period_picker.dart';
import 'package:provider/provider.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

final DateTime _now = DateTime.now();
DateTime _day(int ahead) => DateTime(_now.year, _now.month, _now.day + ahead, 12);

Tracker _flag(String id, String name) => Tracker(
    id: id,
    name: name,
    colorValue: 0xFF2196F3,
    createdAt: 0,
    lastModified: 0,
    modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)]);

TrackerEntry _entry(String id, String tracker, DateTime at) => TrackerEntry(
    id: id,
    trackerId: tracker,
    start: at.millisecondsSinceEpoch,
    createdAt: at.millisecondsSinceEpoch,
    lastModified: 1,
    values: const {});

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('a day far down a long list builds only what shows, and the Home icon comes back', (tester) async {
    _phone(tester);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('t', 'Tea'));
    for (var i = 0; i < 3000; i++) {
      await repo.addEntry(_entry('e$i', 't', _day(-i)));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    var built = 0;
    debugOnRebuildDirtyWidget = (e, _) {
      if (e.widget is EntryRow) built++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    final list = find.byType(CustomScrollView).first;
    for (final back in [2000, 700, 2999, 5]) {
      built = 0;
      appDay.value = DateUtils.dateOnly(_day(-back));
      await tester.pumpAndSettle();
      expect(_key('entry_e$back'), findsOneWidget, reason: 'day $back');
      if (back < 2999) {
        expect(tester.getRect(_key('entry_e$back')).top - tester.getRect(list).top, inInclusiveRange(0, 80),
            reason: 'day $back, at the top');
      } else {
        // The last one: at the foot, no empty screen under it.
        expect(tester.getRect(list).bottom - tester.getRect(_key('entry_e$back')).bottom, lessThan(200));
      }
      expect(built, lessThan(150), reason: 'day $back: not every tile on the way');
    }

    // Upward from an anchored list by hand: newer entries, the app's day with it.
    appDay.value = DateUtils.dateOnly(_day(-1000));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(appDay.value!.isAfter(DateUtils.dateOnly(_day(-1000))), isTrue);

    await tester.tap(_key('mainTab0'));
    await tester.pumpAndSettle();
    expect(appDay.value, isNull);
    expect(_key('entry_e0'), findsOneWidget);
    debugOnRebuildDirtyWidget = null;
    expect(tester.takeException(), isNull);
  });

  testWidgets('a flag set ahead says how many days until it, and is not "the last"', (tester) async {
    _phone(tester);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('t', 'Dentist'));
    await repo.addEntry(_entry('next', 't', _day(12)));
    await repo.addEntry(_entry('soon', 't', _day(1)));
    await repo.addEntry(_entry('was', 't', _day(-10)));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    Finder on(String id, String text) => find.descendant(of: _key('entry_$id'), matching: find.textContaining(text));
    expect(on('next', 'In 12 days'), findsOneWidget);
    expect(on('soon', 'In 1 day'), findsOneWidget);
    expect(on('was', 'In '), findsNothing);
    // Filtered to it, the time since the last counts from the one that has
    // been.
    await openTrackersPage(tester);
    await tester.tap(find.text('Dentist').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: _key('sinceLast'), matching: find.textContaining(RegExp(r'^(9|10) days$'))), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tracker tapped on the trackers page: Back returns to the page, the filter off', (tester) async {
    _phone(tester);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('t', 'Tea'));
    await repo.upsertTracker(_flag('c', 'Coffee'));
    await repo.addEntry(_entry('a', 't', _day(0)));
    await repo.addEntry(_entry('b', 'c', _day(0)));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await openTrackersPage(tester);
    await tester.tap(find.text('Tea').last);
    await tester.pumpAndSettle();
    expect(_key('entry_a'), findsOneWidget);
    expect(_key('entry_b'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Coffee'), findsWidgets);
    expect(_key('swipe_c'), findsOneWidget, reason: 'the trackers page again');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await goToTab(tester, kHomeTab);
    expect(_key('entry_b'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a coming day can be picked on Statistics\' calendar', (tester) async {
    _phone(tester);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('t', 'Tea'));
    await repo.addEntry(_entry('a', 't', _day(0)));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await goToTab(tester, kStatisticsTab);
    final ahead = DateUtils.dateOnly(_day(1));
    // Tomorrow may be next month's first: there by the arrow.
    if (ahead.month == _now.month) {
      final cell = _key('heat_${ahead.year}_${ahead.month}_${ahead.day}');
      await tester.ensureVisible(cell);
      await tester.pumpAndSettle();
      await tester.tap(cell);
      await tester.pumpAndSettle();
      expect(appDay.value, ahead);
    }
    expect(tester.widget<PeriodPicker>(_key('heatMonth')).canNext, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets("the hold menu speaks the phone's language, not the app's; the cursor is the theme's", (tester) async {
    _phone(tester);
    tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    final repo = FakeTrackerRepository();
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(MainPage));
    context.read<SettingsProvider>().setLocale(const Locale('fa'));
    await tester.pumpAndSettle();
    final theme = Theme.of(tester.element(find.byType(MainPage)));
    expect(theme.textSelectionTheme.cursorColor, theme.colorScheme.primary);
    expect(theme.textSelectionTheme.selectionHandleColor, theme.colorScheme.primary);

    await goToTab(tester, kJournalTab);
    await tester.tap(_key('journalPaperTap_0'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('journalPaper_0'), 'word');
    await tester.pumpAndSettle();
    final state = tester.state<EditableTextState>(find.descendant(of: _key('journalPaper_0'), matching: find.byType(EditableText)));
    state.showToolbar();
    await tester.pumpAndSettle();
    expect(find.text('Select all'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  test('every text field takes the hold menu in the phone\'s language', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final text = f.readAsStringSync();
      final fields = RegExp(r'(?<![A-Za-z])TextField\(').allMatches(text).length;
      final menus = 'contextMenuBuilder: deviceTextMenu'.allMatches(text).length;
      expect(menus, fields, reason: f.path);
    }
  });

  testWidgets("a timer or entry added elsewhere keeps an anchored list where it stands", (tester) async {
    _phone(tester);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_flag('t', 'Tea'));
    for (var i = 0; i < 200; i++) {
      await repo.addEntry(_entry('e$i', 't', _day(-i)));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    appDay.value = DateUtils.dateOnly(_day(-100));
    await tester.pumpAndSettle();
    final at = tester.getRect(_key('entry_e100')).top;
    await tester.element(find.byType(MainPage)).read<TrackersProvider>().addEntry('t', values: const {});
    await tester.pumpAndSettle();
    expect(tester.getRect(_key('entry_e100')).top, at);
    expect(tester.takeException(), isNull);
  });
}
