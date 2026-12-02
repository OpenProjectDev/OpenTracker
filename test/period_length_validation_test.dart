import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_bottom_bar.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

void main() {
  setUp(() => navTrail.clear());

  testWidgets("a span's length comes from its wheel: 1 at least, never 0", (tester) async {
    // A span of 0 days would divide by zero in calendarPeriodBounds: the
    // wheel starts at 1.
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await openTrackersPage(tester);
    await tapAdd(tester);
    await tester.enterText(find.byKey(const ValueKey('trackerName')), 'Gym');
    await editorTab(tester, 'Modules');
    await addModule(tester, 'Yes or no', 'Went');
    await editorTab(tester, 'Targets');
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('scheduleOn')), matching: find.text('Time span')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('spanUnit')), matching: find.text('Day')));
    await tester.pumpAndSettle();
    // Turned down past its first value, it stays at 1.
    await turnWheel(tester, 'spanLength', -3);
    await tester.tap(find.byKey(const ValueKey('saveTracker')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final provider = tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();
    final t = provider.trackers.single;
    expect(t.schedule!.unit, PeriodUnit.day);
    expect(t.schedule!.length, 1);
    expect(t.periodLength, 1);

    // Viewing its stats must not crash either.
    await goToTab(tester, kStatisticsTab);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('stats.graph')), findsOneWidget);
  });
}
