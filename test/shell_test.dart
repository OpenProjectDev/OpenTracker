import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_bottom_bar.dart' show mainTab, navTrail;
import 'package:opentracker/app/branding_screen.dart';
import 'package:opentracker/main.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/pages/settings/settings_tab.dart';
import 'package:opentracker/pages/trackers/trackers_page.dart';
import 'package:opentracker/pages/tracker/edit_tracker_page.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

TrackersProvider _provider(WidgetTester tester) => tester.element(find.byType(MainPage)).read<TrackersProvider>();

Future<void> _addTracker(WidgetTester tester, String name) async {
  await _provider(tester).createTracker(
    name: name,
    colorValue: 0xFF2196F3,
    modules: const [ModuleDef(id: 'v', name: 'Value', type: ModuleType.number)],
  );
  await tester.pumpAndSettle();
}

/// The system Back button.
Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  // Where Back goes is kept app-wide (as in OpenFinances): each test starts
  // with none.
  setUp(() {
    navTrail.clear();
    mainTab.value = kHomeTab;
  });

  testWidgets('the bottom bar has the four tabs and the "+", no Material NavigationBar', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsNothing);
    for (final tab in [kHomeTab, kStatisticsTab, kJournalTab, kSettingsTab]) {
      expect(find.byKey(ValueKey('mainTab$tab')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('mainAdd')), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    // Home: the calendar on top, no clock box (developer, 2026-11-17).
    expect(find.byKey(const ValueKey('home.calendar')), findsOneWidget);
    expect(find.byKey(const ValueKey('nowBox')), findsNothing);
    expect(find.byKey(const ValueKey('homeSections')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"+" adds what the tab holds: a tracker on Database, an entry elsewhere', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    // No trackers yet: an entry needs one, so "+" on Home opens the editor.
    await tapAdd(tester);
    expect(find.byType(EditTrackerPage), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // One tracker: straight to its entry sheet.
    await _addTracker(tester, 'Water');
    await tapAdd(tester);
    expect(find.byKey(const ValueKey('saveEntry')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Several: chosen first (Statistics adds an entry too).
    await _addTracker(tester, 'Weight');
    await goToTab(tester, kStatisticsTab);
    await tapAdd(tester);
    expect(find.text('Water'), findsWidgets);
    await tester.tap(find.text('Weight').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('saveEntry')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // The Journal's simple view: on to writing on the page.
    await goToTab(tester, kJournalTab);
    await tester.tap(find.byKey(const ValueKey('mainAdd')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('saveNote')), findsNothing);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('journalPaper_0'))).focusNode!.hasFocus, isTrue);

    // The trackers page: a new tracker, from the templates.
    await openTrackersPage(tester);
    await tapAdd(tester, custom: false);
    expect(find.byKey(const ValueKey('galleryTitle')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('templateCustom')));
    await tester.pumpAndSettle();
    expect(find.byType(EditTrackerPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Back walks back through the tabs, then asks before leaving', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await goToTab(tester, kStatisticsTab);
    await goToTab(tester, kSettingsTab);
    await _back(tester);
    expect(mainTabShown(tester), kStatisticsTab);
    await _back(tester);
    expect(mainTabShown(tester), kHomeTab);

    // Nowhere left to go back to: a notice first, the app stays.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(mainTabShown(tester), kHomeTab);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('Back from a tracker opened on the trackers page returns straight to that page', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await _addTracker(tester, 'Water');
    await _addTracker(tester, 'Weight');

    // Settings > Data > Trackers (Data may be left open by an earlier test).
    await goToTab(tester, kSettingsTab);
    final band = find.byKey(const ValueKey('settings.trackers'));
    if (band.evaluate().isEmpty) {
      await tester.tap(find.text('Data'));
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(band, 200,
        scrollable: find.descendant(of: find.byType(SettingsTab), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(band);
    await tester.pumpAndSettle();
    await tester.tap(band);
    await tester.pumpAndSettle();
    expect(find.byType(TrackersPage), findsOneWidget);
    await tester.tap(find.text('Water'));
    await tester.pumpAndSettle();
    expect(find.byType(TrackersPage), findsNothing);
    expect(mainTabShown(tester), kHomeTab);

    // Back: one frame later the page is already in place, not sliding in over
    // the Settings tab it was opened from.
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(TrackersPage), findsOneWidget);
    expect(tester.getTopLeft(find.byType(TrackersPage)), Offset.zero);
    await tester.pumpAndSettle();

    // Its own Back goes on to Settings, as ever.
    await _back(tester);
    expect(find.byType(TrackersPage), findsNothing);
    expect(mainTabShown(tester), kSettingsTab);
  });

  testWidgets('the whole app, branding screen included, starts and hands over to Home', (tester) async {
    SharedPreferences.setMockInitialValues({'settings.locale': 'en'});
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => TrackersProvider(repository: FakeTrackerRepository())..load()),
        ],
        child: const OpenTrackerApp(firstLaunch: false),
      ),
    );
    expect(find.byType(BrandLockup), findsOneWidget);
    // No splash to match under test (no Android side): the designed place.
    // The mark's image loads for real (outside the test's fake time), then
    // the timeline plays (1.5 s) and the screen goes.
    for (var i = 0; i < 20 && find.byType(BrandLockup).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    expect(find.byType(BrandLockup), findsNothing);
    expect(find.byType(MainPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the shell speaks English by default, and Persian once chosen', (tester) async {
    useTallViewport(tester);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => TrackersProvider(repository: FakeTrackerRepository())..load()),
        ],
        child: const OpenTrackerApp(branding: false),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(MainPage));
    expect(Localizations.localeOf(context).languageCode, 'en');
    expect(Directionality.of(context), TextDirection.ltr);
    List<String?> labels() => [
          for (final tab in [kHomeTab, kStatisticsTab, kJournalTab, kSettingsTab])
            tester.widget<Semantics>(find.byKey(ValueKey('mainTab$tab'))).properties.label,
        ];
    expect(labels(), ['Home', 'Statistics', 'Journal', 'Settings']);

    // Settings > Personalization switches it to Persian, right to left.
    await goToTab(tester, kSettingsTab);
    await tester.tap(find.text('Personalization'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Persian'));
    await tester.pumpAndSettle();
    final after = tester.element(find.byType(MainPage));
    expect(Localizations.localeOf(after).languageCode, 'fa');
    expect(Directionality.of(after), TextDirection.rtl);
    expect(labels(), ['خانه', 'آمار', 'دفتر یادداشت', 'تنظیمات']);
    expect((await SharedPreferences.getInstance()).getString('settings.locale'), 'fa');
    expect(tester.takeException(), isNull);
  });
}

/// The tab the main page shows (its IndexedStack's index).
int mainTabShown(WidgetTester tester) =>
    tester.widget<IndexedStack>(find.descendant(of: find.byType(MainPage), matching: find.byType(IndexedStack)).first).index!;
