// The Home icon on Home steps back toward its start, a step a tap, as
// OpenFinances's (developer, 2026-11-30): the list's top and today, the
// filter, the calendar folded.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/history_calendar.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  setUp(() => appDay.value = null);

  testWidgets('a tap a step: the top and today, then the filter, then the calendar', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final p = tester.element(find.byType(MainPage)).read<TrackersProvider>();
    final t = await p.createTracker(
        name: 'Walk', colorValue: 0xFF2196F3, modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)]);
    final now = DateTime.now();
    for (var i = 0; i < 14; i++) {
      await p.addEntry(t.id, values: const {}, start: DateTime(now.year, now.month, now.day - i, 12));
    }
    await tester.pumpAndSettle();
    await openTrackerLog(tester, t.id);
    bool whole() => tester.widget<HistoryCalendar>(find.byType(HistoryCalendar)).whole;
    Future<void> home() async {
      await tester.tap(_key('mainTab$kHomeTab'));
      await tester.pumpAndSettle();
    }

    // Down the list, then the month opened: a tap on the icon is not a tap
    // outside it.
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(appDay.value, isNotNull);
    await tester.tap(_key('calendarBand'));
    await tester.pumpAndSettle();
    expect(whole(), isTrue);
    final list = tester.state<ScrollableState>(
        find.descendant(of: find.byType(CustomScrollView).first, matching: find.byType(Scrollable)).first);

    await home();
    expect(list.position.pixels, 0, reason: 'first the top');
    expect(appDay.value, isNull, reason: 'and today with it');
    expect(_key('homeTrackerChips'), findsOneWidget, reason: 'the filter stays');
    expect(whole(), isTrue);

    await home();
    expect(_key('homeTrackerChips'), findsNothing, reason: 'then the filter');
    expect(whole(), isTrue);

    await home();
    expect(whole(), isFalse, reason: 'last the calendar');
    expect(tester.takeException(), isNull);
  });
}
