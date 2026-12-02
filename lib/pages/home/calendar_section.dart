// The calendar pinned over Home's list (developer, 2026-11-10: "like the
// collapsible calendar OpenFinances has in History"): a month in the person's calendar, a
// day with nothing greyed out (OpenFinances's HistoryCalendar), folded to the
// day's week at first, the whole month from the band under it (a tap on it
// switches; open, a tap anywhere else folds it, and a drag of the page under it
// opens or folds it live, [CalendarPull]). Every day can be picked. The ring
// stands on the app's day ([appDay]), which every page shares.
//
// Months are browsed as OpenFinances browses its periods (developer,
// 2026-11-10): its period bar over the calendar, the arrows a month back or
// on, the month's name opening the list of months. Days to come are open too
// (developer, 2026-12-01): the arrows go on [kMonthsAhead] months, the list to
// three past this one or to the last with something. Going to a month picks its
// latest day with something (else its last day, or a coming month's first);
// this month, today.

import 'package:flutter/gestures.dart' show VelocityTracker;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../aggregation/tracker_ref.dart';
import '../../app/app_bottom_bar.dart' show homeIconPointer;
import '../../app/app_day.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/period.dart';
import '../../providers/settings_provider.dart';
import '../../shared/calendar_text.dart';
import '../../shared/digits.dart';
import '../../shared/ui/fold_section.dart';
import '../../shared/ui/history_calendar.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/keep_in_view.dart';
import '../../shared/ui/period_picker.dart';
import '../../shared/ui/segmented_pills.dart';
import '../../shared/ui/surfaces.dart';
import '../../shared/ui/tap_outside.dart';
import '../tracker/sheet_parts.dart' show showTrackerSheet;

/// How far on the months go.
const int kMonthsAhead = 120;

/// The month [count] months after the one starting on [start], by [monthOf].
DateTime monthsOn(DateTime start, int count, (DateTime, DateTime) Function(DateTime) monthOf) {
  var at = start;
  for (var i = 0; i < count; i++) {
    at = monthOf(at).$2;
  }
  return at;
}

/// A hand on one calendar's fold: whether its month is open, and the grab of
/// a drag from outside it (the page under it, [CalendarPull]).
class DayCalendarController {
  /// Whether the month is open: the page under it doesn't scroll while it is,
  /// so the swipe that folds it doesn't also take the page down (developer,
  /// 2026-11-17).
  final ValueNotifier<bool> open = ValueNotifier(false);

  /// The fold as a hand holds it, live.
  final CalendarFold fold = CalendarFold();

  /// The mounted calendar.
  _DayCalendarState? _state;

  /// Folds the month to its week.
  void close() => _state?._setWhole(false);

  /// The grab begins: the fold stands where it is.
  void grab() => _state?._grab();

  /// The finger has gone [dy] down since the grab (up is negative): the month
  /// opens or folds with it.
  void move(double dy) => _state?._move(dy);

  /// The finger lets go at [velocity] (down is positive): the fold snaps to the
  /// month or the week, never left half way.
  void release(double velocity) => _state?._release(velocity);
}

/// Home's calendar.
final DayCalendarController homeCalendar = DayCalendarController();

/// A drag on the page under a calendar moves its fold with the finger, live
/// (developer, 2026-11-18): pulled down at the top it opens the month; while
/// the month is open a drag up only folds it, the page staying put. Let go, it
/// snaps to the month or the week. A drag that goes more sideways than up or
/// down is not one (the Journal's pages turn that way).
class CalendarPull extends StatefulWidget {
  const CalendarPull({super.key, required this.controller, required this.scroll, required this.child});

  final DayCalendarController controller;

  /// The page's own scroll position, to know whether it is at its top.
  final ScrollController? Function() scroll;
  final Widget child;

  @override
  State<CalendarPull> createState() => _CalendarPullState();
}

