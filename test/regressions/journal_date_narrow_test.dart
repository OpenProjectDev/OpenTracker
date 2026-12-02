// The simple Journal's date on a narrow phone, with the app's real fonts. Its
// own file: text widths are kept once measured, so an earlier test's, taken
// with the test font, would stand in for these.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/shared/digits.dart' show DateOrder;
import 'package:opentracker/pages/journal/simple_journal.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:provider/provider.dart';

import '../support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  testWidgets('the date stays one row, whole, on a narrow phone, whatever the text size', (tester) async {
    await tester.runAsync(() async {
      Future<void> load(String family, List<String> files) async {
        final loader = FontLoader(family);
        for (final f in files) {
          loader.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
        }
        await loader.load();
      }

      await load('Manrope', [for (final w in [400, 600, 700, 800]) 'assets/fonts/manrope/Manrope-$w.ttf']);
      await load('ManropeNum', [for (final w in [400, 600, 700]) 'assets/fonts/digits/ManropeNum-$w.ttf']);
      await load('VazirNum', [for (final w in [400, 600, 700]) 'assets/fonts/digits/VazirNum-$w.ttf']);
      await load('Shabnam', ['assets/fonts/shabnam/Shabnam-Medium.ttf', 'assets/fonts/shabnam/Shabnam-Bold.ttf']);
    });
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await goToTab(tester, kJournalTab);
    final settings = tester.element(find.byType(MainPage)).read<SettingsProvider>();
    for (final lang in ['en', 'fa']) {
      for (final calendar in AppCalendar.values) {
        await settings.setLocale(Locale(lang));
        await settings.setCalendar(calendar);
        for (final scale in [1.0, 2.0]) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          // The longest month names, Ordibehesht and September, on each day of
          // a week.
          for (var d = 0; d < 7; d++) {
            appDay.value = calendar == AppCalendar.jalali ? DateTime(2026, 4, 22 + d) : DateTime(2026, 9, 22 + d);
            await tester.pumpAndSettle();
            final why = '$lang ${calendar.name} $scale ${appDay.value}';
            expect(tester.takeException(), isNull, reason: why);
            final box = tester.getRect(find.byType(SimpleJournalDate));
            for (final k in ['journalDayWheel', 'journalMonthWheel']) {
              final r = tester.getRect(_key(k));
              expect(r.left, greaterThanOrEqualTo(box.left - .5), reason: why);
              expect(r.right, lessThanOrEqualTo(box.right + .5), reason: why);
              // Its words fit it: nothing cut.
              final words = tester.renderObject<RenderParagraph>(
                  find.descendant(of: _key(k), matching: find.byType(RichText)).first);
              expect(words.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(r.width + .5), reason: why);
            }
            // One row, the two clear of each other.
            final day = tester.getRect(_key('journalDayWheel')), month = tester.getRect(_key('journalMonthWheel'));
            expect(day.top, month.top, reason: why);
            expect(day.overlaps(month), isFalse, reason: why);
            // Side by side, a space apart, whichever way the page reads.
            final gap = day.left < month.left ? month.left - day.right : day.left - month.right;
            expect(gap, closeTo(4, .5), reason: why);
          }
        }
      }
    }
    // The weekday in full where it fits, short where it doesn't (English with
    // Jalali's long month names on a narrow phone).
    await settings.setLocale(const Locale('en'));
    await settings.setCalendar(AppCalendar.jalali);
    appDay.value = DateTime(2026, 4, 22);
    for (final (width, day) in [(320.0, 'Wed 02'), (412.0, 'Wednesday 02')]) {
      tester.view.physicalSize = Size(width, 700);
      await tester.pumpAndSettle();
      expect(find.descendant(of: _key('journalDayWheel'), matching: find.text(day)), findsOneWidget, reason: '$width');
    }
    // M/D/Y: the month first, the day a space after it.
    await settings.setDateOrder(DateOrder.mdy);
    await tester.pumpAndSettle();
    final day = tester.getRect(_key('journalDayWheel')), month = tester.getRect(_key('journalMonthWheel'));
    expect(day.left - month.right, closeTo(4, .5));
    expect(day.right, lessThanOrEqualTo(412));
    expect(tester.takeException(), isNull);
  });
}
