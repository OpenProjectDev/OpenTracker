// A regression guard (audit 2026-11-10): the export keys each module's value by its name, an
// untitled one by its type's English name. Two untitled modules of one
// type in one tracker share the key, and one value is lost from the file.
// Also: a paused (still running) timer exports with an end and a length,
// as if it had ended at its pause; a running one exports with neither.

import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/aggregation/tracker_ref.dart';
import 'package:opentracker/export/exporter.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';

void main() {
  test('two untitled Numbers: one value is lost', () {
    const t = Tracker(
      id: 'bp',
      name: 'Blood pressure',
      colorValue: 1,
      createdAt: 1,
      lastModified: 1,
      modules: [
        ModuleDef(id: 'sys', name: '', type: ModuleType.number),
        ModuleDef(id: 'dia', name: '', type: ModuleType.number),
      ],
    );
    final rows = buildRows([
      TrackerRef(tracker: t, entries: [
        TrackerEntry(id: 'e', trackerId: 'bp', start: 1000, values: const {'sys': 120.0, 'dia': 80.0}, lastModified: 1),
      ]),
    ]);
    // ignore: avoid_print
    print('fields: ${rows.single.fields}');
    expect(rows.single.fields.length, 2, reason: 'both values in the file');
  });

  test('a paused timer exports as ended; a running one does not', () {
    const t = Tracker(
      id: 'f',
      name: 'Focus',
      colorValue: 1,
      createdAt: 1,
      lastModified: 1,
      modules: [ModuleDef(id: 'd', name: '', type: ModuleType.duration)],
    );
    final rows = buildRows([
      TrackerRef(tracker: t, entries: [
        TrackerEntry(id: 'run', trackerId: 'f', start: 0, running: true, values: const {}, lastModified: 1),
        TrackerEntry(id: 'pause', trackerId: 'f', start: 1, running: true, pausedAt: 600001, values: const {}, lastModified: 1),
      ]),
    ]);
    final run = rows.firstWhere((r) => r.entryId == 'run');
    final pause = rows.firstWhere((r) => r.entryId == 'pause');
    // ignore: avoid_print
    print('running: end ${run.end}, ${run.durationMinutes} min; paused: end ${pause.end}, ${pause.durationMinutes} min');
    expect(pause.end == null, run.end == null, reason: 'both are still running');
  });
}
