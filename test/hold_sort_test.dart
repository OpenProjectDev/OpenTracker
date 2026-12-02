// Lists sorted by holding a row and moving it, no handles (developer,
// 2026-11-11), with a tutorial that shows how until the person has sorted
// once by hand.

import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/shared/ui/hold_sort.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<String> items;

  Widget app(SettingsProvider settings) => ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => HoldSortList(
                itemCount: items.length,
                keyOf: (i) => ValueKey('row_${items[i]}'),
                onReorder: (from, to) => setState(() => items.insert(to, items.removeAt(from))),
                itemBuilder: (context, i) => SizedBox(height: 50, child: Text(items[i])),
              ),
            ),
          ),
        ),
      );

  setUp(() {
    items = ['A', 'B', 'C'];
    HoldSortList.hints = true;
  });
  tearDown(() => HoldSortList.hints = false);

  testWidgets('the tutorial: the first row held, traded with the second and back; once sorted by hand, never again',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider();
    await settings.load();
    await tester.pumpWidget(app(settings));
    final a = find.byKey(const ValueKey('row_A'));
    final b = find.byKey(const ValueKey('row_B'));
    final aTop = tester.getTopLeft(a).dy, bTop = tester.getTopLeft(b).dy;

    // It waits for the page to settle, then plays: halfway, the two rows
    // have traded places (on screen only).
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(HoldSortList.hintLength * .55);
    final shownA = tester.getRect(find.descendant(of: a, matching: find.text('A')));
    final shownB = tester.getRect(find.descendant(of: b, matching: find.text('B')));
    expect(shownA.top, greaterThan(bTop - 2));
    expect(shownB.top, lessThan(aTop + 2));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('A')).top, closeTo(aTop, .5), reason: 'back where it was');
    expect(items, ['A', 'B', 'C'], reason: 'the tutorial moves nothing');

    // Held, then moved down past B: sorted, and learned.
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(items, ['B', 'A', 'C']);
    expect(settings.scrollLearned(HoldSortList.lesson), isTrue);

    // A list built again doesn't play it.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(settings));
    final bTop2 = tester.getTopLeft(find.byKey(const ValueKey('row_B'))).dy;
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(HoldSortList.hintLength * .55);
    expect(tester.getRect(find.text('B')).top, closeTo(bTop2, .5));
    await tester.pumpAndSettle();
  });

  testWidgets('a quick tap or swipe is not a hold: nothing moves', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider();
    await settings.load();
    await settings.markScrollLearned(HoldSortList.lesson);
    await tester.pumpWidget(app(settings));
    await tester.drag(find.text('A'), const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(items, ['A', 'B', 'C']);
  });
}
