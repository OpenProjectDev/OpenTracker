// One of two settings as a two-tone chip with an angled cut (developer,
// 2026-11-14): the option not in use takes just its words' room, the one in
// use the rest; a tap switches them, the cut sliding across.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/shared/ui/dual_cut_chip.dart';

import 'support/test_app.dart';

void main() {
  testWidgets('the option in use takes the rest; a tap moves the cut across', (tester) async {
    var value = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 340,
            child: StatefulBuilder(
              builder: (context, setState) => DualCutChip(
                labels: ('Start day', 'End day'),
                value: value,
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        ),
      ),
    ));
    double widthOf(String label) =>
        tester.getSize(find.ancestor(of: find.text(label), matching: find.byType(Positioned)).first).width;
    expect(widthOf('Start day'), greaterThan(widthOf('End day')));
    final small = widthOf('End day');

    await tester.tap(find.byType(DualCutChip));
    await tester.pump();
    await tester.pump(DualCutChip.duration ~/ 2);
    // Mid-way: the cut between the two places.
    expect(widthOf('End day'), greaterThan(small));
    expect(widthOf('End day'), lessThan(340 - small));
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(widthOf('End day'), greaterThan(widthOf('Start day')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('"+" with one tracker shows the chooser, New tracker in it (developer, 2026-11-14)', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await createTracker(tester, 'Water', modules: [('Number', 'Glasses')]);
    // On Home ("+" on the trackers page makes a tracker).
    await goToTab(tester, kHomeTab);
    await tapAdd(tester, pickSingle: false);
    expect(find.byKey(const ValueKey('chooserTitle')), findsOneWidget);
    expect(find.byKey(const ValueKey('chooserNewTracker')), findsOneWidget);
  });
}
