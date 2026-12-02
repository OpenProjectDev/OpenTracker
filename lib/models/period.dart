import 'package:shamsi_date/shamsi_date.dart';

/// How a tracker's per-period total and goal repeat.
enum PeriodUnit { day, week, month, custom }

/// Whether periods are fixed calendar windows (Mon-Sun, 1st-end of month) or
/// a trailing window ending "now" — a per-tracker choice, not a global one.
enum PeriodBasis { calendar, rolling }

PeriodUnit periodUnitFromName(String name) =>
    PeriodUnit.values.firstWhere((e) => e.name == name, orElse: () => PeriodUnit.week);

PeriodBasis periodBasisFromName(String name) =>
    PeriodBasis.values.firstWhere((e) => e.name == name, orElse: () => PeriodBasis.calendar);

/// Which calendar the user reads dates in. Dates are always stored as epoch
/// milliseconds, so switching is purely a display + bucketing concern (same
/// approach as OpenFinances): Jalali means Jalali month buckets and
/// Saturday-start weeks; Gregorian keeps calendar months and Monday-start weeks.
enum AppCalendar { jalali, gregorian }

/// The calendar the stats engines bucket by. Set by SettingsProvider whenever
/// the user's choice loads or changes. A process-wide value rather than a
/// parameter threaded through every stats call, because bucketing follows the
/// user's calendar everywhere by definition.
AppCalendar activeCalendar = AppCalendar.gregorian;

/// A Monday, used as a fixed global anchor so calendar week/month periods
/// line up consistently across trackers regardless of when each was created.
final DateTime calendarAnchor = DateTime(2001, 1, 1);

/// A Saturday (2000-12-30), the same role as [calendarAnchor] for Jalali's
/// Saturday-start weeks.
final DateTime saturdayAnchor = DateTime(2000, 12, 30);

/// A local midnight, made once and kept: a local DateTime asks the system for
/// the clock's offset (about 20 µs), and statistics asked for the same few
/// hundred days tens of thousands of times (audit 2026-12-01). [month] and
/// [day] may run past their ends, as in `DateTime`.
DateTime localDay(int year, int month, int day) =>
    _localDays[(year * 12 + month, day)] ??= DateTime(year, month, day);

final Map<(int, int), DateTime> _localDays = {};

/// The phone's time zone, by its offsets at two ends of a year (so daylight
/// saving coming and going isn't a change).
String _zoneNow() => '${DateTime(2026, 1, 1).timeZoneOffset} ${DateTime(2026, 7, 1).timeZoneOffset}';

String? _zone;

/// Whether the time zone changed since last asked ([zone]: the zone now, for a
/// test). The kept midnights were the old zone's: they go, and whatever was
/// worked out from them must be read again (audit 2026-12-01).
bool forgetLocalDaysIfMoved([String? zone]) {
  final now = zone ?? _zoneNow();
  final moved = _zone != null && _zone != now;
  _zone = now;
  if (moved) _localDays.clear();
  return moved;
}

DateTime dateOnly(DateTime d) => localDay(d.year, d.month, d.day);

int periodLengthInDays(PeriodUnit unit, int length) {
  switch (unit) {
    case PeriodUnit.day:
      return length;
    case PeriodUnit.week:
      return 7 * length;
    case PeriodUnit.month:
      return 30 * length; // a rolling month is 30 days
    case PeriodUnit.custom:
      return length;
  }
}

/// Calendar-basis period containing [date]. Day/week/month periods are
/// anchored to a fixed global date so "this week" means the same thing for
/// every tracker; "custom" N-day periods (the first editor's) have no natural
/// calendar anchor, so they're anchored to [customAnchor] instead (the
/// tracker's own creation date).
///
/// Days are counted on the calendar, not in 24-hour steps, so a daylight
/// saving change between the anchor and [date] can't shift a span by a day.
(DateTime start, DateTime end) calendarPeriodBounds({
  required DateTime date,
  required PeriodUnit unit,
  required int length,
  required DateTime customAnchor,
}) {
  final d = dateOnly(date);
  // [periodDays]-day spans counted from [anchor] (the span holding [d]).
  (DateTime, DateTime) daySpans(DateTime anchor, int periodDays, {bool clampToAnchor = false}) {
    final days = daysBetween(anchor, d);
    final index = clampToAnchor && days < 0 ? 0 : (days / periodDays).floor();
    final start = addDays(anchor, index * periodDays);
    return (start, addDays(start, periodDays));
  }

  switch (unit) {
    case PeriodUnit.day:
      return daySpans(calendarAnchor, length);

    case PeriodUnit.week:
      return daySpans(activeCalendar == AppCalendar.jalali ? saturdayAnchor : calendarAnchor, 7 * length);

    case PeriodUnit.month:
      if (activeCalendar == AppCalendar.jalali) return _jalaliMonthBounds(d, length);
      final anchorMonths = calendarAnchor.year * 12 + calendarAnchor.month;
      final dateMonths = d.year * 12 + d.month;
      final index = ((dateMonths - anchorMonths) / length).floor();
      final startMonths = anchorMonths + index * length;
      final start = DateTime((startMonths - 1) ~/ 12, (startMonths - 1) % 12 + 1, 1);
      final endMonths = startMonths + length;
      final end = DateTime((endMonths - 1) ~/ 12, (endMonths - 1) % 12 + 1, 1);
      return (start, end);

    case PeriodUnit.custom:
      return daySpans(dateOnly(customAnchor), length, clampToAnchor: true);
  }
}

/// Calendar days from [a] to [b], whatever the clock does in between.
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// [d] moved [days] calendar days (negative: back), at the same time of
/// day. Never `add(Duration(days: n))`: a day with a clock change is 23 or
/// 25 hours, and 24-hour steps then land on the wrong day.
DateTime addDays(DateTime d, int days) =>
    d.hour == 0 && d.minute == 0 && d.second == 0 && d.millisecond == 0 && d.microsecond == 0
        ? localDay(d.year, d.month, d.day + days)
        : DateTime(d.year, d.month, d.day + days, d.hour, d.minute, d.second, d.millisecond, d.microsecond);

/// Jalali month periods: months counted from Farvardin 1380 so `length > 1`
/// (e.g. quarterly) lines up the same way for every tracker.
(DateTime, DateTime) _jalaliMonthBounds(DateTime d, int length) {
  final j = Jalali.fromDateTime(d);
  final monthsSinceAnchor = (j.year - 1380) * 12 + (j.month - 1);
  final index = (monthsSinceAnchor / length).floor();
  final startMonths = index * length;
  final start = _jalaliMonthStart(startMonths);
  final end = _jalaliMonthStart(startMonths + length);
  return (start, end);
}

DateTime _jalaliMonthStart(int monthsSince1380) {
  final year = 1380 + (monthsSince1380 / 12).floor();
  final month = monthsSince1380 % 12 + 1; // Dart's % is never negative here
  return Jalali(year, month, 1).toDateTime();
}
