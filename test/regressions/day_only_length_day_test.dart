// A regression guard (audit 2026-11-10), from when this went wrong: on a tracker that records only the day, a typed length ends
// at the picked day's "now" and starts that long before. When the length is
// longer than the time of day the sheet carries (now's hour and minute),
// the entry starts on the day before, and its moment (its start) files it
// there: the person picked one day, the log, calendar, statistics and goals
// put it on another. Shown with 24 h so it holds at any hour; any length
// longer than the clock's time of day does the same (8 h of sleep logged
// at 07:00 on a tracker that splits by day, the default).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/pages/tracker/entry_sheet.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';

import '../support/test_app.dart';

void main() {
  testWidgets('a length added to a picked day lands on the day before', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(MainPage));
    final provider = ctx.read<TrackersProvider>();
    final t = await provider.createTracker(
      name: 'Study',
      colorValue: 0xFF2196F3,
      modules: const [ModuleDef(id: 'd', name: '', type: ModuleType.duration)],
    );
    await tester.pumpAndSettle();
    final now = DateTime.now();
    final picked = DateTime(now.year, now.month, now.day - 3);
    showEntrySheet(ctx, trackerId: t.id, day: picked);
    await tester.pumpAndSettle();
    await setLength(tester, hours: 24);
    await tester.tap(find.byKey(const ValueKey('saveEntry')));
    await tester.pumpAndSettle();
    final e = provider.entriesFor(t.id).single;
    final m = e.moment(onEnd: t.wholeOnEndDay);
    // ignore: avoid_print
    print('picked $picked; start ${e.startDateTime}; end ${e.endedAtDateTime}; filed on $m');
    expect(DateUtils.isSameDay(m, picked), isTrue, reason: 'filed on the day picked');
  });
}
