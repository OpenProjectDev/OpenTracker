import 'package:opentracker/shared/ui/day_wheel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/app/main_page.dart';
import 'package:opentracker/main.dart';
import 'package:opentracker/pages/home/home_tab.dart' show filterHomeTo;
import 'package:opentracker/pages/settings/settings_tab.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/journal_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/timer_outline.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_journal_files.dart';
import 'fake_journal_repository.dart';
import 'fake_tracker_repository.dart';
import 'package:opentracker/shared/ui/hold_sort.dart';

export 'package:opentracker/app/main_page.dart' show MainPage, kHomeTab, kStatisticsTab, kJournalTab, kSettingsTab;

/// The real app (its MainPage tab shell and bottom bar, without the
/// branding screen), in English, backed by an in-memory fake repository (see
/// fake_tracker_repository.dart for why real sqflite/path_provider isn't used
/// here): the fixture for widget tests that exercise cross-tab flows (create
/// in Database, act from Home, etc).
///
/// `SharedPreferences.setMockInitialValues({})` is handled here too:
/// SettingsProvider reads prefs on load, and the real plugin has no platform
/// channel under `flutter test`.
/// [repository]: one already holding trackers and entries.
Widget testApp({
  FakeTrackerRepository? repository,
  FakeJournalRepository? journal,
  FakeJournalFiles? journalFiles,
  Future<void> Function()? clearCopies,
}) {
  SharedPreferences.setMockInitialValues({'settings.locale': 'en'});
  // A running timer's line would go round for ever: no widget test would
  // settle.
  TimerOutline.loops = false;
  HoldSortList.hints = false;
  // The app's day is the app's, not a test's: each starts on today.
  appDay.value = null;
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
      ChangeNotifierProvider(create: (_) => TrackersProvider(repository: repository ?? FakeTrackerRepository())..load()),
      ChangeNotifierProvider(
          create: (_) => JournalProvider(
              repository: journal ?? FakeJournalRepository(), files: journalFiles ?? FakeJournalFiles(), clearCopies: clearCopies ?? () async {})
            ..load()),
    ],
    child: const OpenTrackerApp(branding: false),
  );
}

/// The editor is a long form: a tall viewport builds all of it.
void useTallViewport(WidgetTester tester, {double height = 3200}) {
  tester.view.physicalSize = Size(800, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Taps bottom bar tab [tab] (kHomeTab, kStatisticsTab, kJournalTab,
/// kSettingsTab).
Future<void> goToTab(WidgetTester tester, int tab) async {
  await tester.tap(find.byKey(ValueKey('mainTab$tab')));
  await tester.pumpAndSettle();
}

/// Every start and end on the entry sheet opened (they're folded away until
/// asked for, and stay as left).
Future<void> openRanges(WidgetTester tester) async {
  final toggles = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('rangeToggle'));
  final keys = [for (final w in toggles.evaluate()) (w.widget.key as ValueKey<String>).value];
  for (final key in keys) {
    final suffix = key.substring('rangeToggle'.length);
    if (find.byKey(ValueKey('rangeFromH$suffix')).evaluate().isNotEmpty) continue;
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }
}

/// Turns the entry sheet's length wheels to [hours] and [minutes], whichever
/// of them the Duration's format has (minutes alone take all of them, hours
/// alone count quarters).
Future<void> setLength(WidgetTester tester, {int hours = 0, int minutes = 0}) async {
  final h = find.byKey(const ValueKey('lengthHours'));
  final m = find.byKey(const ValueKey('lengthMinutes'));
  if (h.evaluate().isNotEmpty && m.evaluate().isNotEmpty) {
    tester.widget<DayWheel>(h).onChanged(hours);
    await tester.pump();
    tester.widget<DayWheel>(m).onChanged(minutes);
  } else if (m.evaluate().isNotEmpty) {
    tester.widget<DayWheel>(m).onChanged(hours * 60 + minutes);
  } else {
    tester.widget<DayWheel>(h).onChanged(hours * 4 + minutes ~/ 15);
  }
  await tester.pump();
}

/// Taps the bottom bar's "+". With one tracker the chooser shows anyway
/// (developer, 2026-11-14); [pickSingle]: its tracker picked, as a test of
/// the entry sheet wants.
/// [ranges]: the sheet's starts and ends opened too, as a test of them wants.
Future<void> tapAdd(WidgetTester tester, {bool pickSingle = true, bool custom = true, bool ranges = true}) async {
  await tester.tap(find.byKey(const ValueKey('mainAdd')));
  await tester.pumpAndSettle();
  // "New tracker" opens the templates first; the blank editor is "Custom".
  if (custom && find.byKey(const ValueKey('galleryTitle')).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('templateCustom')));
    await tester.pumpAndSettle();
    return;
  }
  if (!pickSingle || find.byKey(const ValueKey('chooserTitle')).evaluate().isEmpty) return;
  final rows = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('chooseTracker_'));
  if (rows.evaluate().length != 1) return;
  await tester.tap(rows);
  await tester.pumpAndSettle();
  if (ranges) await openRanges(tester);
}

