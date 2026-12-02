// Round 23 (developer, 2026-11-14): a Duration asks for what its format
// says; a Choice's options are a row each, the ones holding modules opening
// under them; a Yes/No's target is with its goal, and no goal per entry
// where an entry's amount is only 1 or 0; a least above its most stops
// Save; the play button, the held "+" and Done.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_bottom_bar.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';
import 'package:opentracker/pages/tracker/edit_tracker_page.dart';

import 'support/test_app.dart';

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

Future<Tracker> _create(WidgetTester tester, List<ModuleDef> modules, {String name = 'Walk', bool withTime = false}) =>
    _provider(tester).createTracker(name: name, colorValue: 0xFF2196F3, modules: modules, withTime: withTime);

Future<void> _openPage(WidgetTester tester, Tracker t) async {
  await openTrackerLog(tester, t.id);
}

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  setUp(navTrail.clear);

  group('a Duration asks for what its format says', () {
    for (final (format, hours, minutes) in [
      (GoalUnit.minutes, false, true),
      (GoalUnit.hours, true, false),
      (GoalUnit.hoursMinutes, true, true),
    ]) {
      testWidgets('$format', (tester) async {
        useTallViewport(tester);
        await tester.pumpWidget(testApp());
        await tester.pumpAndSettle();
        final t = await _create(tester, [ModuleDef(id: 'd', name: '', type: ModuleType.duration, goalUnit: format)]);
        await _openPage(tester, t);
        await tapAdd(tester);
        expect(_key('lengthHours'), hours ? findsOneWidget : findsNothing);
        expect(_key('lengthMinutes'), minutes ? findsOneWidget : findsNothing);
        // On wheels (developer, 2026-11-17): an hour and a half whichever way the format has it.
        await setLength(tester, hours: 1, minutes: 30);
        await tester.tap(_key('saveEntry'));
        await tester.pumpAndSettle();
        final e = _provider(tester).entriesFor(t.id).single;
        expect(e.length()!.inMinutes, 90, reason: 'an hour and a half, typed in the one field the format has');
      });
    }
  });

  testWidgets('the play button starts a timer holding what is filled in', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [
      ModuleDef(id: 'd', name: '', type: ModuleType.duration),
      ModuleDef(id: 'n', name: 'Speed', type: ModuleType.number),
    ]);
    await _openPage(tester, t);
    await tapAdd(tester);
    await tester.enterText(_key('number_n'), '6');
    await tester.tap(_key('startTimer'));
    await tester.pumpAndSettle();
    final e = _provider(tester).runningEntryFor(t.id)!;
    expect(e.values['n'], 6.0);
    expect(_key('saveEntry'), findsNothing, reason: 'the sheet closed');
  });

  testWidgets('a Choice: each option a row; one holding modules opens them under it when picked', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [
      ModuleDef(
        id: 'k',
        name: 'Kind',
        type: ModuleType.choice,
        choices: [
          ChoiceOption('Treadmill', modules: [ModuleDef(id: 'sp', name: 'Speed', type: ModuleType.number)]),
          ChoiceOption('Walk'),
        ],
      ),
    ]);
    await _openPage(tester, t);
    await tapAdd(tester);
    expect(_key('choice_k_0'), findsOneWidget);
    expect(_key('choice_k_1'), findsOneWidget);
    expect(tester.getRect(_key('choice_k_0')).bottom, lessThan(tester.getRect(_key('choice_k_1')).top));
    expect(_key('number_sp'), findsNothing, reason: 'closed until it is picked');
    await tester.tap(_key('choice_k_0'));
    await tester.pumpAndSettle();
    expect(_key('number_sp'), findsOneWidget);
    // Under its own row, above the next option's.
    expect(tester.getRect(_key('number_sp')).top, greaterThan(tester.getRect(_key('choice_k_0')).bottom));
    expect(tester.getRect(_key('number_sp')).bottom, lessThan(tester.getRect(_key('choice_k_1')).top));
    // A tap on the picked one clears it, closing what it held.
    await tester.tap(_key('choice_k_0'));
    await tester.pumpAndSettle();
    expect(_key('number_sp'), findsNothing);
  });

  group('the editor', () {
    Future<String> editor(WidgetTester tester, ModuleType type) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      showTrackerEditor(tester.element(find.byType(MainPage)));
      await tester.pumpAndSettle();
      await tester.enterText(_key('trackerName'), 'T');
      await editorTab(tester, 'Modules');
      await addModule(tester, switch (type) {
        ModuleType.yesNo => 'Yes or no',
        ModuleType.number => 'Number',
        ModuleType.choice => 'Choice',
        ModuleType.duration => 'Duration',
        ModuleType.flag => 'Flag',
      }, '');
      final bands = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('moduleBand_'));
      return (tester.widget(bands.last).key as ValueKey<String>).value.substring('moduleBand_'.length);
    }

    testWidgets("a new module's title isn't opened to be named; the pencil opens it", (tester) async {
      final id = await editor(tester, ModuleType.flag);
      expect(_key('moduleName_$id'), findsNothing);
      await tester.tap(_key('editTitle_$id'));
      await tester.pumpAndSettle();
      expect(_key('moduleName_$id'), findsOneWidget);
    });

    testWidgets("a Yes/No's target is on the Targets tab, and its goal is never per entry", (tester) async {
      final id = await editor(tester, ModuleType.yesNo);
      expect(_key('target_$id'), findsNothing);
      await editorTab(tester, 'Targets');
      expect(_key('target_$id'), findsOneWidget);
      // Per entry greyed: it would only ask whether this entry is the target.
      await tester.tap(find.descendant(of: _key('goalMode_$id'), matching: find.text('Per entry')));
      await tester.pumpAndSettle();
      expect(_key('goalMin_$id'), findsNothing, reason: 'no bounds: nothing was turned on');
    });

    testWidgets('a Choice without scores has no goal per entry; with a score it has', (tester) async {
      final id = await editor(tester, ModuleType.choice);
      await tester.enterText(_key('optionLabel_$id').at(0), 'A');
      await tester.enterText(_key('optionLabel_$id').at(1), 'B');
      await editorTab(tester, 'Targets');
      await tester.tap(find.descendant(of: _key('goalMode_$id'), matching: find.text('Per entry')));
      await tester.pumpAndSettle();
      expect(_key('goalMin_$id'), findsNothing);
      await tester.enterText(_key('optionWeight_$id').first, '2');
      await tester.pump();
      await tester.tap(find.descendant(of: _key('goalMode_$id'), matching: find.text('Per entry')));
      await tester.pumpAndSettle();
      expect(_key('goalMin_$id'), findsOneWidget);
    });

    testWidgets('an at least above its at most stops Save and says so', (tester) async {
      final id = await editor(tester, ModuleType.number);
      await editorTab(tester, 'Targets');
      await tester.tap(find.descendant(of: _key('goalMode_$id'), matching: find.text('Per entry')));
      await tester.pumpAndSettle();
      await tester.enterText(_key('goalMin_$id'), '9');
      await tester.enterText(_key('goalMax_$id'), '3');
      await tester.pump();
      await tester.tap(_key('saveTracker'));
      await tester.pump(); // (a notice fades for 6.5 s: not pumpAndSettle)
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text("At least can't be above At most"), findsOneWidget);
      expect(_provider(tester).trackers, isEmpty, reason: 'not saved');
      await tester.pump(const Duration(seconds: 7));
    });
  });

  group('a blank timer', () {
    Future<void> hold(WidgetTester tester) async {
      await tester.longPress(_key('mainAdd'));
      await tester.pumpAndSettle();
    }

    testWidgets('with exactly one tracker that can be timed, "+" held starts its timer', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final t = await _create(tester, const [ModuleDef(id: 'd', name: '', type: ModuleType.duration)]);
      await _create(tester, const [ModuleDef(id: 'n', name: 'N', type: ModuleType.number)], name: 'Weight');
      await hold(tester);
      expect(_provider(tester).runningEntryFor(t.id), isNotNull);
      expect(_provider(tester).looseTimer, isNull);
    });

    testWidgets('with several, it runs with no tracker; a tracker is given while it runs, then it is that tracker\'s', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final a = await _create(tester, const [ModuleDef(id: 'd', name: '', type: ModuleType.duration)], name: 'Run');
      await _create(tester, const [ModuleDef(id: 'd', name: '', type: ModuleType.duration)], name: 'Read');
      await hold(tester);
      expect(_provider(tester).looseTimer, isNotNull);
      expect(_key('looseTimer'), findsOneWidget);
      // Pause and carry on.
      await tester.tap(_key('loosePause'));
      await tester.pumpAndSettle();
      expect(_provider(tester).looseTimer!.paused, isTrue);
      await tester.tap(_key('loosePause'));
      await tester.pumpAndSettle();
      // A tracker, while it runs.
      await tester.tap(_key('looseChoose'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('chooseTracker_${a.id}')));
      await tester.pumpAndSettle();
      expect(_provider(tester).looseTimer, isNull);
      expect(_provider(tester).runningEntryFor(a.id), isNotNull);
      expect(_key('looseTimer'), findsNothing);
    });

    testWidgets('done with no tracker asks for one, then opens its entry sheet on the timed span', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final a = await _create(tester, const [ModuleDef(id: 'd', name: '', type: ModuleType.duration)], name: 'Run');
      await _create(tester, const [ModuleDef(id: 'd', name: '', type: ModuleType.duration)], name: 'Read');
      await hold(tester);
      await tester.tap(_key('looseDone'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('chooseTracker_${a.id}')));
      await tester.pumpAndSettle();
      final e = _provider(tester).entriesFor(a.id).single;
      expect(e.running, isFalse);
      expect(e.endedAt, isNotNull);
      expect(_key('saveEntry'), findsOneWidget, reason: 'its entry sheet is open');
      expect(_provider(tester).looseTimer, isNull);
    });

    testWidgets('discarding one with no tracker asks first, then it is gone', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await _create(tester, const [ModuleDef(id: 'd', name: '', type: ModuleType.duration)], name: 'Run');
      await _create(tester, const [ModuleDef(id: 'd', name: '', type: ModuleType.duration)], name: 'Read');
      await hold(tester);
      await tester.tap(_key('looseDiscard'));
      await tester.pumpAndSettle();
      expect(_provider(tester).looseTimer, isNotNull, reason: 'asked first');
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(_provider(tester).looseTimer, isNull);
    });
  });

  testWidgets("Done on a tracker's timer opens its entry sheet, start and end from the timer", (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _create(tester, const [ModuleDef(id: 'd', name: '', type: ModuleType.duration)], withTime: true);
    await _provider(tester).startTimer(t.id);
    await tester.pumpAndSettle();
    await tester.tap(_key('stop_${t.id}'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(_provider(tester).runningEntryFor(t.id), isNull);
    expect(_key('saveEntry'), findsOneWidget, reason: 'its entry sheet is open');
    await openRanges(tester);
    expect(_key('rangeFromH'), findsOneWidget);
  });
}
