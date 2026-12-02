import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/l10n/generated/app_localizations.dart';
import 'package:opentracker/shared/ui/icon_picker_page.dart';
import 'package:opentracker/shared/ui/uicons.g.dart';

/// A page with one button that opens the picker (from [initial]) and keeps
/// what it resolves to in [picked].
Widget _host(void Function(String?) picked, {String? initial}) => MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => picked(await showIconPicker(context, initial: initial)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('the picker opens on All, searches by name, and gives the picked name back', (tester) async {
    String? picked = 'unset';
    await tester.pumpWidget(_host((v) => picked = v));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Pick an icon'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Fitness'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('iconPicker.search')), 'dumbbell');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('icon.dumbbell-fitness')), findsOneWidget);
    // Only what matches is left.
    expect(find.byKey(const ValueKey('icon.utensils')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('icon.dumbbell-fitness')));
    await tester.pumpAndSettle();
    expect(picked, 'dumbbell-fitness');
    expect(find.text('Pick an icon'), findsNothing);
  });

  testWidgets('a group tab picks too, and the close square gives nothing back', (tester) async {
    String? picked = 'unset';
    await tester.pumpWidget(_host((v) => picked = v, initial: 'heart-rate'));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fitness'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('icon.dumbbell-fitness')));
    await tester.pumpAndSettle();
    expect(picked, 'dumbbell-fitness');

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('iconPicker.close')));
    await tester.pumpAndSettle();
    expect(picked, isNull);
  });

  testWidgets('TrackerIcon draws a saved name at its size and color, and nothing for an unknown one', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TrackerIcon('heart', size: 30, color: Color(0xFF123456)),
          TrackerIcon('no-such-icon', size: 30),
          TrackerIcon(null, size: 30),
        ],
      ),
    ));

    final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
    expect(icons, hasLength(1));
    expect(icons.single.icon, kUIconsSolid['heart']);
    expect(icons.single.icon!.fontFamily, 'UIconsSR');
    expect(icons.single.size, 30);
    expect(icons.single.color, const Color(0xFF123456));
    expect(trackerIconData('heart'), kUIconsSolid['heart']);
    expect(trackerIconData('no-such-icon'), isNull);
    // An unknown name keeps the icon's room.
    expect(tester.getSize(find.byType(TrackerIcon).at(1)), const Size(30, 30));
  });
}