class _CalendarPullState extends State<CalendarPull> {
  // One finger's drag on the page.
  int? _pointer;
  double _dx = 0, _dy = 0;
  bool _driving = false, _openAtDown = false, _topAtDown = false;
  VelocityTracker? _velocity;

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    _pointer = e.pointer;
    _dx = 0;
    _dy = 0;
    _driving = false;
    _openAtDown = widget.controller.open.value;
    final c = widget.scroll();
    _topAtDown = c == null || !c.hasClients || c.offset <= c.position.minScrollExtent + .5;
    _velocity = VelocityTracker.withKind(e.kind)..addPosition(e.timeStamp, e.position);
  }

  void _moved(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    _dx += e.delta.dx;
    _dy += e.delta.dy;
    _velocity?.addPosition(e.timeStamp, e.position);
    if (!_driving) {
      // Open: up folds it. Folded and at the top: down opens it.
      final engage = _dy.abs() > _dx.abs() && (_openAtDown ? _dy < -6 : (_topAtDown && _dy > 6));
      if (!engage) return;
      _driving = true;
      widget.controller.grab();
    }
    widget.controller.move(_dy);
  }

  void _end(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_driving) {
      _driving = false;
      widget.controller.release(_velocity?.getVelocity().pixelsPerSecond.dy ?? 0);
    }
    _velocity = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: _down,
        onPointerMove: _moved,
        onPointerUp: _end,
        onPointerCancel: _end,
        child: widget.child,
      );
}

/// The box's sides beside the calendar (developer, 2026-11-11: "reduce the
/// horizontal paddings around the calendar"; they were 18, as the band).
const double _kFrame = 8;

/// The calendar's own padding inside the box, the same all round once the
/// room under the weeks it keeps for today's glow is counted (was 14).
const double _kInner = 10;

/// Home's calendar: a day with no entry is greyed.
class HomeCalendar extends StatefulWidget {
  const HomeCalendar({super.key, this.trackerId});

  /// Only this tracker's entries mark the days (null: every tracker's).
  final String? trackerId;

  @override
  State<HomeCalendar> createState() => _HomeCalendarState();
}

class _HomeCalendarState extends State<HomeCalendar> {
  /// The days with an entry, kept until the entries change ([_sig] tells).
  Object? _sig;
  Set<DateTime> _days = const {};

  @override
  Widget build(BuildContext context) {
    final refs = [
      for (final r in allTrackerRefs(context))
        if (widget.trackerId == null || r.id == widget.trackerId) r,
    ];
    // Every entry's day: worked out again only when the entries or the
    // trackers change (audit 2026-11-18: it was most of a scroll frame).
    final sig = Object.hashAll([
      widget.trackerId,
      for (final r in refs) Object.hash(identityHashCode(r.tracker), identityHashCode(r.entries)),
    ]);
    if (sig != _sig) {
      _sig = sig;
      _days = {
        for (final r in refs)
          for (final e in r.entries) e.day(onEnd: r.tracker.wholeOnEndDay),
      };
    }
    return DayCalendar(
      key: const ValueKey('home.calendar'),
      tab: 0,
      controller: homeCalendar,
      days: _days,
    );
  }
}

/// The month bar, the calendar and the band: one box.
class DayCalendar extends StatefulWidget {
  const DayCalendar({
    super.key,
    required this.tab,
    required this.controller,
    required this.days,
  });

  /// The bar tab it is on: it follows the app's day while that tab shows.
  final int tab;
  final DayCalendarController controller;

  /// The days with something on them; the others are greyed.
  final Set<DateTime> days;

  @override
  State<DayCalendar> createState() => _DayCalendarState();
}

class _DayCalendarState extends State<DayCalendar> {
  /// The whole month, else the day's week (developer, 2026-11-10: folded to
  /// begin with).
  bool _whole = false;

