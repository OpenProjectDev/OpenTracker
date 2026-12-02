// Numbers are in English digits until Persian ones are picked in Settings,
// whatever the language (developer, 2026-12-01). The choice used to show only
// in Persian, and English forced English digits.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/shared/digits.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_app.dart';

void main() {
  testWidgets('English digits in both languages until picked; the pick holds in both', (tester) async {
    useTallViewport(tester);
    final app = testApp();
    SharedPreferences.setMockInitialValues({'settings.locale': 'fa'});
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    final settings = tester.element(find.byType(MainPage)).read<SettingsProvider>();
    expect(settings.digitStyle, DigitStyle.english, reason: 'Persian alone changes no digits');

    await settings.setLocale(const Locale('en'));
    await goToTab(tester, kSettingsTab);
    // Personalization starts closed.
    await tester.tap(find.text('Personalization'));
    await tester.pumpAndSettle();
    final pills = find.byKey(const ValueKey('settings.digits'));
    expect(pills, findsOneWidget, reason: 'shown in English too');

    await tester.tap(find.descendant(of: pills, matching: find.text('۱۲۳')));
    await tester.pumpAndSettle();
    expect(settings.digitStyle, DigitStyle.persian);

    for (final code in ['fa', 'en']) {
      await settings.setLocale(Locale(code));
      await tester.pumpAndSettle();
      expect(settings.digitStyle, DigitStyle.persian, reason: code);
    }
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('settings.digits'), 'persian');

    await tester.tap(find.descendant(of: pills, matching: find.text('123')));
    await tester.pumpAndSettle();
    expect(settings.digitStyle, DigitStyle.english);
    expect(tester.takeException(), isNull);
  });
}
