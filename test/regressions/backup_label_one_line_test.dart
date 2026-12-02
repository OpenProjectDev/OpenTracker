// The Android backup row's words fit one line at the developer's phone width
// (developer, 2026-12-01), measured with the app's real fonts.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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
  testWidgets('"Allow Android to back up my data" is one line at 384 dp', (tester) async {
    await _load('Manrope', [for (final w in [300, 400, 500, 600, 700, 800]) 'assets/fonts/manrope/Manrope-$w.ttf']);
    // The digits font's name too: it leads the font list, and under a test a
    // family not loaded draws every letter an em wide.
    await _load('ManropeNum', [for (final w in [300, 400, 500, 600, 700, 800]) 'assets/fonts/manrope/Manrope-$w.ttf']);
    tester.view.physicalSize = const Size(1440, 3120);
    tester.view.devicePixelRatio = 3.75;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await goToTab(tester, kSettingsTab);
    await tester.ensureVisible(find.text('Data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Data'));
    await tester.pumpAndSettle();
    final f = find.text('Allow Android to back up my data');
    expect(tester.getSize(f).height, lessThan(26));
    expect(tester.takeException(), isNull);
  });
}
