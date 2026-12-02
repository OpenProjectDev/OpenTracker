import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../models/period.dart';
import '../providers/settings_provider.dart';

const List<String> jalaliMonthNames = [
  'Farvardin',
  'Ordibehesht',
  'Khordad',
  'Tir',
  'Mordad',
  'Shahrivar',
  'Mehr',
  'Aban',
  'Azar',
  'Dey',
  'Bahman',
  'Esfand',
];

const List<String> _gregorianMonthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// "3 Shahrivar 1405" or "Sep 3, 2026" depending on [calendar].
String formatDate(DateTime d, AppCalendar calendar) {
  if (calendar == AppCalendar.jalali) {
    final j = Jalali.fromDateTime(d);
    return '${j.day} ${jalaliMonthNames[j.month - 1]} ${j.year}';
  }
  return '${_gregorianMonthNames[d.month - 1]} ${d.day}, ${d.year}';
}

/// 24-hour clock (Iran doesn't use AM/PM).
String formatTime(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

String formatDateTime(DateTime d, AppCalendar calendar) => '${formatDate(d, calendar)}  ${formatTime(d)}';

/// Minutes since midnight (0..1439) as "HH:mm".
String formatMinutesOfDay(num minutes) {
  final m = minutes.round() % 1440;
  return '${_two(m ~/ 60)}:${_two(m % 60)}';
}

/// A length of time as "7h 30m" / "45m" / "2d 3h".
String formatSpan(Duration d) {
  if (d.isNegative) d = Duration.zero;
  if (d.inMinutes < 1) return '${d.inSeconds}s';
  if (d.inHours < 1) return '${d.inMinutes}m';
  if (d.inDays >= 1) return '${d.inDays}d ${d.inHours % 24}h';
  final m = d.inMinutes % 60;
  return m == 0 ? '${d.inHours}h' : '${d.inHours}h ${m}m';
}

/// Widget-side access to the user's calendar choice (rebuilds on change).
extension CalendarContext on BuildContext {
  AppCalendar get calendar => watch<SettingsProvider>().calendar;

  String fmtDate(DateTime d) => formatDate(d, calendar);
  String fmtDateTime(DateTime d) => formatDateTime(d, calendar);
}

/// Picks a date in the user's calendar (a Jalali grid or the stock Gregorian
/// picker). Returns midnight of the chosen day, or null if cancelled.
Future<DateTime?> pickDate(BuildContext context, {DateTime? initial}) async {
  final start = initial ?? DateTime.now();
  final calendar = context.read<SettingsProvider>().calendar;
  if (calendar == AppCalendar.gregorian) {
    return showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
  }
  return showDialog<DateTime>(
    context: context,
    builder: (_) => _JalaliDatePickerDialog(initial: start),
  );
}

/// Date then time (24-hour), in the user's calendar. Null if either is cancelled.
Future<DateTime?> pickDateTime(BuildContext context, {DateTime? initial}) async {
  final start = initial ?? DateTime.now();
  final date = await pickDate(context, initial: start);
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(start),
    builder: (ctx, child) => MediaQuery(
      data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

/// Time-of-day only, as minutes since midnight.
Future<int?> pickTimeOfDay(BuildContext context, {int? initialMinutes}) async {
  final m = initialMinutes ?? 0;
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: m ~/ 60 % 24, minute: m % 60),
    builder: (ctx, child) => MediaQuery(
      data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );
  return t == null ? null : t.hour * 60 + t.minute;
}

class _JalaliDatePickerDialog extends StatefulWidget {
  const _JalaliDatePickerDialog({required this.initial});

  final DateTime initial;

  @override
  State<_JalaliDatePickerDialog> createState() => _JalaliDatePickerDialogState();
}

class _JalaliDatePickerDialogState extends State<_JalaliDatePickerDialog> {
  late int _year;
  late int _month;
  late int _selectedDay;
  late final Jalali _initial;

  @override
  void initState() {
    super.initState();
    _initial = Jalali.fromDateTime(widget.initial);
    _year = _initial.year;
    _month = _initial.month;
    _selectedDay = _initial.day;
  }

  void _shiftMonth(int delta) {
    setState(() {
      final index = _year * 12 + (_month - 1) + delta;
      _year = index ~/ 12;
      _month = index % 12 + 1;
      final max = Jalali(_year, _month, 1).monthLength;
      if (_selectedDay > max) _selectedDay = max;
    });
  }

  @override
  Widget build(BuildContext context) {
    final first = Jalali(_year, _month, 1);
    final length = first.monthLength;
    // Jalali weekDay: 1 = Saturday ... 7 = Friday, so it is already the leading-blank count + 1.
    final leading = first.weekDay - 1;
    const weekdayHeads = ['Sa', 'Su', 'Mo', 'Tu', 'We', 'Th', 'Fr'];

    return AlertDialog(
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _shiftMonth(-1)),
                Text('${jalaliMonthNames[_month - 1]} $_year', style: Theme.of(context).textTheme.titleMedium),
                IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _shiftMonth(1)),
              ],
            ),
            Row(
              children: [
                for (final h in weekdayHeads)
                  Expanded(child: Center(child: Text(h, style: Theme.of(context).textTheme.labelSmall))),
              ],
            ),
            const SizedBox(height: 4),
            for (var row = 0; row < 6; row++)
              Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(child: _dayCell(row * 7 + col - leading + 1, length)),
                ],
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(context, Jalali(_year, _month, _selectedDay).toDateTime()),
          child: const Text('OK'),
        ),
      ],
    );
  }

  Widget _dayCell(int day, int monthLength) {
    if (day < 1 || day > monthLength) return const SizedBox(height: 36);
    final selected = day == _selectedDay;
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: () => setState(() => _selectedDay = day),
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: selected
            ? BoxDecoration(color: Theme.of(context).colorScheme.primary, shape: BoxShape.circle)
            : null,
        child: Text(
          '$day',
          style: TextStyle(color: selected ? Theme.of(context).colorScheme.onPrimary : null),
        ),
      ),
    );
  }
}
