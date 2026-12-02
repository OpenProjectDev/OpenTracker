// What isn't a tracker's main module starts out empty, and a Duration's start
// and end are each optional (developer, 2026-11-30).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/period.dart' show addDays;
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/day_wheel.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

DayWheel _wheel(WidgetTester tester, String key) => tester.widget<DayWheel>(_key(key));

bool _blank(WidgetTester tester, String key) => _wheel(tester, key).blank != null;

Future<void> _turn(WidgetTester tester, String key, int to) async {
  _wheel(tester, key).onChanged(to);
  await tester.pump();
}

const _flag = ModuleDef(id: 'f', name: '', type: ModuleType.flag, primary: true);
const _length = ModuleDef(id: 'd', name: 'Length', type: ModuleType.duration);

/// In the open date picker: [day] picked.
Future<void> pickDay(WidgetTester tester, DateTime day) async {
  Navigator.of(tester.element(_key('datePicker.confirm'))).pop(day);
  await tester.pumpAndSettle();
}

/// A new entry's sheet on a tracker of [modules].
Future<Tracker> _open(
  WidgetTester tester, {
  List<ModuleDef> modules = const [_flag, _length],
  bool withTime = true,
}) async {
  useTallViewport(tester);
  await tester.pumpWidget(testApp());
  await tester.pumpAndSettle();
  final t = await _provider(tester)
      .createTracker(name: 'Walk', colorValue: 0xFF2196F3, withTime: withTime, modules: modules);
  await tester.pumpAndSettle();
  await tapAdd(tester);
  return t;
}

Future<TrackerEntry> _save(WidgetTester tester, Tracker t) async {
  await tester.tap(_key('saveEntry'));
  await tester.pumpAndSettle();
  return _provider(tester).entriesFor(t.id).single;
}

Future<void> _reopen(WidgetTester tester, TrackerEntry e) async {
  await tester.tap(_key('entry_${e.id}').first);
  await tester.pumpAndSettle();
}

const _wheels = ['lengthHours', 'lengthMinutes', 'rangeFromH', 'rangeFromM', 'rangeToH', 'rangeToM'];

