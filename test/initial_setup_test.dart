// The first launch's page (developer, 2026-11-17: as OpenFinances has it):
// languages, More options, the privacy row, Continue grey until it's
// ticked, and never again once done.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/initial_setup.dart';
import 'package:opentracker/main.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Widget _app(Map<String, Object> prefs) {
  SharedPreferences.setMockInitialValues(prefs);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
      ChangeNotifierProvider(create: (_) => TrackersProvider(repository: FakeTrackerRepository())..load()),
    ],
    child: const OpenTrackerApp(branding: false, firstLaunch: true),
  );
}

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  testWidgets('the first launch shows the page, not the app; Continue waits for the privacy row', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(_app({}));
    await tester.pumpAndSettle();
    expect(_key('setupContinue'), findsOneWidget);
    expect(find.byType(MainPage), findsNothing);

    // Tapped before it's ticked: the privacy row pulses, nothing opens.
    await tester.tap(_key('setupContinue'));
    await tester.pumpAndSettle();
    expect(find.byType(MainPage), findsNothing);

    // Its name opens the policy; "Got it" ticks the row.
    await tester.tap(_key('setupPrivacyOpen'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing leaves your phone'), findsOneWidget);
    await tester.tap(_key('privacyOk'));
    await tester.pumpAndSettle();

    await tester.tap(_key('setupContinue'));
    await tester.pumpAndSettle();
    expect(find.byType(MainPage), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(kOnboardingDoneKey), isTrue);
  });

  testWidgets('a language chip puts the page in it at once, with its calendar', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(_app({}));
    await tester.pumpAndSettle();
    await tester.tap(_key('setupLanguage_fa'));
    await tester.pumpAndSettle();
    expect(find.text('ادامه'), findsOneWidget);
    expect(tester.element(_key('setupContinue')).read<SettingsProvider>().locale.languageCode, 'fa');
  });

  testWidgets('once done, the app opens straight away', (tester) async {
    useTallViewport(tester);
    await tester.pumpWidget(_app({kOnboardingDoneKey: true}));
    await tester.pumpAndSettle();
    expect(find.byType(MainPage), findsOneWidget);
    expect(_key('setupContinue'), findsNothing);
  });
}
