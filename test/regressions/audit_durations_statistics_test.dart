// The audit of 2026-11-30: what it found in the entry sheet, the timers, the
// notes, the export and Statistics, each proved fixed.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/aggregation/tracker_ref.dart';
import 'package:opentracker/export/exporter.dart';
import 'package:opentracker/models/journal_note.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/numeric_aggregation.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/entry_sheet.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/day_wheel.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/series_chart.dart';
import 'package:opentracker/stats/series_analysis.dart';
import 'package:opentracker/stats/stat_series.dart';
import 'package:provider/provider.dart';

import '../support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

const _own = ModuleDef(id: 'd', name: 'Length', type: ModuleType.duration, primary: true);
const _second = ModuleDef(id: 'd2', name: 'Second', type: ModuleType.duration, separate: true, wholeOnEndDay: true);

Future<Tracker> _setup(WidgetTester tester, List<ModuleDef> modules, {bool withTime = true}) async {
  useTallViewport(tester);
  await tester.pumpWidget(testApp());
  await tester.pumpAndSettle();
  final t = await _provider(tester)
      .createTracker(name: 'Walk', colorValue: 0xFF2196F3, withTime: withTime, modules: modules);
  await tester.pumpAndSettle();
  return t;
}

/// The sheet of [t]'s only entry; a running one's never settles.
Future<void> _open(WidgetTester tester, Tracker t) async {
  final e = _provider(tester).entriesFor(t.id).single;
  showEntrySheet(tester.element(find.byType(MainPage)), trackerId: t.id, existing: e);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _pickDay(WidgetTester tester, String chip, DateTime day) async {
  await tester.tap(_key(chip));
  await tester.pump(const Duration(seconds: 1));
  Navigator.of(tester.element(_key('datePicker.confirm'))).pop(day);
  await tester.pump(const Duration(seconds: 1));
}

Future<TrackerEntry> _save(WidgetTester tester, Tracker t) async {
  await tester.tap(_key('saveEntry'));
  await tester.pump(const Duration(seconds: 1));
  return _provider(tester).entriesFor(t.id).single;
}

/// The first Duration filled on [day], a timer running on the second: as the
/// sheet writes it.
Map<String, Object?> _timingSecond(DateTime day) => {
      kTimerKey: 'd2',
      kStashKey: {
        'start': day.millisecondsSinceEpoch,
        'end': day.add(const Duration(hours: 1)).millisecondsSinceEpoch,
        'range': null,
      },
    };

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

void main() {
  final now = DateTime.now();
  final noon = DateTime(now.year, now.month, now.day, 12);

  test('a paused timer on a second Duration ends when it ended, its pause left out', () {
    final from = DateTime(2026, 11, 28, 22), to = DateTime(2026, 11, 29, 1);
    final e = TrackerEntry(
      id: 'e',
      trackerId: 't',
      start: from.millisecondsSinceEpoch,
      values: {
        'd2': 90.0,
        spanKey('d2'): {'from': from.millisecondsSinceEpoch, 'to': to.millisecondsSinceEpoch},
      },
      lastModified: 1,
    );
    final span = e.spanOf(_second);
    expect(span.endedAtDateTime, to);
    expect(span.length(), const Duration(minutes: 90));
    activeCalendar = AppCalendar.gregorian;
    const t = Tracker(id: 't', name: 'T', colorValue: 0, createdAt: 0, lastModified: 0, modules: [_own, _second]);
    final ref = TrackerRef(tracker: t, entries: [e]);
    final days = daySpans(DateTime(2026, 11, 28), DateTime(2026, 11, 29));
    expect(seriesValues(StatSeries(ref: ref, module: _second), [ref], days, now: noon), [null, 1.5]);
  });

  testWidgets('day only, filed by its start: the sheet shows that day, and a date picked moves it there', (tester) async {
    final t = await _setup(tester, const [_own], withTime: false);
    await _provider(tester).addEntry(t.id,
        values: {}, start: DateTime(2026, 11, 10, 23), endedAt: DateTime(2026, 11, 11, 1));
    await _open(tester, t);
    await _pickDay(tester, 'entryDate', DateTime(2026, 11, 9));
    final e = await _save(tester, t);
    expect(_dayOf(e.moment(onEnd: false)), DateTime(2026, 11, 9));
    expect(e.length(), const Duration(hours: 2));
  });

  for (final withTime in [false, true]) {
    testWidgets("a second Duration's timer stopped: saving a note leaves the entry on its day ($withTime)",
        (tester) async {
      final t = await _setup(tester, const [_own, _second], withTime: withTime);
      final p = _provider(tester);
      await p.addEntry(t.id, values: _timingSecond(addDays(noon, -3)), running: true);
      await p.stopTimer(t.id);
      await tester.pumpAndSettle();
      final before = p.entriesFor(t.id).single.moment(onEnd: false);
      expect(_dayOf(before), _dayOf(now));
      await _open(tester, t);
      await tester.tap(_key('noteChip'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'hello');
      await tester.pumpAndSettle();
      final after = await _save(tester, t);
      expect(after.note, 'hello');
      expect(after.moment(onEnd: false), before);
    });

    testWidgets("a second Duration's timer ended in the sheet leaves the entry where it started ($withTime)",
        (tester) async {
      final t = await _setup(tester, const [_own, _second], withTime: withTime);
      final p = _provider(tester);
      await p.addEntry(t.id, values: _timingSecond(addDays(noon, -3)), running: true);
      await tester.pump();
      await _open(tester, t);
      await openRanges(tester);
      final end = DateTime.now().add(const Duration(minutes: 5));
      tester.widget<DayWheel>(_key('rangeToH_d2')).onChanged(end.hour);
      await tester.pump();
      tester.widget<DayWheel>(_key('rangeToM_d2')).onChanged(end.minute);
      await tester.pump();
      final after = await _save(tester, t);
      expect(after.running, isFalse);
      expect(_dayOf(after.moment(onEnd: false)), _dayOf(now));
    });
  }

  testWidgets('the same day confirmed on a date chip changes nothing', (tester) async {
    final t = await _setup(tester, const [_own]);
    final p = _provider(tester);
    final from = DateTime(2026, 11, 10, 10, 0, 30);
    final e = await p.addEntry(t.id, values: {}, start: from, endedAt: DateTime(2026, 11, 10, 12, 0, 45));
    await p.updateEntry(e.copyWith(pausedMs: 90 * 60000));
    await tester.pumpAndSettle();
    await _open(tester, t);
    await openRanges(tester);
    await _pickDay(tester, 'rangeFromDate', from);
    expect(tester.widget<OutlinedButton>(_key('saveEntry')).onPressed, isNull, reason: 'nothing to save');
  });

  testWidgets('a paused timer moved a day back keeps its length', (tester) async {
    final t = await _setup(tester, const [_own]);
    final p = _provider(tester);
    final start = now.subtract(const Duration(minutes: 40));
    final e = await p.addEntry(t.id, values: {}, start: start, running: true);
    await p.updateEntry(e.copyWith(pausedAt: start.add(const Duration(minutes: 30)).millisecondsSinceEpoch));
    await tester.pump();
    await _open(tester, t);
    await _pickDay(tester, 'entryDate', addDays(_dayOf(start), -1));
    final after = await _save(tester, t);
    expect(after.paused, isTrue);
    expect(after.length(), const Duration(minutes: 30));
    expect(_dayOf(after.startDateTime), addDays(_dayOf(start), -1));
  });

  test("a note keeps its first line's indent and a last empty box", () {
    expect(noteBody(' indented\n'), ' indented');
    expect(noteBody('\n\n  words  \n\n'), 'words');
    expect(noteBody('list\n☐ '), 'list\n☐ ');
    expect(noteBody('• '), '• ');
    expect(noteBody('  \n   \n'), '');
  });

  test('the export prints no start or end that was never chosen', () {
    final at = DateTime(2026, 11, 10, 9);
    TrackerEntry entry(String id, String range, {int? end}) => TrackerEntry(
        id: id,
        trackerId: 't',
        start: at.millisecondsSinceEpoch,
        endedAt: end,
        values: {kRangeKey: range},
        lastModified: 1);
    const t = Tracker(
        id: 't', name: 'T', colorValue: 0, createdAt: 0, lastModified: 0, withTime: true, modules: [_own]);
    final rows = trackerRows(TrackerRef(tracker: t, entries: [
      entry('length', kRangeNone, end: at.add(const Duration(hours: 2)).millisecondsSinceEpoch),
      entry('end', kRangeEnd),
    ]));
    final byId = {for (final r in rows) r.entryId: r};
    expect((byId['length']!.start, byId['length']!.startKnown, byId['length']!.end, byId['length']!.durationMinutes),
        (at, true, null, 120));
    expect((byId['end']!.startKnown, byId['end']!.end), (false, at));
  });

  testWidgets('Statistics: a reading against the whole span before, a tiny change signed, large text whole',
      (tester) async {
    useTallViewport(tester, height: 6000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final p = _provider(tester);
    const weight = ModuleDef(
        id: 'kg',
        name: 'Weight of the morning',
        type: ModuleType.number,
        unit: 'kg',
        decimals: 3,
        aggregation: NumericAggregation.latest,
        primary: true);
    final t = await p.createTracker(name: 'Morning body', colorValue: 0xFF2196F3, modules: const [weight]);
    await p.addEntry(t.id, values: {'kg': 70.001}, start: addDays(noon, -1));
    await p.addEntry(t.id, values: {'kg': 70.002}, start: noon);
    await tester.pumpAndSettle();
    await goToTab(tester, kStatisticsTab);
    expect(
        tester
            .widgetList<InkText>(find.descendant(of: _key('graphCompare'), matching: find.byType(InkText)))
            .any((w) => w.data.contains('+')),
        isTrue);
    for (final scale in [1.5, 2.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      tester.view.physicalSize = const Size(360, 6000);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$scale');
    }
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  testWidgets("a chart keeps today on it however far ahead something is dated", (tester) async {
    useTallViewport(tester, height: 6000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final p = _provider(tester);
    const water = ModuleDef(id: 'ml', name: 'Amount', type: ModuleType.number, primary: true);
    final t = await p.createTracker(name: 'Water', colorValue: 0xFF2196F3, modules: const [water]);
    await p.addEntry(t.id, values: {'ml': 1.0}, start: addDays(noon, -3));
    await p.addEntry(t.id, values: {'ml': 2.0}, start: addDays(noon, 900));
    await tester.pumpAndSettle();
    await goToTab(tester, kStatisticsTab);
    final chart =
        tester.widget<SeriesChart>(find.descendant(of: _key('stats.graph'), matching: find.byType(SeriesChart)));
    expect(chart.now, greaterThanOrEqualTo(0));
    expect(chart.selected, chart.now);
  });
}
