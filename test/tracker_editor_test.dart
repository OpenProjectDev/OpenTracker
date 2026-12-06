// The tracker editor, a sheet in three tabs (developer, 2026-11-08):
// General (title, color, icon, whether entries record the day or the day
// and time, a description), Modules (each a folding section titled by its
// type, added in steps; a Choice's options added in steps too) and Schedule
// renamed Targets (Time span, off by default: a length on a wheel and a
// unit; then each module's goal under its title: off, per entry or per
// span, its bounds on wheels or typed). Save and Cancel always show; a grey
// Save points at what's missing, Duration is offered once, and Delete asks
// first.

import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_bottom_bar.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/pages/tracker/edit_tracker_page.dart';
import 'package:opentracker/shared/ui/day_wheel.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/dual_cut_chip.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

Finder _key(String k) => find.byKey(ValueKey(k));

Finder _in(String key, String text) => find.descendant(of: _key(key), matching: find.text(text));

/// The editor sheet is open (it has no title: its tabs mark it).
final Finder _editor = _key('editorTabs');

Future<void> _open(WidgetTester tester, {Tracker? existing, bool pumpApp = true}) async {
  useTallViewport(tester, height: 6000);
  if (pumpApp) {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
  }
  showTrackerEditor(tester.element(find.byType(MainPage)), existing: existing);
  await tester.pumpAndSettle();
}

/// The id of the module added last: its name field's key carries it.
String _lastModuleId(WidgetTester tester) {
  final keys = [
    for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('moduleName_')).evaluate())
      (e.widget.key as ValueKey<String>).value.substring('moduleName_'.length),
    // Not being named: its title in the header.
    if (find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('moduleName_')).evaluate().isEmpty)
      for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('moduleTitle_')).evaluate())
        (e.widget.key as ValueKey<String>).value.substring('moduleTitle_'.length),
  ];
  return keys.last;
}

Future<String> _addModule(WidgetTester tester, String typeLabel, String name) async {
  await addModule(tester, typeLabel, name);
  return _lastModuleId(tester);
}

/// A module's goal mode, in the Schedule tab: 'Off', 'Per entry', 'Per span'.
Future<void> _goalMode(WidgetTester tester, String id, String mode) async {
  await tester.tap(_in('goalMode_$id', mode));
  await tester.pumpAndSettle();
}

