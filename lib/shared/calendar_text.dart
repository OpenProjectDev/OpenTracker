import 'package:flutter/widgets.dart';
import 'package:shamsi_date/shamsi_date.dart' as s;

import 'package:opentracker/models/period.dart';
import 'package:opentracker/shared/digits.dart';

/// Date wording for both calendars in both languages. The calendar decides
/// the dates (Jalali or Gregorian); the app language decides the words; the
/// digit setting alone decides the digits. (Before, Jalali always meant
/// Persian text and digits, so an English UI on the Jalali calendar showed
/// Persian.)

bool isFaUi(BuildContext context) {
  // Whoever asks (to write digits, mostly) follows the digit choice too.
  DigitsScope.watch(context);
  return Localizations.localeOf(context).languageCode == 'fa';
}

/// [text]'s digits as the digit setting writes them ([faDigitsFor]; [fa],
/// the UI language, has no say).
String uiDigits(String text, bool fa) =>
    faDigitsFor(fa) ? toFaDigits(text) : text;

const _jalaliFa = [
  'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور', //
  'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند',
];
const _jalaliEn = [
  'Farvardin', 'Ordibehesht', 'Khordad', 'Tir', 'Mordad', 'Shahrivar', //
  'Mehr', 'Aban', 'Azar', 'Dey', 'Bahman', 'Esfand',
];
const _gregorianFa = [
  'ژانویه', 'فوریه', 'مارس', 'آوریل', 'مه', 'ژوئن', //
  'ژوئیه', 'اوت', 'سپتامبر', 'اکتبر', 'نوامبر', 'دسامبر',
];
const _gregorianEn = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

// Indexed by DateTime.weekday - 1 (Monday first).
const _weekdayFa = [
  'دوشنبه',
  'سه‌شنبه',
  'چهارشنبه',
  'پنجشنبه',
  'جمعه',
  'شنبه',
  'یکشنبه',
];
const _weekdayEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdayFullEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _weekdayLetterFa = ['د', 'س', 'چ', 'پ', 'ج', 'ش', 'ی'];
const _weekdayLetterEn = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// Day of month, month name and year of [d] in [cal].
({int day, String month, int year}) _parts(
  DateTime d,
  AppCalendar cal,
  bool fa,
) {
  if (cal == AppCalendar.jalali) {
    final j = s.Jalali.fromDateTime(d);
    return (
      day: j.day,
      month: (fa ? _jalaliFa : _jalaliEn)[j.month - 1],
      year: j.year,
    );
  }
  return (
    day: d.day,
    month: (fa ? _gregorianFa : _gregorianEn)[d.month - 1],
    year: d.year,
  );
}

/// A date's day and month in words: the day first, unless the order chosen
/// puts the month first (M/D/Y). Y/M/D is for numbers only: in words the year
/// stays last, as OpenFinances has it (developer, 2026-11-29).
String _dayMonth(({int day, String month, int year}) p) =>
    appDateOrder == DateOrder.mdy ? '${p.month} ${p.day}' : '${p.day} ${p.month}';

/// A whole date in words: the year last.
String _whole(({int day, String month, int year}) p) => '${_dayMonth(p)} ${p.year}';

/// "Sat 25 Mehr" / «شنبه ۲۵ مهر».
String dayTitle(DateTime d, AppCalendar cal, bool fa) {
  final p = _parts(d, cal, fa);
  final wd = (fa ? _weekdayFa : _weekdayEn)[d.weekday - 1];
  return uiDigits('$wd ${_dayMonth(p)}', fa);
}

/// The weekday in full: "Saturday" / «شنبه».
String weekdayName(DateTime d, bool fa) => (fa ? _weekdayFa : _weekdayFullEn)[d.weekday - 1];

/// The weekday where the full one doesn't fit: "Sat" (Persian has no shorter
/// name: «شنبه»).
String weekdayShortName(DateTime d, bool fa) => (fa ? _weekdayFa : _weekdayEn)[d.weekday - 1];

/// Every weekday in full, Monday first (as [DateTime.weekday] - 1).
List<String> weekdayNames(bool fa) => fa ? _weekdayFa : _weekdayFullEn;

/// "25 Mehr" / «۲۵ مهر» ([dayTitle] without its weekday, where a row is
/// short of room).
String dayShort(DateTime d, AppCalendar cal, bool fa) {
  return uiDigits(_dayMonth(_parts(d, cal, fa)), fa);
}

/// "25 Mehr 1405" / «۲۵ مهر ۱۴۰۵».
String dayWithYear(DateTime d, AppCalendar cal, bool fa) =>
    uiDigits(_whole(_parts(d, cal, fa)), fa);

/// A date's pieces in the order chosen ([appDateOrder]), all numbers: the
/// day, the month and the year, each with whether it keeps its own width
/// (the day, the year) or takes what's left (the month): the Now box's date
/// as a cut chip (developer, 2026-11-10: the month's name didn't fit there,
/// one letter a line).
List<(String, bool)> dayWithYearParts(DateTime d, AppCalendar cal, bool fa) {
  final (dd, mm, yy) = switch (cal) {
    AppCalendar.jalali => () {
        final j = s.Jalali.fromDateTime(d);
        return (j.day, j.month, j.year);
      }(),
    AppCalendar.gregorian => (d.day, d.month, d.year),
  };
  // Day and month two digits each: 08, not 8 (developer, 2026-11-14).
  final day = (uiDigits('$dd'.padLeft(2, '0'), fa), true);
  final month = (uiDigits('$mm'.padLeft(2, '0'), fa), false);
  final year = (uiDigits('$yy', fa), true);
  return switch (appDateOrder) {
    DateOrder.ymd => [year, month, day],
    DateOrder.mdy => [month, day, year],
    DateOrder.dmy => [day, month, year],
  };
}

/// "Aban 1405" / «آبان ۱۴۰۵»: the month holding [d] in [cal].
String monthWithYear(DateTime d, AppCalendar cal, bool fa) {
  final p = _parts(d, cal, fa);
  return uiDigits('${p.month} ${p.year}', fa);
}

/// "1 Mehr 1405 – 30 Mehr 1405".
String rangeText(DateTime start, DateTime end, AppCalendar cal, bool fa) {
  final a = _parts(start, cal, fa);
  final b = _parts(end, cal, fa);
  // The year once when both ends share it (shorter: the picker's bar is one
  // line high; the owner, 2026-10-28), on the end it reads from.
  final String from, to;
  if (a.year != b.year) {
    from = _whole(a);
    to = _whole(b);
  } else {
    from = _dayMonth(a);
    to = _whole(b);
  }
  return uiDigits('$from – $to', fa);
}

/// The months' names in [cal], in the UI language.
List<String> monthNames(AppCalendar cal, bool fa) => cal == AppCalendar.jalali
    ? (fa ? _jalaliFa : _jalaliEn)
    : (fa ? _gregorianFa : _gregorianEn);

/// One-letter weekday headers in calendar order: Saturday first for
/// Jalali, Monday first for Gregorian.
List<String> weekdayLetters(AppCalendar cal, bool fa) {
  final letters = fa ? _weekdayLetterFa : _weekdayLetterEn;
  // Monday-first table; Jalali weeks start on Saturday (index 5).
  final start = cal == AppCalendar.jalali ? 5 : 0;
  return [for (var i = 0; i < 7; i++) letters[(start + i) % 7]];
}

/// Text direction for date text in the UI language.
TextDirection uiTextDirection(bool fa) =>
    fa ? TextDirection.rtl : TextDirection.ltr;
