import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_bottom_bar.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

Future<void> _openEditor(WidgetTester tester) async {
  await tester.pumpWidget(testApp());
  await tester.pumpAndSettle();
  await openTrackersPage(tester);
  // No type picker: + opens the editor directly.
  await tapAdd(tester);
  expect(_editor, findsOneWidget);
}

/// The editor sheet is open (it has no title: its tabs mark it).
final Finder _editor = _key('editorTabs');

void main() {
  setUp(() => navTrail.clear());

  testWidgets('a tracker with an empty name is not saved; Save points at the name', (tester) async {
    useTallViewport(tester);
    await _openEditor(tester);
    await editorTab(tester, 'Modules');
    await addModule(tester, 'Yes or no', 'Done');

    // Name left blank: Save takes the tap, nothing is saved, the sheet stays
    // and goes back to General, where the name is.
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    expect(_provider(tester).trackers, isEmpty);
    expect(_editor, findsOneWidget);
    expect(_key('trackerName'), findsOneWidget);

    await tester.enterText(_key('trackerName'), 'Teeth');
    await tester.pump();
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    expect(_editor, findsNothing);
    expect(_provider(tester).trackers.single.name, 'Teeth');
  });

  testWidgets('a tracker needs at least one module', (tester) async {
    useTallViewport(tester);
    await _openEditor(tester);

    await tester.enterText(_key('trackerName'), 'Teeth');
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    expect(_provider(tester).trackers, isEmpty);
    expect(_editor, findsOneWidget);
    // It went to the Modules tab, where the first module is wanted.
    expect(_key('addModule'), findsOneWidget);

    await addModule(tester, 'Yes or no', 'Done');
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    expect(_editor, findsNothing);
    expect(_provider(tester).trackers.single.modules.single.name, 'Done');
  });

  testWidgets('the editor offers Duration again once the tracker has one', (tester) async {
    useTallViewport(tester);
    await _openEditor(tester);
    await editorTab(tester, 'Modules');
    await addModule(tester, 'Duration', 'Length');

    await openAddModule(tester);
    expect(_key('addModule_number'), findsOneWidget);
    expect(_key('addModule_duration'), findsOneWidget);
    await openModule(tester);
    expect(find.text('Start day'), findsOneWidget); // the Duration module's two-way chip
  });
}
