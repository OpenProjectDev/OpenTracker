// Typing in a sheet scrolled down, with the keyboard up, keeps the sheet
// still (2026-11-10: it jumped up and slid back on every letter, because
// KeyboardInset laid the sheet out at full height before shortening it
// above the keyboard, and the scroll position was clamped in between).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_bottom_bar.dart';
import 'package:opentracker/pages/tracker/edit_tracker_page.dart';

import 'support/sheet_helpers.dart';
import 'support/test_app.dart';

void main() {
  setUp(navTrail.clear);

  testWidgets("typing in a new module's unit, scrolled down, the sheet doesn't move", (tester) async {
    tester.view.physicalSize = const Size(384 * 3, 700 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    showTrackerEditor(tester.element(find.byType(MainPage)));
    await tester.pumpAndSettle();
    await editorTab(tester, 'Modules');
    await addModule(tester, 'Choice', 'A');
    await addModule(tester, 'Duration', 'B');
    await openAddModule(tester);
    await tester.tap(find.byKey(const ValueKey('addModule_number')));
    await tester.pumpAndSettle();
    await tester.showKeyboard(fieldWithHint('Unit').last);
    // The keyboard comes up.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
    await tester.pumpAndSettle();

    final position = tester
        .state<ScrollableState>(
            find.descendant(of: find.byType(SingleChildScrollView).last, matching: find.byType(Scrollable)).first)
        .position;
    final before = position.pixels;
    expect(before, greaterThan(0), reason: 'the sheet is scrolled down');
    var text = '';
    for (final letter in 'kg'.split('')) {
      text += letter;
      tester.testTextInput.updateEditingValue(
          TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)));
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(position.pixels, closeTo(before, .5), reason: 'after "$text", frame $frame');
      }
    }
  });
}
