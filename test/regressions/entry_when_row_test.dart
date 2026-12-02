// A regression guard (2026-11-17): the entry sheet's date and time sat in one
// row beside the Note chip and overflowed at 360 dp and under (the time's
// colon took the row's room and squeezed the date, which was a little wider
// as one plain chip). The row now measures: side by side when the date fits
// whole, else the time under the date; the Note chip has its own row since
// 2026-11-18. With the app's real fonts (the test
// font is an em a glyph), in English and Persian, every date order.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_bottom_bar.dart' show navTrail;
import 'package:opentracker/main.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/pages/tracker/entry_sheet.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/timer_outline.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_tracker_repository.dart';
import '../support/test_app.dart';

Future<void> _load(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File(f).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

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
  setUp(navTrail.clear);

  for (final locale in ['en', 'fa']) {
    for (final width in [320.0, 360.0, 384.0]) {
      testWidgets('$locale at $width dp: date, time and Note fit, or the time goes under the date', (tester) async {
        TimerOutline.loops = false;
        tester.view.physicalSize = Size(width * 3, 2400);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({'settings.locale': locale});
        final repo = FakeTrackerRepository();
        await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
            ChangeNotifierProvider(create: (_) => TrackersProvider(repository: repo)..load()),
          ],
          child: const OpenTrackerApp(branding: false),
        ));
        await tester.pumpAndSettle();
        final provider = tester.element(find.byType(MainPage)).read<TrackersProvider>();
        final t = await provider.createTracker(
          name: 'Blood pressure',
          colorValue: 0xFF2196F3,
          withTime: true,
          modules: const [ModuleDef(id: 'n', name: 'Systolic', type: ModuleType.number, unit: 'mmHg')],
        );
        showEntrySheet(tester.element(find.byType(MainPage)), trackerId: t.id);
        await tester.pumpAndSettle();

        final date = tester.getRect(find.byKey(const ValueKey('entryDate')));
        final time = tester.getRect(find.byKey(const ValueKey('entryTime')));
        final note = tester.getRect(find.byKey(const ValueKey('noteChip')));
        // Nothing past the screen's sides, nothing on top of anything.
        for (final r in [date, time, note]) {
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(width + .5));
        }
        expect(date.overlaps(time), isFalse);
        expect(date.overlaps(note), isFalse);
        // The date's text sits whole in its chip.
        final text = find.descendant(of: find.byKey(const ValueKey('entryDate')), matching: find.byType(RichText)).last;
        final box = tester.getRect(text);
        expect(box.left, greaterThanOrEqualTo(date.left));
        expect(box.right, lessThanOrEqualTo(date.right + .5));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
