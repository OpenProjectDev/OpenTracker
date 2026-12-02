// The premade trackers (developer, 2026-11-19): "New tracker" offers templates,
// a template opens the editor prefilled and nothing is created until Save;
// "Custom" is the blank editor. Templates are data, in both languages, with
// icons that exist and modules the editor accepts.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/l10n/generated/app_localizations_en.dart';
import 'package:opentracker/l10n/generated/app_localizations_fa.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker_templates.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/uicons.g.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

TrackersProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

void main() {
  test('the six, in the developer\'s order, each with a real icon, a name and a primary module in both languages', () {
    expect([for (final t in kTrackerTemplates) t.id], ['teeth', 'weight', 'workout', 'sleep', 'mood', 'water']);
    for (final l in [AppLocalizationsEn(), AppLocalizationsFa()]) {
      final names = <String>{};
      for (final t in kTrackerTemplates) {
        expect(kUIconsSolid.containsKey(t.icon), isTrue, reason: 'icon ${t.icon}');
        final d = t.draft(l);
        expect(d.name.trim(), isNotEmpty);
        expect(names.add(d.name), isTrue, reason: 'one name each');
        expect(d.modules, isNotEmpty);
        expect(d.modules.where((m) => m.primary), hasLength(1), reason: '${t.id}: one primary module');
        expect(d.modules.map((m) => m.id).toSet().length, d.modules.length);
        // Neutral (P3): nothing is judged until the person sets a target.
        expect(d.modules.any((m) => m.hasGoal || m.target != null), isFalse);
        for (final m in d.modules.where((m) => m.type == ModuleType.choice)) {
          expect(m.choices, isNotEmpty);
        }
      }
    }
  });

  test('module ids are new on every draft', () {
    final l = AppLocalizationsEn();
    final a = kTrackerTemplates.first.draft(l).modules.first.id;
    final b = kTrackerTemplates.first.draft(l).modules.first.id;
    expect(a, isNot(b));
  });

  testWidgets('"+" on an empty app opens the templates; a template opens the editor prefilled and Save creates it',
      (tester) async {
    useTallViewport(tester, height: 3000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tapAdd(tester, custom: false);
    expect(find.byKey(const ValueKey('galleryTitle')), findsOneWidget);
    for (final t in kTrackerTemplates) {
      expect(find.byKey(ValueKey('template_${t.id}')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('templateCustom')), findsOneWidget);
    // Nothing is created by closing it.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(_provider(tester).trackers, isEmpty);

    await tapAdd(tester, custom: false);
    await tester.tap(find.byKey(const ValueKey('template_sleep')));
    await tester.pumpAndSettle();
    final name = tester.widget<TextField>(find.byKey(const ValueKey('trackerName')));
    expect(name.controller!.text, 'Sleep');
    // Prefilled: Save is ready at once.
    expect(_provider(tester).trackers, isEmpty);
    await tester.tap(find.byKey(const ValueKey('saveTracker')));
    await tester.pumpAndSettle();
    final t = _provider(tester).trackers.single;
    expect(t.name, 'Sleep');
    expect(t.icon, 'moon');
    expect(t.modules.map((m) => m.type), [ModuleType.duration, ModuleType.number]);
    expect(t.primary!.type, ModuleType.duration);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a template can be changed in the editor before Save, and Custom is blank', (tester) async {
    useTallViewport(tester, height: 3000);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tapAdd(tester, custom: false);
    await tester.tap(find.byKey(const ValueKey('template_mood')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('trackerName')), 'How I feel');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('saveTracker')));
    await tester.pumpAndSettle();
    final t = _provider(tester).trackers.single;
    expect(t.name, 'How I feel');
    final level = t.modules.single;
    expect(level.choices.map((c) => c.label), ['Very low', 'Low', 'Neutral', 'High', 'Very high']);
    expect(level.choices.map((c) => c.weight), [1, 2, 3, 4, 5]);

    // Two from one template never share a module id.
    await tapAdd(tester, custom: false, pickSingle: false);
    await tester.tap(find.byKey(const ValueKey('chooserNewTracker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('template_mood')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('saveTracker')));
    await tester.pumpAndSettle();
    final all = _provider(tester).trackers;
    expect(all, hasLength(2));
    expect(all[0].modules.single.id, isNot(all[1].modules.single.id));

    await tapAdd(tester, custom: false, pickSingle: false);
    await tester.tap(find.byKey(const ValueKey('chooserNewTracker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('templateCustom')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('trackerName'))).controller!.text, isEmpty);
  });
}
