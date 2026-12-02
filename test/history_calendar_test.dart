// The calendar ported from OpenFinances (lib/shared/ui/history_calendar.dart):
// a period's weeks in the heatmap's tones, letters over them in the
// calendar's order, a tap on a day with entries picks it (framed), and the
// handle folds it to the picked day's week and opens it again.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/l10n/generated/app_localizations.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/shared/calendar_text.dart';
import 'package:opentracker/shared/ui/history_calendar.dart';
import 'package:shamsi_date/shamsi_date.dart' as s;

/// Holds what the page would: the day picked and whole / week.
class _Host extends StatefulWidget {
  const _Host({
    required this.from,
    required this.to,
    required this.values,
    this.calendar = AppCalendar.gregorian,
    this.faDigits = false,
    this.whole = true,
    this.selected,
  });

  final DateTime from, to;
  final Map<DateTime, int> values;
  final AppCalendar calendar;
  final bool faDigits, whole;
  final DateTime? selected;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late bool whole = widget.whole;
  late DateTime? selected = widget.selected;
  final picks = <DateTime>[];

  /// A day picked from elsewhere (the page, not a tap here).
  void select(DateTime d) => setState(() => selected = d);

  @override
  Widget build(BuildContext context) => Center(
        child: SizedBox(
          width: 360,
          child: HistoryCalendar(
            from: widget.from,
            to: widget.to,
            values: widget.values,
            pickable: {
              for (final e in widget.values.entries)
                if (e.value > 0) e.key,
            },
            selected: selected,
            onPick: (d) => setState(() {
              picks.add(d);
              selected = d;
            }),
            whole: whole,
            onToggle: () => setState(() => whole = !whole),
            calendar: widget.calendar,
            faDigits: widget.faDigits,
          ),
        ),
      );
}

Widget _app(Widget child, {String lang = 'en'}) => MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

// November 2026: the 1st a Sunday, so six Monday-first weeks.
final _from = DateTime(2026, 11, 1), _to = DateTime(2026, 11, 30);
final _values = {
  DateTime(2026, 11, 3): 1,
  DateTime(2026, 11, 10): 4,
  DateTime(2026, 11, 18): 2,
  DateTime(2026, 11, 26): 8,
};

_HostState _host(WidgetTester t) => t.state<_HostState>(find.byType(_Host));

/// Where the frame stands now (days across, weeks down), or null: none
/// painted (a folded week without the picked day paints none).
Offset? _frame(WidgetTester t) {
  for (final w in t.widgetList<CustomPaint>(find.byType(CustomPaint))) {
    final p = w.painter;
    if (p is DayFramePainter) {
      final at = p.at();
      if (at != null) return at;
    }
  }
  return null;
}

