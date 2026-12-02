// The trackers page (developer, 2026-11-19): reached from Settings, not a tab;
// a tap on a tracker sends the person to Home filtered to it. Its statistics
// are on Statistics; there is no tracker page.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

void main() {
  testWidgets('Settings > Trackers lists them; a tap goes to Home filtered to that tracker, and the filter can be cleared',
      (tester) async {
    useTallViewport(tester, height: 3000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final walk = await _provider(tester).createTracker(
        name: 'Walk', colorValue: 0xFF2196F3, modules: const [ModuleDef(id: 'n', name: 'Km', type: ModuleType.number)]);
    final read = await _provider(tester).createTracker(
        name: 'Read', colorValue: 0xFFE91E63, modules: const [ModuleDef(id: 'n', name: 'Pages', type: ModuleType.number)]);
    await _provider(tester).addEntry(walk.id, values: {'n': 3.0});
    await _provider(tester).addEntry(read.id, values: {'n': 20.0});
    await tester.pumpAndSettle();

    // Not a tab of the bar; a row inside Settings' Data.
    await goToTab(tester, kSettingsTab);
    expect(find.byKey(const ValueKey('settings.trackers')).hitTestable(), findsNothing);
    await tester.tap(find.text('Data'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings.trackers')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings.trackers')));
    await tester.pumpAndSettle();
    expect(find.text('Trackers'), findsWidgets);
    expect(find.text('Walk'), findsOneWidget);
    expect(find.text('Read'), findsOneWidget);
    // No figures on the page: statistics are on Statistics.
    expect(find.textContaining('Streak'), findsNothing);

    await tester.tap(find.text('Walk'));
    await tester.pumpAndSettle();
    // Home, only Walk's entries; the chips show (two trackers) with Walk on.
    expect(find.byKey(const ValueKey('homeEntries')), findsOneWidget);
    expect(find.byKey(const ValueKey('homeTrackerChips')), findsOneWidget);
    expect(find.text('Trackers'), findsNothing);
    expect(find.textContaining('3'), findsWidgets);
    expect(find.textContaining('Pages'), findsNothing);
    // Tapping the picked chip clears the filter: both again.
    await tester.tap(find.byKey(ValueKey('homeChip_${walk.id}')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pages'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a filter from elsewhere shows the chips even with one tracker, so it can be taken off', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _provider(tester).createTracker(
        name: 'Walk', colorValue: 0xFF2196F3, modules: const [ModuleDef(id: 'n', name: 'Km', type: ModuleType.number)]);
    await _provider(tester).addEntry(t.id, values: {'n': 3.0});
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('homeTrackerChips')), findsNothing);
    await openTrackerLog(tester, t.id);
    expect(find.byKey(const ValueKey('homeTrackerChips')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('homeChip_${t.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('homeTrackerChips')), findsNothing);
  });
}
