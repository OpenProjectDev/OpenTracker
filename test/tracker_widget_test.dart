import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';

import 'support/sheet_helpers.dart';
import 'support/test_app.dart';

TrackersProvider _provider(WidgetTester tester) => tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

void main() {
  testWidgets('a tracker whose overall number is a Number module logs and charts', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await createTracker(tester, 'Mood Log', modules: [('Yes or no', 'Planned'), ('Number', 'Intensity')]);
    expect(find.text('Mood Log'), findsWidgets);
    final tracker = _provider(tester).trackers.single;
    expect(tracker.modules.map((m) => m.name), ['Planned', 'Intensity']);
    // The first module added is the primary; the Number made primary is the
    // tracker's overall number.
    expect(tracker.primary!.name, 'Planned');
    expect(tracker.primaryModule, isNull);
    await _provider(tester).saveTracker(tracker.copyWith(modules: [
      for (final m in tracker.modules) m.copyWith(primary: m.name == 'Intensity'),
    ]));
    await tester.pumpAndSettle();
    expect(_provider(tester).trackers.single.primaryModule!.name, 'Intensity');

    // Log an entry from the Home tab's quick-log chip (opens the entry sheet).
    await goToTab(tester, kHomeTab);
    await tapAdd(tester);

    await tester.tap(find.descendant(of: find.byKey(ValueKey('yesNo_${tracker.modules.first.id}')), matching: find.text('Yes')));
    await tester.pump();
    await tester.enterText(fieldWithHint('Intensity'), '7');
    await tester.pump();
    await tester.tap(saveEntry);
    await tester.pumpAndSettle();

    final t = _provider(tester).trackers.single;
    final logged = _provider(tester).entriesFor(t.id).single;
    expect(logged.values[t.modules.first.id], isTrue);
    expect(logged.values[t.primaryModule!.id], 7.0);

    // Statistics: its sections, the graph starting on the main module.
    await goToTab(tester, kStatisticsTab);
    for (final id in ['stats.calendar', 'stats.graph', 'stats.bars']) {
      expect(find.byKey(ValueKey(id)), findsOneWidget, reason: id);
    }
    expect(find.textContaining('Intensity'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
