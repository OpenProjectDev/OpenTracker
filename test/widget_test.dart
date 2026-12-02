import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';

import 'support/sheet_helpers.dart';
import 'support/test_app.dart';

void main() {
  testWidgets('a tracker with a Number module, made in Database, logs from the Home + button', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await createTracker(tester, 'Water', modules: [('Number', 'Amount')]);
    expect(find.text('Water'), findsOneWidget);

    // A number has to come from the person: Home's "+" opens the entry
    // sheet (one tracker, so no choice first).
    await goToTab(tester, kHomeTab);
    await tapAdd(tester);
    expect(saveEntry, findsOneWidget);
    await tester.enterText(fieldWithHint('Amount'), '250');
    await tester.pump();
    await tester.tap(saveEntry);
    await tester.pumpAndSettle();

    expect(saveEntry, findsNothing);
    final provider = tester.element(find.byType(MainPage)).read<TrackersProvider>();
    expect(provider.entriesFor(provider.trackers.single.id).single.values.values.single, 250.0);
    expect(tester.takeException(), isNull);
  });
}
