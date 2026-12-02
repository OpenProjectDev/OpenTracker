// A tracker takes as many Durations as wanted, and an entry's time is its
// own, apart from any Duration (developer, 2026-11-30).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/sheet_parts.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/day_wheel.dart';
import 'package:opentracker/stats/tracker_stats.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

DayWheel _wheel(WidgetTester tester, String key) => tester.widget<DayWheel>(_key(key));

Future<void> _turn(WidgetTester tester, String key, int to) async {
  _wheel(tester, key).onChanged(to);
  await tester.pump();
}

const _work = ModuleDef(id: 'a', name: 'Work', type: ModuleType.duration, primary: true);
const _travel = ModuleDef(id: 'b', name: 'Travel', type: ModuleType.duration, separate: true);

Future<Tracker> _open(WidgetTester tester,
    {List<ModuleDef> modules = const [_work, _travel], bool withTime = true}) async {
  useTallViewport(tester);
  await tester.pumpWidget(testApp());
  await tester.pumpAndSettle();
  final t = await _provider(tester)
      .createTracker(name: 'Day', colorValue: 0xFF2196F3, withTime: withTime, modules: modules);
  await tester.pumpAndSettle();
  await tapAdd(tester);
  return t;
}

TrackerEntry _only(WidgetTester tester, Tracker t) => _provider(tester).entriesFor(t.id).single;

Future<void> _save(WidgetTester tester) async {
  await tester.tap(_key('saveEntry'));
  await tester.pumpAndSettle();
}

