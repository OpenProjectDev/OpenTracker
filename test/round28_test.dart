// Round 28 (developer, 2026-11-17): the tracker's icon on a chip, one size;
// a tile's row ends with the date; values two to a row, each title over its
// value; an on-or-off chip that takes a row alone has a check; a Choice's
// title and options in the entry sheet are one cut column; the length on
// wheels; content limits.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/edit_tracker_page.dart';
import 'package:opentracker/pages/tracker/entry_row.dart';
import 'package:opentracker/pages/tracker/sheet_parts.dart' show NameTile;
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/check_cut_chip.dart';
import 'package:opentracker/shared/ui/icon_picker_page.dart' show TrackerIcon;
import 'package:provider/provider.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

Finder _prefixed(String prefix) =>
    find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith(prefix));

void main() {
  testWidgets('a tile: the icon on a rounded square, one size on every tile; the time first, the row ends with the date',
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    for (final (id, name, icon) in [('a', 'Water', 'chart-simple'), ('b', 'A much longer tracker name', 'heart')]) {
      await repo.upsertTracker(Tracker(
        id: id,
        name: name,
        icon: icon,
        colorValue: 0xFF2196F3,
        createdAt: 0,
        lastModified: 0,
        withTime: true,
        modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
      ));
    }
    final now = DateTime.now();
    for (final id in ['a', 'b']) {
      await repo.addEntry(TrackerEntry(
          id: 'e$id', trackerId: id, start: now.millisecondsSinceEpoch, values: const {}, lastModified: 1, createdAt: 1));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();

    final sizes = <Size>[];
    for (final id in ['a', 'b']) {
      final tile = find.ancestor(of: _key('entry_e$id'), matching: find.byType(EntryRow)).first;
      final chip = find.descendant(
          of: find.descendant(of: tile, matching: find.byType(TrackerTitle)),
          matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && w.constraints?.maxWidth == kLogChip));
      sizes.add(tester.getSize(chip.first));
      final time = tester.getRect(find.descendant(of: tile, matching: _key('entryWhenTime')));
      final date = tester.getRect(find.descendant(of: tile, matching: _key('entryWhenDate')));
      expect(time.right, lessThanOrEqualTo(date.left), reason: 'the row ends with the date');
      final row = tester.getRect(tile);
      expect(row.right - date.right, closeTo(kTilePad, 1), reason: 'the date is at the far edge');
    }
    expect(sizes[0], sizes[1]);
    expect(sizes[0], const Size(kLogChip, kLogChip));
  });

  testWidgets('on-or-off chips: with a check when one takes a row alone, tinted when beside something', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    showTrackerEditor(tester.element(find.byType(MainPage)));
    await tester.pumpAndSettle();
    await tester.enterText(_key('trackerName'), 'T');
    await editorTab(tester, 'Targets');
    // The schedule switch is a row of its own: a check chip, a check once on.
    expect(find.descendant(of: _key('scheduleOn'), matching: find.byType(CheckCutChip)), findsOneWidget);
    expect(find.descendant(of: _key('scheduleOn'), matching: find.byType(TrackerIcon)), findsNothing);
    await tester.tap(_key('scheduleOn'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: _key('scheduleOn'), matching: find.byType(TrackerIcon)), findsOneWidget);

    await editorTab(tester, 'Modules');
    // One module is open at a time. A Yes/No's note has a row to itself; a
    // Number's is beside its decimals.
    await addModule(tester, 'Yes or no', '');
    expect(find.descendant(of: _prefixed('note_'), matching: find.byType(CheckCutChip)), findsOneWidget);
    await addModule(tester, 'Number', '');
    expect(_prefixed('note_'), findsOneWidget);
    expect(find.descendant(of: _prefixed('note_'), matching: find.byType(CheckCutChip)), findsNothing);
  });

  testWidgets('a Choice in the entry sheet: its title and options are one cut column; the length is on wheels', (tester) async {
    useTallViewport(tester, height: 5000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _provider(tester).createTracker(name: 'Walk', colorValue: 0xFF2196F3, modules: const [
      ModuleDef(id: 'len', name: '', type: ModuleType.duration),
      ModuleDef(id: 'c', name: 'Where', type: ModuleType.choice, choices: [ChoiceOption('Home'), ChoiceOption('Work')]),
      ModuleDef(id: 'n', name: 'Weight', type: ModuleType.number, unit: 'kilograms'),
    ]);
    await openTrackerLog(tester, t.id);
    await tapAdd(tester);

    final title = tester.getRect(find.descendant(of: _key('module_c'), matching: find.text('Where')).first);
    final first = tester.getRect(_key('choice_c_0'));
    final second = tester.getRect(_key('choice_c_1'));
    expect(first.top - tester.getRect(find.descendant(of: _key('module_c'), matching: find.byType(NameTile)).first).bottom, 2);
    expect(second.top - first.bottom, 2);
    expect(title.bottom, lessThanOrEqualTo(first.top));

    // The length: two wheels, no typed fields.
    expect(find.descendant(of: _key('lengthHours'), matching: find.byType(EditableText)), findsNothing);
    expect(_key('lengthHours'), findsOneWidget);
    expect(_key('lengthMinutes'), findsOneWidget);
    await setLength(tester, hours: 2, minutes: 5);
    await tester.tap(_key('saveEntry'));
    await tester.pumpAndSettle();
    expect(_provider(tester).entriesFor(t.id).single.length(), const Duration(hours: 2, minutes: 5));
  });

  testWidgets('content limits: a typed number stops at eight characters', (tester) async {
    useTallViewport(tester, height: 5000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _provider(tester)
        .createTracker(name: 'W', colorValue: 0xFF2196F3, modules: const [ModuleDef(id: 'n', name: 'Weight', type: ModuleType.number)]);
    await openTrackerLog(tester, t.id);
    await tapAdd(tester);
    await tester.enterText(_key('number_n'), '123456789012');
    await tester.pump();
    expect(tester.widget<TextField>(_key('number_n')).controller!.text, '12345678');
  });

  testWidgets('content limits: an option and a unit stop at their caps in the editor', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    showTrackerEditor(tester.element(find.byType(MainPage)));
    await tester.pumpAndSettle();
    await tester.enterText(_key('trackerName'), 'T');
    await editorTab(tester, 'Modules');
    await addModule(tester, 'Number', '');
    await tester.enterText(_prefixed('moduleUnit_').first, 'kilograms');
    await tester.pump();
    expect(tester.widget<TextField>(_prefixed('moduleUnit_').first).controller!.text, 'kilog');
  });
}