void main() {
  test('heat tones: five, by share of the biggest day; none for nothing', () {
    expect(heatBucket(0, 8), 0);
    expect(heatBucket(3, 0), 0);
    expect(heatBucket(1, 8), 1); // a little still shows
    expect(heatBucket(4, 8), 2);
    expect(heatBucket(8, 8), 5);
    final light = heatBuckets(Colors.teal, Brightness.light);
    expect(light, hasLength(5));
    // Lightest (least) to darkest (most).
    for (var i = 1; i < 5; i++) {
      expect(
        HSLColor.fromColor(light[i]).lightness,
        lessThan(HSLColor.fromColor(light[i - 1]).lightness),
      );
    }
  });

  testWidgets('Gregorian: Monday-first letters, the month in its weeks', (t) async {
    await t.pumpWidget(_app(_Host(from: _from, to: _to, values: _values)));
    await t.pumpAndSettle();
    for (final l in weekdayLetters(AppCalendar.gregorian, false)) {
      expect(find.text(l), findsWidgets);
    }
    for (var d = 1; d <= 30; d++) {
      expect(find.text('$d'), findsOneWidget, reason: 'day $d');
    }
    // The 1st, a Sunday, ends the first week; the 2nd starts the next.
    final one = t.getCenter(find.text('1')), two = t.getCenter(find.text('2'));
    expect(one.dx, greaterThan(two.dx));
    expect(two.dy, greaterThan(one.dy));
    expect(find.text('31'), findsNothing);
  });

  testWidgets('a day with entries is picked and framed; an empty day is not',
      (t) async {
    await t.pumpWidget(_app(_Host(from: _from, to: _to, values: _values)));
    await t.pumpAndSettle();
    expect(_frame(t), isNull);

    await t.tap(find.text('5')); // nothing logged
    await t.pumpAndSettle();
    expect(_host(t).picks, isEmpty);

    await t.tap(find.text('10'));
    await t.pumpAndSettle();
    expect(_host(t).picks, [DateTime(2026, 11, 10)]);
    // Tuesday of the third week.
    expect(_frame(t), const Offset(1, 2));

    // The frame slides to the next day picked.
    await t.tap(find.text('26'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final mid = _frame(t)!;
    expect(mid.dy, inExclusiveRange(2, 4));
    await t.pumpAndSettle();
    expect(_frame(t), const Offset(3, 4));
  });

  testWidgets('the handle folds to the picked day\'s week and opens again',
      (t) async {
    await t.pumpWidget(_app(_Host(
      from: _from,
      to: _to,
      values: _values,
      selected: DateTime(2026, 11, 18),
    )));
    await t.pumpAndSettle();
    final l = lookupAppLocalizations(const Locale('en'));
    final wholeH = t.getSize(find.byType(HistoryCalendar)).height;
    expect(find.bySemanticsLabel(l.calendarWeek), findsOneWidget);
    expect(find.byType(PageView), findsNothing);

    await t.tap(find.byType(CalendarHandle));
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    // Part way: the weeks are moving, not cut.
    final midH = t.getSize(find.byType(HistoryCalendar)).height;
    expect(midH, lessThan(wholeH));
    await t.pumpAndSettle();

    expect(_host(t).whole, isFalse);
    expect(find.bySemanticsLabel(l.calendarFull), findsOneWidget);
    final foldedH = t.getSize(find.byType(HistoryCalendar)).height;
    expect(foldedH, lessThan(midH));
    // Seven across: one week's height is one cell (5 weeks fewer, a cell and
    // a gap each).
    final c = (360 - 6 * HistoryCalendar.gap) / 7;
    expect(wholeH - foldedH, closeTo(5 * (c + HistoryCalendar.gap), .01));
    // Folded and still: a week a page, the picked day's (the 16th to 22nd).
    expect(find.byType(PageView), findsOneWidget);
    expect(find.text('16'), findsOneWidget);
    expect(find.text('22'), findsOneWidget);
    expect(find.text('9'), findsNothing);
    expect(_frame(t), const Offset(2, 0));

    // A swipe: the next week.
    await t.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await t.pumpAndSettle();
    expect(find.text('23'), findsOneWidget);
    expect(find.text('16'), findsNothing);
    expect(_frame(t), isNull); // the picked day isn't in this week

    // Opened again: the whole month.
    await t.tap(find.byType(CalendarHandle));
    await t.pumpAndSettle();
    expect(_host(t).whole, isTrue);
    expect(find.byType(PageView), findsNothing);
    expect(t.getSize(find.byType(HistoryCalendar)).height, closeTo(wholeH, .01));
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('folded, a day picked in another week turns the page there',
      (t) async {
    await t.pumpWidget(_app(_Host(
      from: _from,
      to: _to,
      values: _values,
      whole: false,
      selected: DateTime(2026, 11, 3),
    )));
    await t.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    expect(find.text('26'), findsNothing);
    _host(t).select(DateTime(2026, 11, 26));
    await t.pumpAndSettle();
    expect(find.text('26'), findsOneWidget);
    expect(find.text('3'), findsNothing);
    expect(_frame(t), const Offset(3, 0));
  });

  testWidgets('Jalali, in Persian: Saturday first, Jalali day numbers, Persian digits',
      (t) async {
    // Aban 1405.
    final from = s.Jalali(1405, 8, 1).toDateTime();
    final to = s.Jalali(1405, 8, 30).toDateTime();
    final picked = s.Jalali(1405, 8, 1).toDateTime();
    await t.pumpWidget(_app(
      _Host(
        from: from,
        to: to,
        values: {picked: 2},
        calendar: AppCalendar.jalali,
        faDigits: true,
        selected: picked,
      ),
      lang: 'fa',
    ));
    await t.pumpAndSettle();
    expect(find.text(weekdayLetters(AppCalendar.jalali, true).first), findsWidgets);
    expect(find.text('۱'), findsOneWidget);
    expect(find.text('۳۰'), findsOneWidget);
    expect(find.text('۳۱'), findsNothing);
    expect(find.text('1'), findsNothing);
    // The 1st in its weekday's place, counted from Saturday.
    expect(_frame(t), Offset(((from.weekday + 1) % 7).toDouble(), 0));
    // Right to left: the week's first day at the right.
    // (Days 2 and 3: one of them may end a week, never both.)
    String fa(int n) => '$n'.split('').map((c) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(c)]).join();
    var d = 2;
    if (t.getCenter(find.text(fa(d))).dy != t.getCenter(find.text(fa(d + 1))).dy) d++;
    expect(
      t.getCenter(find.text(fa(d))).dx,
      greaterThan(t.getCenter(find.text(fa(d + 1))).dx),
    );
  });
}
