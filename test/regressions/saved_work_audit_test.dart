// The audit of 2026-12-01's finds, each with the state that showed it: pages
// kept while hidden acting on old things, Home losing its place, goals read
// from days to come, notes' marks, ties, restore and the time zone.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/models/journal_note.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/numeric_aggregation.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/home/home_tab.dart' show homeFilterShown;
import 'package:opentracker/pages/journal/note_format.dart';
import 'package:opentracker/pages/settings/backup_section.dart' show restorePrefs;
import 'package:opentracker/pages/trackers/trackers_page.dart';
import 'package:opentracker/providers/journal_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/stats/tracker_stats.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_journal_repository.dart';
import '../support/fake_tracker_repository.dart';
import '../support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

final DateTime _now = DateTime.now();
DateTime _day(int ahead) => DateTime(_now.year, _now.month, _now.day + ahead, 12);

Tracker _flag(String id, [int at = 0]) => Tracker(
    id: id, name: id, colorValue: 0xFF2196F3, createdAt: at, lastModified: 0,
    modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)]);

/// A year's worth of one entry a day, Home gone to the day 100 back.
Future<TrackersProvider> _homeFarBack(WidgetTester tester) async {
  useTallViewport(tester, height: 1600);
  final repo = FakeTrackerRepository();
  await repo.upsertTracker(_flag('Tea'));
  for (var i = 0; i < 200; i++) {
    final at = _day(-i).millisecondsSinceEpoch;
    await repo.addEntry(TrackerEntry(id: 'e$i', trackerId: 'Tea', start: at, createdAt: at, lastModified: 1, values: const {}));
  }
  await tester.pumpWidget(testApp(repository: repo));
  await tester.pumpAndSettle();
  appDay.value = DateUtils.dateOnly(_day(-100));
  await tester.pumpAndSettle();
  expect(_key('entry_e100').hitTestable(), findsOneWidget);
  return tester.element(find.byType(MainPage)).read<TrackersProvider>();
}

/// The place held: the day gone to, or the one under it, still tops the list,
/// and nothing newer than a day above it shows.
void _expectStillThere() {
  expect(_key('entry_e101').hitTestable(), findsOneWidget);
  expect(_key('entry_e0').hitTestable(), findsNothing);
  expect(_key('entry_e90').hitTestable(), findsNothing);
}

