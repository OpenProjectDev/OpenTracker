// Round 29 (developer, 2026-11-17): a tile is viewing only (no check); two
// cells that meet are round, square where they meet the option above;
// several picks and a Choice inside an option are cells and columns, never a
// comma; the ghost bar's biggest unit; the pulled-down list opens the
// calendar; Delete is with Cancel and Save; the color picker shows the icon
// as it looks, once per icon.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/edit_tracker_page.dart';
import 'package:opentracker/pages/tracker/tracker_text.dart';
import 'package:opentracker/shared/ui/history_calendar.dart';
import 'package:opentracker/shared/ui/icon_picker_page.dart' show TrackerIcon;

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

const _gym = [
  ModuleDef(id: 'k', name: '', type: ModuleType.choice, multiSelect: true, choices: [
    ChoiceOption('Treadmill', modules: [
      ModuleDef(id: 'speed', name: 'Speed', type: ModuleType.number, unit: 'km/h'),
      ModuleDef(id: 'dur', name: '', type: ModuleType.duration),
    ]),
    ChoiceOption('Workout', modules: [
      ModuleDef(id: 'sets', name: 'Sets', type: ModuleType.number),
      ModuleDef(id: 'moves', name: 'Exercises', type: ModuleType.choice, multiSelect: true, choices: [
        ChoiceOption('Situps', modules: [ModuleDef(id: 'sr', name: 'Reps', type: ModuleType.number)]),
        ChoiceOption('Pushups', modules: [ModuleDef(id: 'pr', name: 'Reps', type: ModuleType.number)]),
      ]),
    ]),
  ]),
];

