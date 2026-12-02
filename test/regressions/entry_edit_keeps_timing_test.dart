// Audit 2026-11-13: saving any change to a finished timed entry rebuilt its
// start and end from the range wheels on the sheet's day, a day off on
// some trackers, a 30 h entry cut to 6 h, its pause and seconds lost; and
// moving only a running timer's start saved it ended. Now a save changes
// only what was changed.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/entry_sheet.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/day_wheel.dart';
import 'package:provider/provider.dart';

import '../support/fake_tracker_repository.dart';
import '../support/test_app.dart';

Future<BuildContext> _app(WidgetTester tester, {required bool withTime, required bool endDay, required TrackerEntry e}) async {
  useTallViewport(tester);
  final repo = FakeTrackerRepository();
  await repo.upsertTracker(Tracker(
    id: 't',
    name: 'T',
    colorValue: 0xFF2196F3,
    createdAt: 0,
    lastModified: 0,
    withTime: withTime,
    modules: [
      ModuleDef(id: 'd', name: 'D', type: ModuleType.duration, wholeOnEndDay: endDay),
      const ModuleDef(id: 'n', name: 'N', type: ModuleType.number),
    ],
  ));
  await repo.addEntry(e);
  await tester.pumpWidget(testApp(repository: repo));
  await tester.pumpAndSettle();
  final ctx = tester.element(find.byType(MainPage));
  showEntrySheet(ctx, trackerId: 't', existing: e);
  await tester.pumpAndSettle();
  await openRanges(tester);
  return ctx;
}

Future<TrackerEntry> _save(WidgetTester tester, BuildContext ctx) async {
  await tester.tap(find.byKey(const ValueKey('saveEntry')));
  await tester.pumpAndSettle();
  return ctx.read<TrackersProvider>().entriesFor('t').single;
}

/// Opened, a Number changed, saved.
Future<TrackerEntry> _editValue(WidgetTester tester, {required bool withTime, required bool endDay, required TrackerEntry e}) async {
  final ctx = await _app(tester, withTime: withTime, endDay: endDay, e: e);
  await tester.enterText(find.byKey(const ValueKey('number_n')), '5');
  await tester.pump();
  return _save(tester, ctx);
}

TrackerEntry _ended(DateTime s, DateTime en, {int pausedMs = 0}) => TrackerEntry(
      id: 'e',
      trackerId: 't',
      start: s.millisecondsSinceEpoch,
      endedAt: en.millisecondsSinceEpoch,
      values: const {},
      lastModified: 1,
      pausedMs: pausedMs,
    );

void _same(TrackerEntry after, TrackerEntry before) {
  expect(after.start, before.start);
  expect(after.endedAt, before.endedAt);
  expect(after.pausedMs, before.pausedMs);
  expect(after.values['n'], 5.0);
}

void main() {
  for (final (what, withTime, endDay, entry) in [
    ('day only, filed by its start, past midnight', false, false, _ended(DateTime(2026, 11, 10, 23), DateTime(2026, 11, 11, 1))),
    ('with time, filed by its end (sleep)', true, true, _ended(DateTime(2026, 11, 10, 23), DateTime(2026, 11, 11, 7))),
    ('a 30 h entry', true, false, _ended(DateTime(2026, 11, 10, 8), DateTime(2026, 11, 11, 14))),
    ('paused 30 min', true, false, _ended(DateTime(2026, 11, 10, 10), DateTime(2026, 11, 10, 11, 30), pausedMs: 30 * 60000)),
    ('with seconds', true, false, _ended(DateTime(2026, 11, 10, 10, 0, 40), DateTime(2026, 11, 10, 10, 20, 10))),
  ]) {
    testWidgets('a value changed on a finished entry ($what): its start, end and pause kept', (tester) async {
      _same(await _editValue(tester, withTime: withTime, endDay: endDay, e: entry), entry);
    });
  }

  testWidgets('an end wheel turned on a sleep entry: the end moves on its own day, the start stays', (tester) async {
    final e = _ended(DateTime(2026, 11, 10, 23), DateTime(2026, 11, 11, 7));
    final ctx = await _app(tester, withTime: true, endDay: true, e: e);
    tester.widget<DayWheel>(find.byKey(const ValueKey('rangeToH'))).onChanged(8);
    await tester.pump();
    final after = await _save(tester, ctx);
    expect(after.startDateTime, DateTime(2026, 11, 10, 23));
    expect(after.endedAtDateTime, DateTime(2026, 11, 11, 8));
  });

  testWidgets("a running timer whose start alone is moved keeps running", (tester) async {
    final start = DateTime.now().subtract(const Duration(hours: 1));
    final e = TrackerEntry(
      id: 'e',
      trackerId: 't',
      start: DateTime(start.year, start.month, start.day, start.hour, start.minute).millisecondsSinceEpoch,
      values: const {},
      lastModified: 1,
      running: true,
    );
    final ctx = await _app(tester, withTime: true, endDay: false, e: e);
    final wheel = tester.widget<DayWheel>(find.byKey(const ValueKey('rangeFromM')));
    wheel.onChanged((start.minute + 59) % 60);
    await tester.pump();
    final after = await _save(tester, ctx);
    expect(after.running, isTrue);
    expect(after.endedAt, isNull);
    expect(after.startDateTime.minute, (start.minute + 59) % 60);
  });
}
