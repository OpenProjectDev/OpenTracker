// The app's date (developer, 2026-11-29): one day, shared by every page. It is
// whatever Home's ring stands on, picked or scrolled to; the Journal shows its
// page, Statistics stands at it, and the bar's "+" adds on it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/models/journal_note.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/journal/simple_journal.dart' show SimpleDayPage;
import 'package:opentracker/pages/statistics/goal_tile.dart';
import 'package:opentracker/providers/journal_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/history_calendar.dart';
import 'package:opentracker/shared/ui/series_chart.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_journal_repository.dart';
import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

final DateTime _now = DateTime.now();
final DateTime _today = DateTime(_now.year, _now.month, _now.day);
DateTime _ago(int days) => DateTime(_today.year, _today.month, _today.day - days);

const _water = Tracker(
  id: 'water',
  name: 'Water',
  colorValue: 0xFF2196F3,
  createdAt: 0,
  lastModified: 0,
  withTime: true,
  modules: [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
);

TrackerEntry _entry(String id, String tracker, DateTime at, [Map<String, Object?> values = const {}]) => TrackerEntry(
      id: id,
      trackerId: tracker,
      start: at.millisecondsSinceEpoch,
      values: values,
      lastModified: 1,
      createdAt: at.millisecondsSinceEpoch,
    );

JournalNote _note(String id, DateTime at) =>
    JournalNote(id: id, at: at.millisecondsSinceEpoch, text: 'note $id', createdAt: 1, lastModified: 1);

/// Thirty days of one entry a day.
Future<FakeTrackerRepository> _month() async {
  final repo = FakeTrackerRepository();
  await repo.upsertTracker(_water);
  for (var i = 0; i < 30; i++) {
    await repo.addEntry(_entry('e$i', 'water', _ago(i).add(const Duration(hours: 12))));
  }
  return repo;
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

HistoryCalendar _cal(WidgetTester tester) => tester.widget<HistoryCalendar>(find.byType(HistoryCalendar));

/// What the Journal's page of the day holds.
String _paper(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).controller!.text;

void main() {
  testWidgets('a day picked on Home is the Journal page, and what "+" writes on it', (tester) async {
    _phone(tester);
    final journal = FakeJournalRepository()..stored = [_note('old', _ago(3).add(const Duration(hours: 9)))];
    await tester.pumpWidget(testApp(repository: await _month(), journal: journal));
    await tester.pumpAndSettle();
    _cal(tester).onPick(_ago(3));
    await tester.pumpAndSettle();
    expect(appDay.value, _ago(3));

    await goToTab(tester, kJournalTab);
    expect(_paper(tester), 'note old');
    appDay.value = _ago(5);
    await tester.pumpAndSettle();
    expect(_paper(tester), '');
    await tester.tap(_key('mainAdd'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Added on that day');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    final added = tester
        .element(find.byType(MainPage, skipOffstage: false))
        .read<JournalProvider>()
        .notes
        .firstWhere((n) => n.text == 'Added on that day');
    expect(DateUtils.dateOnly(added.moment), _ago(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('"+" dates an entry the app day from Statistics too', (tester) async {
    _phone(tester);
    await tester.pumpWidget(testApp(repository: await _month()));
    await tester.pumpAndSettle();
    appDay.value = _ago(5);
    await goToTab(tester, kStatisticsTab);
    await tapAdd(tester);
    await tester.tap(_key('saveEntry'));
    await tester.pumpAndSettle();
    final entries = tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>().entriesFor('water');
    expect(entries.where((e) => DateUtils.isSameDay(e.startDateTime, _ago(5))), hasLength(2));
  });

  testWidgets('turning the Journal page moves the app day; Home goes to it when it comes up', (tester) async {
    _phone(tester);
    await tester.pumpWidget(testApp(repository: await _month()));
    await tester.pumpAndSettle();
    await goToTab(tester, kJournalTab);
    expect(appDay.value, isNull);

    // English reads left to right: a swipe to the right is the day before.
    for (var i = 1; i <= 2; i++) {
      await tester.fling(_key('journalPages'), const Offset(500, 0), 1500);
      await tester.pumpAndSettle();
      expect(appDay.value, _ago(i));
    }
    // And on past today into the days to come (developer, 2026-12-01).
    for (var i = 0; i < 3; i++) {
      await tester.fling(_key('journalPages'), const Offset(-500, 0), 1500);
      await tester.pumpAndSettle();
    }
    expect(appDay.value, _ago(-1));

    // Far back, then Home: its list is there.
    appDay.value = _ago(22);
    await tester.pumpAndSettle();
    await goToTab(tester, kHomeTab);
    expect(_key('entry_e22'), findsOneWidget);
    expect(tester.getRect(_key('entry_e22')).top, lessThan(500));
    expect(_cal(tester).selected, _ago(22));
    expect(appDay.value, _ago(22), reason: 'going there is not a scroll by hand');
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolling Home moves the app day, back at the top it is today; the Journal follows', (tester) async {
    _phone(tester);
    final journal = FakeJournalRepository();
    await tester.pumpWidget(testApp(repository: await _month(), journal: journal));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    final day = appDay.value;
    expect(day, isNotNull);
    expect(day!.isBefore(_today), isTrue);
    await goToTab(tester, kJournalTab);
    expect(tester.widget<SimpleDayPage>(find.byType(SimpleDayPage)).day, day);
    await goToTab(tester, kHomeTab);
    expect(appDay.value, day);
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(appDay.value, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back to today: the Journal icon again', (tester) async {
    _phone(tester);
    await tester.pumpWidget(testApp(repository: await _month()));
    await tester.pumpAndSettle();
    await goToTab(tester, kJournalTab);
    appDay.value = _ago(10);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('mainTab$kJournalTab')));
    await tester.pumpAndSettle();
    expect(appDay.value, isNull);
    expect(tester.widget<SimpleDayPage>(find.byType(SimpleDayPage)).day, _today);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in Persian the pages turn the other way, and a later day with a note is a page', (tester) async {
    _phone(tester);
    final later = DateTime(_today.year, _today.month, _today.day + 2);
    final journal = FakeJournalRepository()..stored = [_note('later', later.add(const Duration(hours: 9)))];
    final app = testApp(journal: journal);
    SharedPreferences.setMockInitialValues({'settings.locale': 'fa'});
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await goToTab(tester, kJournalTab);
    await tester.fling(_key('journalPages'), const Offset(-500, 0), 1500);
    await tester.pumpAndSettle();
    expect(appDay.value, _ago(1));
    appDay.value = later;
    await tester.pumpAndSettle();
    expect(_paper(tester), 'note later');
    expect(appDay.value, later);
    appDay.value = null;
    await tester.pumpAndSettle();
    expect(tester.widget<SimpleDayPage>(find.byType(SimpleDayPage)).day, _today);
    expect(appDay.value, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets("Statistics: the app day's period is tinted and a goal's amount is that day's; the rest is as of now",
      (tester) async {
    // Tall: every section is built.
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(const Tracker(
      id: 'w',
      name: 'Weight',
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      modules: [ModuleDef(id: 'n', name: 'Kg', type: ModuleType.number, goalMax: 100)],
    ));
    await repo.addEntry(_entry('a', 'w', _ago(40).add(const Duration(hours: 9)), {'n': 71.0}));
    await repo.addEntry(_entry('b', 'w', _today, {'n': 82.0}));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await goToTab(tester, kStatisticsTab);
    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();
    // The bars, in weeks to begin with.
    SeriesChart chart() => tester.widget<SeriesChart>(
        find.descendant(of: _key('stats.bars'), matching: find.byType(SeriesChart)));
    List<double?> values() => chart().lines.single.values;
    GoalCard tile() => tester.widget<GoalCard>(find.byType(GoalCard));
    double? latest() => (tile().on ?? tile().goal).latest;
    expect(chart().selected, values().length - 1);
    expect(latest(), 82);

    appDay.value = _ago(40);
    await tester.pumpAndSettle();
    expect(latest(), 71, reason: "that day's amount");
    expect(tile().goal.latest, 82, reason: 'the rest of the tile is as of now');
    expect(chart().selected, lessThan(values().length - 1), reason: 'what follows shows too');
    expect(values()[chart().selected], 71, reason: "that week's weight");

    appDay.value = null;
    await tester.pumpAndSettle();
    expect(latest(), 82);
    expect(tester.takeException(), isNull);
  });

  testWidgets("Home lands on a far day's first entry, however uneven the tiles on the way", (tester) async {
    _phone(tester);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(_water);
    // Tall tiles near the top, short ones further down: an estimate from the
    // ones in view misses by many screens.
    for (var i = 0; i < 300; i++) {
      final e = _entry('e$i', 'water', _ago(i).add(const Duration(hours: 12)));
      await repo.addEntry(i < 12 ? e.copyWith(note: List.filled(14, 'a line').join('\n')) : e);
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    for (final back in [150, 40, 260]) {
      await goToTab(tester, kJournalTab);
      appDay.value = _ago(back);
      await tester.pumpAndSettle();
      await goToTab(tester, kHomeTab);
      expect(_key('entry_e$back'), findsOneWidget, reason: 'day $back');
      final list = tester.getRect(find.byType(CustomScrollView).first);
      expect(tester.getRect(_key('entry_e$back')).top - list.top, inInclusiveRange(0, 80), reason: 'day $back, at the top');
      expect(appDay.value, _ago(back));
    }
    expect(tester.takeException(), isNull);
  });

}
