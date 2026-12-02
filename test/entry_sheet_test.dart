// The tracker page and the entry sheet (OpenFinances's add/edit sheet
// pattern): logging through the page's "+", Yes/No as pills with a No kept
// as a miss, a Choice with one or several picks, a Number kept to its
// decimals, module notes and the tracker's note, editing and deleting an
// entry from its row, the timer button, one entry per span, and the Goals
// section shown only for a module with a goal.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/pages/statistics/goal_tile.dart';
import 'package:opentracker/shared/ui/scroll_hint.dart';
import 'package:opentracker/app/app_bottom_bar.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/entry_sheet.dart';
import 'package:opentracker/pages/tracker/tracker_text.dart' show isolated;
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/split_chip.dart';
import 'package:opentracker/shared/ui/tinted_dropdown.dart';
import 'package:provider/provider.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';
import 'package:opentracker/shared/ui/day_wheel.dart';

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

Future<Tracker> _create(
  WidgetTester tester,
  List<ModuleDef> modules, {
  String name = 'Water',
  bool withTime = false,
  bool noteEnabled = false,
  TrackerSchedule? schedule,
}) =>
    _provider(tester).createTracker(
      name: name,
      colorValue: 0xFF2196F3,
      modules: modules,
      withTime: withTime,
      noteEnabled: noteEnabled,
      schedule: schedule,
    );

Future<void> _openPage(WidgetTester tester, Tracker t) async {
  await openTrackerLog(tester, t.id);
}

Finder _field(String key) => find.byKey(ValueKey(key));

Finder _in(String key, String text) => find.descendant(of: _field(key), matching: find.text(text));

Future<void> _save(WidgetTester tester) async {
  await tester.tap(_field('saveEntry'));
  await tester.pumpAndSettle();
}

TrackerEntry _at(DateTime t) =>
    TrackerEntry(id: '${t.millisecondsSinceEpoch}', trackerId: 't', start: t.millisecondsSinceEpoch, values: const {}, lastModified: 1);

Tracker _scheduled(TrackerSchedule? s) => Tracker(
      id: 't',
      name: 'T',
      colorValue: 1,
      createdAt: DateTime(2026, 1, 1).millisecondsSinceEpoch,
      modules: const [ModuleDef(id: 'y', name: 'Y', type: ModuleType.yesNo)],
      schedule: s,
      lastModified: 1,
    );

