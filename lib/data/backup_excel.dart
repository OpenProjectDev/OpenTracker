// lib/data/backup_excel.dart
// A backup as an Excel file, as OpenFinances writes one: a sheet per part, a
// row per item, numbers as numbers. In front, a sheet per tracker to read
// (each entry a row, each module a column: lib/export/exporter.dart); after
// them the sheets a restore reads, the backup's own tables whole: META (the
// app and the format), TRACKERS, ENTRIES, JOURNAL, PREFS (each setting with
// its type) and FILES (the notes' photos and files in base64, cut into cells).
// Reading one back goes through the JSON backup's checks.

import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xls;

import '../export/exporter.dart' show ExportSheet;
import 'backup.dart';

/// The sheets a restore reads: the file's facts and its settings, and each
/// table by its name in capitals (`trackers` → TRACKERS).
const String kMetaSheet = 'META';
const String kPrefsSheet = 'PREFS';
const String kFilesSheet = 'FILES';

/// A file's text in a cell, at most.
const int _kPart = 32000;
String tableSheet(String table) => table.toUpperCase();

/// The most an Excel cell holds; a longer text can't be written whole.
const int _kCellMax = 32767;

/// [data] as an Excel file, [readable] (a sheet per tracker) in front.
Uint8List backupToXlsx(BackupData data, {List<ExportSheet> readable = const []}) {
  final excel = xls.Excel.createExcel();
  final first = excel.getDefaultSheet();

  xls.CellValue? cell(Object? v) => switch (v) {
        null => null,
        final bool b => xls.BoolCellValue(b),
        final int n => xls.IntCellValue(n),
        final double d => xls.DoubleCellValue(d),
        final DateTime t => xls.DateTimeCellValue(
            year: t.year,
            month: t.month,
            day: t.day,
            hour: t.hour,
            minute: t.minute,
            second: t.second,
          ),
        _ => () {
            final s = '$v';
            if (s.length > _kCellMax) {
              throw const FormatException('a part is too long for Excel; back up as JSON');
            }
            return xls.TextCellValue(s);
          }(),
      };
  void sheet(String name, List<String> columns, Iterable<List<Object?>> rows) {
    final sh = excel[name];
    sh.appendRow([for (final c in columns) xls.TextCellValue(c)]);
    for (final r in rows) {
      sh.appendRow([for (final v in r) cell(v)]);
    }
  }

  final reserved = {kMetaSheet, kPrefsSheet, kFilesSheet, for (final t in kBackupTables) tableSheet(t)};
  final taken = <String>{for (final r in reserved) r.toLowerCase()};
  for (final s in readable) {
    final name = sheetName(s.name, taken);
    taken.add(name.toLowerCase());
    sheet(name, s.columns, s.rows);
  }

  final json = data.toJson();
  sheet(kMetaSheet, const ['key', 'value'], [
    ['app', json['app']],
    ['format', json['format']],
  ]);
  for (final MapEntry(key: table, value: rows) in data.tables.entries) {
    // Every column any row has, in the first row's order.
    // An empty table still has its sheet (a head row), so a restore reads it
    // as a part with nothing in it, as JSON's empty list.
    final columns = <String>{for (final r in rows) ...r.keys}.toList();
    if (columns.isEmpty) columns.add('id');
    sheet(tableSheet(table), columns, [
      for (final r in rows) [for (final c in columns) r[c]],
    ]);
  }
  sheet(kPrefsSheet, const ['key', 'value', 'type'], [
    for (final MapEntry(:key, :value) in data.prefs.entries)
      if (_typeOf(value) case final type?) [key, value is List ? jsonEncode(value) : value, type],
  ]);

  if (data.files.isNotEmpty) {
    sheet(kFilesSheet, const ['name', 'part', 'data'], [
      for (final MapEntry(:key, :value) in data.files.entries)
        for (var i = 0; i * _kPart < value.length; i++)
          [key, i, value.substring(i * _kPart, ((i + 1) * _kPart).clamp(0, value.length))],
    ]);
  }

  // The workbook's own first sheet, still empty, goes (unless it is one
  // of ours: a tracker named like it).
  if (first != null && (excel.tables[first]?.maxRows ?? 0) == 0) excel.delete(first);
  return Uint8List.fromList(excel.save()!);
}

