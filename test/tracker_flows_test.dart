import 'package:opentracker/shared/ui/day_wheel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart' show kRangeKey, kRangeNone;
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

Future<void> _openPage(WidgetTester tester, Tracker t) async {
  await openTrackerLog(tester, t.id);
}

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  testWidgets('time tracking: the page\'s timer starts and stops, and starting another closes the previous one',
      (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final provider = _provider(tester);

    final tracker = await provider.createTracker(
      name: 'Time',
      colorValue: 0xFF3B82F6,
      modules: const [
        ModuleDef(id: 'dur', name: 'Duration', type: ModuleType.duration),
        ModuleDef(
            id: 'act', name: 'Activity', type: ModuleType.choice, choices: [ChoiceOption('Work'), ChoiceOption('Gaming')]),
      ],
    );
    await tester.pumpAndSettle();
    expect(provider.runningEntryFor(tracker.id), isNull);

    await provider.startTimer(tracker.id);
    await tester.pump();
    expect(provider.runningEntryFor(tracker.id), isNotNull);

    // One call switches: the first session is closed, a Work one starts.
    await provider.startTimer(tracker.id, values: const {
      'act': ['Work'],
    });
    await tester.pump();
    final entries = provider.entriesFor(tracker.id);
    expect(entries.length, 2);
    expect(entries.first.endedAt, isNotNull);
    expect(entries.first.running, isFalse);
    expect(provider.runningEntryFor(tracker.id)!.picks('act'), ['Work']);

    await provider.stopTimer(tracker.id);
    await tester.pump();
    expect(provider.runningEntryFor(tracker.id), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a typed length sets the end', (tester) async {
    useTallViewport(tester, height: 2000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final provider = _provider(tester);

    final tracker = await provider.createTracker(
      name: 'Sleep',
      colorValue: 0xFF8B5CF6,
      modules: const [
        ModuleDef(id: 'dur', name: 'Sleep', type: ModuleType.duration, wholeOnEndDay: true),
        ModuleDef(id: 'q', name: 'Quality', type: ModuleType.number),
      ],
    );
    await tester.pumpAndSettle();

    // Logging from the tracker's page (its Start would start the timer).
    await _openPage(tester, tracker);
    await tapAdd(tester);

    await setLength(tester, hours: 7, minutes: 30);
    await tester.enterText(_key('number_q'), '82');
    await tester.pump();
    await tester.tap(_key('saveEntry'));
    await tester.pumpAndSettle();

    final saved = provider.entriesFor(tracker.id).single;
    expect(saved.length(), const Duration(hours: 7, minutes: 30));
    expect(saved.running, isFalse);
    // A length alone: marked as one with no start or end chosen.
    expect(saved.values, {'q': 82.0, kRangeKey: kRangeNone});
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing a running entry leaves it running until an end is given', (tester) async {
    useTallViewport(tester, height: 6000); // the history is below the tracker page's insights
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final provider = _provider(tester);
    final tracker = await provider.createTracker(
      name: 'Nap',
      colorValue: 0xFF8B5CF6,
      modules: const [
        ModuleDef(id: 'dur', name: 'Duration', type: ModuleType.duration, noteEnabled: true),
      ],
    );
    await provider.startTimer(tracker.id);
    await tester.pump();

    // Home's running entry has its controls.
    expect(find.byKey(ValueKey('stop_${tracker.id}')), findsOneWidget);
    await openTrackerLog(tester, tracker.id, settle: false); // a clock ticks: no settling
    // Its row shows its length so far; a tap opens it in the sheet.
    await tester.tap(find.byKey(const ValueKey('entryLength')).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // The length is on wheels, standing on how long it has run.
    expect(tester.widget<DayWheel>(_key('lengthHours')).value, 0);
    expect(_key('lengthMinutes'), findsOneWidget);
    await tester.enterText(_key('note_dur'), 'Sofa');
    await tester.pump();
    await tester.tap(_key('saveEntry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final e = provider.entriesFor(tracker.id).single;
    expect(e.running, isTrue);
    expect(e.endedAt, isNull);
    expect(e.values[noteKey('dur')], 'Sofa');
    expect(provider.runningEntryFor(tracker.id), isNotNull);
  });
}
