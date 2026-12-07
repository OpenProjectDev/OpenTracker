// Nested tracking (developer, 2026-11-13): a Choice's option holds its own
// modules, asked in an entry once the option is picked; up to two levels.
// The developer's example: Exercise, Treadmill (a length and a speed) and
// Workout (exercises, each with sets and reps).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/aggregation/tracker_ref.dart';
import 'package:opentracker/pages/statistics/series_text.dart';
import 'package:opentracker/stats/stat_series.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/shared/ui/day_wheel.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/stats/module_periods.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/edit_tracker_page.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

Finder _key(String k) => find.byKey(ValueKey(k));

/// An option's chip in module [id]'s row in the entry sheet.
Finder _pick(String id, String label) => find.descendant(of: _key('module_$id'), matching: find.text(label)).first;

const _exercise = [
  ModuleDef(
    id: 'kind',
    name: 'Kind',
    type: ModuleType.choice,
    multiSelect: true,
    choices: [
      ChoiceOption('Treadmill', modules: [
        ModuleDef(id: 'tm', name: '', type: ModuleType.duration),
        ModuleDef(id: 'speed', name: 'Speed', type: ModuleType.number, unit: 'km/h', decimals: 1),
      ]),
      ChoiceOption('Workout', modules: [
        ModuleDef(
          id: 'moves',
          name: 'Exercises',
          type: ModuleType.choice,
          multiSelect: true,
          choices: [
            ChoiceOption('Push-ups', modules: [
              ModuleDef(id: 'pSets', name: 'Sets', type: ModuleType.number),
              ModuleDef(id: 'pReps', name: 'Reps', type: ModuleType.number),
            ]),
            ChoiceOption('Sit-ups', modules: [
              ModuleDef(id: 'sSets', name: 'Sets', type: ModuleType.number),
              ModuleDef(id: 'sReps', name: 'Reps', type: ModuleType.number),
            ]),
          ],
        ),
      ]),
    ],
  ),
];

Tracker _tracker() => Tracker(id: 't', name: 'Exercise', colorValue: 0, createdAt: 0, lastModified: 0, modules: _exercise);

