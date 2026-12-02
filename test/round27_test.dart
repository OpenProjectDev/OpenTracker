// Round 27 (developer, 2026-11-17): no theme-colored mark on the calendar's
// days, the tracker and the date as plain text on a tile (the tracker also
// when filtered), a Duration as a cut chip with its name and "hh:mm", the
// nested values of a Choice in a column of joined rows, a Choice's options
// as cut chips with a check, and an option turned on focuses and scrolls to
// what it holds.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/entry_row.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/check_cut_chip.dart';
import 'package:opentracker/shared/ui/icon_picker_page.dart' show TrackerIcon;
import 'package:provider/provider.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

Tracker _flag(String id, String name) => Tracker(
      id: id,
      name: name,
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
    );

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

void main() {
  testWidgets('a tile: the tracker and the date are plain text, the tracker also on a filtered Home; the length is a cut chip',
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(Tracker(
      id: 'run',
      name: 'Running',
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      withTime: true,
      modules: const [ModuleDef(id: 'len', name: '', type: ModuleType.duration)],
    ));
    await repo.upsertTracker(Tracker(
      id: 'sleep',
      name: 'Sleep',
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      modules: const [ModuleDef(id: 'len2', name: 'Night', type: ModuleType.duration)],
    ));
    await repo.upsertTracker(_flag('tea', 'Tea'));
    final now = DateTime.now();
    // A time of its own: three hours before now read as a tile's "07:05" when
    // run at five past ten.
    final start = DateTime(now.year, now.month, now.day - 1, 14);
    await repo.addEntry(TrackerEntry(
      id: 'a',
      trackerId: 'run',
      start: start.millisecondsSinceEpoch,
      endedAt: start.add(const Duration(minutes: 90)).millisecondsSinceEpoch,
      values: const {},
      lastModified: 1,
    ));
    await repo.addEntry(TrackerEntry(
      id: 'b',
      trackerId: 'sleep',
      start: start.millisecondsSinceEpoch,
      endedAt: start.add(const Duration(minutes: 425)).millisecondsSinceEpoch,
      values: const {},
      lastModified: 1,
    ));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();

    // No unit words: a clock, in a cut chip named by the Duration (its
    // default name, or its own).
    expect(find.text('01:30'), findsOneWidget);
    expect(find.text('07:05'), findsOneWidget);
    expect(find.text('Duration'), findsOneWidget);
    expect(find.text('Night'), findsOneWidget);
    expect(find.textContaining('1h'), findsNothing);
    // Plain text, no chip round the tracker or the date.
    final tile = find.ancestor(of: _key('entry_a'), matching: find.byType(EntryRow)).first;
    expect(find.descendant(of: tile, matching: find.byType(TrackerTitle)), findsOneWidget);
    expect(find.descendant(of: tile, matching: _key('entryWhenDate')), findsOneWidget);
    final title = tester.getRect(find.descendant(of: tile, matching: find.byType(TrackerTitle)));
    expect(title.height, greaterThan(22 - 1), reason: 'a bit bigger than a 34 chip held');

    // Filtered to a tracker, its tiles still name it.
    await tester.tap(_key('homeChip_run'));
    await tester.pumpAndSettle();
    expect(_key('entry_b'), findsNothing);
    expect(find.descendant(of: _key('homeEntries'), matching: find.byType(TrackerTitle)), findsOneWidget);
    expect(find.descendant(of: _key('homeEntries'), matching: find.text('Running')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Choice: its options are cut chips with a check while on; an option turned on focuses what it holds',
      (tester) async {
    useTallViewport(tester, height: 5000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _provider(tester).createTracker(name: 'Gym', colorValue: 0xFF2196F3, modules: const [
      ModuleDef(id: 'k', name: '', type: ModuleType.choice, multiSelect: true, choices: [
        ChoiceOption('Treadmill', modules: [
          ModuleDef(id: 'speed', name: 'Speed', type: ModuleType.number, unit: 'km/h'),
        ]),
        ChoiceOption('Workout'),
      ]),
    ]);
    await tester.pumpAndSettle();
    await tapAdd(tester);
    final first = _key('choice_k_0');
    expect(find.descendant(of: first, matching: find.byType(CheckCutChip)), findsNothing, reason: 'the key is on the chip');
    expect(tester.widget<CheckCutChip>(first).on, isFalse);
    expect(find.descendant(of: first, matching: find.byType(TrackerIcon)), findsNothing, reason: 'no check while off');

    await tester.tap(first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckCutChip>(first).on, isTrue);
    expect(find.descendant(of: first, matching: find.byType(TrackerIcon)), findsOneWidget, reason: 'a check while on');
    // The Number it opened has the focus.
    expect(tester.widget<TextField>(_key('number_speed')).focusNode!.hasFocus, isTrue);

    // An option that holds nothing opens nothing, and takes no focus.
    await tester.tap(_key('choice_k_1'));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckCutChip>(_key('choice_k_1')).on, isTrue);
    expect(t.id, isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an option turned on far down scrolls the sheet to what it holds', (tester) async {
    // A short screen: what the option opens starts below the visible part.
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await _provider(tester).createTracker(name: 'Gym', colorValue: 0xFF2196F3, modules: [
      ModuleDef(id: 'k', name: '', type: ModuleType.choice, choices: [
        for (var i = 0; i < 8; i++) ChoiceOption('Option $i'),
        const ChoiceOption('Last', modules: [
          ModuleDef(id: 'n1', name: 'Reps', type: ModuleType.number),
          ModuleDef(id: 'n2', name: 'Sets', type: ModuleType.number),
        ]),
      ]),
    ]);
    await tester.pumpAndSettle();
    await tapAdd(tester);
    final last = _key('choice_k_8');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    final field = tester.getRect(_key('number_n1'));
    final view = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(field.top, greaterThanOrEqualTo(0));
    expect(field.bottom, lessThanOrEqualTo(view), reason: 'what the option holds is in view');
    expect(tester.widget<TextField>(_key('number_n1')).focusNode!.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Choice whose options hold modules: a column of joined rows per picked option, no option name in front',
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(Tracker(
      id: 'gym',
      name: 'Gym',
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      modules: const [
        ModuleDef(id: 'k', name: '', type: ModuleType.choice, multiSelect: true, choices: [
          ChoiceOption('Treadmill', modules: [
            ModuleDef(id: 'speed', name: 'Speed', type: ModuleType.number, unit: 'km/h'),
            ModuleDef(id: 'dur', name: '', type: ModuleType.duration),
          ]),
          ChoiceOption('Workout', modules: [ModuleDef(id: 'sets', name: 'Sets', type: ModuleType.number)]),
          ChoiceOption('Stretch'),
        ]),
      ],
    ));
    final now = DateTime.now();
    await repo.addEntry(TrackerEntry(
      id: 'e',
      trackerId: 'gym',
      start: now.millisecondsSinceEpoch,
      values: const {
        'k': ['Treadmill', 'Workout'],
        'speed': 8.0,
        'dur': 45,
        'sets': 3.0,
      },
      lastModified: 1,
    ));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();

    // Two picked options, two columns; the unpicked one isn't shown.
    final tm = _key('pick_k_Treadmill');
    final wo = _key('pick_k_Workout');
    expect(tm, findsOneWidget);
    expect(wo, findsOneWidget);
    expect(_key('pick_k_Stretch'), findsNothing);
    expect(find.descendant(of: tm, matching: find.byType(TrackerIcon)), findsNothing, reason: 'a tile only views: no check');
    expect(find.descendant(of: tm, matching: find.text('Treadmill')), findsOneWidget);
    expect(find.descendant(of: tm, matching: find.text('Speed')), findsOneWidget);
    expect(find.descendant(of: tm, matching: find.text('Duration')), findsOneWidget, reason: 'the default name');
    expect(find.descendant(of: tm, matching: find.textContaining('00:45')), findsOneWidget);
    expect(find.descendant(of: wo, matching: find.text('Sets')), findsOneWidget);
    expect(find.textContaining('Treadmill ·'), findsNothing);
    // The column is joined: the option's row, then, a part gap under it, the
    // two modules it holds side by side (a title over its value), a part gap
    // between them.
    final head = tester.getRect(find.descendant(of: tm, matching: find.byType(ClipRRect)).first);
    Rect cellOf(String title) =>
        tester.getRect(find.ancestor(of: find.descendant(of: tm, matching: find.text(title)), matching: find.byType(ClipRRect)).first);
    final speed = cellOf('Speed'), dur = cellOf('Duration');
    expect(speed.top, dur.top);
    expect(speed.top - head.bottom, 2);
    expect(dur.left - speed.right, 2);
    expect(tester.getRect(find.descendant(of: tm, matching: find.text('Speed'))).bottom,
        lessThanOrEqualTo(tester.getRect(find.descendant(of: tm, matching: find.textContaining('8'))).top));
    expect(tester.takeException(), isNull);
  });
}