/// Home filtered to [trackerId]: where a tracker's entries are now (there is
/// no tracker page; developer, 2026-11-19). [settle] false for a page with a
/// running clock, which never settles.
Future<void> openTrackerLog(WidgetTester tester, String trackerId, {bool settle = true}) async {
  filterHomeTo(trackerId);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// The module type chips' labels in English.
const Map<String, String> _typeKeys = {
  'Number': 'number',
  'Duration': 'duration',
  'Yes or no': 'yesNo',
  'Choice': 'choice',
  'Flag': 'flag',
};

/// In the open tracker editor: switches to its tab labelled [label]
/// ('General', 'Modules' or 'Targets').
Future<void> editorTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byKey(const ValueKey('editorTabs')), matching: find.text(label)));
  await tester.pumpAndSettle();
}

/// In the open editor, on its Modules tab: adds a module of [typeLabel]
/// ('Number', 'Duration', 'Yes or no', 'Choice', 'Flag') in two steps, the Add chip
/// then its type's chip, and names it.
Future<void> addModule(WidgetTester tester, String typeLabel, String name) async {
  final type = _typeKeys[typeLabel]!;
  await openAddModule(tester);
  await tester.tap(find.byKey(ValueKey('addModule_$type')));
  await tester.pumpAndSettle();
  // A new module's title isn't open (its type is its title: developer,
  // 2026-11-14): the pencil in its header opens it, to be named.
  if (name.isEmpty) return;
  await nameLastModule(tester, name);
}

/// The newest module in the editor named [name]: its header's pencil, then
/// the field.
Future<void> nameLastModule(WidgetTester tester, String name) async {
  final bands = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('moduleBand_'));
  final id = (tester.widget(bands.last).key as ValueKey<String>).value.substring('moduleBand_'.length);
  await nameModule(tester, id, name);
}

/// Module [id]'s title typed: the pencil in its header, then the field.
Future<void> nameModule(WidgetTester tester, String id, String name) async {
  if (find.byKey(ValueKey('moduleName_$id')).evaluate().isEmpty) {
    await tester.tap(find.byKey(ValueKey('editTitle_$id')));
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byKey(ValueKey('moduleName_$id')), name);
  await tester.pump();
}

/// In the editor: module [id] (else the last) opened, if a tap outside it
/// folded it (developer, 2026-11-14).
Future<void> openModule(WidgetTester tester, [String? id]) async {
  final bands = id != null
      ? find.byKey(ValueKey('moduleBand_$id'))
      : find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('moduleBand_'));
  if (bands.evaluate().isEmpty) return;
  final band = bands.last;
  final key = (tester.widget(band).key as ValueKey<String>).value.substring('moduleBand_'.length);
  // Open: its description chip shows.
  if (find.byKey(ValueKey('description_$key')).evaluate().isNotEmpty) return;
  await tester.ensureVisible(band);
  await tester.tapAt(tester.getRect(band).center);
  await tester.pumpAndSettle();
}

/// In the editor's Modules tab: the Add chip tapped, so the type chips show
/// (nothing, when they already do).
Future<void> openAddModule(WidgetTester tester) async {
  final add = find.byKey(const ValueKey('addModule'));
  if (add.evaluate().isEmpty) return;
  // A long module (a Choice's options) can leave it under the pinned
  // actions, as a person would scroll to it.
  await tester.ensureVisible(add);
  await tester.pumpAndSettle();
  await tester.tap(add);
  await tester.pumpAndSettle();
}

/// A wheel chip ([key]) turned [steps] values on (up the list; negative
/// back), as a slow drag on it: past the touch slop first (which the wheel
/// never sees), then 30 dp a value, held still before the lift so it
/// doesn't fling.
Future<void> turnWheel(WidgetTester tester, String key, int steps) async {
  final dir = steps > 0 ? -1.0 : 1.0;
  final g = await tester.startGesture(tester.getCenter(find.byKey(ValueKey(key))));
  await g.moveBy(Offset(0, dir * 20));
  await tester.pump(const Duration(milliseconds: 50));
  for (var i = 0; i < steps.abs(); i++) {
    await g.moveBy(Offset(0, dir * 30));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 300));
  await g.up();
  await tester.pumpAndSettle();
}

/// Settings > Trackers (the trackers page, pushed over the main page).
Future<void> openTrackersPage(WidgetTester tester) async {
  await goToTab(tester, kSettingsTab);
  // Inside Data, which starts closed.
  if (find.byKey(const ValueKey('settings.trackers')).hitTestable().evaluate().isEmpty) {
    final data = find.text('Data');
    if (data.evaluate().isNotEmpty) {
      await tester.ensureVisible(data);
      await tester.pumpAndSettle();
      await tester.tap(data);
      await tester.pumpAndSettle();
    }
  }
  final band = find.byKey(const ValueKey('settings.trackers'));
  await tester.scrollUntilVisible(band, 200,
      scrollable: find.descendant(of: find.byType(SettingsTab), matching: find.byType(Scrollable)).first);
  await tester.ensureVisible(band);
  await tester.pumpAndSettle();
  await tester.tap(band);
  await tester.pumpAndSettle();
}

/// From anywhere: the trackers page, +, Custom, a name, then the given modules on the Modules
/// tab, Save.
Future<void> createTracker(
  WidgetTester tester,
  String name, {
  List<(String, String)> modules = const [('Number', 'Value')],
}) async {
  await openTrackersPage(tester);
  await tapAdd(tester);
  await tester.enterText(find.byKey(const ValueKey('trackerName')), name);
  await editorTab(tester, 'Modules');
  for (final (type, moduleName) in modules) {
    await addModule(tester, type, moduleName);
  }
  await tester.tap(find.byKey(const ValueKey('saveTracker')));
  await tester.pumpAndSettle();
}