Future<void> _reopen(WidgetTester tester, TrackerEntry e) async {
  await tester.tap(_key('entry_${e.id}').first);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

double? _hours(TrackerEntry e, ModuleDef m) => e.amountOf(m);

void main() {
  testWidgets('the editor adds a second Duration, which keeps its own times', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await createTracker(tester, 'Day', modules: const [('Duration', 'Work'), ('Duration', 'Travel')]);
    final t = _provider(tester).trackers.single;
    expect([for (final m in t.modules) (m.name, m.separate)], [('Work', false), ('Travel', true)]);
    expect(t.durationModule!.name, 'Work');
    expect(decodeModuleDefs(encodeModuleDefs(t.modules)).last.separate, isTrue);
  });

  testWidgets('several Durations each show their name in the entry sheet', (tester) async {
    await _open(tester);
    expect(find.widgetWithText(NameTile, 'Work'), findsOneWidget);
    expect(find.widgetWithText(NameTile, 'Travel'), findsOneWidget);
  });

  testWidgets('a Duration alone shows no name in the entry sheet', (tester) async {
    await _open(tester, modules: const [_work]);
    expect(_key('lengthHours'), findsOneWidget);
    expect(find.byType(NameTile), findsNothing);
  });

  testWidgets('each Duration takes its own length, start and end', (tester) async {
    final t = await _open(tester);
    await _turn(tester, 'lengthHours', 2);
    await _turn(tester, 'rangeFromH_b', 9);
    await _turn(tester, 'rangeFromM_b', 0);
    await _turn(tester, 'rangeToH_b', 9);
    await _turn(tester, 'rangeToM_b', 40);
    expect(_wheel(tester, 'lengthMinutes_b').value, 40);
    await _save(tester);
    var e = _only(tester, t);
    expect(_hours(e, _work), 2);
    expect(_hours(e, _travel), closeTo(40 / 60, 1e-9));
    expect(e.spanOf(_travel).startDateTime.hour, 9);
    expect(e.endedAt! - e.start, const Duration(hours: 2).inMilliseconds);
    // Shown on the tile, and again in the sheet.
    expect(find.text('02:00'), findsOneWidget);
    expect(find.textContaining('00:40'), findsOneWidget);
    await _reopen(tester, e);
    expect(_wheel(tester, 'lengthHours').value, 2);
    expect(_wheel(tester, 'rangeToM_b').value, 40);
    await tester.tap(_key('clearRange_b'));
    await tester.pumpAndSettle();
    await _save(tester);
    e = _only(tester, t);
    expect(_hours(e, _travel), closeTo(40 / 60, 1e-9), reason: 'the length stays');
    expect(e.values.containsKey(spanKey('b')), isFalse);
    expect(_hours(e, _work), 2);
    await _reopen(tester, e);
    await tester.tap(_key('clearLength_b'));
    await tester.pumpAndSettle();
    await _save(tester);
    e = _only(tester, t);
    expect(_hours(e, _travel), isNull);
    expect(_hours(e, _work), 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a timer on the second Duration, with the first filled in beside it', (tester) async {
    final t = await _open(tester);
    await _turn(tester, 'lengthHours', 3);
    await tester.tap(_key('startTimer_b'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    var e = _only(tester, t);
    expect(e.running, isTrue);
    expect(e.values[kTimerKey], 'b');
    expect(_hours(e, _work), 3, reason: 'put aside while the other is timed');
    expect(e.spanOf(_travel).running, isTrue);
    expect(find.text('Travel'), findsWidgets);
    // Opened and saved with only its time changed, it keeps running.
    await _reopen(tester, e);
    expect(_wheel(tester, 'lengthHours').value, 3);
    tester.widget<DayWheel>(find.descendant(of: _key('entryTime'), matching: find.byType(DayWheel)).first).onChanged(6);
    await tester.pump();
    await tester.tap(_key('saveEntry'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    e = _only(tester, t);
    expect(e.running, isTrue);
    expect(e.values[kTimerKey], 'b');
    expect(e.moment(onEnd: false).hour, 6);
    expect(_hours(e, _work), 3);
    await _provider(tester).stopTimer(t.id);
    await tester.pumpAndSettle();
    e = _only(tester, t);
    expect(e.running, isFalse);
    expect(e.values.containsKey(kTimerKey), isFalse);
    expect(e.values.containsKey(kStashKey), isFalse);
    expect(_hours(e, _work), 3);
    expect(_hours(e, _travel), isNotNull);
    expect(e.values[spanKey('b')], isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an end typed on a running second Duration ends it', (tester) async {
    final t = await _open(tester);
    await tester.tap(_key('startTimer_b'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await _reopen(tester, _only(tester, t));
    await _turn(tester, 'lengthMinutes_b', 15);
    await tester.tap(_key('saveEntry'));
    await tester.pumpAndSettle();
    final e = _only(tester, t);
    expect(e.running, isFalse);
    expect(_hours(e, _travel), closeTo(.25, 1e-9));
    expect(_hours(e, _work), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets("an entry's time is set with no Duration filled in", (tester) async {
    final t = await _open(tester, modules: const [
      ModuleDef(id: 'f', name: '', type: ModuleType.flag, primary: true),
      ModuleDef(id: 'd', name: 'Length', type: ModuleType.duration),
    ]);
    final wheels = find.descendant(of: _key('entryTime'), matching: find.byType(DayWheel));
    tester.widget<DayWheel>(wheels.first).onChanged(7);
    await tester.pump();
    tester.widget<DayWheel>(wheels.last).onChanged(25);
    await tester.pump();
    expect(_wheel(tester, 'rangeFromH').blank, isNotNull);
    await _save(tester);
    final e = _only(tester, t);
    final now = DateTime.now();
    expect(e.moment(onEnd: false), DateTime(now.year, now.month, now.day, 7, 25));
    expect(e.endedAt, isNull);
    expect(e.length(), isNull);
    expect(find.text('07:25'), findsOneWidget);
  });

  testWidgets('a time chosen stays apart from the start and end; unchosen it follows them', (tester) async {
    final t = await _open(tester, modules: const [_work]);
    final wheels = find.descendant(of: _key('entryTime'), matching: find.byType(DayWheel));
    int hour() => tester.widget<DayWheel>(wheels.first).value;
    await _turn(tester, 'rangeFromH', 14);
    await _turn(tester, 'rangeFromM', 0);
    expect(hour(), 14, reason: 'follows the start until chosen');
    tester.widget<DayWheel>(wheels.first).onChanged(9);
    await tester.pump();
    await _turn(tester, 'rangeToH', 15);
    await _turn(tester, 'rangeToM', 0);
    await _turn(tester, 'rangeFromH', 13);
    expect(hour(), 9, reason: 'chosen: its own');
    await _save(tester);
    var e = _only(tester, t);
    expect(e.moment(onEnd: false).hour, 9);
    expect(e.startDateTime.hour, 13);
    expect(e.endedAtDateTime!.hour, 15);
    await _reopen(tester, e);
    expect(hour(), 9);
    expect(_wheel(tester, 'rangeFromH').value, 13);
    // The Duration's hours count from its own times.
    final goal = computeModuleGoal(tracker: t, module: _work, entries: [e]);
    expect(goal.latest, 2);
    // Saved again unchanged but for the time.
    tester.widget<DayWheel>(wheels.first).onChanged(8);
    await tester.pump();
    await _save(tester);
    e = _only(tester, t);
    expect(e.moment(onEnd: false).hour, 8);
    expect(e.startDateTime.hour, 13);
    expect(tester.takeException(), isNull);
  });
}
