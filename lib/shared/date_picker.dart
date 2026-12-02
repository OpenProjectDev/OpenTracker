import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart' as s;

import 'package:opentracker/models/period.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/shared/digits.dart';
import 'package:opentracker/shared/ui/date_picker_dialog.dart';

/// Shows the date picker in the user's calendar (Jalali or Gregorian).
/// Returns a local date at midnight, or null if dismissed.
Future<DateTime?> pickDateForCalendar({
  required BuildContext context,
  required DateTime initial,
  required AppCalendar calendar,
}) => showAppDatePicker(context: context, initial: initial, calendar: calendar);

/// Picks a date from an add/edit sheet. A field being written in gets the
/// keyboard back when the picker closes (keyboard_keeper.dart). (In
/// OpenFinances this lives in entry_fields.dart; here, so the sheets' fields
/// and the picker don't import each other.)
Future<DateTime?> pickSheetDate(BuildContext context, DateTime initial) => pickDateForCalendar(
      context: context,
      initial: initial,
      calendar: context.read<SettingsProvider>().calendar,
    );

/// A date in numbers in [calendar], yyyy/MM/dd unless another order is chosen
/// ([appDateOrder]); Persian digits when [fa] (the UI language).
String formatDateForCalendar(
  DateTime dt,
  AppCalendar calendar, {
  required bool fa,
}) {
  final int year, month, day;
  if (calendar == AppCalendar.jalali) {
    final j = s.Jalali.fromDateTime(dt);
    (year, month, day) = (j.year, j.month, j.day);
  } else {
    (year, month, day) = (dt.year, dt.month, dt.day);
  }
  final m = month.toString().padLeft(2, '0');
  final d = day.toString().padLeft(2, '0');
  final text = switch (appDateOrder) {
    DateOrder.dmy => '$d/$m/$year',
    DateOrder.mdy => '$m/$d/$year',
    DateOrder.ymd => '$year/$m/$d',
  };
  return faDigitsFor(fa) ? toFaDigits(text) : text;
}

/// Same day next month in the user's calendar, clamped to the month's
/// length (e.g. Jalali 6/31 → 7/30, Jan 31 → Feb 28).
DateTime addOneMonthForCalendar(DateTime dt, AppCalendar calendar) {
  if (calendar == AppCalendar.jalali) {
    final j = s.Jalali.fromDateTime(dt);
    final y = j.month == 12 ? j.year + 1 : j.year;
    final m = j.month == 12 ? 1 : j.month + 1;
    final len = s.Jalali(y, m, 1).monthLength;
    return s.Jalali(y, m, j.day > len ? len : j.day).toDateTime();
  }
  final y = dt.month == 12 ? dt.year + 1 : dt.year;
  final m = dt.month == 12 ? 1 : dt.month + 1;
  final len = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, dt.day > len ? len : dt.day);
}
