import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../models/module.dart';
import '../../models/tracker.dart';
import '../../providers/settings_provider.dart';
import '../../shared/calendar_text.dart';
import '../../shared/date_picker.dart';
import '../../shared/digits.dart';

/// How the tracker screens write numbers, times, lengths and values, in the
/// app's language and digits, with dates in the person's calendar.

/// [v] with no trailing ".0", one decimal at most.
String plainNumber(num v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

/// [v] as a field holds it for editing, exactly: whole numbers bare,
/// otherwise Dart's shortest form that reads back as the same number (0.25
/// stays 0.25, where [plainNumber] would show 0.3).
String exactNumber(num v) =>
    v == v.roundToDouble() && v.abs() < 1e15 ? v.round().toString() : v.toDouble().toString();

/// [v] with up to two decimals, no trailing zeros (0.25 h, 7.5 h).
String _upTo2(double v) {
  final s = v.toStringAsFixed(2);
  return s.endsWith('.00') ? s.substring(0, s.length - 3) : (s.endsWith('0') ? s.substring(0, s.length - 1) : s);
}

/// A number as the person types it back: Persian digits and either decimal
/// mark are read too.
double? parseNumber(String text) {
  final t = faToEnDigits(text.trim()).replaceAll('٫', '.').replaceAll(',', '.');
  return t.isEmpty ? null : double.tryParse(t);
}

String _hm(int minutes) => '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';

/// A Duration's formats as they read on their pills (the same in both
/// languages: they're the notation, not words).
const Map<GoalUnit, String> kDurationFormats = {
  GoalUnit.hours: 'hh',
  GoalUnit.minutes: 'mm',
  GoalUnit.hoursMinutes: 'hh:mm',
};

/// Shorthands for one [BuildContext].
extension TrackerText on BuildContext {
  bool get _fa => isFaUi(this);

  /// [s]'s digits in the person's digits.
  String digits(String s) => uiDigits(s, _fa);

  String number(num v) => digits(plainNumber(v));

  /// 24-hour time.
  String time(DateTime t) =>
      digits('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');

  /// A date in numbers, in the person's calendar.
  String date(DateTime d) => formatDateForCalendar(d, read<SettingsProvider>().calendar, fa: _fa);

  String dateTime(DateTime d) => '${date(d)}  ${time(d)}';

  /// A length as a clock, "01:05": no unit words (developer, 2026-11-17).
  String span(Duration d) => durationClock(d.inMinutes);

  /// [minutes] as "hh:mm", two digits each, in the person's digits.
  String durationClock(int minutes) =>
      digits('${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}');

  /// A length of time as its biggest unit alone, months, days, hours or
  /// minutes ("3 days"; developer, 2026-11-17: between a tracker's entries);
  /// empty under a minute, or under a day for a tracker that keeps only the
  /// day ([daysOnly]: days are its smallest).
  String biggestUnit(Duration d, {bool daysOnly = false}) {
    final l = AppLocalizations.of(this)!;
    String n(String s) => s.replaceAllMapped(RegExp(r'\d+'), (m) => digits(m[0]!));
    if (d.inDays >= 30) return n(l.gapMonths(d.inDays ~/ 30));
    if (d.inDays >= 1) return n(l.gapDays(d.inDays));
    if (daysOnly) return '';
    if (d.inHours >= 1) return n(l.gapHours(d.inHours));
    if (d.inMinutes >= 1) return n(l.gapMinutes(d.inMinutes));
    return '';
  }

  /// A length of time as hours and minutes under two days, then days
  /// (a Flag's gap between entries, the time since its last).
  String elapsed(Duration d) {
    final l = AppLocalizations.of(this)!;
    if (d.inHours < 48) return span(d);
    return l.daysValue(d.inDays).replaceAllMapped(RegExp(r'\d+'), (m) => digits(m[0]!));
  }

  /// How long ago, by [d]: "Just now" under a minute, hours and minutes
  /// under two days, then days.
  String since(Duration d) {
    final l = AppLocalizations.of(this)!;
    if (d.inMinutes < 1) return l.justNow;
    if (d.inHours < 48) return l.agoValue(span(d));
    return l.daysAgo(d.inDays).replaceAllMapped(RegExp(r'\d+'), (m) => digits(m[0]!));
  }

  /// An amount toward [module]'s goal: a Duration's hours in its goal's
  /// unit, a Number's value with its decimals and unit, else a plain number.
  String goalAmount(ModuleDef module, double x) {
    final l = AppLocalizations.of(this)!;
    switch (module.type) {
      case ModuleType.duration:
        return switch (module.format) {
          GoalUnit.hours => l.hoursValue(digits(_upTo2(x))),
          GoalUnit.minutes => l.minutesValue(digits(_upTo2(x * 60))),
          GoalUnit.hoursMinutes => digits(_hm((x * 60).round())),
        };
      case ModuleType.number:
        final s = digits(x.toStringAsFixed(module.decimals));
        return module.unit.isEmpty ? s : '$s ${module.unit}';
      default:
        return number(x);
    }
  }

  /// A value module's value as text. (A Duration module has no value: its
  /// length is the entry's own start to end.)
  String moduleValue(ModuleDef module, Object? value) {
    final l = AppLocalizations.of(this)!;
    if (value == null) return '';
    switch (module.type) {
      case ModuleType.choice:
        return value is List ? value.join(', ') : value.toString();
      case ModuleType.number:
        final s = digits((value as num).toStringAsFixed(module.decimals));
        return module.unit.isEmpty ? s : '$s ${module.unit}';
      case ModuleType.yesNo:
        return value == true ? l.yes : l.no;
      case ModuleType.duration:
        // One an option holds: its typed minutes, as a clock.
        return value is num ? durationClock(value.round()) : '';
      case ModuleType.flag:
        return '';
    }
  }
}

/// [s] reading in its own direction inside a line of the other one (a
/// first-strong isolate): "250 ml" stays "250 ml" in Persian instead of
/// turning into "ml 250"; a value with no letters (81 %) reads left to
/// right. For values shown, not for values compared or saved.
String isolated(String s) => s.isEmpty ? s : '${String.fromCharCode(0x2068)}$s${String.fromCharCode(0x2069)}';

String moduleTypeLabel(AppLocalizations l, ModuleType t) => switch (t) {
      ModuleType.yesNo => l.moduleYesNo,
      ModuleType.number => l.moduleNumber,
      ModuleType.duration => l.moduleDuration,
      ModuleType.choice => l.moduleChoice,
      ModuleType.flag => l.moduleFlag,
    };

/// [m] was saved with no title of its own: none, or (as editors before
/// 2026-11-10 saved one left empty) its type's name in either language.
bool isUntitled(ModuleDef m) {
  final n = m.name.trim();
  return n.isEmpty || _typeNames[m.type]!.contains(n);
}

/// Each type's name in both languages, looked up once: [isUntitled] runs
/// for every module of every tile on each build (audit 2026-11-10).
final Map<ModuleType, Set<String>> _typeNames = {
  for (final t in ModuleType.values)
    t: {for (final code in const ['en', 'fa']) moduleTypeLabel(lookupAppLocalizations(Locale(code)), t)},
};

/// [m]'s title, else its type's name in the app's language.
String moduleName(AppLocalizations l, ModuleDef m) => isUntitled(m) ? moduleTypeLabel(l, m.type) : m.name.trim();

/// [m]'s own title on an entry tile, under the option that holds it (the
/// option is its own row there, so no "Option · " in front): null untitled,
/// but a Duration always has one, its default name or its custom one
/// (developer, 2026-11-17).
String? lineTitle(AppLocalizations l, ModuleDef m) =>
    m.isDuration ? moduleName(l, m) : (isUntitled(m) ? null : m.name.trim());

/// [m]'s title where it shows beside its value: its own (null untitled);
/// held by an option, the option's first ("Treadmill · Speed", or
/// "Treadmill" alone untitled).
String? valueTitle(Tracker t, ModuleDef m) {
  final own = isUntitled(m) ? null : m.name.trim();
  final option = t.optionOf(m.id);
  if (option == null) return own;
  return own == null ? option : '$option · $own';
}
