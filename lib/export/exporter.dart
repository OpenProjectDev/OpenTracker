// lib/export/exporter.dart
// Every entry of every tracker, readable: a row per entry, each module's
// value under its name. An Excel backup carries these as a sheet per
// tracker, in front of the sheets a restore reads (lib/data/backup_excel.dart).

import 'package:flutter/widgets.dart' show Locale;
import 'package:shamsi_date/shamsi_date.dart';

import '../aggregation/entry_views.dart';
import '../aggregation/tracker_ref.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/module.dart' show ModuleDef, noteKey;
import '../models/tracker.dart' show Tracker;
import '../pages/tracker/tracker_text.dart' show moduleName;

String _two(int n) => n.toString().padLeft(2, '0');

/// ISO-8601 in the device's local zone *with* its UTC offset (e.g.
/// `2026-09-12T07:05:00+03:30`), so a row is unambiguous without knowing
/// where it was recorded.
String isoWithOffset(DateTime t) {
  final local = t.toLocal();
  final off = local.timeZoneOffset;
  final sign = off.isNegative ? '-' : '+';
  final a = off.abs();
  return '${local.year.toString().padLeft(4, '0')}-${_two(local.month)}-${_two(local.day)}'
      'T${_two(local.hour)}:${_two(local.minute)}:${_two(local.second)}'
      '$sign${_two(a.inHours)}:${_two(a.inMinutes % 60)}';
}

String jalaliDate(DateTime t) {
  final j = Jalali.fromDateTime(t);
  return '${j.year}-${_two(j.month)}-${_two(j.day)}';
}

class ExportRow {
  const ExportRow({
    required this.tracker,
    required this.entryId,
    required this.start,
    this.startKnown = true,
    this.end,
    this.durationMinutes,
    this.value,
    this.fields = const {},
    this.note,
  });

  final String tracker;
  final String entryId;
  /// When it counts from; not [startKnown]: only its end was recorded, and
  /// [start] dates and orders the row.
  final DateTime start;
  final bool startKnown;
  final DateTime? end;
  final double? durationMinutes;
  final double? value;
  final Map<String, Object?> fields; // by module *name*
  final String? note;
}

/// Every entry of [ref]'s tracker, oldest first.
List<ExportRow> trackerRows(TrackerRef ref) {
  final modules = ref.tracker.valueModules;
  final names = columnNames(ref.tracker);
  final t = ref.tracker;
  final timed = (t.primary?.isDuration ?? false) ? t.primary : t.durationModule;
  final byId = {for (final e in ref.entries) e.id: e};
  final rows = <ExportRow>[
    for (final v in entryViewsFor(ref, withMisses: true))
      () {
        // A timer still going (paused or not) has no end or length yet.
        final end = v.running ? null : v.end;
        final entry = byId[v.id]!;
        // A length alone places a start and end nobody chose: the entry's
        // time and the length are what there is.
        final chosen = timed == null ? null : entry.chosenEnds(timed);
        final lengthAlone = chosen != null && end != null && !chosen.start && !chosen.end;
        final endAlone = chosen != null && chosen.end && !chosen.start && end == null;
        return ExportRow(
          tracker: ref.name,
          entryId: v.id,
          start: lengthAlone ? entry.moment(onEnd: timed!.wholeOnEndDay) : v.start,
          startKnown: !endAlone,
          end: lengthAlone ? null : (endAlone ? v.start : end),
          durationMinutes: end == null ? null : (end.difference(v.start) - v.paused).inSeconds / 60,
          value: v.amount,
          // Each module's value by its name (an untitled one by its type's,
          // in English), and its note, if any, beside it.
          fields: {
            for (final m in modules) ...{
              if (v.fields[m.id] != null) names[m.id]!: v.fields[m.id],
              if (v.fields[noteKey(m.id)] != null) '${names[m.id]} note': v.fields[noteKey(m.id)],
            },
          },
          note: v.note,
        );
      }(),
  ];
  rows.sort((a, b) => a.start.compareTo(b.start));
  return rows;
}

/// Every entry of every tracker, oldest first.
List<ExportRow> buildRows(List<TrackerRef> refs) {
  final rows = [for (final ref in refs) ...trackerRows(ref)];
  rows.sort((a, b) => a.start.compareTo(b.start));
  return rows;
}

String _name(ModuleDef m) => moduleName(lookupAppLocalizations(const Locale('en')), m);

/// Each module's column name: its name, a second of the same name (two
/// untitled Numbers) numbered, so no value is written over another. A
/// module held by a Choice's option is "Option · Title".
Map<String, String> columnNames(Tracker t) {
  final seen = <String, int>{};
  return {
    for (final m in t.valueModules)
      m.id: () {
        // Held by an option: the option's name first.
        final option = t.optionOf(m.id);
        final base = option == null ? _name(m) : '$option · ${_name(m)}';
        final n = (seen[base] ?? 0) + 1;
        seen[base] = n;
        return n == 1 ? base : '$base $n';
      }(),
  };
}

/// One tracker's entries as a table: [columns] heads, a row per entry.
/// Cells are a [DateTime] (local), a number, a bool, text or null.
class ExportSheet {
  const ExportSheet({required this.name, required this.columns, required this.rows});

  /// The tracker's name (an Excel sheet's name is made from it).
  final String name;
  final List<String> columns;
  final List<List<Object?>> rows;
}

/// The columns every tracker's sheet starts with: when an entry started (as
/// a date and time, and its Jalali date), when it ended and its length.
const kSheetLeadColumns = ['start', 'start_jalali', 'end', 'duration_minutes'];

/// A sheet per tracker, in [refs]' order: the lead columns, then each
/// module's value under its name (its note after it, where any entry has
/// one), then the entry's note. A Choice's picks are its labels, comma
/// separated.
List<ExportSheet> buildSheets(List<TrackerRef> refs) => [
      for (final ref in refs)
        () {
          final rows = trackerRows(ref);
          final names = columnNames(ref.tracker);
          final fieldColumns = <String>[
            for (final m in ref.tracker.valueModules) ...[
              names[m.id]!,
              if (rows.any((r) => r.fields.containsKey('${names[m.id]} note'))) '${names[m.id]} note',
            ],
          ];
          return ExportSheet(
            name: ref.name,
            columns: [...kSheetLeadColumns, ...fieldColumns, 'note'],
            rows: [
              for (final r in rows)
                [
                  r.startKnown ? r.start : null,
                  jalaliDate(r.start),
                  r.end,
                  r.durationMinutes,
                  for (final c in fieldColumns) _cell(r.fields[c]),
                  r.note,
                ],
            ],
          );
        }(),
    ];

Object? _cell(Object? v) => v is List ? v.join(', ') : v;
