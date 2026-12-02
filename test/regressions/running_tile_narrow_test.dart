// A regression guard (audit 2026-11-10): a running timer on a narrow phone, real fonts.
// The tracker's chip is Expanded beside the time, the pause square and
// Done: what's left for the name may be narrower than one of its words.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/main.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_tracker_repository.dart';

Future<void> _load(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _load('Manrope', [for (final w in [300, 400, 500, 600, 700, 800]) 'assets/fonts/manrope/Manrope-$w.ttf']);
    // Letters too: the test engine's fallback to Manrope is not certain, so
    // the primary family is given Manrope's whole cut.
    await _load('ManropeNum', [for (final w in [300, 400, 500, 600, 700, 800]) 'assets/fonts/manrope/Manrope-$w.ttf']);
  });

  for (final width in [360.0, 393.0]) {
    testWidgets('a running "Meditation" at $width dp', (tester) async {
      tester.view.physicalSize = Size(width, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = FakeTrackerRepository();
      await repo.upsertTracker(const Tracker(
        id: 'm',
        name: 'Meditation',
        colorValue: 0xFF2196F3,
        createdAt: 0,
        lastModified: 0,
        modules: [ModuleDef(id: 'd', name: '', type: ModuleType.duration)],
      ));
      final start = DateTime.now().subtract(const Duration(minutes: 75));
      await repo.addEntry(TrackerEntry(
          id: 'r', trackerId: 'm', start: start.millisecondsSinceEpoch, running: true, values: const {},
          lastModified: start.millisecondsSinceEpoch));
      SharedPreferences.setMockInitialValues({'settings.locale': 'en'});
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
          ChangeNotifierProvider(create: (_) => TrackersProvider(repository: repo)..load()),
        ],
        child: const OpenTrackerApp(branding: false),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final names = [
        for (final e in find
            .descendant(of: find.byKey(const ValueKey('entry_r')), matching: find.byType(RichText))
            .evaluate())
          if ((e.renderObject! as RenderParagraph).text.toPlainText() == 'Meditation') e.renderObject! as RenderParagraph,
      ];
      expect(names, hasLength(1));
      final p = names.single;
      final lines = (p.size.height / p.preferredLineHeight).round();
      // ignore: avoid_print
      print('$width: "Meditation" laid out in ${p.size.width.toStringAsFixed(1)} of '
          '${p.getMaxIntrinsicWidth(double.infinity).toStringAsFixed(1)}, $lines line(s)');
      expect(lines, 1, reason: 'a one-word name broken mid-word');
    });
  }
}