void main() {
  testWidgets('a tile: cells round where they meet each other, square under the option; levels are inset columns; no comma',
      (tester) async {
    useTallViewport(tester, height: 5000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(const Tracker(id: 'gym', name: 'Gym', colorValue: 0xFF2196F3, createdAt: 0, lastModified: 0, modules: _gym));
    await repo.upsertTracker(const Tracker(id: 'tea', name: 'Tea', colorValue: 0xFF2196F3, createdAt: 0, lastModified: 0, modules: [
      ModuleDef(id: 'w', name: '', type: ModuleType.choice, multiSelect: true, choices: [
        ChoiceOption('Honey'),
        ChoiceOption('Sugar'),
        ChoiceOption('Lemon'),
      ]),
    ]));
    final now = DateTime.now();
    await repo.addEntry(TrackerEntry(
      id: 'e',
      trackerId: 'gym',
      start: now.millisecondsSinceEpoch,
      values: const {
        'k': ['Treadmill', 'Workout'],
        'speed': 8.0,
        'dur': 45,
        'sets': 2.0,
        'moves': ['Situps', 'Pushups'],
        'sr': 28.0,
        'pr': 25.0,
      },
      lastModified: 1,
    ));
    await repo.addEntry(TrackerEntry(
      id: 't',
      trackerId: 'tea',
      start: now.subtract(const Duration(minutes: 5)).millisecondsSinceEpoch,
      values: const {'w': ['Honey', 'Lemon']},
      lastModified: 1,
    ));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();

    // Treadmill: its option row, then Speed and Duration side by side. Their
    // top corners are square (the option is above), their bottom ones round.
    final tm = _key('pick_k_Treadmill');
    final cells = find.descendant(of: tm, matching: find.byType(ClipRRect));
    final cellClips = [
      for (final e in cells.evaluate())
        if ((e.widget as ClipRRect).child is Column) e.widget as ClipRRect,
    ];
    expect(cellClips, hasLength(2));
    for (final c in cellClips) {
      final r = c.borderRadius as BorderRadius;
      expect(r.topLeft, Radius.zero);
      expect(r.topRight, Radius.zero);
      expect(r.bottomLeft.x, greaterThan(0));
      expect(r.bottomRight.x, greaterThan(0), reason: 'round where the two cells meet each other');
    }

    // Workout holds a Choice with its own columns, each inset under it, one
    // per pick, nothing joined with a comma.
    final wo = tester.getRect(_key('pick_k_Workout'));
    final situps = tester.getRect(_key('pick_moves_Situps'));
    final pushups = tester.getRect(_key('pick_moves_Pushups'));
    expect(situps.left - wo.left, 16);
    expect(pushups.left - wo.left, 16);
    expect(situps.top, greaterThan(wo.bottom - 1));
    expect(pushups.top, greaterThan(situps.bottom));
    expect(find.textContaining('Situps,'), findsNothing);
    expect(find.descendant(of: _key('pick_moves_Situps'), matching: find.text('Reps')), findsOneWidget);
    expect(find.descendant(of: _key('pick_moves_Situps'), matching: find.textContaining('28')), findsOneWidget);
    expect(find.descendant(of: _key('pick_moves_Pushups'), matching: find.textContaining('25')), findsOneWidget);
    expect(find.descendant(of: _key('pick_k_Workout'), matching: find.byType(TrackerIcon)), findsNothing, reason: 'no check on a tile');

    // Several picks with nothing nested: a cell each.
    expect(find.text(isolated('Honey')), findsOneWidget);
    expect(find.text(isolated('Lemon')), findsOneWidget);
    expect(find.textContaining('Honey,'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the ghost bar says the biggest unit alone', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(MainPage));
    expect(ctx.biggestUnit(const Duration(days: 65)), '2 months');
    expect(ctx.biggestUnit(const Duration(days: 30)), '1 month');
    expect(ctx.biggestUnit(const Duration(days: 3, hours: 5)), '3 days');
    expect(ctx.biggestUnit(const Duration(hours: 26)), '1 day');
    expect(ctx.biggestUnit(const Duration(hours: 5, minutes: 40)), '5 hours');
    expect(ctx.biggestUnit(const Duration(minutes: 45, seconds: 30)), '45 minutes');
    expect(ctx.biggestUnit(const Duration(seconds: 40)), '');
  });

  testWidgets('pulling the list down at its top opens the calendar to its month', (tester) async {
    useTallViewport(tester, height: 1800);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(const Tracker(
      id: 'w',
      name: 'Water',
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      modules: [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
    ));
    final now = DateTime.now();
    for (var i = 0; i < 6; i++) {
      await repo.addEntry(TrackerEntry(
          id: 'e$i',
          trackerId: 'w',
          start: now.subtract(Duration(hours: i)).millisecondsSinceEpoch,
          values: const {},
          lastModified: 1,
          createdAt: i));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    expect(tester.widget<HistoryCalendar>(find.byType(HistoryCalendar)).whole, isFalse);
    await tester.fling(find.byType(CustomScrollView).first, const Offset(0, 300), 1500);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<HistoryCalendar>(find.byType(HistoryCalendar)).whole, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Delete is pinned with Cancel and Save, 12 above them', (tester) async {
    useTallViewport(tester, height: 3000);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(const Tracker(
      id: 'w',
      name: 'Water',
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      modules: [ModuleDef(id: 'n', name: 'Amount', type: ModuleType.number)],
    ));
    final now = DateTime.now();
    await repo.addEntry(TrackerEntry(
        id: 'e', trackerId: 'w', start: now.millisecondsSinceEpoch, values: const {'n': 2.0}, lastModified: 1, createdAt: 1));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await tester.tap(_key('entry_e'));
    await tester.pumpAndSettle();
    final del = tester.getRect(_key('deleteEntry'));
    final save = tester.getRect(_key('saveEntry'));
    expect(save.top - del.bottom, 12);
  });

  testWidgets('the color picker shows the icon in its color on its chip, and each other icon once', (tester) async {
    useTallViewport(tester, height: 3200);
    final repo = FakeTrackerRepository();
    for (final (id, icon, color) in [
      ('a', 'heart', 0xFFE91E63),
      ('b', 'heart', 0xFF4CAF50),
      ('c', 'bed', 0xFF3F51B5),
    ]) {
      await repo.upsertTracker(Tracker(
        id: id,
        name: id,
        icon: icon,
        colorValue: color,
        createdAt: 0,
        lastModified: 0,
        modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
      ));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    showTrackerEditor(tester.element(find.byType(MainPage)));
    await tester.pumpAndSettle();
    await tester.tap(_key('trackerColor'));
    await tester.pumpAndSettle();
    expect(_key('colorPreviewIcon'), findsOneWidget, reason: 'the icon as it looks');
    // The preview's icon, then the other trackers' icons: heart once, bed once.
    expect(find.byType(TrackerIcon), findsNWidgets(1 + 2));
  });
}
