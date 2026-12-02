// A regression guard (audit 2026-11-10): in the entry sheet a titled Yes/No sits beside its title
// tile (NamedChoice) with no check that its pills still fit, unlike a
// single Choice, which falls back to a dropdown. The title tile is a
// non-flexible child of a Row: it never wraps, and takes what it wants.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/main.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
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

  testWidgets('a Yes/No with a long title on a 360 dp phone', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = FakeTrackerRepository();
    await repo.upsertTracker(const Tracker(
      id: 'v',
      name: 'Vitamins',
      colorValue: 0xFF2196F3,
      createdAt: 0,
      lastModified: 0,
      modules: [ModuleDef(id: 'y', name: 'Took my vitamins with breakfast', type: ModuleType.yesNo)],
    ));
    SharedPreferences.setMockInitialValues({'settings.locale': 'en'});
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
        ChangeNotifierProvider(create: (_) => TrackersProvider(repository: repo)..load()),
      ],
      child: const OpenTrackerApp(branding: false),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mainAdd')));
    await tester.pumpAndSettle();
    // One tracker: the chooser still shows (developer, 2026-11-14).
    await tester.tap(find.byKey(const ValueKey('chooseTracker_v')));
    await tester.pumpAndSettle();
    final errors = <String>[];
    Object? e;
    while ((e = tester.takeException()) != null) {
      errors.add('$e'.split('\n').first);
    }
    final pills = find.byKey(const ValueKey('yesNo_y'));
    expect(pills, findsOneWidget);
    final paragraphs = [
      for (final el in find.descendant(of: pills, matching: find.byType(RichText)).evaluate())
        el.renderObject! as RenderParagraph,
    ];
    final report = [
      for (final p in paragraphs)
        '"${p.text.toPlainText()}" ${p.size.width.toStringAsFixed(1)} wide of '
            '${p.getMaxIntrinsicWidth(double.infinity).toStringAsFixed(1)}, lines>1: ${p.size.height > p.preferredLineHeight * 1.5}',
    ];
    // ignore: avoid_print
    print('pills ${tester.getSize(pills)}; $report; errors: $errors');
    expect(errors, isEmpty);
    for (final p in paragraphs) {
      expect(p.size.width + .5, greaterThanOrEqualTo(p.getMaxIntrinsicWidth(double.infinity)),
          reason: '"${p.text.toPlainText()}" does not fit on one line');
    }
  });
}
