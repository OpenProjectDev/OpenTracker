// A message stays whole for its time and fades quickly at the very end
// (developer, 2026-12-02); the time it shows is the same.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/shared/ui/app_notice.dart';

void main() {
  testWidgets('whole until its last moments, a quick fade, gone at 6.5 s', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(builder: (c) {
        context = c;
        return const SizedBox();
      })),
    ));
    showAppNotice(context, 'Saved');
    await tester.pump();
    double opacity() => tester.widget<FadeTransition>(find.ancestor(of: find.text('Saved'), matching: find.byType(FadeTransition)).first).opacity.value;

    expect(kNoticeDuration, const Duration(milliseconds: 6500));
    expect(opacity(), 1);
    await tester.pump(const Duration(milliseconds: 3000));
    expect(opacity(), 1, reason: 'not dimming half way');
    await tester.pump(const Duration(milliseconds: 3000)); // 6.0 s
    expect(opacity(), 1, reason: 'still whole half a second before its end');
    await tester.pump(const Duration(milliseconds: 275)); // 6.275 s: halfway into the fade
    expect(opacity(), inExclusiveRange(.05, .95));
    await tester.pump(const Duration(milliseconds: 250)); // past 6.5 s
    await tester.pump();
    expect(find.text('Saved'), findsNothing);
  });
}
