// The keyboard stays with a field when the app is left and comes back
// (developer, 2026-11-30): the system putting it away on the way out, or once
// more on the way back, must not take the field's focus.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/shared/keyboard_restorer.dart';

import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  testWidgets('the keyboard is asked back, a late drop on the way in too', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(KeyboardRestorer(child: MaterialApp(home: Material(child: TextField(focusNode: focus)))));
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.testTextInput.log.clear();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    int asked() => tester.testTextInput.log.where((c) => c.method == 'TextInput.show').length;
    // Still reported up when first looked at, dropped half a second in.
    await tester.pump(const Duration(milliseconds: 300));
    expect(asked(), 0);
    await tester.pump(const Duration(milliseconds: 200));
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump(const Duration(milliseconds: 450));
    expect(asked(), 1);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump(const Duration(seconds: 1));
    expect(focus.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the simple Journal keeps its field when the app is left; Back still lets it go', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await goToTab(tester, kJournalTab);
    await tester.tap(_key('journalPaperTap_0'));
    await tester.pumpAndSettle();
    TextField paper() => tester.widget<TextField>(_key('journalPaper_0'));
    Future<void> keyboard(double height) async {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pumpAndSettle();
    }

    Future<void> app(AppLifecycleState state) async {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pumpAndSettle();
    }

    await keyboard(300);
    // Left: the system hides the keyboard on the way out.
    await app(AppLifecycleState.inactive);
    await keyboard(0);
    expect(paper().focusNode!.hasFocus, isTrue);
    await app(AppLifecycleState.resumed);
    expect(paper().focusNode!.hasFocus, isTrue);
    // As seen from the recent apps (emulator): still up while away, and on the
    // way back, in front already, reported, dropped, then restored.
    await keyboard(300);
    await app(AppLifecycleState.inactive);
    await app(AppLifecycleState.resumed);
    await keyboard(301);
    await keyboard(0);
    expect(paper().focusNode!.hasFocus, isTrue);
    await keyboard(300);
    // Put away by the person, a while after coming back: the field lets go.
    await tester.pump(const Duration(seconds: 2));
    await keyboard(0);
    expect(paper().focusNode!.hasFocus, isFalse);
    expect(tester.takeException(), isNull);
  });
}
