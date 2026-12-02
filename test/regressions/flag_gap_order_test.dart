// A regression guard (audit 2026-11-10), from when this went wrong: Home's log of a Flag tracker orders a day's entries by when
// they were added (newestFirst), but each entry's gap is its own moment
// minus the moment of the row under it. An entry added later for an
// earlier time (Home's calendar "+" on yesterday, a backdated entry) puts
// a negative gap in the log.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/main.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/home/home_tab.dart' show filterHomeTo;
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_tracker_repository.dart';

void main() {
  testWidgets('a log of one tracker: the ghost bar between entries counts by when each happened, not when added', (tester) async {
    tester.view.physicalSize = const Size(800, 5000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeTrackerRepository();
    await repo.upsertTracker(const Tracker(
      id: 'water',
      name: 'Water',
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      withTime: true,
      modules: [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
    ));
    final now = DateTime.now();
    final y20 = DateTime(now.year, now.month, now.day - 1, 20);
    final y15 = DateTime(now.year, now.month, now.day - 1, 15);
    final addedToday = DateTime(now.year, now.month, now.day, 0, 5);
    // Logged yesterday at 20:00.
    await repo.addEntry(TrackerEntry(
        id: 'a', trackerId: 'water', start: y20.millisecondsSinceEpoch, values: const {},
        lastModified: y20.millisecondsSinceEpoch, createdAt: y20.millisecondsSinceEpoch));
    // Added today for yesterday at 15:00 (as the calendar's "+" does).
    await repo.addEntry(TrackerEntry(
        id: 'b', trackerId: 'water', start: y15.millisecondsSinceEpoch, values: const {},
        lastModified: addedToday.millisecondsSinceEpoch, createdAt: addedToday.millisecondsSinceEpoch));

    SharedPreferences.setMockInitialValues({
      'settings.locale': 'en',
    });
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
        ChangeNotifierProvider(create: (_) => TrackersProvider(repository: repo)..load()),
      ],
      child: const OpenTrackerApp(branding: false),
    ));
    await tester.pumpAndSettle();
    filterHomeTo('water');
    await tester.pumpAndSettle();

    final log = find.byKey(const ValueKey('homeEntries'));
    expect(log, findsOneWidget);
    // Only the biggest unit, hours here; no "after" chip on a tile.
    final gaps = [
      for (final e in find.descendant(of: log, matching: find.byKey(const ValueKey('ghostGap'))).evaluate())
        for (final t in find.descendant(of: find.byWidget(e.widget), matching: find.byType(InkText)).evaluate())
          (t.widget as InkText).data,
    ];
    expect(gaps.single, '5 hours', reason: '20:00 came 5 h after 15:00');
    expect(find.byKey(const ValueKey('entryGap')), findsNothing);
  });
}
