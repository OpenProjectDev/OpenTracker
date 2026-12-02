// Round 35 (developer, 2026-11-18): a tracker's name stops at the longest that
// fits beside the widest date and time (measured with the app's real fonts);
// the ghost chips; a note field that follows the language being typed.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/main.dart';
import 'package:opentracker/pages/tracker/edit_tracker_page.dart';
import 'package:opentracker/pages/tracker/entry_row.dart';
import 'package:opentracker/shared/ui/entry_fields.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Future<void> _load(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File(f).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  setUpAll(() async {
    const m = 'assets/fonts/manrope';
    const d = 'assets/fonts/digits';
    await _load('Manrope', [for (final w in [300, 400, 500, 600, 700, 800]) '$m/Manrope-$w.ttf']);
    await _load('ManropeNum', [for (final w in [200, 300, 400, 500, 600, 700]) '$d/ManropeNum-$w.ttf']);
    await _load('VazirNum', [for (final w in [200, 300, 400, 500, 600, 700]) '$d/VazirNum-$w.ttf']);
    await _load('Shabnam', [
      'assets/fonts/shabnam/Shabnam-Light.ttf',
      'assets/fonts/shabnam/Shabnam-Medium.ttf',
      'assets/fonts/shabnam/Shabnam-Bold.ttf',
    ]);
  });

  Future<BuildContext> pump(WidgetTester tester, double width, String locale) async {
    tester.view.physicalSize = Size(width * 3, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'settings.locale': locale});
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
        ChangeNotifierProvider(create: (_) => TrackersProvider(repository: FakeTrackerRepository())..load()),
      ],
      child: const OpenTrackerApp(branding: false),
    ));
    await tester.pumpAndSettle();
    return tester.element(find.byType(MainPage));
  }

  // How many characters of typical names fit, per screen width.
  for (final (name, locale) in [
    ('Blood pressure and the pulse after a long walk', 'en'),
    ('WWWWWWWWWWWWWWWWWWWWWWWW', 'en'),
    ('فشار خون و ضربان قلب بعد از پیاده روی طولانی', 'fa'),
  ]) {
    testWidgets('limits for "${name.substring(0, 8)}" in $locale', (tester) async {
      final fits = <double, int>{};
      for (final width in [320.0, 360.0, 384.0, 412.0]) {
        final context = await pump(tester, width, locale);
        var n = 0;
        while (n < name.length && trackerNameFits(context, name.substring(0, n + 1))) {
          n++;
        }
        fits[width] = n;
      }
      // ignore: avoid_print
      print('$locale ${name.substring(0, 8)}: $fits');
      expect(fits[320]!, lessThanOrEqualTo(fits[412]!));
    });
  }

  testWidgets('the name field stops at the longest name that fits; deleting and shorter names are free', (tester) async {
    final context = await pump(tester, 360, 'en');
    showTrackerEditor(context, existing: null);
    await tester.pumpAndSettle();
    await tester.enterText(_key('trackerName'), 'Blood pressure and the pulse after a long walk');
    await tester.pump();
    final typed = tester.widget<TextField>(_key('trackerName')).controller!.text;
    expect(typed.length, lessThan(20));
    expect(typed.length, greaterThan(8));
    expect(trackerNameFits(tester.element(_key('trackerName')), typed), isTrue);
    expect(trackerNameFits(tester.element(_key('trackerName')), '$typed${typed[0]}'), isFalse, reason: 'one more would not fit');
    // Nothing more can be added; a deletion goes through.
    await tester.enterText(_key('trackerName'), '${typed}WW');
    await tester.pump();
    expect(tester.widget<TextField>(_key('trackerName')).controller!.text, typed);
    await tester.enterText(_key('trackerName'), typed.substring(0, typed.length - 1));
    await tester.pump();
    expect(tester.widget<TextField>(_key('trackerName')).controller!.text.length, typed.length - 1);
  });

  group('typing a note', () {
    test('the line the caret is on says the direction; none yet says nothing', () {
      const text = 'سلام\nhello\n\n۱۲';
      TextSelection at(int i) => TextSelection.collapsed(offset: i);
      expect(LanguageOfLine.of(text, at(2)), TextDirection.rtl);
      expect(LanguageOfLine.of(text, at(6)), TextDirection.ltr);
      expect(LanguageOfLine.of(text, at(11)), isNull, reason: 'an empty line');
      expect(LanguageOfLine.of('', at(0)), isNull);
    });

    testWidgets('the field follows the language being typed, and a new line keeps it', (tester) async {
      final controller = TextEditingController();
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.ltr,
          child: Scaffold(body: MultiLineField(controller: controller, hint: 'Note', fieldKey: const ValueKey('f'), followLanguage: true)),
        ),
      ));
      TextField field() => tester.widget<TextField>(find.byKey(const ValueKey('f')));
      expect(field().textDirection, TextDirection.ltr, reason: 'nothing typed: the app');
      await tester.enterText(find.byKey(const ValueKey('f')), 'سلام');
      await tester.pump();
      expect(field().textDirection, TextDirection.rtl);
      expect(field().textAlign, TextAlign.start);
      await tester.enterText(find.byKey(const ValueKey('f')), 'سلام\n');
      await tester.pump();
      expect(field().textDirection, TextDirection.rtl, reason: 'a fresh line keeps the one before');
      await tester.enterText(find.byKey(const ValueKey('f')), 'سلام\nhello');
      await tester.pump();
      expect(field().textDirection, TextDirection.ltr, reason: 'the first letter sets it');
    });
  });
}
