import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

Future<void> _deleteFromDatabase(WidgetTester tester, String name) async {
  await openTrackersPage(tester);
  // Swiped from start to end, the row asks in a sheet, then deletes.
  await tester.drag(find.text(name), const Offset(500, 0));
  await tester.pumpAndSettle();
  expect(find.text('Delete tracker'), findsOneWidget);
  await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('deleting a tracker whose timer is running removes it from Home without crashing', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await createTracker(tester, 'Focus', modules: [('Duration', 'Time')]);

    final provider = tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();
    final focus = provider.trackers.single;
    await provider.startTimer(focus.id);
    await goToTab(tester, kHomeTab);
    await tester.pump(); // don't settle: the running clock ticks every second
    // Home shows what's being timed.
    expect(find.byKey(ValueKey('stop_${focus.id}')), findsOneWidget);

    await _deleteFromDatabase(tester, 'Focus');

    await goToTab(tester, kHomeTab);
    expect(find.byKey(ValueKey('stop_${focus.id}'), skipOffstage: false), findsNothing);
    expect(find.text('Focus'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting a tracker selected in Statistics drops it from the view without crashing', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await createTracker(tester, 'Gym', modules: [('Yes or no', 'Went')]);
    await createTracker(tester, 'Reading', modules: [('Yes or no', 'Read')]);

    // Statistics begins on the first tracker, Gym: its series and its answers.
    await goToTab(tester, kStatisticsTab);
    expect(find.textContaining('Gym'), findsWidgets);

    await _deleteFromDatabase(tester, 'Gym');

    // It falls back to the one left.
    await goToTab(tester, kStatisticsTab);
    expect(find.textContaining('Gym'), findsNothing);
    expect(find.textContaining('Reading'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
