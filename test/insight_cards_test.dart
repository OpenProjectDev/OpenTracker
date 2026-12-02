// Every insight kind draws on the new cards, with entries and with none, in
// English and in Persian, without an exception or a "—" placeholder.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_bottom_bar.dart';
import 'package:opentracker/insights/engine.dart';
import 'package:opentracker/insights/insight_def.dart';
import 'package:opentracker/insights/insight_widgets.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:provider/provider.dart';

import 'support/test_app.dart';

const _modules = [
  ModuleDef(id: 'd', name: 'Duration', type: ModuleType.duration),
  ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number, unit: 'kg'),
  ModuleDef(id: 'c', name: 'Where', type: ModuleType.choice, choices: [ChoiceOption('Home'), ChoiceOption('Away')]),
  ModuleDef(id: 'y', name: 'Paid', type: ModuleType.yesNo),
];

final _tracker = Tracker(
  id: 't',
  name: 'Test',
  colorValue: 0xFF2196F3,
  createdAt: 1,
  modules: _modules,
  lastModified: 1,
);

List<InsightDef> get _defs => [
      for (final k in InsightKind.values)
        InsightDef(
          id: k.name,
          kind: k,
          title: k.name,
          sourceKind: switch (k) {
            InsightKind.total || InsightKind.trend || InsightKind.change || InsightKind.timeOfDay => SourceKind.field,
            InsightKind.lastValue => SourceKind.field,
            _ => SourceKind.count,
          },
          sourceFieldId: switch (k) {
            InsightKind.total || InsightKind.trend || InsightKind.change || InsightKind.timeOfDay => 'kg',
            InsightKind.lastValue => 'kg',
            InsightKind.distinct => 'c',
            InsightKind.ratio => 'y',
            _ => null,
          },
          groupFieldId: k == InsightKind.groupTotal ? 'c' : null,
        ),
    ];

List<EntryView> _views() {
  final now = DateTime.now();
  return [
    for (var i = 0; i < 10; i++)
      EntryView(
        id: 'e$i',
        start: now.subtract(Duration(days: i, hours: 2)),
        end: now.subtract(Duration(days: i, hours: 1)),
        fields: {'kg': 70.0 - i / 2, 'c': i.isEven ? 'Home' : 'Away', 'y': i % 3 == 0},
      ),
  ];
}

Future<void> _show(WidgetTester tester, List<EntryView> views, String locale) async {
  useTallViewport(tester, height: 8000);
  await tester.pumpWidget(testApp());
  await tester.pumpAndSettle();
  final settings = tester.element(find.byType(MainPage, skipOffstage: false)).read<SettingsProvider>();
  if (locale == 'fa') {
    await settings.setLocale(const Locale('fa'));
    await tester.pumpAndSettle();
  }
  tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(
        builder: (_) => Scaffold(
          body: ListView(children: [InsightPanel(defs: _defs, views: views, tracker: _tracker)]),
        ),
      ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUp(navTrail.clear);

  for (final locale in ['en', 'fa']) {
    testWidgets('every kind draws with entries, in $locale', (tester) async {
      await _show(tester, _views(), locale);
      expect(tester.takeException(), isNull);
      expect(find.text('—'), findsNothing);
      expect(find.byType(InsightCard), findsNWidgets(InsightKind.values.length));
    });

    testWidgets('every kind draws with no entries, in $locale', (tester) async {
      await _show(tester, const [], locale);
      expect(tester.takeException(), isNull);
      expect(find.text('—'), findsNothing);
    });
  }
}