void main() {
  group('the model', () {
    test('options keep their modules through JSON; old options read as holding none', () {
      final back = decodeModuleDefs(encodeModuleDefs(_exercise));
      expect(encodeModuleDefs(back), encodeModuleDefs(_exercise));
      expect(ChoiceOption.fromJson({'label': 'A', 'weight': null}).modules, isEmpty);
      expect(ChoiceOption.fromJson('A').modules, isEmpty);
    });

    test('the tree, depth first; values shown after the module holding them; where each sits', () {
      final t = _tracker();
      expect([for (final n in t.tree) (n.module.id, n.depth)], [
        ('kind', 0),
        ('tm', 1),
        ('speed', 1),
        ('moves', 1),
        ('pSets', 2),
        ('pReps', 2),
        ('sSets', 2),
        ('sReps', 2),
      ]);
      // A held Duration holds a value; the tracker's own is the entry's length.
      expect([for (final m in t.valueModules) m.id], ['kind', 'tm', 'speed', 'moves', 'pSets', 'pReps', 'sSets', 'sReps']);
      expect(t.isTimed, isFalse, reason: 'a held Duration is no timer');
      expect(t.optionOf('speed'), 'Treadmill');
      expect(t.optionOf('pReps'), 'Push-ups');
      expect(t.optionOf('kind'), isNull);
      expect(t.moduleById('pReps')?.name, 'Reps');
    });

    test("a pick no option has any more (renamed): what it may have held is kept", () {
      final t = _tracker();
      final values = t.activeValues({'kind': ['Running'], 'tm': 30, 'speed': 8.5});
      expect(values, {'kind': ['Running'], 'tm': 30, 'speed': 8.5});
    });

    test("a held Duration's amount is its typed value only, never the entry's own length", () {
      final t = Tracker(id: 't', name: 'E', colorValue: 0, createdAt: 0, lastModified: 0, modules: const [
        ModuleDef(id: 'len', name: '', type: ModuleType.duration),
        ModuleDef(id: 'c', name: 'C', type: ModuleType.choice, choices: [
          ChoiceOption('Run', modules: [ModuleDef(id: 'w', name: 'Warmup', type: ModuleType.duration)]),
          ChoiceOption('Walk'),
        ]),
      ]);
      final day = DateTime(2026, 11, 10, 8);
      TrackerEntry e(String id, Map<String, Object?> v, int minutes) => TrackerEntry(
            id: id,
            trackerId: 't',
            start: day.millisecondsSinceEpoch,
            endedAt: day.add(Duration(minutes: minutes)).millisecondsSinceEpoch,
            values: v,
            lastModified: 1,
          );
      final entries = [e('a', {'c': 'Walk'}, 60), e('b', {'c': 'Run', 'w': 15}, 30)];
      final amount = moduleAmount(t, t.moduleById('w')!, entries, (DateTime(2026, 11, 10), DateTime(2026, 11, 11)));
      expect(amount, .25);
    });

    test("the primary's held modules follow it to the front", () {
      final t = Tracker(id: 't', name: 'E', colorValue: 0, createdAt: 0, lastModified: 0, modules: const [
        ModuleDef(id: 'n', name: 'N', type: ModuleType.number),
        ModuleDef(id: 'c', name: 'C', type: ModuleType.choice, primary: true, choices: [
          ChoiceOption('A', modules: [ModuleDef(id: 'w', name: 'W', type: ModuleType.number)]),
        ]),
      ]);
      expect([for (final m in t.primaryFirst(t.valueModules)) m.id], ['c', 'w', 'n']);
    });

    test("an option unpicked drops what it held, and what that held", () {
      final t = _tracker();
      final values = t.activeValues({
        'kind': ['Treadmill'],
        'tm': 30,
        'speed': 8.5,
        'moves': ['Push-ups'],
        'pSets': 3.0,
        noteKey('pSets'): 'hard',
      });
      expect(values, {'kind': ['Treadmill'], 'tm': 30, 'speed': 8.5});
    });
  });

  testWidgets('an entry: picking an option asks what it holds; saved flat, an unpicked one dropped; shown and charted',
      (tester) async {
    useTallViewport(tester, height: 5000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _provider(tester).createTracker(name: 'Exercise', colorValue: 0xFF2196F3, modules: _exercise);
    await openTrackerLog(tester, t.id);
    await tapAdd(tester);

    expect(_key('held_kind_0'), findsNothing, reason: 'nothing asked until picked');
    await tester.tap(_pick('kind', 'Treadmill'));
    await tester.pumpAndSettle();
    expect(_key('held_kind_0'), findsOneWidget);
    tester.widget<DayWheel>(_key('heldMinutes_tm')).onChanged(30);
    await tester.pump();
    await tester.enterText(_key('number_speed'), '8.5');
    await tester.tap(_pick('kind', 'Workout'));
    await tester.pumpAndSettle();
    // Workout's own Choice; Push-ups picked asks its sets and reps.
    expect(_key('module_moves'), findsOneWidget);
    expect(_key('held_moves_0'), findsNothing);
    await tester.tap(_pick('moves', 'Push-ups'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('number_pSets'), '3');
    await tester.enterText(_key('number_pReps'), '20');
    // Sit-ups picked and typed, then unpicked: not saved.
    await tester.tap(_pick('moves', 'Sit-ups'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('number_sReps'), '25');
    await tester.tap(_pick('moves', 'Sit-ups'));
    await tester.pumpAndSettle();
    expect(_key('held_moves_1'), findsNothing);
    await tester.tap(_key('saveEntry'));
    await tester.pumpAndSettle();

    final e = _provider(tester).entriesFor(t.id).single;
    expect(e.values, {
      'kind': ['Treadmill', 'Workout'],
      'tm': 30,
      'speed': 8.5,
      'moves': ['Push-ups'],
      'pSets': 3.0,
      'pReps': 20.0,
    });

    // The entry's tile: a column of joined rows for each picked option, the
    // option first, then what it holds, titled by the module alone (no
    // option's name in front); a Duration says its name and a clock.
    expect(find.byKey(const ValueKey('pick_kind_Treadmill')), findsOneWidget);
    expect(find.byKey(const ValueKey('pick_kind_Workout')), findsOneWidget);
    expect(find.text('Treadmill · Speed'), findsNothing);
    expect(find.text('Push-ups · Reps'), findsNothing);
    expect(find.descendant(of: find.byKey(const ValueKey('pick_kind_Treadmill')), matching: find.text('Speed')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('pick_kind_Treadmill')), matching: find.textContaining('00:30')), findsOneWidget);
    expect(find.textContaining('8.5 km/h'), findsWidgets);

    // Opened again, it holds them.
    await tester.tap(find.byKey(ValueKey('entry_${e.id}')).first);
    await tester.pumpAndSettle();
    expect(tester.widget<DayWheel>(_key('heldMinutes_tm')).value, 30);
    expect(tester.widget<TextField>(_key('number_pReps')).controller!.text, '20');
    Navigator.of(tester.element(_key('saveEntry'))).pop();
    await tester.pumpAndSettle();

    // Statistics: each held module is a series after the one holding it, named
    // by its option.
    await goToTab(tester, kStatisticsTab);
    final provider = _provider(tester);
    final refs = [for (final t in provider.trackers) TrackerRef(tracker: t, entries: provider.entriesFor(t.id))];
    final held = [for (final s in allSeries(refs)) if (s.module != null && s.option == null) s];
    expect([for (final s in held) s.module!.id], ['kind', 'tm', 'speed', 'pSets', 'pReps', 'sSets', 'sReps'],
        reason: "'moves' has no scores: it is only its options");
    // A Choice is also its options, one series each (developer, 2026-12-06).
    expect([for (final s in allSeries(refs)) if (s.option != null) s.option], contains('Treadmill'));
    final context = tester.element(find.byKey(const ValueKey('stats.graph')));
    expect(seriesLabel(context, held[2]), contains('Treadmill · Speed'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the editor: an option holds modules (no Flag); two levels at most; saved inside the option',
      (tester) async {
    useTallViewport(tester, height: 8000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    showTrackerEditor(tester.element(find.byType(MainPage)));
    await tester.pumpAndSettle();
    await tester.enterText(_key('trackerName'), 'Exercise');
    await editorTab(tester, 'Modules');
    await addModule(tester, 'Choice', 'Kind');
    final kind = _provider(tester).trackers.isEmpty
        ? (find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('moduleBand_')).evaluate().single.widget.key as ValueKey<String>)
            .value
            .substring('moduleBand_'.length)
        : '';
    final labels = _key('optionLabel_$kind');
    await tester.enterText(labels.at(0), 'Treadmill');
    await tester.enterText(labels.at(1), 'Workout');

    Set<String> moduleIds() => {
          for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('moduleBand_')).evaluate())
            (e.widget.key as ValueKey<String>).value.substring('moduleBand_'.length),
        };
    Future<String> hold(String prefix, String type, String name) async {
      final before = moduleIds();
      await tester.tap(_key(prefix));
      await tester.pumpAndSettle();
      expect(_key('${prefix}_flag'), findsNothing, reason: 'an option holds no Flag');
      await tester.tap(_key('${prefix}_$type'));
      await tester.pumpAndSettle();
      final id = moduleIds().difference(before).single;
      if (name.isNotEmpty) await nameModule(tester, id, name);
      return id;
    }

    // Treadmill: a Duration and a Speed. A held module is never primary.
    final tm = await hold('addHeld_${kind}_1', 'duration', '');
    expect(_key('primary_$tm'), findsNothing);
    expect(_key('endDay_$tm'), findsNothing, reason: 'a typed length: no span to file it by');
    await hold('addHeld_${kind}_1', 'number', 'Speed');
    // Workout: a Choice of exercises; Push-ups holds Sets (depth 2).
    final moves = await hold('addHeld_${kind}_2', 'choice', 'Exercises');
    await tester.enterText(_key('optionLabel_$moves').at(0), 'Push-ups');
    await tester.enterText(_key('optionLabel_$moves').at(1), 'Sit-ups');
    final sets = await hold('addHeld_${moves}_1', 'choice', 'Sets');
    // A Choice two levels down holds nothing more.
    expect(_key('addHeld_${sets}_1'), findsNothing);
    await tester.enterText(_key('optionLabel_$sets').at(0), '3');
    await tester.enterText(_key('optionLabel_$sets').at(1), '4');

    await tester.tap(_key('saveTracker'));
    await tester.pumpAndSettle();
    final t = _provider(tester).trackers.single;
    final k = t.modules.single;
    expect(k.primary, isTrue);
    expect([for (final o in k.choices) o.label], ['Treadmill', 'Workout']);
    expect([for (final m in k.choices[0].modules) m.type], [ModuleType.duration, ModuleType.number]);
    expect(k.choices[0].modules[1].name, 'Speed');
    final ex = k.choices[1].modules.single;
    expect(ex.name, 'Exercises');
    expect(ex.choices[0].modules.single.name, 'Sets');
    expect([for (final n in t.tree) n.depth], [0, 1, 1, 1, 2]);

    // Opened again, what each option holds is folded to its type and
    // title, until opened (developer, 2026-11-13: "a lot of boxes").
    showTrackerEditor(tester.element(find.byType(MainPage)), existing: t);
    await tester.pumpAndSettle();
    await editorTab(tester, 'Modules');
    expect(_key('moduleTitle_${ex.id}'), findsOneWidget);
    expect(_key('optionLabel_${ex.id}'), findsNothing, reason: 'folded');
    // A tap on the band beside the title opens it (one on the title edits it).
    final band = tester.getRect(_key('moduleBand_${ex.id}'));
    await tester.tapAt(band.center);
    await tester.pumpAndSettle();
    expect(_key('optionLabel_${ex.id}'), findsNWidgets(2));
    expect(_key('moduleTitle_${ex.choices[0].modules.single.id}'), findsOneWidget, reason: 'its own held module, folded');
    expect(_key('moduleName_${ex.id}'), findsNothing, reason: 'not being edited');
  });
}
