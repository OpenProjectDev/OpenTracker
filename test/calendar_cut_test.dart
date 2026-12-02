// The calendar's arrows are thin chevrons with round joints, drawn, no icon
// files (developer, 2026-11-17; the arrowhead cuts of 2026-11-16 were
// dropped): the month bar's previous / next point to the start / end side in
// both reading directions, the band's points down to open the month and up
// to fold it, and the tiles take their taps. (The arrowhead cut stays the
// Duration's start / end chip's.)

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/l10n/generated/app_localizations.dart';
import 'package:opentracker/shared/ui/arrow_cut_chip.dart';
import 'package:opentracker/shared/ui/arrowhead_cut.dart';
import 'package:opentracker/shared/ui/chevron_mark.dart';
import 'package:opentracker/shared/ui/history_calendar.dart';
import 'package:opentracker/shared/ui/period_picker.dart';

Widget _app(Widget child, {String lang = 'en'}) => MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: SizedBox(width: 360, child: child))),
    );

List<ChevronMark> _marks(WidgetTester t, Finder of) =>
    t.widgetList<ChevronMark>(find.descendant(of: of, matching: find.byType(ChevronMark))).toList();

class _Handle extends StatefulWidget {
  const _Handle();
  @override
  State<_Handle> createState() => _HandleState();
}

class _HandleState extends State<_Handle> {
  bool open = true;
  @override
  Widget build(BuildContext context) =>
      CalendarHandle(open: open, onTap: () => setState(() => open = !open), color: Colors.grey);
}

void main() {
  test('the cut: a band along the arrowhead, its crook left whole', () {
    final p = arrowheadCut(tip: const Offset(50, 50), pointing: AxisDirection.right, depth: 10, span: 16, gap: 3);
    expect(p.contains(const Offset(50, 50)), isTrue, reason: 'the tip');
    expect(p.contains(const Offset(45, 54)), isTrue, reason: 'halfway down an arm');
    expect(p.contains(const Offset(45, 50)), isFalse, reason: 'inside the crook');
    expect(p.contains(const Offset(53, 50)), isFalse, reason: 'past the tip');
    final up = arrowheadCut(tip: const Offset(50, 50), pointing: AxisDirection.up, depth: 10, span: 16, gap: 3);
    expect(up.contains(const Offset(50, 50)), isTrue);
    expect(up.contains(const Offset(54, 55)), isTrue, reason: 'an arm, under the tip');
    expect(up.contains(const Offset(50, 45)), isFalse, reason: 'above the tip');
  });

  test('the tile is painted all round the cut, and nothing in it', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const size = Size(100, 40);
    // Larger than the calendar's, so whole pixels fall inside the band.
    const hole = ArrowheadHole(anchor: Alignment.center, pointing: AxisDirection.down, span: 28, depth: 18, gap: 6);
    final recorder = ui.PictureRecorder();
    const ArrowCutTilePainter(color: Colors.black, holes: [hole]).paint(Canvas(recorder), size);
    final image = await recorder.endRecording().toImage(100, 40);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    int alpha(int x, int y) => bytes.getUint8((y * 100 + x) * 4 + 3);
    // Pointing down, centered: its tip 9 under the middle, on the middle
    // line.
    expect(alpha(50, 28), 0, reason: 'the tip of the cut: a hole');
    expect(alpha(50, 18), 255, reason: 'the crook: the tile');
    expect(alpha(10, 20), 255, reason: 'the tile');
  });

  for (final lang in ['en', 'fa']) {
    testWidgets('$lang: the month bar\'s arrows are cuts pointing out, and take their taps', (t) async {
      final l = lookupAppLocalizations(Locale(lang));
      var prev = 0, next = 0, list = 0;
      Widget bar({bool canPrev = true}) => PeriodPicker(
            label: 'November 2026',
            labelDirection: TextDirection.ltr,
            canPrev: canPrev,
            canNext: true,
            onPrev: () => prev++,
            onNext: () => next++,
            onOpenList: () => list++,
            prevTooltip: l.prevMonth,
            nextTooltip: l.nextMonth,
          );
      await t.pumpWidget(_app(bar(), lang: lang));
      final rtl = lang == 'fa';
      expect(find.byType(ImageIcon), findsNothing);
      final marks = _marks(t, find.byType(PeriodPicker));
      expect(marks, hasLength(2));
      // Previous at the start, pointing there; next at the end.
      expect(marks[0].pointing, rtl ? AxisDirection.right : AxisDirection.left);
      expect(marks[1].pointing, rtl ? AxisDirection.left : AxisDirection.right);
      expect(marks.every((m) => m.color.a == 1), isTrue);
      // Thin: a stroke of a couple of units.
      expect(marks[0].stroke, lessThanOrEqualTo(2.5));

      final r = t.getRect(find.byType(PeriodPicker));
      final left = r.centerLeft + const Offset(32, 0), right = r.centerRight - const Offset(32, 0);
      await t.tapAt(left);
      await t.tapAt(right);
      await t.tap(find.text('November 2026'));
      expect((prev, next, list), (1, 1, 1));
      expect(find.bySemanticsLabel(l.prevMonth), findsOneWidget);
      expect(find.bySemanticsLabel(l.nextMonth), findsOneWidget);

      // Can't go back: the chevron faint, the tap does nothing.
      await t.pumpWidget(_app(bar(canPrev: false), lang: lang));
      expect(_marks(t, find.byType(PeriodPicker))[0].color.a, lessThan(.5));
      await t.tapAt(rtl ? right : left);
      expect(prev, 1);
    });
  }

  testWidgets('the band: a thin line with round tips; a tap switches the month and the week', (t) async {
    final l = lookupAppLocalizations(const Locale('en'));
    await t.pumpWidget(_app(const _Handle()));
    expect(find.byType(ImageIcon), findsNothing);
    expect(find.descendant(of: find.byType(CalendarHandle), matching: find.byType(LineMark)), findsOneWidget);
    expect(find.descendant(of: find.byType(CalendarHandle), matching: find.byType(ChevronMark)), findsNothing);
    expect(t.getSize(find.byType(CalendarHandle)).height, lessThanOrEqualTo(24), reason: 'a thin band');
    expect(find.bySemanticsLabel(l.calendarFull), findsOneWidget);

    await t.tap(find.byType(CalendarHandle));
    await t.pump();
    expect(t.state<_HandleState>(find.byType(_Handle)).open, isFalse);
    expect(find.bySemanticsLabel(l.calendarWeek), findsOneWidget);

    await t.tap(find.byType(CalendarHandle));
    await t.pump();
    expect(t.state<_HandleState>(find.byType(_Handle)).open, isTrue);
  });

  testWidgets('the Duration\'s start → end chip still lays out its two parts round the cut', (t) async {
    for (final lang in ['en', 'fa']) {
      await t.pumpWidget(_app(
        const ArrowCutChip(from: Text('9:00'), to: Text('10:30'), color: Colors.grey),
        lang: lang,
      ));
      final a = t.getRect(find.text('9:00')), b = t.getRect(find.text('10:30'));
      // The start on the reading's start side.
      expect(lang == 'fa' ? a.left > b.left : a.left < b.left, isTrue, reason: lang);
      expect(t.takeException(), isNull);
    }
  });
}