void main() {
  setUp(navTrail.clear);

  testWidgets('it opens on General; Save points at the name, then the modules, until both are there', (tester) async {
    await _open(tester);
    expect(_editor, findsOneWidget);
    expect(_key('trackerName'), findsOneWidget);
    expect(_key('addModule'), findsNothing, reason: 'the modules are on their own tab');

    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    expect(_editor, findsOneWidget, reason: 'nothing saved, still here');
    expect(_provider(tester).trackers, isEmpty);

    await tester.enterText(_key('trackerName'), 'Teeth');
    await tester.pump();
    await tester.tap(_key('saveTracker'));
    await tester.pump();
    await tester.pump();
    // It went to the Modules tab, where the Add chip pulses red three times,
    // then rests as it was (not red for good).
    expect(_key('addModule'), findsOneWidget);
    Color addColor() => (tester.widget<Container>(
            find.descendant(of: _key('addModule'), matching: find.byType(Container)).first)
        .decoration! as BoxDecoration).color!;
    final rest = addColor();
    await tester.pump(const Duration(milliseconds: 320));
    expect(addColor(), isNot(rest), reason: 'red at the pulse');
    await tester.pumpAndSettle();
    expect(_provider(tester).trackers, isEmpty);
    expect(addColor(), rest);

    await addModule(tester, 'Yes or no', 'Done');
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();

    final t = _provider(tester).trackers.single;
    expect(t.name, 'Teeth');
    expect(t.modules.single.name, 'Done');
    expect(t.modules.single.type, ModuleType.yesNo);
    expect(t.modules.single.hasGoal, isFalse, reason: 'goals are off by default');
    expect(t.colorValue, 0xFF2196F3, reason: 'the brand blue by default');
    expect(t.icon, kDefaultTrackerIcon, reason: 'every tracker has an icon');
    expect(t.withTime, isFalse, reason: 'the day only, by default');
    expect(t.noteEnabled, isFalse);
    expect(t.schedule, isNull, reason: 'off by default');
    expect(_editor, findsNothing);
  });

  testWidgets('Flag is offered once, Duration again; a nameless module is saved untitled; a module can be removed',
      (tester) async {
    await _open(tester);
    await tester.enterText(_key('trackerName'), 'Walk');
    await editorTab(tester, 'Modules');
    final length = await _addModule(tester, 'Duration', 'Length');
    await openAddModule(tester);
    expect(_key('addModule_duration'), findsOneWidget);
    // Both options in one two-tone chip, the end day in use by default; a
    // tap the start day (developer, 2026-11-14). (The Add chip's tap folded
    // the module: a tap outside it.)
    await openModule(tester, length);
    expect(find.text('Start day'), findsOneWidget);
    expect(find.text('End day'), findsOneWidget);
    await editorTab(tester, 'Modules');
    await openModule(tester, length); // the tab's tap folded it
    DualCutChip endDay() => tester.widget<DualCutChip>(find.descendant(of: _key('endDay_$length'), matching: find.byType(DualCutChip)));
    expect(endDay().value, isTrue);
    await tester.tap(_key('endDay_$length'));
    await tester.pumpAndSettle();
    expect(endDay().value, isFalse);
    await openAddModule(tester);

    // Added and left nameless.
    await tester.tap(_key('addModule_number'));
    await tester.pumpAndSettle();
    final yesNo = await _addModule(tester, 'Yes or no', 'Music');
    await tester.tap(_key('removeModule_$yesNo'));
    await tester.pumpAndSettle();
    expect(_key('moduleName_$yesNo'), findsNothing);

    // A Flag: nothing to set but its title and description, and only one.
    final flag = await _addModule(tester, 'Flag', '');
    expect(_key('description_$flag'), findsOneWidget);
    await openAddModule(tester);
    expect(_key('addModule_flag'), findsNothing);
    // A tap elsewhere in the sheet closes the type chips.
    await editorTab(tester, 'Modules');

    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    final t = _provider(tester).trackers.single;
    expect(t.isTimed, isTrue);
    // Untitled modules are saved with no name: they show their type's, in
    // the app's language, wherever they need one.
    expect(t.modules.map((m) => m.name), ['Length', '', '']);
    expect(t.modules.map((m) => m.type), [ModuleType.duration, ModuleType.number, ModuleType.flag]);
  });

  testWidgets("a module saved with its type's name, in either language, opens untitled", (tester) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _open(
      tester,
      existing: Tracker(
        id: 't',
        name: 'Old',
        colorValue: 0xFF2196F3,
        createdAt: now,
        lastModified: now,
        modules: const [
          ModuleDef(id: 'a', name: 'Yes or no', type: ModuleType.yesNo),
          ModuleDef(id: 'b', name: 'بله یا خیر', type: ModuleType.yesNo),
          ModuleDef(id: 'c', name: 'Pills', type: ModuleType.yesNo),
        ],
      ),
    );
    await editorTab(tester, 'Modules');
    // Untitled: the header shows the type's name.
    String shown(String id) => tester.widget<InkText>(_key('moduleTitle_$id')).data;
    expect(shown('a'), 'Yes or no');
    expect(shown('b'), 'Yes or no');
    expect(shown('c'), 'Pills');
    // Tapped, the title opens as a field: empty for an untitled one.
    await tester.tap(_key('moduleTitle_b'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_key('moduleName_b')).controller!.text, '');
  });

  testWidgets('one module is primary, never none: marking another moves it; the first is primary; it drives the overall number',
      (tester) async {
    useTallViewport(tester, height: 6000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final made = await _provider(tester).createTracker(
      name: 'Sleep',
      colorValue: 0xFF2196F3,
      modules: const [
        ModuleDef(id: 'q', name: 'Quality', type: ModuleType.number),
        ModuleDef(id: 'd', name: '', type: ModuleType.duration),
      ],
    );
    // None marked: the first Number, as before.
    expect(made.primary?.id, 'q');
    expect(made.primaryModule?.id, 'q');
    await _open(tester, existing: made, pumpApp: false);
    await editorTab(tester, 'Modules');
    // Shown marked in the editor; tapped, it stays: never none.
    await tester.tap(_key('primary_q'));
    await tester.pumpAndSettle();
    await tester.tap(_key('primary_d'));
    await tester.pumpAndSettle();
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();

    final t = _provider(tester).trackerById(made.id)!;
    expect([for (final m in t.modules) m.primary], [false, true], reason: 'one at most');
    expect(t.primary?.id, 'd');
    // A Duration primary: the overall number is its time, no Number's.
    expect(t.primaryModule, isNull);
    expect(t.primarySource, PrimarySource.duration);
    expect([for (final m in t.primaryFirst(t.modules)) m.id], ['d', 'q']);
    // Kept through the modules' JSON.
    expect(decodeModuleDefs(encodeModuleDefs(t.modules))[1].primary, isTrue);

    // Tapped again: still the primary. Removed: the first left takes it.
    await _open(tester, existing: t, pumpApp: false);
    await editorTab(tester, 'Modules');
    await tester.tap(_key('primary_d'));
    await tester.pumpAndSettle();
    await tester.tap(_key('removeModule_d'));
    await tester.pumpAndSettle();
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    final left = _provider(tester).trackerById(made.id)!;
    expect([for (final m in left.modules) m.primary], [true]);

    // A new tracker: its first module is the primary.
    await _open(tester, pumpApp: false);
    await tester.enterText(_key('trackerName'), 'Run');
    await editorTab(tester, 'Modules');
    final first = await _addModule(tester, 'Yes or no', 'Done');
    await _addModule(tester, 'Number', 'Km');
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    final run = _provider(tester).trackers.firstWhere((t) => t.name == 'Run');
    expect(run.modules.first.id, first);
    expect([for (final m in run.modules) m.primary], [true, false]);
  });

  testWidgets('an option renamed changes in every entry that picked it (developer, 2026-12-06)', (tester) async {
    useTallViewport(tester, height: 6000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final made = await _provider(tester).createTracker(
      name: 'Meetings',
      colorValue: 0xFF2196F3,
      modules: const [
        ModuleDef(id: 'w', name: 'Who', type: ModuleType.choice, choices: [ChoiceOption('met'), ChoiceOption('alone')]),
        ModuleDef(
          id: 'g',
          name: 'Tags',
          type: ModuleType.choice,
          multiSelect: true,
          choices: [ChoiceOption('red'), ChoiceOption('blue')],
        ),
      ],
    );
    final p = _provider(tester);
    final a = await p.addEntry(made.id, values: {
      'w': 'met',
      'g': ['red', 'blue'],
    });
    final b = await p.addEntry(made.id, values: {
      'w': 'alone',
      'g': ['blue'],
    });
    final c = await p.addEntry(made.id, values: {'w': 'met'});

    await _open(tester, existing: made, pumpApp: false);
    await editorTab(tester, 'Modules');
    // met becomes mehrdad; red and blue swap words.
    // (A module of the tracker's own may open as the editor does.)
    Future<void> openModule(String id) async {
      if (_key('optionLabel_$id').evaluate().isNotEmpty) return;
      await tester.tapAt(tester.getRect(_key('moduleBand_$id')).center);
      await tester.pumpAndSettle();
    }

    await openModule('w');
    await tester.enterText(_key('optionLabel_w').at(0), 'mehrdad');
    await tester.pump();
    await openModule('g');
    await tester.enterText(_key('optionLabel_g').at(0), 'blue');
    await tester.enterText(_key('optionLabel_g').at(1), 'red');
    await tester.pump();
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();

    Map<String, Object?> values(String id) => p.entriesFor(made.id).firstWhere((e) => e.id == id).values;
    expect(values(a.id), {'w': 'mehrdad', 'g': ['blue', 'red']});
    expect(values(b.id), {'w': 'alone', 'g': ['red']});
    expect(values(c.id), {'w': 'mehrdad'});
    expect([for (final o in p.trackerById(made.id)!.modules.first.choices) o.label], ['mehrdad', 'alone']);

    // Kept for good: read back from the store.
    await p.load();
    expect(p.entriesFor(made.id).firstWhere((e) => e.id == c.id).values['w'], 'mehrdad');
  });

  testWidgets('modules are held by their band and moved; held ones only within their option', (tester) async {
    useTallViewport(tester, height: 6000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final made = await _provider(tester).createTracker(
      name: 'Exercise',
      colorValue: 0xFF2196F3,
      modules: const [
        ModuleDef(id: 'a', name: 'A', type: ModuleType.yesNo),
        ModuleDef(id: 'b', name: 'B', type: ModuleType.number),
        ModuleDef(id: 'k', name: 'Kind', type: ModuleType.choice, choices: [
          ChoiceOption('Treadmill', modules: [
            ModuleDef(id: 'x', name: 'X', type: ModuleType.number),
            ModuleDef(id: 'y', name: 'Y', type: ModuleType.number),
          ]),
          ChoiceOption('Workout'),
        ]),
      ],
    );
    await _open(tester, existing: made, pumpApp: false);
    await editorTab(tester, 'Modules');

    Future<void> move(String id, String past) async {
      final from = tester.getCenter(_key('moduleBand_$id'));
      final to = tester.getRect(_key('moduleBand_$past'));
      final g = await tester.startGesture(from);
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      final dy = to.bottom + 30 - from.dy;
      for (var i = 1; i <= 10; i++) {
        await g.moveBy(Offset(0, dy / 10));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await g.up();
      await tester.pumpAndSettle();
    }

    await move('a', 'b');
    await move('x', 'y');
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    final t = _provider(tester).trackerById(made.id)!;
    expect([for (final m in t.modules) m.id], ['b', 'a', 'k']);
    expect([for (final m in t.modules[2].choices[0].modules) m.id], ['y', 'x']);
  });

  testWidgets("a module's title stops at 16 characters", (tester) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _open(
      tester,
      existing: Tracker(
        id: 't',
        name: 'Old',
        colorValue: 0xFF2196F3,
        createdAt: now,
        lastModified: now,
        modules: const [ModuleDef(id: 'a', name: 'Pills', type: ModuleType.yesNo)],
      ),
    );
    await editorTab(tester, 'Modules');
    // The title in the header, tapped to edit.
    await tester.tap(_key('moduleTitle_a'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('moduleName_a'), 'Took my vitamins with breakfast');
    await tester.pump();
    expect(tester.widget<TextField>(_key('moduleName_a')).controller!.text, 'Took my vitamins');
  });

  testWidgets('a Flag goal is per span only, counted on a wheel', (tester) async {
    await _open(tester);
    await tester.enterText(_key('trackerName'), 'Sneeze');
    await editorTab(tester, 'Modules');
    final flag = await _addModule(tester, 'Flag', 'Sneezed');
    await editorTab(tester, 'Targets');
    // Per entry would always be one: greyed, like Per span with no span.
    await _goalMode(tester, flag, 'Per entry');
    expect(_key('goalMin_$flag'), findsNothing);
    await tester.tap(_key('scheduleOn'));
    await tester.pumpAndSettle();
    await _goalMode(tester, flag, 'Per span');
    expect(tester.widget(_key('goalMin_$flag')), isA<DayWheel>());
  });

  testWidgets('a tracker with an icon, a Choice with weights, goals per span and per entry, and a schedule; edited; deleted',
      (tester) async {
    await _open(tester);

    // General.
    await tester.enterText(_key('trackerName'), 'Mood');
    // One two-tone chip, both options in it: the day in use; a tap, the day
    // and time.
    expect(_in('withTime', 'Day'), findsOneWidget);
    expect(_in('withTime', 'Day and time'), findsOneWidget);
    DualCutChip withTime() => tester.widget<DualCutChip>(find.descendant(of: _key('withTime'), matching: find.byType(DualCutChip)));
    expect(withTime().value, isFalse);
    await tester.tap(_key('withTime'));
    await tester.pumpAndSettle();
    expect(withTime().value, isTrue);
    await tester.tap(_key('trackerIcon'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('iconPicker.search'), 'dumbbell');
    await tester.pumpAndSettle();
    await tester.tap(_key('icon.dumbbell-fitness'));
    await tester.pumpAndSettle();
    expect(_editor, findsOneWidget, reason: 'back in the editor');

    // Modules. A new Choice has two empty options.
    await editorTab(tester, 'Modules');
    final choice = await _addModule(tester, 'Choice', 'Feeling');
    final labels = _key('optionLabel_$choice');
    expect(labels, findsNWidgets(2));
    await tester.enterText(labels.at(0), 'Good');
    await tester.enterText(labels.at(1), 'Fine');
    await tester.tap(_key('addChoice_$choice'));
    await tester.pumpAndSettle();
    await tester.enterText(labels.at(2), 'Low');
    await tester.pumpAndSettle();
    // Scores aren't with the options: they're on the Targets tab.
    expect(_key('optionWeight_$choice'), findsNothing);
    // Single and Multiple in one two-tone chip, Single in use; a tap, Multiple.
    expect(_in('multi_$choice', 'Single'), findsOneWidget);
    expect(_in('multi_$choice', 'Multiple'), findsOneWidget);
    await tester.tap(_key('multi_$choice'));
    await tester.pumpAndSettle();

    final yesNo = await _addModule(tester, 'Yes or no', 'Slept well');
    // Its target is with its goal, on the Targets tab.
    expect(_key('target_$yesNo'), findsNothing);

    final number = await _addModule(tester, 'Number', 'Energy');
    // 0, 1, 2: pills.
    await tester.tap(_in('decimals_$number', '2'));
    await tester.pump();

    // Schedule, then the goals.
    await editorTab(tester, 'Targets');
    await tester.tap(_in('target_$yesNo', 'No'));
    await tester.pump();
    // Each named option with its score, the Choice's goal counting them.
    final weights = _key('optionWeight_$choice');
    expect(weights, findsNWidgets(3));
    await tester.enterText(weights.at(0), '2');
    await tester.enterText(weights.at(1), '1');
    await tester.pump();
    expect(_key('spanUnit'), findsNothing, reason: 'off by default');
    await tester.tap(_in('scheduleOn', 'Time span'));
    await tester.pumpAndSettle();
    // A frame between taps, as a person gives it: each tap builds on the last.
    for (final (key, label) in [('spanUnit', 'Week'), ('spanBasis', 'Rolling'), ('perSpan', 'One entry')]) {
      await tester.tap(_in(key, label));
      await tester.pumpAndSettle();
    }
    expect(_key('goalMin_$choice'), findsNothing, reason: 'goals are off until a mode is picked');
    await _goalMode(tester, choice, 'Per span');
    await tester.enterText(_key('goalMin_$choice'), '3');
    await _goalMode(tester, number, 'Per entry');
    await tester.enterText(_key('goalMin_$number'), '1.5');
    await tester.enterText(_key('goalMax_$number'), '4');
    await tester.pump();

    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();

    var t = _provider(tester).trackers.single;
    expect(t.name, 'Mood');
    expect(t.icon, 'dumbbell-fitness');
    expect(t.withTime, isTrue);
    expect(t.modules.map((m) => m.type), [ModuleType.choice, ModuleType.yesNo, ModuleType.number]);
    final feeling = t.moduleById(choice)!;
    expect(feeling.name, 'Feeling');
    expect(feeling.choices, const [ChoiceOption('Good', weight: 2), ChoiceOption('Fine', weight: 1), ChoiceOption('Low')]);
    expect(feeling.multiSelect, isTrue);
    expect(feeling.goalMin, 3);
    expect(feeling.goalMax, isNull);
    expect(feeling.goalBasis, GoalBasis.perSpan);
    expect(t.moduleById(yesNo)!.target, isFalse);
    expect(t.moduleById(yesNo)!.hasGoal, isFalse);
    final energy = t.moduleById(number)!;
    expect(energy.decimals, 2);
    expect(energy.goalMin, 1.5);
    expect(energy.goalMax, 4);
    expect(energy.goalBasis, GoalBasis.perEntry);
    expect(
      t.schedule,
      const TrackerSchedule(unit: PeriodUnit.week, basis: PeriodBasis.rolling, onePerSpan: true),
    );

    // Edited: it opens on General with what was saved.
    await _open(tester, existing: t, pumpApp: false);
    expect(tester.widget<TextField>(_key('trackerName')).controller!.text, 'Mood');
    await tester.enterText(_key('trackerName'), 'Mood log');
    await editorTab(tester, 'Modules');
    await tester.tap(_key('removeModule_$yesNo'));
    await tester.pumpAndSettle();
    await editorTab(tester, 'Targets');
    expect(tester.widget<TextField>(_key('goalMin_$choice')).controller!.text, '3');
    await tester.enterText(_key('goalMin_$choice'), '');
    await tester.enterText(_key('goalMax_$choice'), '5');
    await tester.pump();
    await tester.tap(_in('scheduleOn', 'Time span'));
    await tester.pumpAndSettle();
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();

    t = _provider(tester).trackers.single;
    expect(t.name, 'Mood log');
    expect(t.modules.map((m) => m.id), [choice, number], reason: 'ids kept, so entries keep their values');
    expect(t.moduleById(choice)!.goalMin, isNull);
    expect(t.moduleById(choice)!.goalMax, 5);
    expect(t.moduleById(choice)!.goalBasis, GoalBasis.perSpan, reason: 'kept, and not judged while the schedule is off');
    expect(t.goalActive(t.moduleById(choice)!), isFalse);
    expect(t.goalActive(t.moduleById(number)!), isTrue);
    expect(t.moduleById(choice)!.choices.first.weight, 2);
    expect(t.schedule, isNull);
    expect(t.icon, 'dumbbell-fitness');

    // Delete is on General when editing; it asks in a sheet, then the tracker is gone.
    await _open(tester, existing: t, pumpApp: false);
    expect(_key('deleteTracker'), findsOneWidget);
    await editorTab(tester, 'Modules');
    expect(_key('deleteTracker'), findsNothing);
    await editorTab(tester, 'General');
    await tester.tap(_key('deleteTracker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(_provider(tester).trackers, isEmpty);
    expect(_editor, findsNothing);
  });

  testWidgets('a new tracker has no Delete', (tester) async {
    await _open(tester);
    expect(_key('deleteTracker'), findsNothing);
  });

  testWidgets('modules are added in steps, and a tap anywhere else goes back to the Add chip', (tester) async {
    await _open(tester);
    await editorTab(tester, 'Modules');
    expect(_key('addModule'), findsOneWidget);
    expect(_key('addModule_number'), findsNothing);
    await tester.tap(_key('addModule'));
    await tester.pumpAndSettle();
    expect(_key('addModule'), findsNothing);
    for (final t in ModuleType.values) {
      expect(_key('addModule_${t.name}'), findsOneWidget);
    }
    // Elsewhere: back to step one.
    await tester.tap(_key('editorTabs'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(_key('addModule'), findsOneWidget);
    expect(_key('addModule_number'), findsNothing);

    await tester.tap(_key('addModule'));
    await tester.pumpAndSettle();
    await tester.tap(_key('addModule_number'));
    await tester.pumpAndSettle();
    expect(_key('addModule'), findsOneWidget, reason: 'a new Add chip under the module');
    expect(_key('addModule_yesNo'), findsNothing);
    // No title field of its own, and not opened to be named: its type is its
    // title; the pencil opens it as a field, the type's name its placeholder
    // (developer, 2026-11-14).
    expect(find.text('Number'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is TextField && (w.decoration?.hintText ?? '') == 'Number'), findsNothing);
    await tester.tap(_key('editTitle_${_lastModuleId(tester)}'));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is TextField && (w.decoration?.hintText ?? '') == 'Number'), findsOneWidget);
  });

  testWidgets("Add option adds an empty option, its text focused; an empty one isn't saved", (tester) async {
    await _open(tester);
    await tester.enterText(_key('trackerName'), 'Out');
    await editorTab(tester, 'Modules');
    final c = await _addModule(tester, 'Choice', 'Place');
    final labels = _key('optionLabel_$c');
    expect(labels, findsNWidgets(2));
    await tester.enterText(labels.at(0), 'Home');
    await tester.enterText(labels.at(1), 'Work');
    await tester.tap(_key('addChoice_$c'));
    await tester.pumpAndSettle();
    expect(labels, findsNWidgets(3));
    expect(tester.widget<TextField>(labels.at(2)).focusNode!.hasFocus, isTrue, reason: 'one step: ready to type');
    await tester.enterText(labels.at(2), 'Cafe');
    await tester.tap(_key('addChoice_$c'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(labels.at(3)).focusNode!.hasFocus, isTrue);
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    final m = _provider(tester).trackers.single.modules.single;
    expect([for (final o in m.choices) o.label], ['Home', 'Work', 'Cafe']);
  });

  testWidgets('no explanation lines in the editor', (tester) async {
    await _open(tester);
    await tester.enterText(_key('trackerName'), 'Run');
    await editorTab(tester, 'Modules');
    await _addModule(tester, 'Duration', 'Time');
    await editorTab(tester, 'Targets');
    final lines = [
      'Goals are judged on each entry',
      'Goals are judged on each span',
      'Weeks run Saturday to Friday',
      'Weeks run Monday to Sunday',
      'Any span of this length, ending now',
      'What each entry records',
      'Time goals are in hours',
      'Show due and missed',
    ];
    void none() {
      for (final line in lines) {
        expect(find.text(line), findsNothing, reason: line);
      }
    }

    none();
    await tester.tap(_in('scheduleOn', 'Time span'));
    await tester.pumpAndSettle();
    none();
    await tester.tap(_in('spanBasis', 'Rolling'));
    await tester.pumpAndSettle();
    none();
  });

  testWidgets("descriptions: a chip opens into its box; its ✕ or a tap elsewhere closes it, keeping the text",
      (tester) async {
    await _open(tester);
    await tester.enterText(_key('trackerName'), 'Sleep');
    expect(_key('trackerDescription'), findsNothing);
    await tester.tap(_key('trackerDescriptionChip'));
    await tester.pumpAndSettle();
    expect(_key('trackerDescriptionChip'), findsNothing, reason: 'the chip became the box');
    // The keyboard comes once the box has opened, not with it.
    final field = tester.widget<TextField>(_key('trackerDescription'));
    expect(field.focusNode!.hasFocus, isTrue);
    expect(tester.widget<TextField>(_key('trackerDescription')).minLines, 3);
    await tester.enterText(_key('trackerDescription'), 'Nights only');
    await tester.tap(_key('close_trackerDescriptionChip'));
    await tester.pumpAndSettle();
    expect(_key('trackerDescription'), findsNothing);
    expect(_key('trackerDescriptionChip'), findsOneWidget);

    await editorTab(tester, 'Modules');
    final m = await _addModule(tester, 'Number', 'Hours');
    await tester.tap(_key('description_$m'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('moduleDescription_$m'), 'From the watch');
    // Being written, a tap beside it leaves it, and the keyboard (developer,
    // 2026-12-01).
    await tester.tap(_key('editorTabs'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(_key('moduleDescription_$m'), findsOneWidget);
    expect(tester.widget<TextField>(_key('moduleDescription_$m')).focusNode!.hasFocus, isTrue);
    // Put away, a tap elsewhere closes it (and folds the module).
    tester.widget<TextField>(_key('moduleDescription_$m')).focusNode!.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(_key('editorTabs'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await openModule(tester, m);
    expect(_key('moduleDescription_$m'), findsNothing);
    expect(_key('description_$m'), findsOneWidget);
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();

    var t = _provider(tester).trackers.single;
    expect(t.description, 'Nights only');
    expect(t.moduleById(m)!.description, 'From the watch');

    // Emptied, there is no description.
    await _open(tester, existing: t, pumpApp: false);
    await tester.tap(_key('trackerDescriptionChip'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_key('trackerDescription')).controller!.text, 'Nights only');
    await tester.enterText(_key('trackerDescription'), '');
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    t = _provider(tester).trackers.single;
    expect(t.description, '');
    expect(t.moduleById(m)!.description, 'From the watch');
  });

  testWidgets('a Choice keeps two options at least: their delete squares do nothing until there is a third',
      (tester) async {
    await _open(tester);
    await editorTab(tester, 'Modules');
    final c = await _addModule(tester, 'Choice', 'Place');
    final remove = _key('removeOption_$c');
    expect(remove, findsNWidgets(2));
    // Each option is numbered.
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await tester.tap(remove.first);
    await tester.pump();
    expect(_key('optionLabel_$c'), findsNWidgets(2));
    expect(find.text('A choice needs at least two options'), findsOneWidget, reason: 'it says why');
    await tester.enterText(_key('optionLabel_$c').at(0), 'Cafe');
    await tester.enterText(_key('optionLabel_$c').at(1), 'Park');
    await tester.tap(_key('addChoice_$c'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('optionLabel_$c').at(2), 'Gym');
    await tester.pumpAndSettle();
    expect(_key('optionLabel_$c'), findsNWidgets(3));
    await tester.tap(remove.first);
    await tester.pumpAndSettle();
    expect([for (final e in _key('optionLabel_$c').evaluate()) (e.widget as TextField).controller!.text], ['Park', 'Gym']);
  });

  testWidgets('Save and Cancel always show, however long the form', (tester) async {
    useTallViewport(tester, height: 800);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    showTrackerEditor(tester.element(find.byType(MainPage)));
    await tester.pumpAndSettle();
    await editorTab(tester, 'Modules');
    for (var i = 0; i < 4; i++) {
      await addModule(tester, 'Choice', 'C$i');
    }
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final save = tester.getRect(_key('saveTracker'));
    expect(save.bottom <= screen.height, isTrue, reason: 'Save is on screen: $save');
    // The form is longer than the screen: it scrolled down to the new module, its tabs out of view above.
    expect(tester.getRect(_key('editorTabs')).bottom < 0, isTrue, reason: 'the form itself is longer than the screen');
    expect(tester.getRect(_key('addModule')).bottom <= save.top, isTrue, reason: 'the rows end above the pinned actions');
  });

  testWidgets('a span of two weeks, and a Duration goal per span on a wheel in hours and minutes', (tester) async {
    await _open(tester);
    await tester.enterText(_key('trackerName'), 'Study');
    await editorTab(tester, 'Modules');
    final d = await _addModule(tester, 'Duration', 'Time');
    // Its format is the module's: hh, mm or hh:mm.
    await tester.tap(_in('format_$d', 'hh:mm'));
    await tester.pump();
    await editorTab(tester, 'Targets');
    // Per span needs the schedule: greyed, and a tap does nothing.
    await _goalMode(tester, d, 'Per span');
    expect(_key('goalMin_$d'), findsNothing);
    await tester.tap(_in('scheduleOn', 'Time span'));
    await tester.pumpAndSettle();
    expect(_in('spanUnit', 'Week'), findsOneWidget);
    // The Time span chip is as tall as a section's title band.
    expect(tester.getSize(_key('scheduleOn')).height, 64);
    await turnWheel(tester, 'spanLength', 1);
    expect(_in('spanUnit', 'Weeks'), findsOneWidget, reason: 'the unit reads with its number');
    await _goalMode(tester, d, 'Per span');
    // Off, 0:15, 0:30, ... 1:30 is six turns.
    await turnWheel(tester, 'goalMin_$d', 6);
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();

    final t = _provider(tester).trackers.single;
    final time = t.moduleById(d)!;
    expect(time.goalUnit, GoalUnit.hoursMinutes);
    expect(time.goalMin, 1.5, reason: 'kept in hours');
    expect(time.goalMax, isNull);
    expect(time.goalBasis, GoalBasis.perSpan);
    expect(t.schedule, const TrackerSchedule(unit: PeriodUnit.week, length: 2));
  });

  testWidgets('a typed bound that is not a number stops Save and shows where', (tester) async {
    await _open(tester);
    await tester.enterText(_key('trackerName'), 'Weight');
    await editorTab(tester, 'Modules');
    final n = await _addModule(tester, 'Number', 'Kg');
    await editorTab(tester, 'Targets');
    await _goalMode(tester, n, 'Per entry');
    // A part of the cut chip: square where it meets "At least".
    final border = tester.widget<TextField>(_key('goalMin_$n')).decoration!.enabledBorder! as OutlineInputBorder;
    expect(border.borderRadius, BorderRadius.zero);
    await tester.enterText(_key('goalMin_$n'), '5x');
    await tester.pump();
    await editorTab(tester, 'General');
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    expect(_provider(tester).trackers, isEmpty);
    expect(_key('goalMin_$n'), findsOneWidget, reason: 'it went to the Schedule tab');
    await tester.enterText(_key('goalMin_$n'), '52.5');
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    expect(_provider(tester).trackers.single.modules.single.goalMin, 52.5);
  });

  testWidgets("an old custom span stays custom, anchored to the tracker, unless its unit is changed", (tester) async {
    await _open(tester);
    final p = _provider(tester);
    final made = await p.createTracker(
      name: 'Plants',
      colorValue: 0xFF000000,
      modules: const [ModuleDef(id: 'w', name: 'Watered', type: ModuleType.yesNo)],
      schedule: const TrackerSchedule(unit: PeriodUnit.custom, length: 10),
    );
    Navigator.of(tester.element(_editor)).pop();
    await tester.pumpAndSettle();
    await _open(tester, existing: made, pumpApp: false);
    await editorTab(tester, 'Targets');
    expect(find.descendant(of: _key('spanLength'), matching: find.text('10')), findsOneWidget);
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    expect(p.trackerById(made.id)!.schedule, const TrackerSchedule(unit: PeriodUnit.custom, length: 10));

    await _open(tester, existing: p.trackerById(made.id), pumpApp: false);
    await editorTab(tester, 'Targets');
    await tester.tap(_in('spanUnit', 'Weeks'));
    await tester.pumpAndSettle();
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    expect(p.trackerById(made.id)!.schedule, const TrackerSchedule(unit: PeriodUnit.week, length: 10));
  });

  testWidgets('a Duration has no Default: hh:mm until another format is picked', (tester) async {
    await _open(tester);
    await tester.enterText(_key('trackerName'), 'Read');
    await editorTab(tester, 'Modules');
    final d = await _addModule(tester, 'Duration', 'Time');
    expect(_in('format_$d', 'Default'), findsNothing);
    expect(_in('format_$d', 'hh:mm'), findsOneWidget);
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    var m = _provider(tester).trackers.single.moduleById(d)!;
    expect(m.format, GoalUnit.hoursMinutes, reason: 'no format of its own is hh:mm');

    await _open(tester, existing: _provider(tester).trackers.single, pumpApp: false);
    await editorTab(tester, 'Modules');
    await tester.tap(_in('format_$d', 'hh'));
    await tester.pump();
    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    m = _provider(tester).trackers.single.moduleById(d)!;
    expect(m.goalUnit, GoalUnit.hours);
    expect(m.format, GoalUnit.hours);
  });
}