/// A sheet's name from a tracker's: what Excel can't have in one goes, it's
/// at most 31 long, and one already [taken] (any case) gets a number.
String sheetName(String name, Set<String> taken) {
  var base = name.replaceAll(RegExp(r'[\\/?*\[\]:]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  // Excel refuses a name that starts or ends with an apostrophe.
  base = base.replaceAll(RegExp(r"^'+|'+$"), '').trim();
  if (base.isEmpty) base = 'Tracker';
  // Excel counts UTF-16 units: whole characters up to [max] units (an
  // emoji is two; audit 2026-11-13).
  String cut(String s, int max) {
    if (s.length <= max) return s;
    final out = StringBuffer();
    for (final r in s.runes) {
      final c = String.fromCharCode(r);
      if (out.length + c.length > max) break;
      out.write(c);
    }
    return out.toString().trim();
  }
  var candidate = cut(base, 31);
  for (var n = 2; taken.contains(candidate.toLowerCase()); n++) {
    final suffix = ' $n';
    candidate = '${cut(base, 31 - suffix.length)}$suffix';
  }
  return candidate;
}

String? _typeOf(Object? v) => switch (v) {
      bool _ => 'bool',
      int _ => 'int',
      double _ => 'double',
      String _ => 'string',
      List _ => 'list',
      _ => null,
    };

/// Reads an Excel backup ([backupToXlsx]'s sheets; the sheets to read by
/// trackers are skipped). Throws [BackupFormatException] if it can't be
/// restored, before anything has been touched.
BackupData backupFromXlsx(List<int> bytes) {
  final xls.Excel excel;
  try {
    excel = xls.Excel.decodeBytes(bytes);
  } catch (_) {
    throw const BackupFormatException('This file is not a backup');
  }

  Object? value(xls.Data? c) => switch (c?.value) {
        null => null,
        xls.TextCellValue(:final value) => value.toString(),
        xls.IntCellValue(:final value) => value,
        xls.DoubleCellValue(:final value) => value,
        xls.BoolCellValue(:final value) => value,
        final v => v.toString(),
      };
  List<Map<String, Object?>>? read(String name) {
    final sh = excel.tables[name];
    if (sh == null) return null;
    final rows = sh.rows;
    if (rows.isEmpty) return [];
    final head = [for (final c in rows.first) value(c)?.toString() ?? ''];
    return [
      for (final r in rows.skip(1))
        if (r.any((c) => value(c) != null))
          {
            for (var i = 0; i < head.length; i++)
              if (head[i].isNotEmpty) head[i]: i < r.length ? value(r[i]) : null,
          },
    ];
  }

  final meta = {for (final r in read(kMetaSheet) ?? const <Map<String, Object?>>[]) '${r['key']}': r['value']};
  final tables = {
    for (final t in kBackupTables)
      if (read(tableSheet(t)) case final rows?) t: [
        for (final r in rows)
          {
            for (final MapEntry(:key, :value) in r.entries)
              // An id written as a number by a spreadsheet stays text.
              key: key == 'id' && value is num ? '$value' : value,
          },
      ],
  };
  final prefs = <String, Object?>{
    for (final r in read(kPrefsSheet) ?? const <Map<String, Object?>>[])
      if (r['key'] != null) '${r['key']}': ?_prefValue(r['value'], '${r['type']}'),
  };
  // Each file's parts joined in their order.
  final parts = <String, Map<int, String>>{};
  for (final r in read(kFilesSheet) ?? const <Map<String, Object?>>[]) {
    final (name, part, data) = (r['name'], r['part'], r['data']);
    if (name == null || part is! num || data == null) continue;
    (parts['$name'] ??= {})[part.toInt()] = '$data';
  }
  final files = {
    for (final MapEntry(:key, :value) in parts.entries)
      key: [for (final i in value.keys.toList()..sort()) value[i]].join(),
  };
  return BackupData.fromRoot({
    if (files.isNotEmpty) 'files': files,
    'app': meta['app'],
    'format': switch (meta['format']) {
      final double d when d == d.roundToDouble() => d.toInt(),
      final v => v,
    },
    'tables': tables,
    'prefs': prefs,
  });
}

/// A setting read back as the type it was saved as (null: unreadable).
Object? _prefValue(Object? v, String type) {
  if (v == null) return type == 'string' ? '' : null;
  return switch (type) {
    'bool' => v is bool ? v : switch ('$v'.toLowerCase()) { 'true' => true, 'false' => false, _ => null },
    'int' => v is num ? v.toInt() : int.tryParse('$v'),
    'double' => v is num ? v.toDouble() : double.tryParse('$v'),
    'string' => '$v',
    'list' => () {
        try {
          final l = jsonDecode('$v');
          return l is List ? l.map((e) => '$e').toList() : null;
        } catch (_) {
          return null;
        }
      }(),
    _ => null,
  };
}
