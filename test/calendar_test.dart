import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/utils/calendar_format.dart';

void main() {
  tearDown(() => activeCalendar = AppCalendar.gregorian);

  test('Jalali weeks start on Saturday', () {
    activeCalendar = AppCalendar.jalali;
    // 2026-09-12 is a Saturday; the 16th (Wednesday) is in the same week.
    final (start, end) = calendarPeriodBounds(
      date: DateTime(2026, 9, 16),
      unit: PeriodUnit.week,
      length: 1,
      customAnchor: DateTime(2026, 1, 1),
    );
    expect(start, DateTime(2026, 9, 12));
    expect(end, DateTime(2026, 9, 19));
  });

  test('Gregorian weeks still start on Monday', () {
    final (start, _) = calendarPeriodBounds(
      date: DateTime(2026, 9, 16),
      unit: PeriodUnit.week,
      length: 1,
      customAnchor: DateTime(2026, 1, 1),
    );
    expect(start, DateTime(2026, 9, 14));
  });

  test('Jalali months bucket by Jalali month (Shahrivar 1405 = Aug 23 - Sep 22)', () {
    activeCalendar = AppCalendar.jalali;
    final (start, end) = calendarPeriodBounds(
      date: DateTime(2026, 9, 12),
      unit: PeriodUnit.month,
      length: 1,
      customAnchor: DateTime(2026, 1, 1),
    );
    expect(start, DateTime(2026, 8, 23));
    expect(end, DateTime(2026, 9, 23));
  });

  // Spans longer than one unit (developer, 2026-11-08: "3 days, 2 weeks").
  group('spans of several units', () {
    (DateTime, DateTime) bounds(DateTime d, PeriodUnit unit, int length) =>
        calendarPeriodBounds(date: d, unit: unit, length: length, customAnchor: DateTime(2026, 1, 1));

    /// The spans around [d] hold it, follow each other with no gap, and
    /// each is [days] calendar days long (not 24-hour steps).
    void tiles(DateTime d, PeriodUnit unit, int length, int days) {
      final (start, end) = bounds(d, unit, length);
      expect(!d.isBefore(start) && d.isBefore(end), isTrue, reason: '$d in $start..$end');
      expect(end, DateTime(start.year, start.month, start.day + days));
      expect(bounds(end, unit, length).$1, end, reason: 'the next span starts where this one ends');
      expect(bounds(start.subtract(const Duration(hours: 1)), unit, length).$2, start);
    }

    test('days: 3 at a time', () {
      for (var day = 1; day <= 40; day++) {
        tiles(DateTime(2026, 9, day), PeriodUnit.day, 3, 3);
      }
    });

    test('weeks: 2 at a time, Monday-start in the Gregorian calendar and Saturday-start in the Jalali', () {
      for (var day = 1; day <= 30; day++) {
        final d = DateTime(2026, 9, day);
        tiles(d, PeriodUnit.week, 2, 14);
        expect(bounds(d, PeriodUnit.week, 2).$1.weekday, DateTime.monday);
      }
      activeCalendar = AppCalendar.jalali;
      for (var day = 1; day <= 30; day++) {
        final d = DateTime(2026, 9, day);
        tiles(d, PeriodUnit.week, 2, 14);
        expect(bounds(d, PeriodUnit.week, 2).$1.weekday, DateTime.saturday);
      }
    });

    test('months: Gregorian quarters, and Jalali two-month spans', () {
      expect(bounds(DateTime(2026, 9, 16), PeriodUnit.month, 3), (DateTime(2026, 7, 1), DateTime(2026, 10, 1)));
      expect(bounds(DateTime(2026, 10, 1), PeriodUnit.month, 3), (DateTime(2026, 10, 1), DateTime(2027, 1, 1)));
      activeCalendar = AppCalendar.jalali;
      // Mordad and Shahrivar 1405: Jul 23 to Sep 23.
      expect(bounds(DateTime(2026, 9, 12), PeriodUnit.month, 2), (DateTime(2026, 7, 23), DateTime(2026, 9, 23)));
      expect(bounds(DateTime(2026, 9, 23), PeriodUnit.month, 2).$1, DateTime(2026, 9, 23));
    });
  });

  test('formatters', () {
    expect(formatDate(DateTime(2026, 9, 12), AppCalendar.jalali), '21 Shahrivar 1405');
    expect(formatDate(DateTime(2026, 9, 12), AppCalendar.gregorian), 'Sep 12, 2026');
    expect(formatSpan(const Duration(hours: 7, minutes: 30)), '7h 30m');
    expect(formatMinutesOfDay(23 * 60 + 5), '23:05');
  });
}
