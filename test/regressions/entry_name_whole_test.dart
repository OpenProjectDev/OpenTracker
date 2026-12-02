// A regression guard (2026-11-11): an entry tile's date became a cut chip
// of its numbers, a little wider than the text it was, and «Masturbatio|n»
// broke mid-word beside it on the S25 (384 dp). A name that can't sit whole
// beside the date takes the row, the date under it; a short one keeps the
// row. With the app's real fonts (the test font is an em a glyph).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/main.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/entry_row.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/timer_outline.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_tracker_repository.dart';

Future<void> _load(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final bytes = File(f).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

Tracker _tracker(String id, String name, {bool withTime = false}) => Tracker(
      id: id,
      name: name,
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      withTime: withTime,
      modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
    );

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

  for (final locale in ['fa', 'en']) {
    testWidgets('$locale at 384 dp: every tracker name whole; a short one beside its date', (tester) async {
      TimerOutline.loops = false;
      tester.view.physicalSize = const Size(1440, 3600);
      tester.view.devicePixelRatio = 3.75;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({'settings.locale': locale});
      final repo = FakeTrackerRepository();
      final trackers = [
        _tracker('m', 'Masturbation and other habits'),
        _tracker('t', 'Time tracking of all the work', withTime: true),
        _tracker('w', 'Water', withTime: true),
      ];
      final now = DateTime.now();
      for (final (i, t) in trackers.indexed) {
        await repo.upsertTracker(t);
        final at = now.subtract(Duration(minutes: 5 + i)).millisecondsSinceEpoch;
        await repo.addEntry(TrackerEntry(id: 'e$i', trackerId: t.id, start: at, values: const {}, lastModified: at, createdAt: at));
      }
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
          ChangeNotifierProvider(create: (_) => TrackersProvider(repository: repo)..load()),
        ],
        child: const OpenTrackerApp(branding: false),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final latest = find.byKey(const ValueKey('homeEntries'));
      for (final t in trackers) {
        final tile = find.ancestor(of: find.descendant(of: latest, matching: find.text(t.name)), matching: find.byType(EntryRow)).first;
        final name = tester.renderObject<RenderParagraph>(
            find.descendant(of: find.descendant(of: tile, matching: find.text(t.name)), matching: find.byType(RichText)).first);
        expect(name.size.width + .5, greaterThanOrEqualTo(name.getMaxIntrinsicWidth(double.infinity)),
            reason: '"${t.name}" is whole on one line');
        final chip = tester.getRect(find.descendant(of: tile, matching: find.byType(TrackerTitle)));
        final when = tester.getRect(find.descendant(of: tile, matching: find.byKey(const ValueKey('entryWhen'))));
        if (t.name == 'Water') {
          expect(when.top, lessThan(chip.bottom), reason: 'a short name keeps its date beside it');
        } else {
          expect(when.top, greaterThan(chip.bottom), reason: '"${t.name}" takes the row, its date under it');
        }
      }
      expect(tester.takeException(), isNull);
    });
  }
}