void main() {
  testWidgets('a Journal that is not showing never writes its old words over a restored note', (tester) async {
    useTallViewport(tester, height: 1600);
    final repo = FakeJournalRepository();
    final now = DateTime.now().millisecondsSinceEpoch;
    JournalNote note(String text) => JournalNote(id: 'n1', at: now, text: text, createdAt: now, lastModified: now);
    repo.stored = [note('before restore')];
    await tester.pumpWidget(testApp(journal: repo));
    await tester.pumpAndSettle();
    await goToTab(tester, kJournalTab);
    await goToTab(tester, kSettingsTab);
    // What a restore does: the store replaced, then read again.
    repo.stored = [note('from the backup')];
    await tester.element(find.byType(MainPage)).read<JournalProvider>().load();
    await tester.pumpAndSettle();
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
    expect(repo.stored.single.text, 'from the backup');
  });

  testWidgets('Home keeps its place when the top entry of the day gone to is deleted', (tester) async {
    final provider = await _homeFarBack(tester);
    await provider.deleteEntry('Tea', 'e100');
    await tester.pumpAndSettle();
    _expectStillThere();
  });

  testWidgets('Home keeps its place when that entry moves to another day', (tester) async {
    final provider = await _homeFarBack(tester);
    final e = provider.entriesFor('Tea').firstWhere((e) => e.id == 'e100');
    await provider.updateEntry(e.copyWith(start: _day(-3).millisecondsSinceEpoch));
    await tester.pumpAndSettle();
    _expectStillThere();
  });

  testWidgets('an entry added to the day gone to shows', (tester) async {
    final provider = await _homeFarBack(tester);
    final added = await provider.addEntry('Tea', values: const {}, start: _day(-100));
    await tester.pumpAndSettle();
    expect(_key('entry_${added.id}').hitTestable(), findsOneWidget);
    expect(appDay.value, DateUtils.dateOnly(_day(-100)));
  });

  testWidgets('two jumps from the trackers page and Back twice leave Home unfiltered', (tester) async {
    useTallViewport(tester, height: 1600);
    final repo = FakeTrackerRepository();
    for (final (i, n) in ['Alpha', 'Beta', 'Gamma'].indexed) {
      await repo.upsertTracker(_flag(n, i));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await openTrackersPage(tester);
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    for (final n in ['Alpha', 'Beta']) {
      await tester.tap(find.descendant(of: find.byType(TrackersPage), matching: find.text(n)));
      await tester.pumpAndSettle();
      await back();
    }
    await back();
    await goToTab(tester, kHomeTab);
    expect(homeFilterShown, isNull);
  });

  group('goals', () {
    final now = DateTime(2026, 12, 1, 12);
    TrackerEntry at(String id, DateTime d, double v, [int added = 0]) => TrackerEntry(
        id: id, trackerId: 't', start: d.millisecondsSinceEpoch, values: {'n': v}, createdAt: added, lastModified: 0);

    test('a per-entry goal is not read from an entry dated ahead', () {
      const m = ModuleDef(id: 'n', name: 'Weight', type: ModuleType.number, goalMax: 80);
      const t = Tracker(id: 't', name: 't', colorValue: 0, createdAt: 0, lastModified: 0, modules: [m]);
      final goal = computeModuleGoal(
          tracker: t, module: m, entries: [at('a', now, 75), at('b', DateTime(2026, 12, 20, 12), 99)], now: now);
      expect(goal.latest, 75);
      expect(goal.successRate, 1);
    });

    test('of entries sharing a moment, the one added last is the latest, in any order and number', () {
      const m = ModuleDef(
          id: 'n', name: 'Weight', type: ModuleType.number, goalMax: 80, aggregation: NumericAggregation.latest);
      const t = Tracker(id: 't', name: 't', colorValue: 0, createdAt: 0, lastModified: 0, modules: [m]);
      // Over 32, where Dart's sort no longer keeps equal items in order.
      final entries = [for (var i = 0; i < 60; i++) at('e$i', now, i.toDouble(), i)]..shuffle();
      expect(computeModuleGoal(tracker: t, module: m, entries: entries, now: now).latest, 59);
    });
  });

  group('marks', () {
    test('the number tool stops at 999', () {
      final value = toggleKind(
          const TextEditingValue(text: '999. a\nb', selection: TextSelection.collapsed(offset: 8)), LineKind.number);
      expect(value.text, '999. a\n999. b');
      expect(lineMark('999. b')?.kind, LineKind.number);
    });

    test('a last line typed as "42." or "#" stays words; a mark keeps its space', () {
      expect(noteBody('answer\n42.'), 'answer\n42.');
      expect(noteBody('tags\n#'), 'tags\n#');
      expect(noteBody('list\n2. '), 'list\n2. ');
      expect(noteBody('head\n# \n'), 'head\n# ');
    });
  });

  test("a replace restore takes the backup's tool colors, a tool with none too", () async {
    SharedPreferences.setMockInitialValues({'settings.toolColor.checkbox': 1, 'settings.toolColor.header': 2});
    final prefs = await SharedPreferences.getInstance();
    await restorePrefs(prefs, const {'settings.calendar': 'jalali', 'settings.toolColor.header': 3});
    expect(prefs.getInt('settings.toolColor.checkbox'), isNull);
    expect(prefs.getInt('settings.toolColor.header'), 3);
  });

  test('another time zone forgets the days kept', () {
    forgetLocalDaysIfMoved('a');
    final kept = localDay(2026, 12, 1);
    expect(forgetLocalDaysIfMoved('a'), isFalse);
    expect(identical(localDay(2026, 12, 1), kept), isTrue);
    expect(forgetLocalDaysIfMoved('b'), isTrue);
    expect(identical(localDay(2026, 12, 1), kept), isFalse);
  });
}