void main() {
  setUp(navTrail.clear);

  group('entryInCurrentSpan: the entry a one-entry span already holds', () {
    setUp(() => activeCalendar = AppCalendar.gregorian);
    final now = DateTime(2026, 9, 16, 15); // a Wednesday

    test('none without a schedule, or when a span takes several entries', () {
      final entries = [_at(DateTime(2026, 9, 16, 9))];
      expect(entryInCurrentSpan(_scheduled(null), entries, now: now), isNull);
      expect(entryInCurrentSpan(_scheduled(const TrackerSchedule(unit: PeriodUnit.day)), entries, now: now), isNull);
    });

    test('fixed spans: the calendar week (Monday to Sunday in the Gregorian calendar)', () {
      final t = _scheduled(const TrackerSchedule(unit: PeriodUnit.week, onePerSpan: true));
      final sunday = _at(DateTime(2026, 9, 13, 20));
      final monday = _at(DateTime(2026, 9, 14, 8));
      expect(entryInCurrentSpan(t, [sunday], now: now), isNull, reason: 'last week');
      expect(entryInCurrentSpan(t, [sunday, monday], now: now)!.id, monday.id);
      final day = _scheduled(const TrackerSchedule(unit: PeriodUnit.day, onePerSpan: true));
      expect(entryInCurrentSpan(day, [monday], now: now), isNull);
      expect(entryInCurrentSpan(day, [monday, _at(DateTime(2026, 9, 16, 1))], now: now), isNotNull);
    });

    test('fixed spans in the Jalali calendar start on Saturday', () {
      activeCalendar = AppCalendar.jalali;
      final t = _scheduled(const TrackerSchedule(unit: PeriodUnit.week, onePerSpan: true));
      // Saturday the 12th opens the Jalali week holding Wednesday the 16th.
      expect(entryInCurrentSpan(t, [_at(DateTime(2026, 9, 12, 10))], now: now), isNotNull);
      expect(entryInCurrentSpan(t, [_at(DateTime(2026, 9, 11, 10))], now: now), isNull);
    });

    test('rolling spans: the last seven days, today included', () {
      final t = _scheduled(const TrackerSchedule(unit: PeriodUnit.week, basis: PeriodBasis.rolling, onePerSpan: true));
      expect(entryInCurrentSpan(t, [_at(DateTime(2026, 9, 10, 0, 5))], now: now), isNotNull);
      expect(entryInCurrentSpan(t, [_at(DateTime(2026, 9, 9, 23))], now: now), isNull);
      // The latest one, when there are several.
      final a = _at(DateTime(2026, 9, 11)), b = _at(DateTime(2026, 9, 15));
      expect(entryInCurrentSpan(t, [a, b], now: now)!.id, b.id);
    });
  });

  testWidgets('the page "+" opens the sheet; module names are the placeholders; it saves', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [
      ModuleDef(id: 'who', name: 'Who', type: ModuleType.choice, choices: [ChoiceOption('Sam'), ChoiceOption('Ana')]),
      ModuleDef(id: 'ml', name: 'Amount', type: ModuleType.number, unit: 'ml'),
    ]);
    await _openPage(tester, t);
    // Home with nothing logged says nothing (developer, 2026-11-13).
    expect(find.text('No entries yet'), findsNothing);

    await tapAdd(tester);
    expect(_field('saveEntry'), findsOneWidget);
    // The tracker's name on top (developer, 2026-11-10).
    expect(tester.widget<InkText>(_field('sheetTracker')).data, 'Water');
    // No labels: the module names are the placeholders.
    expect(find.text('Who'), findsOneWidget);
    expect(find.text('Amount'), findsOneWidget);
    expect(find.text('ml'), findsOneWidget);
    // The tracker keeps only the day: a date and no time.
    expect(_field('entryDate'), findsOneWidget);
    expect(_field('entryTime'), findsNothing);

    await tester.tap(_in('choice_who_0', 'Sam'));
    await tester.enterText(_field('number_ml'), '۲۵۰');
    await tester.pump();
    await _save(tester);

    final e = _provider(tester).entriesFor(t.id).single;
    expect(e.values, {
      'who': ['Sam'],
      'ml': 250.0,
    });
    // The full moment is kept; only the day shows (developer, 2026-11-10).
    expect(DateTime.now().difference(e.startDateTime).inMinutes.abs(), lessThan(2));
    expect(_field('saveEntry'), findsNothing);
    // The history row shows what it holds.
    expect(find.text(isolated('Sam')), findsOneWidget);
    // In its own direction, so a Persian line doesn't turn it into "ml 250".
    expect(find.text(isolated('250 ml')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tracker that keeps the hour shows the time wheels', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [ModuleDef(id: 'y', name: 'Done', type: ModuleType.yesNo)], withTime: true);
    await _openPage(tester, t);
    await tapAdd(tester);
    expect(_field('entryDate'), findsOneWidget);
    expect(_field('entryTime'), findsOneWidget);
  });

  testWidgets('Yes/No is a pair of pills; a No is saved and stays a miss', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [ModuleDef(id: 'taken', name: 'Taken', type: ModuleType.yesNo)]);
    await _openPage(tester, t);

    await tapAdd(tester);
    await tester.tap(_in('yesNo_taken', 'No'));
    await tester.pumpAndSettle();
    await _save(tester);

    final e = _provider(tester).entriesFor(t.id).single;
    expect(e.values, {'taken': false});
    expect(t.isMiss(e.values), isTrue);
    // Its overall number counts entries: the miss isn't counted.
    expect(_provider(tester).statsFor(t.id)!.currentPeriod.amount, 0);
  });

  testWidgets('a Choice with several picks: chips turn on and off, saved in the options\' order', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [
      ModuleDef(
        id: 'with',
        name: 'With',
        type: ModuleType.choice,
        multiSelect: true,
        choices: [ChoiceOption('Tea'), ChoiceOption('Milk'), ChoiceOption('Sugar'), ChoiceOption('Honey')],
      ),
    ]);
    await _openPage(tester, t);
    await tapAdd(tester);

    // Each option its own row (developer, 2026-11-14).
    expect(_field('choice_with_0'), findsOneWidget);
    expect(_field('choice_with_3'), findsOneWidget);
    await tester.tap(_in('choice_with_3', 'Honey'));
    await tester.pump();
    await tester.tap(_in('choice_with_2', 'Sugar'));
    await tester.pump();
    await tester.tap(_in('choice_with_0', 'Tea'));
    await tester.pump();
    await tester.tap(_in('choice_with_2', 'Sugar')); // off again
    await tester.pump();
    await _save(tester);

    final e = _provider(tester).entriesFor(t.id).single;
    expect(e.picks('with'), ['Tea', 'Honey']);
    // Each pick its own cell on the tile, never joined with a comma.
    expect(find.text(isolated('Tea')), findsOneWidget, reason: 'the history row');
    expect(find.text(isolated('Honey')), findsOneWidget);
    expect(find.textContaining('Tea,'), findsNothing);
  });

  testWidgets('a Number is kept to its decimals', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [
      ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number, decimals: 1),
      ModuleDef(id: 'n', name: 'Steps', type: ModuleType.number),
    ]);
    await _openPage(tester, t);
    await tapAdd(tester);
    await tester.enterText(_field('number_kg'), '70.46');
    await tester.enterText(_field('number_n'), '3.6');
    await tester.pump();
    await _save(tester);

    final e = _provider(tester).entriesFor(t.id).single;
    expect(e.values, {'kg': 70.5, 'n': 4.0});
    expect(find.text(isolated('70.5')), findsOneWidget, reason: 'the row writes the overall number to its decimals');

    // Opened again, the field shows it the same way.
    await tester.tap(find.text(isolated('70.5')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_field('number_kg')).controller!.text, '70.5');
    expect(tester.widget<TextField>(_field('number_n')).controller!.text, '4');
  });

  testWidgets('a module\'s note and the tracker\'s note are saved apart', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(
      tester,
      const [
        ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number, noteEnabled: true),
        ModuleDef(id: 'y', name: 'Fasted', type: ModuleType.yesNo),
      ],
      noteEnabled: true,
    );
    await _openPage(tester, t);
    await tapAdd(tester);

    // Only the module that asks for one has a note.
    expect(_field('note_kg'), findsOneWidget);
    expect(_field('note_y'), findsNothing);
    expect(find.text('Note on Weight'), findsOneWidget);
    // The tracker's note folds behind its chip until tapped.
    expect(_field('noteField'), findsNothing);

    await tester.enterText(_field('number_kg'), '70');
    await tester.enterText(_field('note_kg'), ' after lunch ');
    await tester.tap(_field('noteChip'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('noteField'), 'travelling');
    await tester.pump(const Duration(milliseconds: 100));
    await _save(tester);

    final e = _provider(tester).entriesFor(t.id).single;
    expect(e.values, {'kg': 70.0, noteKey('kg'): 'after lunch'});
    expect(e.note, 'travelling');

    // An empty module note leaves no key behind.
    await tester.tap(find.text(isolated('70')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_field('note_kg')).controller!.text, 'after lunch');
    await tester.enterText(_field('note_kg'), '');
    await tester.pump();
    await _save(tester);
    expect(_provider(tester).entriesFor(t.id).single.values, {'kg': 70.0});
    expect(_provider(tester).entriesFor(t.id).single.note, 'travelling');
  });

  testWidgets('a row opens the entry to edit; Save waits for a change; Delete asks, then removes it', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number, decimals: 1)]);
    await _provider(tester).addEntry(t.id, values: {'kg': 70.0});
    await _openPage(tester, t);

    await tester.tap(find.text(isolated('70.0')).last);
    await tester.pumpAndSettle();
    expect(find.text('Save changes'), findsOneWidget);
    final save = tester.widget<OutlinedButton>(_field('saveEntry'));
    expect(save.onPressed, isNull, reason: 'nothing changed yet');

    await tester.enterText(_field('number_kg'), '69.5');
    await tester.pump();
    await _save(tester);
    expect(_provider(tester).entriesFor(t.id).single.values, {'kg': 69.5});

    await tester.tap(find.text(isolated('69.5')).last);
    await tester.pumpAndSettle();
    await tester.tap(_field('deleteEntry'));
    await tester.pumpAndSettle();
    expect(find.text('This entry is removed for good'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    // Not pumpAndSettle: the notice animates for its whole 6.5 s.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(_provider(tester).entriesFor(t.id), isEmpty);
    expect(find.text('Entry deleted'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('one entry per span: the "+" opens the span\'s entry instead of adding a second', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(
      tester,
      const [ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number)],
      schedule: const TrackerSchedule(unit: PeriodUnit.day, onePerSpan: true),
    );
    await _provider(tester).addEntry(t.id, values: {'kg': 70.0});
    await _openPage(tester, t);

    await tapAdd(tester);
    expect(find.text('Save changes'), findsOneWidget);
    expect(tester.widget<TextField>(_field('number_kg')).controller!.text, '70');
    await tester.enterText(_field('number_kg'), '71');
    await tester.pump();
    await _save(tester);
    expect(_provider(tester).entriesFor(t.id).single.values, {'kg': 71.0});
  });

  testWidgets('a timed tracker: a running timer is a tile on Home, Done opens its sheet, a typed length sets the end', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [ModuleDef(id: 'd', name: 'Duration', type: ModuleType.duration)]);
    await openTrackerLog(tester, t.id);

    await _provider(tester).startTimer(t.id);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(_provider(tester).runningEntryFor(t.id), isNotNull);
    expect(_field('stop_${t.id}'), findsOneWidget);
    await tester.tap(_field('stop_${t.id}'));
    await tester.pumpAndSettle();
    expect(_provider(tester).runningEntryFor(t.id), isNull);
    // Done, it opens its entry sheet on what was timed (developer,
    // 2026-11-14); leaving it keeps the entry.
    expect(_field('saveEntry'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(_provider(tester).entriesFor(t.id), hasLength(1));

    await tapAdd(tester);
    // Recording only the day, it shows no time, timed or not (developer,
    // 2026-11-10); a typed length ends now, as something just done.
    expect(_field('entryTime'), findsNothing);
    await setLength(tester, hours: 1, minutes: 30);
    final saved = DateTime.now();
    await _save(tester);
    final typed = _provider(tester).entriesFor(t.id).firstWhere((e) => !e.running && e.length()! > const Duration(hours: 1));
    expect(typed.length(), const Duration(hours: 1, minutes: 30));
    expect(typed.endedAtDateTime!.difference(saved).inMinutes.abs(), lessThan(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a timed tracker that records the time: the time of its own, and a length alone runs from it', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [ModuleDef(id: 'd', name: 'Duration', type: ModuleType.duration)], withTime: true);
    await _openPage(tester, t);
    await tapAdd(tester);
    // The entry's time by the date, apart from the Duration (developer,
    // 2026-11-30).
    expect(_field('entryTime'), findsOneWidget);
    expect(_field('lengthRange'), findsOneWidget);
    await setLength(tester, minutes: 20);
    final before = DateTime.now();
    await _save(tester);
    final e = _provider(tester).entriesFor(t.id).single;
    expect(e.startDateTime.difference(before).inMinutes.abs(), lessThan(2));
    expect(e.length(), const Duration(minutes: 20));
  });

  testWidgets('Statistics: Goals show only for a module with a goal; streaks need a schedule', (tester) async {
    useTallViewport(tester, height: 4000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final plain = await _create(tester, const [ModuleDef(id: 'y', name: 'Done', type: ModuleType.yesNo)], name: 'Plain');
    // No schedule: judged on each entry, with a success rate and no streak.
    final perEntry = await _create(tester, const [ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number, goalMax: 80)],
        name: 'Weight');
    await _provider(tester).addEntry(perEntry.id, values: {'kg': 75.0});
    await _provider(tester).addEntry(perEntry.id, values: {'kg': 85.0}, start: DateTime.now().subtract(const Duration(days: 1)));
    // On a schedule: judged per span, with a streak.
    final teeth = await _create(
        tester, const [ModuleDef(id: 'y', name: 'Done', type: ModuleType.yesNo, goalMin: 2, goalBasis: GoalBasis.perSpan)],
        name: 'Teeth', schedule: const TrackerSchedule(unit: PeriodUnit.day));

    await goToTab(tester, kStatisticsTab);
    // One section for goals, a tracker at a time from its dropdown: those with
    // one (developer, 2026-12-01).
    expect(find.text('Goals'), findsOneWidget);
    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();
    GoalCard card() => tester.widget<GoalCard>(find.byType(GoalCard));
    final dropdown = find.byKey(const ValueKey('goalsTracker'));
    // The first with a goal to begin with.
    expect(card().tracker.name, 'Weight');
    expect(card().goal.span, isNull);
    expect(find.textContaining('Success rate'), findsOneWidget);
    expect(find.textContaining('50%'), findsOneWidget);
    expect(find.text('Streak'), findsNothing, reason: 'only one on a schedule has a streak');
    await tester.ensureVisible(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    // Only the trackers with a goal are offered.
    final menu = find.byWidgetPredicate((w) => w is HintedScroll && w.id == ScrollHint.menu);
    expect(find.descendant(of: menu, matching: find.text(isolated(plain.name))), findsNothing);
    await tester.tap(find.text(isolated('Teeth')).last);
    await tester.pumpAndSettle();
    expect(card().tracker.id, teeth.id);
    expect(find.text('Streak'), findsOneWidget);
    expect(find.text('At least ${isolated('2')} per period'), findsOneWidget);
    // No due or missed tracking (developer, 2026-11-08).
    expect(find.text('Due'), findsNothing);
    expect(find.text('Missed'), findsNothing);
  });

  testWidgets("an untitled module shows no name: no type's name, in either language", (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [
      ModuleDef(id: 'a', name: '', type: ModuleType.yesNo),
      // As editors before 2026-11-10 saved one left untitled.
      ModuleDef(id: 'b', name: 'Yes or no', type: ModuleType.yesNo),
      ModuleDef(id: 'c', name: 'Took it', type: ModuleType.yesNo),
    ]);
    await _openPage(tester, t);
    await tapAdd(tester);
    expect(_field('yesNo_a'), findsOneWidget);
    expect(find.text('Yes or no'), findsNothing);
    expect(find.text('Took it'), findsOneWidget, reason: 'a title of its own still shows');
    // Every entry takes a note, whatever the tracker's old switch says.
    expect(t.noteEnabled, isFalse);
    expect(_field('noteChip'), findsOneWidget);
  });

  testWidgets('a Flag has no input: the entry is the record, and counts one', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)], name: 'Sneeze');
    await _openPage(tester, t);
    await tapAdd(tester);
    expect(_field('module_f'), findsNothing);
    expect(find.text('Flag'), findsNothing);
    await _save(tester);
    final e = _provider(tester).entriesFor(t.id).single;
    expect(e.values, isEmpty);
    expect(e.amountOf(t.modules.single), 1);
    expect(_provider(tester).statsFor(t.id)!.currentPeriod.amount, 1);
  });

  testWidgets("every module's row is one height, its parts alike; a Choice's options are a row each",
      (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [
      ModuleDef(id: 'y', name: 'Took it', type: ModuleType.yesNo),
      ModuleDef(id: 'u', name: '', type: ModuleType.yesNo),
      ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number, unit: 'kg'),
      ModuleDef(id: 'c', name: 'Where', type: ModuleType.choice, choices: [ChoiceOption('Home'), ChoiceOption('Work')]),
      ModuleDef(
        id: 'long',
        name: 'Exercise',
        type: ModuleType.choice,
        choices: [ChoiceOption('Treadmill intervals'), ChoiceOption('Stationary bike'), ChoiceOption('Rowing machine')],
      ),
      ModuleDef(id: 'd', name: 'Duration', type: ModuleType.duration),
    ], withTime: true);
    await _openPage(tester, t);
    await tapAdd(tester);

    for (final id in ['y', 'u', 'kg']) {
      expect(tester.getSize(_field('module_$id')).height, 50, reason: id);
    }
    // A Choice: its name's row, then each option its own row, 50 tall, a part
    // gap apart: one cut column (developer, 2026-11-17).
    expect(tester.getSize(_field('module_c')).height, 50 + 2 * (2 + 50));
    expect(tester.getSize(_field('module_long')).height, 50 + 3 * (2 + 50));
    for (final id in ['c_0', 'c_1', 'long_0', 'long_1', 'long_2']) {
      expect(tester.getSize(_field('choice_$id')).height, 50, reason: id);
    }
    // The Duration: its length and, under it, its start's and end's dates and
    // times, each a row.
    expect(tester.getSize(_field('module_d')).height, 50 + 8 + 50 + 8 + 50);
    expect(tester.getSize(_field('lengthRange')).height, 50);
    expect(tester.getSize(_field('rangeFromDate')).height, 50);
    // The name tile and the pills beside it: one height.
    expect(tester.getSize(_field('yesNo_y')).height, 50);
    // A row each: a long option is never a dropdown, nor a word broken.
    expect(find.descendant(of: _field('module_long'), matching: find.byType(TintedDropdown<String?>)), findsNothing);
    expect(tester.getSize(_field('entryDate')).height, 50);
    expect(tester.takeException(), isNull);
  });

  testWidgets("a module's description is a chip joined under its input, square where they meet", (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [
      ModuleDef(id: 'y', name: 'Took it', type: ModuleType.yesNo, description: 'With food'),
      ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number, unit: 'kg', description: 'Morning'),
      ModuleDef(id: 'n', name: 'Plain', type: ModuleType.number),
      ModuleDef(id: 'f', name: '', type: ModuleType.flag, description: 'Each one'),
    ]);
    await _openPage(tester, t);
    await tapAdd(tester);

    BorderRadius corners(Finder f) =>
        (tester.widget<Container>(find.descendant(of: f, matching: find.byType(Container)).first).decoration!
                as BoxDecoration)
            .borderRadius! as BorderRadius;
    for (final id in ['y', 'kg']) {
      final module = tester.getRect(_field('module_$id'));
      final chip = tester.getRect(_field('description_$id'));
      // Right under its module, as wide, a part's gap apart.
      expect(chip.top - module.bottom, kPartGap);
      expect(chip.width, module.width);
      expect(corners(_field('description_$id')).topLeft, Radius.zero);
    }
    expect(_in('description_y', 'With food'), findsOneWidget);
    // The module's own bottom corners are square where the chip meets them.
    expect(corners(_field('yesNo_y')).bottomLeft, Radius.zero);
    expect(corners(_field('yesNo_y')).topLeft, const Radius.circular(12));
    // Beside its name tile, the pills reach the chip too, not centered above it.
    expect(tester.getRect(_field('yesNo_y')).bottom, tester.getRect(_field('module_y')).bottom);
    // A module without one keeps its round corners; a Flag's stands alone.
    expect(_field('description_n'), findsNothing);
    expect(corners(_field('description_f')).topLeft, const Radius.circular(12));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the bar\'s "+" chooses the tracker: every tracker, last added first, searchable once long', (tester) async {
    useTallViewport(tester, height: 4000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final p = _provider(tester);
    final made = <Tracker>[];
    for (var i = 1; i <= 11; i++) {
      made.add(await p.createTracker(
        name: 'Tracker $i',
        colorValue: 0xFF2196F3,
        modules: const [ModuleDef(id: 'y', name: '', type: ModuleType.yesNo)],
      ));
    }
    await p.addEntry(made[4].id, values: const {'y': true});
    await tester.pump(const Duration(milliseconds: 5));
    await p.addEntry(made[7].id, values: const {'y': true});
    await tester.pumpAndSettle();

    await tapAdd(tester);
    // No sections: every tracker, the last added to first, then the rest in
    // their own order (developer, 2026-11-11).
    final rows = find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('chooseTracker_'));
    final shown = [for (final e in rows.evaluate()) (e.widget.key as ValueKey<String>).value];
    expect(shown.take(2), ['chooseTracker_${made[7].id}', 'chooseTracker_${made[4].id}']);
    expect(shown.toSet(), {for (final t in made) 'chooseTracker_${t.id}'});
    expect(find.text('Recent'), findsNothing);
    expect(find.text('All'), findsNothing);

    // First, before every tracker: a new tracker (developer, 2026-11-29).
    final first = tester.getRect(rows.first);
    expect(tester.getRect(_field('chooserNewTracker')).bottom, lessThan(first.top));

    await tester.enterText(_field('searchTrackers'), 'tracker 1');
    await tester.pumpAndSettle();
    // Tracker 1, 10 and 11; searching, no new tracker.
    expect(rows, findsNWidgets(3));
    expect(_field('chooserNewTracker'), findsNothing);
    await tester.enterText(_field('searchTrackers'), '');
    await tester.pumpAndSettle();
    await tester.ensureVisible(_field('chooserNewTracker'));
    await tester.tap(_field('chooserNewTracker'));
    await tester.pumpAndSettle();
    // The chooser closed; the templates opened, and Custom is the blank editor.
    expect(_field('chooserTitle'), findsNothing);
    expect(_field('galleryTitle'), findsOneWidget);
    await tester.tap(_field('templateCustom'));
    await tester.pumpAndSettle();
    expect(_field('trackerName'), findsOneWidget);
    Navigator.of(tester.element(_field('trackerName'))).pop();
    await tester.pumpAndSettle();
    await tapAdd(tester);

    await tester.tap(_field('chooseTracker_${made[9].id}'));
    await tester.pumpAndSettle();
    expect(tester.widget<InkText>(_field('sheetTracker')).data, 'Tracker 10');
  });

  testWidgets('the chooser puts what is usually added about now on a strip at its bottom, unless Settings turns it off', (tester) async {
    useTallViewport(tester, height: 4000);
    final repo = FakeTrackerRepository();
    final now = DateTime.now();
    for (final id in ['sleep', 'tea']) {
      await repo.upsertTracker(Tracker(
        id: id,
        name: id,
        colorValue: 0xFF2196F3,
        createdAt: 0,
        lastModified: 0,
        modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
      ));
    }
    for (var d = 1; d <= 10; d++) {
      final at = DateTime(now.year, now.month, now.day - d, now.hour, now.minute).millisecondsSinceEpoch;
      await repo.addEntry(TrackerEntry(id: 'e$d', trackerId: 'sleep', start: at, values: const {}, lastModified: at, createdAt: at));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();

    await tapAdd(tester);
    // On the strip, and in the list of every tracker under it.
    expect(_field('chooserSuggested'), findsOneWidget);
    expect(_field('suggestTracker_sleep'), findsOneWidget);
    expect(_field('suggestTracker_tea'), findsNothing);
    expect(_field('chooseTracker_sleep'), findsOneWidget);
    expect(_field('chooseTracker_tea'), findsOneWidget);
    // Under the list, at the sheet's bottom (developer, 2026-11-11).
    expect(tester.getRect(_field('chooserSuggested')).top,
        greaterThan(tester.getRect(_field('chooseTracker_tea')).bottom));
    // A tap on the strip picks it.
    await tester.tap(_field('suggestTracker_sleep'));
    await tester.pumpAndSettle();
    expect(tester.widget<InkText>(_field('sheetTracker')).data, 'sleep');
    Navigator.of(tester.element(_field('sheetTracker'))).pop();
    await tester.pumpAndSettle();

    await tester.element(find.byType(MainPage)).read<SettingsProvider>().setSuggestionsOn(false);
    await tapAdd(tester);
    expect(_field('chooserSuggested'), findsNothing);
    expect(_field('chooseTracker_sleep'), findsOneWidget);
  });

  testWidgets('the chooser: a title, the strip at the bottom; pulled down and eased back, its list stays at its top',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = FakeTrackerRepository();
    final now = DateTime.now();
    for (var i = 0; i < 20; i++) {
      await repo.upsertTracker(Tracker(
        id: 't$i',
        name: 'Tracker $i',
        colorValue: 0xFF2196F3,
        createdAt: 0,
        lastModified: 0,
        modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
      ));
    }
    for (var d = 1; d <= 10; d++) {
      final at = DateTime(now.year, now.month, now.day - d, now.hour, now.minute).millisecondsSinceEpoch;
      await repo.addEntry(TrackerEntry(id: 'e$d', trackerId: 't3', start: at, values: const {}, lastModified: at, createdAt: at));
    }
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pumpAndSettle();
    await tapAdd(tester);

    expect(_field('chooserTitle'), findsOneWidget);
    // The strip under the list, at the sheet's bottom.
    final strip = tester.getRect(_field('chooserSuggested'));
    expect(strip.bottom, greaterThan(800 - 60));
    final list = find.ancestor(of: _field('chooseTracker_t0'), matching: find.byType(Scrollable)).first;
    final pos = tester.state<ScrollableState>(list).position;
    expect(pos.pixels, 0);
    // The strip stays put while the list scrolls under the title.
    await tester.drag(list, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(pos.pixels, greaterThan(0));
    expect(tester.getRect(_field('chooserSuggested')), strip);
    pos.jumpTo(0);
    await tester.pumpAndSettle();

    // Pulled down 70 (not far enough to close), then eased back up 50.
    final g = await tester.startGesture(tester.getCenter(_field('chooseTracker_t0')));
    for (var i = 0; i < 7; i++) {
      await g.moveBy(const Offset(0, 10));
      await tester.pump();
    }
    for (var i = 0; i < 5; i++) {
      await g.moveBy(const Offset(0, -10));
      await tester.pump();
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(_field('chooserTitle'), findsOneWidget, reason: 'still open');
    expect(pos.pixels, 0, reason: 'the list did not run ahead of the sheet');
  });

  group('a Duration from its start and end', () {
    Future<Tracker> open(WidgetTester tester, {bool endDay = false}) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final t = await _create(tester, [
        ModuleDef(id: 'd', name: 'Sleep', type: ModuleType.duration, wholeOnEndDay: endDay),
      ]);
      await _openPage(tester, t);
      await tapAdd(tester);
      return t;
    }

    Future<void> turn(WidgetTester tester, String wheel, int to) async {
      tester.widget<DayWheel>(_field(wheel)).onChanged(to);
      await tester.pump();
    }

    int typed(WidgetTester tester, String key) => tester.widget<DayWheel>(_field(key)).value;

    testWidgets('set: the length is worked out; past midnight, the end is the next day', (tester) async {
      final t = await open(tester);
      await turn(tester, 'rangeFromH', 22);
      await turn(tester, 'rangeFromM', 0);
      await turn(tester, 'rangeToH', 6);
      await turn(tester, 'rangeToM', 30);
      expect([typed(tester, 'lengthHours'), typed(tester, 'lengthMinutes')], [8, 30]);
      await _save(tester);
      final e = _provider(tester).entriesFor(t.id).single;
      final now = DateTime.now();
      expect(e.startDateTime, DateTime(now.year, now.month, now.day, 22));
      expect(e.endedAtDateTime, DateTime(now.year, now.month, now.day + 1, 6, 30));
      expect(e.length(), const Duration(hours: 8, minutes: 30));
      expect(e.running, isFalse);
    });

    testWidgets('filed by its end (sleep): the day picked is the end\'s, the start the day before', (tester) async {
      final t = await open(tester, endDay: true);
      await turn(tester, 'rangeFromH', 23);
      await turn(tester, 'rangeFromM', 15);
      await turn(tester, 'rangeToH', 7);
      await turn(tester, 'rangeToM', 0);
      await _save(tester);
      final e = _provider(tester).entriesFor(t.id).single;
      final now = DateTime.now();
      expect(e.startDateTime, DateTime(now.year, now.month, now.day - 1, 23, 15));
      expect(e.endedAtDateTime, DateTime(now.year, now.month, now.day, 7));
      // Opened again: its own start and end on the wheels.
      await tester.tap(find.byKey(ValueKey('entry_${e.id}')).first);
      await tester.pumpAndSettle();
      expect(tester.widget<DayWheel>(_field('rangeFromH')).value, 23);
      expect(tester.widget<DayWheel>(_field('rangeToM')).value, 0);
    });

    testWidgets('a length typed: no start or end is filled in, and it ends now', (tester) async {
      final t = await open(tester);
      await setLength(tester, hours: 1);
      final now = DateTime.now();
      expect(tester.widget<DayWheel>(_field('rangeToH')).blank, isNotNull);
      expect(tester.widget<DayWheel>(_field('rangeFromH')).blank, isNotNull);
      await _save(tester);
      final e = _provider(tester).entriesFor(t.id).single;
      expect(e.length(), const Duration(hours: 1));
      // Filed by its start on a day-only tracker: on today, whatever the hour.
      expect(DateUtils.isSameDay(e.startDateTime, now), isTrue);
    });
  });
}
