// The keyboard stays up while the person is writing (developer, 2026-12-01):
// no tap beside a field takes the focus from it, and a picker or page opened
// over it gives it back.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/keyboard_keeper.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

/// The key of the field being written in.
String? _writing() {
  final context = writtenField()?.context;
  if (context == null) return null;
  final field = context.findAncestorWidgetOfExactType<TextField>();
  final key = field?.key;
  return key is ValueKey<String> ? key.value : '$key';
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void _keyboardUp(WidgetTester tester) {
  tester.view.viewInsets = const FakeViewPadding(bottom: 600);
  addTearDown(tester.view.resetViewInsets);
}

Future<void> _openEntry(WidgetTester tester) async {
  useTallViewport(tester, height: 3200);
  await tester.pumpWidget(testApp());
  await tester.pumpAndSettle();
  await tester.element(find.byType(MainPage)).read<TrackersProvider>().createTracker(
    name: 'Walk',
    colorValue: 0xFF2196F3,
    withTime: true,
    modules: const [
      ModuleDef(id: 'n', name: 'Km', type: ModuleType.number, unit: 'km'),
      ModuleDef(id: 'm', name: 'Steps', type: ModuleType.number),
      ModuleDef(id: 'y', name: 'Rain', type: ModuleType.yesNo),
      ModuleDef(id: 'd', name: 'Time', type: ModuleType.duration),
      ModuleDef(id: 'c', name: 'Where', type: ModuleType.choice, choices: [
        ChoiceOption('Park', modules: [ModuleDef(id: 'p', name: 'Laps', type: ModuleType.number)]),
        ChoiceOption('Road'),
      ]),
    ],
  );
  await tester.pumpAndSettle();
  await tapAdd(tester);
}

void main() {
  testWidgets("the entry sheet: no tap beside a field takes its keyboard", (tester) async {
    await _openEntry(tester);
    await _tap(tester, _key('number_n'));
    _keyboardUp(tester);
    await tester.pumpAndSettle();
    expect(_writing(), 'number_n');

    await _tap(tester, find.text('Yes'));
    await _tap(tester, _key('rangeToggle'));
    await _tap(tester, _key('choice_c_1'));
    expect(_writing(), 'number_n');

    // The keyboard's "next" goes to the next field, not to a button.
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(_writing(), 'number_m');

    // The date picker over it gives the keyboard back.
    await _tap(tester, _key('entryDate'));
    expect(_writing(), isNull);
    await _tap(tester, find.text('Cancel').last);
    expect(_writing(), 'number_m');
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the entry sheet: an empty note being written stays; an option folding away hands the keyboard on',
      (tester) async {
    await _openEntry(tester);
    await _tap(tester, _key('noteChip'));
    _keyboardUp(tester);
    await tester.pumpAndSettle();
    expect(_writing(), 'noteField');
    await _tap(tester, find.text('Yes'));
    await _tap(tester, _key('noteChip'));
    expect(_writing(), 'noteField');
    // Another field takes over: the empty note folds.
    await _tap(tester, _key('number_n'));
    expect(_writing(), 'number_n');
    expect(_key('noteField'), findsNothing);

    await _tap(tester, _key('choice_c_0'));
    await _tap(tester, _key('number_p'));
    expect(_writing(), 'number_p');
    await _tap(tester, _key('choice_c_1'));
    expect(_key('number_p'), findsNothing);
    expect(_writing(), isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the tracker editor: pills, the color page and a tap beside the description keep the keyboard',
      (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await openTrackersPage(tester);
    await tapAdd(tester);
    if (_key('trackerName').evaluate().isEmpty) await _tap(tester, find.text('Custom'));
    _keyboardUp(tester);
    await _tap(tester, _key('trackerName'));
    await _tap(tester, find.text('Day and time'));
    expect(_writing(), 'trackerName');

    await _tap(tester, _key('trackerDescriptionChip'));
    final description = _writing();
    expect(description, isNotNull);
    await _tap(tester, find.text('Day'));
    expect(_writing(), description);
    expect(tester.takeException(), isNull);
  });
}