void main() {
  testWidgets('a Duration beside a Flag starts empty and saves with no time of its own', (tester) async {
    final t = await _open(tester);
    for (final k in _wheels) {
      expect(_blank(tester, k), isTrue, reason: k);
    }
    expect(find.descendant(of: _key('lengthHours'), matching: find.text('--')), findsOneWidget);
    expect(_key('clearLength'), findsNothing);
    expect(_key('clearRange'), findsNothing);
    final e = await _save(tester, t);
    expect(e.endedAt, isNull);
    expect(e.length(), isNull);
    expect(e.running, isFalse);
    expect(e.values.containsKey(kRangeKey), isFalse);
    // Opened again, still empty.
    await _reopen(tester, e);
    for (final k in _wheels) {
      expect(_blank(tester, k), isTrue, reason: k);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the main Duration shows its zero; its start and end are empty', (tester) async {
    await _open(tester, modules: const [ModuleDef(id: 'd', name: 'Length', type: ModuleType.duration, primary: true)]);
    expect(_blank(tester, 'lengthHours'), isFalse);
    expect(_blank(tester, 'rangeFromH'), isTrue);
    expect(_blank(tester, 'rangeToH'), isTrue);
  });

  testWidgets('the start and end stand folded away, open from the length, and stay as left', (tester) async {
    final t = await _open(tester);
    await tester.tap(_key('rangeToggle'));
    await tester.pumpAndSettle();
    for (final k in ['rangeFromH', 'rangeToH', 'rangeFromDate', 'rangeToDate']) {
      expect(_key(k), findsNothing, reason: k);
    }
    await tester.tap(_key('rangeToggle'));
    await tester.pumpAndSettle();
    await _turn(tester, 'rangeFromH', 7);
    final e = await _save(tester, t);
    await _reopen(tester, e);
    expect(_key('rangeFromH'), findsOneWidget, reason: 'left open');
    await tester.tap(_key('rangeToggle'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await _reopen(tester, e);
    expect(_key('rangeFromH'), findsNothing, reason: 'left folded');
    expect(tester.takeException(), isNull);
  });

  testWidgets("the dates stand one under the other where two don't fit, nothing overflowing", (tester) async {
    await _open(tester);
    for (final width in [320.0, 360.0, 800.0]) {
      tester.view.physicalSize = Size(width, 3200);
      await tester.pumpAndSettle();
      final from = tester.getRect(_key('rangeFromDate')), to = tester.getRect(_key('rangeToDate'));
      if (width == 800) {
        expect(from.top, to.top);
        expect(from.right, lessThan(to.left), reason: 'the start on the left');
      } else {
        expect(from.right, closeTo(to.right, .5));
        expect(to.top, greaterThan(from.bottom));
      }
      expect(tester.takeException(), isNull, reason: '$width');
    }
  });

  testWidgets('equal start and end are no time between them, on one date', (tester) async {
    for (final onEnd in [false, true]) {
      final t = await _open(tester, modules: [_flag, ModuleDef(id: 'd', name: 'Length', type: ModuleType.duration, wholeOnEndDay: onEnd)]);
      await _turn(tester, 'rangeFromH', 7);
      await _turn(tester, 'rangeFromM', 20);
      await _turn(tester, 'rangeToH', 7);
      await _turn(tester, 'rangeToM', 20);
      expect(_wheel(tester, 'lengthHours').value, 0);
      expect(_wheel(tester, 'lengthMinutes').value, 0);
      final e = await _save(tester, t);
      expect(e.endedAt, e.start);
      expect(e.length(), Duration.zero);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a date on the start and the end: picked, it stays; before the start, no save', (tester) async {
    final t = await _open(tester);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String date(String key) =>
        tester.widget<InkText>(find.descendant(of: _key(key), matching: find.byType(InkText))).data;
    expect(find.descendant(of: _key('rangeFromDate'), matching: find.text('--')), findsOneWidget);
    expect(find.descendant(of: _key('rangeToDate'), matching: find.text('--')), findsOneWidget);
    await _turn(tester, 'rangeFromH', 22);
    await _turn(tester, 'rangeFromM', 0);
    await _turn(tester, 'rangeToH', 6);
    await _turn(tester, 'rangeToM', 0);
    // Past midnight: the end's chip says the next day.
    expect(date('rangeToDate'), isNot(date('rangeFromDate')));
    expect(_key('rangeToDateReset'), findsNothing);

    Future<void> pick(String chip, DateTime day) async {
      await tester.tap(_key(chip));
      await tester.pumpAndSettle();
      await pickDay(tester, day);
    }

    // Two days later: the length grows, and a wheel turned keeps that date.
    await pick('rangeToDate', addDays(today, 2));
    expect(_wheel(tester, 'lengthHours').value, 32);
    expect(_key('rangeToDateReset'), findsOneWidget);
    await _turn(tester, 'rangeToH', 7);
    expect(_wheel(tester, 'lengthHours').value, 33);
    // Back to what the times say.
    await tester.tap(_key('rangeToDateReset'));
    await tester.pumpAndSettle();
    expect(_wheel(tester, 'lengthHours').value, 9);
    // Before the start: Save points at it and nothing is saved.
    await pick('rangeToDate', today);
    await tester.tap(_key('saveEntry'));
    await tester.pump();
    expect(find.text('The end is before the start'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(_provider(tester).entriesFor(t.id), isEmpty);
    await pick('rangeToDate', addDays(today, 3));
    final e = await _save(tester, t);
    expect(e.startDateTime, DateTime(today.year, today.month, today.day, 22));
    expect(e.endedAtDateTime, DateTime(today.year, today.month, today.day + 3, 7));
    // Opened again, the dates as saved; nothing to save.
    await _reopen(tester, e);
    expect(_key('rangeToDateReset'), findsOneWidget);
    await _turn(tester, 'rangeFromH', 21);
    expect(_wheel(tester, 'lengthHours').value, 58);
    expect(tester.takeException(), isNull);
  });

  testWidgets("where only the day is kept, the entry's date follows the day picked on the end filed by", (tester) async {
    await _open(tester,
        withTime: false,
        modules: const [_flag, ModuleDef(id: 'd', name: 'Sleep', type: ModuleType.duration, wholeOnEndDay: true)]);
    String date(String key) =>
        tester.widget<InkText>(find.descendant(of: _key(key), matching: find.byType(InkText))).data;
    await _turn(tester, 'rangeFromH', 23);
    await _turn(tester, 'rangeToH', 7);
    expect(date('entryDate'), date('rangeToDate'));
    await tester.tap(_key('rangeToDate'));
    await tester.pumpAndSettle();
    await pickDay(tester, addDays(DateTime.now(), -3));
    expect(date('entryDate'), date('rangeToDate'));
    expect(date('rangeFromDate'), isNot(date('rangeToDate')), reason: 'the night before still');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a length alone: saved with no start or end, shown so again', (tester) async {
    final t = await _open(tester);
    final before = DateTime.now();
    await setLength(tester, hours: 2, minutes: 15);
    expect(_blank(tester, 'lengthHours'), isFalse);
    expect(_blank(tester, 'rangeFromH'), isTrue);
    expect(_blank(tester, 'rangeToH'), isTrue);
    final e = await _save(tester, t);
    expect(e.length(), const Duration(hours: 2, minutes: 15));
    expect(e.values[kRangeKey], kRangeNone);
    // The entry's time is when it was recorded.
    expect(e.startDateTime.difference(before).inMinutes.abs(), lessThan(2));
    await _reopen(tester, e);
    expect(_wheel(tester, 'lengthHours').value, 2);
    expect(_blank(tester, 'rangeFromH'), isTrue);
    expect(_blank(tester, 'rangeToH'), isTrue);
    // Nothing changed: nothing to save.
    expect(tester.takeException(), isNull);
  });

  testWidgets('a length alone on one filed by its end ends when recorded, on today', (tester) async {
    final t = await _open(tester,
        modules: const [_flag, ModuleDef(id: 'd', name: 'Sleep', type: ModuleType.duration, wholeOnEndDay: true)]);
    final before = DateTime.now();
    await setLength(tester, hours: 23);
    final e = await _save(tester, t);
    expect(e.endedAtDateTime!.difference(before).inMinutes.abs(), lessThan(2));
    expect(e.length(), const Duration(hours: 23));
    // Saved again after a new length, it still ends then.
    await _reopen(tester, e);
    await setLength(tester, hours: 1);
    await tester.tap(_key('saveEntry'));
    await tester.pumpAndSettle();
    final again = _provider(tester).entriesFor(t.id).single;
    expect(again.endedAt, e.endedAt);
    expect(again.length(), const Duration(hours: 1));
  });

  testWidgets('a start alone, or an end alone: the entry\'s time, with no length', (tester) async {
    for (final (side, mark) in [('From', kRangeStart), ('To', kRangeEnd)]) {
      final t = await _open(tester);
      await _turn(tester, 'range${side}H', 7);
      await _turn(tester, 'range${side}M', 20);
      final other = side == 'From' ? 'To' : 'From';
      expect(_blank(tester, 'range${other}H'), isTrue, reason: side);
      expect(_blank(tester, 'lengthHours'), isTrue, reason: side);
      final e = await _save(tester, t);
      final now = DateTime.now();
      expect(e.startDateTime, DateTime(now.year, now.month, now.day, 7, 20), reason: side);
      expect(e.endedAt, isNull, reason: side);
      expect(e.values[kRangeKey], mark);
      await _reopen(tester, e);
      expect(_wheel(tester, 'range${side}H').value, 7, reason: side);
      expect(_blank(tester, 'range${side}H'), isFalse, reason: side);
      expect(_blank(tester, 'range${other}H'), isTrue, reason: side);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a length and one end place the other, in either order', (tester) async {
    final t = await _open(tester);
    await setLength(tester, hours: 1, minutes: 30);
    await _turn(tester, 'rangeFromH', 9);
    await _turn(tester, 'rangeFromM', 0);
    expect(_wheel(tester, 'rangeToH').value, 10);
    expect(_wheel(tester, 'rangeToM').value, 30);
    // The length turned: the end follows the start.
    await setLength(tester, hours: 2);
    expect(_wheel(tester, 'rangeToH').value, 11);
    var e = await _save(tester, t);
    expect(e.length(), const Duration(hours: 2));
    expect(e.startDateTime.hour, 9);
    expect(e.values.containsKey(kRangeKey), isFalse);
    // The end chosen first: the length places the start.
    await _reopen(tester, e);
    await tester.tap(_key('clearRange'));
    await tester.pumpAndSettle();
    await _turn(tester, 'rangeToH', 18);
    await _turn(tester, 'rangeToM', 15);
    expect(_wheel(tester, 'rangeFromH').value, 16);
    expect(_wheel(tester, 'rangeFromM').value, 15);
    expect(_wheel(tester, 'lengthHours').value, 2);
    // Then the start chosen too: the length is worked out.
    await _turn(tester, 'rangeFromH', 15);
    expect(_wheel(tester, 'lengthHours').value, 3);
    await tester.tap(_key('saveEntry'));
    await tester.pumpAndSettle();
    e = _provider(tester).entriesFor(t.id).single;
    expect(e.length(), const Duration(hours: 3));
    expect(e.endedAtDateTime!.hour, 18);
  });

  testWidgets('the erasers: the range goes and the length stays; the length goes with the end', (tester) async {
    final t = await _open(tester);
    await _turn(tester, 'rangeFromH', 9);
    await _turn(tester, 'rangeFromM', 0);
    await _turn(tester, 'rangeToH', 10);
    await _turn(tester, 'rangeToM', 0);
    var e = await _save(tester, t);
    await _reopen(tester, e);
    await tester.tap(_key('clearRange'));
    await tester.pumpAndSettle();
    expect(_blank(tester, 'rangeFromH'), isTrue);
    expect(_blank(tester, 'rangeToH'), isTrue);
    expect(_wheel(tester, 'lengthHours').value, 1);
    await tester.tap(_key('saveEntry'));
    await tester.pumpAndSettle();
    e = _provider(tester).entriesFor(t.id).single;
    expect(e.values[kRangeKey], kRangeNone);
    expect(e.length(), const Duration(hours: 1));
    expect(e.startDateTime.hour, 9, reason: 'the entry keeps its time');

    await _reopen(tester, e);
    await tester.tap(_key('clearLength'));
    await tester.pumpAndSettle();
    expect(_blank(tester, 'lengthHours'), isTrue);
    expect(_key('clearLength'), findsNothing);
    await tester.tap(_key('saveEntry'));
    await tester.pumpAndSettle();
    e = _provider(tester).entriesFor(t.id).single;
    expect(e.endedAt, isNull);
    expect(e.values.containsKey(kRangeKey), isFalse);
    expect(e.startDateTime.hour, 9);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap on an empty start fills it with the entry\'s time; a drag turns from there', (tester) async {
    await _open(tester);
    final now = DateTime.now();
    await tester.tap(_key('rangeFromM'));
    await tester.pumpAndSettle();
    expect(_blank(tester, 'rangeFromH'), isFalse);
    expect((_wheel(tester, 'rangeFromH').value - now.hour) % 24, lessThanOrEqualTo(1));
    expect(_blank(tester, 'rangeToH'), isTrue);
    await turnWheel(tester, 'lengthMinutes', 3);
    expect(_wheel(tester, 'lengthMinutes').value, 3);
    expect(_blank(tester, 'rangeToH'), isFalse, reason: 'the start and a length make the end');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Duration an option holds starts empty and can be erased', (tester) async {
    final t = await _open(tester, modules: const [
      ModuleDef(id: 'c', name: 'Kind', type: ModuleType.choice, primary: true, choices: [
        ChoiceOption('Run', modules: [ModuleDef(id: 'h', name: 'Warmup', type: ModuleType.duration)]),
        ChoiceOption('Swim'),
      ]),
    ]);
    await tester.tap(_key('choice_c_0'));
    await tester.pumpAndSettle();
    expect(_blank(tester, 'heldHours_h'), isTrue);
    expect(_key('heldClear_h'), findsNothing);
    await _turn(tester, 'heldMinutes_h', 10);
    expect(_blank(tester, 'heldHours_h'), isFalse);
    await tester.tap(_key('heldClear_h'));
    await tester.pumpAndSettle();
    expect(_blank(tester, 'heldMinutes_h'), isTrue);
    final e = await _save(tester, t);
    expect(e.values.containsKey('h'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a running entry shows its start, and nothing erases what the clock says', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final t = await _provider(tester)
        .createTracker(name: 'Walk', colorValue: 0xFF2196F3, withTime: true, modules: const [_flag, _length]);
    await _provider(tester).startTimer(t.id);
    await tester.pump();
    await tester.tap(_key('entry_${_provider(tester).entriesFor(t.id).single.id}').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    // Folded away until asked for.
    expect(_key('rangeFromH'), findsNothing);
    await tester.tap(_key('rangeToggle'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(_blank(tester, 'rangeFromH'), isFalse);
    expect(_blank(tester, 'rangeToH'), isTrue);
    expect(_blank(tester, 'lengthHours'), isFalse);
    expect(_key('clearRange'), findsNothing);
    expect(_key('clearLength'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with only one tracker, Home has no bars and no time since its last until filtered', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final p = _provider(tester);
    final t = await p.createTracker(name: 'Water', colorValue: 0xFF2196F3, modules: const [_flag]);
    await p.addEntry(t.id, values: const {}, start: DateTime.now().subtract(const Duration(days: 3)));
    await tester.pumpAndSettle();
    expect(_key('sinceLast'), findsNothing);
    await p.addEntry(t.id, values: const {});
    await tester.pumpAndSettle();
    expect(_key('ghostGap'), findsNothing);
    await openTrackerLog(tester, t.id);
    expect(_key('sinceLast'), findsOneWidget);
    expect(_key('ghostGap'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