  double _startOpen = 0;

  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
  }

  void _setWhole(bool open) {
    setState(() => _whole = open);
    widget.controller.open.value = open;
  }

  void _grab() {
    _startOpen = _whole ? 1 : 0;
    widget.controller.fold.open = _startOpen;
  }

  void _move(double dy) {
    final fold = widget.controller.fold;
    fold.open = (_startOpen + dy / fold.range).clamp(0.0, 1.0);
  }

  void _release(double velocity) {
    final now = widget.controller.fold.open ?? _startOpen;
    // Flicked, or past the middle: to that side.
    final target = velocity > 300 ? true : (velocity < -300 ? false : now > .5);
    widget.controller.fold.open = null;
    _setWhole(target);
  }

  @override
  void dispose() {
    if (widget.controller._state == this) {
      widget.controller._state = null;
      widget.controller.open.value = false;
      widget.controller.fold.open = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppDayBuilder(tab: widget.tab, builder: _box);

  Widget _box(BuildContext context, DateTime? chosen) {
    final l = AppLocalizations.of(context)!;
    final calendar = context.select<SettingsProvider, AppCalendar>((s) => s.calendar);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    (DateTime, DateTime) monthOf(DateTime d) =>
        calendarPeriodBounds(date: d, unit: PeriodUnit.month, length: 1, customAnchor: d);
    // The month shown is the app's day's; the ring stands on that day.
    final day = chosen;
    final (from, end) = monthOf(chosen ?? today);
    final to = addDays(end, -1);
    final thisMonth = monthOf(today).$1;

    final days = widget.days;
    final marked = {
      for (final d in days)
        if (!d.isBefore(from) && !d.isAfter(to)) d,
    };

    // From the first month with something (or the one shown, picked on another
    // page) to this one.
    final firstDay =
        days.where((d) => !d.isAfter(today)).fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);
    var firstMonth = firstDay == null ? thisMonth : monthOf(firstDay).$1;
    if (from.isBefore(firstMonth)) firstMonth = from;
    // The list's last month, and the arrows'.
    var listEnd = monthsOn(thisMonth, 3, monthOf);
    for (final d in [from, if (days.isNotEmpty) days.reduce((a, b) => a.isAfter(b) ? a : b)]) {
      final month = monthOf(d).$1;
      if (month.isAfter(listEnd)) listEnd = month;
    }
    final canNext = from.isBefore(monthsOn(thisMonth, kMonthsAhead, monthOf));
    final fa = isFaUi(context);

    // To the month holding [d]: its latest day with something, else its last
    // (a coming month's first); this month, today.
    void goTo(DateTime d) {
      final (start, stop) = monthOf(d);
      if (start == thisMonth) {
        backToToday();
        return;
      }
      final last = addDays(stop, -1);
      final here = days.where((k) => !k.isBefore(start) && !k.isAfter(last)).toList()..sort();
      setAppDay(here.isNotEmpty ? here.last : (start.isAfter(today) ? start : last));
    }

    Future<void> openList() async {
      final months = <DateTime>[];
      for (var m = listEnd; !m.isBefore(firstMonth); m = monthOf(addDays(m, -1)).$1) {
        months.add(m);
      }
      await showTrackerSheet<void>(
          context, MonthList(months: months, shown: from, calendar: calendar, onPick: goTo));
    }

    return Padding(
      padding: EdgeInsets.zero,
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The month bar, the calendar and the band: one box.
            Padding(
              padding: EdgeInsets.zero,
              // Opened to the whole month: the month comes into view once it
              // has unfolded (developer, 2026-11-11: what appears comes
              // into view).
              child: KeepShown(
                trigger: _whole ? true : null,
                delay: kSectionAnim,
                child: TapOutside(
                enabled: _whole,
                // The Home icon steps Home back, the calendar last.
                except: widget.tab == 0 ? (pointer) => pointer == homeIconPointer : null,
                onTapOutside: () => _setWhole(false),
                // Each part paints its own tone, no box under them all: the
                // arrowheads cut in the bar and the band show the section's
                // tone through them (developer, 2026-11-16).
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PeriodPicker(
                          key: const ValueKey('calendarMonth'),
                          label: monthWithYear(from, calendar, fa),
                          labelDirection: uiTextDirection(fa),
                          canPrev: from.isAfter(firstMonth),
                          canNext: canNext,
                          onPrev: () => goTo(addDays(from, -1)),
                          onNext: () => goTo(end),
                          onOpenList: openList,
                          prevTooltip: l.prevMonth,
                          nextTooltip: l.nextMonth,
                          color: context.raised,
                          radius: BorderRadius.zero,
                        ),
                        // The box's sides beside the calendar, their tone
                        // reaching under the bar's and the band's edges so
                        // no seam shows where they meet.
                        CustomPaint(
                          painter: _Bleed(context.raised),
                          child: Container(
                          key: const ValueKey('calendarFrame'),
                          margin: const EdgeInsets.symmetric(horizontal: _kFrame),
                          decoration: BoxDecoration(
                            color: context.surfaceHere,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: HistoryCalendar(
                            padding: const EdgeInsets.fromLTRB(
                                _kInner, _kInner, _kInner, _kInner - HistoryCalendar.glow),
                            // The whole month: a swipe goes a month on or
                            // back, as the arrows do.
                            onSwipe: (step) {
                              if (step < 0 && from.isAfter(firstMonth)) goTo(addDays(from, -1));
                              if (step > 0 && canNext) goTo(end);
                            },
                            from: from,
                            to: to,
                            values: {for (final d in marked) d: 1},
                            pickable: marked,
                            tapEmpty: true,
                            showHandle: false,
                            selected: day,
                            // The framed day tapped: back to today; another:
                            // every page goes to it.
                            onPick: (d) {
                              if (d == day || DateUtils.isSameDay(d, DateTime.now())) {
                                backToToday();
                              } else {
                                appDay.value = d;
                              }
                            },
                            fold: widget.controller.fold,
                            whole: _whole,
                            onToggle: () => _setWhole(!_whole),
                            calendar: calendar,
                            faDigits: faDigitsFor(isFaUi(context)),
                            backdrop: context.surfaceHere,
                            // A day with entries: its edge colored, as the day off's.
                            marked: marked,
                          ),
                        ),
                        ),
                        // The month or the week: the box's bottom band with
                        // its arrowhead (developer, 2026-11-11: "increase the
                        // bottom line and add a chevron back"; 2026-11-16: a
                        // cut, not an icon).
                        CalendarHandle(
                          key: const ValueKey('calendarBand'),
                          open: !_whole,
                          onTap: () => _setWhole(!_whole),
                          onGrab: _grab,
                          onMove: _move,
                          onRelease: _release,
                          color: context.raised,
                        ),
                      ],
                    ),
                ),
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The box's tone behind the calendar's frame, one unit past its own top
/// and bottom: drawn before the band, under the bar's last unit (both its
/// tone there), so the parts meet with no seam however they fall on the
/// screen's pixels.
class _Bleed extends CustomPainter {
  const _Bleed(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Rect.fromLTRB(0, -1, size.width, size.height + 1), Paint()..color = color);

  @override
  bool shouldRepaint(_Bleed old) => old.color != color;
}

/// The months to go to, the latest first (OpenFinances's range list): the one
/// shown tinted; a tap goes there and closes the list.
class MonthList extends StatelessWidget {
  const MonthList({super.key, required this.months, required this.shown, required this.calendar, required this.onPick});

  final List<DateTime> months;
  final DateTime shown;
  final AppCalendar calendar;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final fa = isFaUi(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkText(
          l.pickMonth,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        for (final (i, m) in months.indexed) ...[
          if (i > 0) const SizedBox(height: 8),
          GestureDetector(
            key: ValueKey('month_${m.year}_${m.month}_${m.day}'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              onPick(m);
              Navigator.of(context).pop();
            },
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: m == shown ? SegmentedPills.selectedColor(scheme, context.raised) : context.raised,
                borderRadius: BorderRadius.circular(12),
              ),
              child: InkText(
                monthWithYear(m, calendar, fa),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
