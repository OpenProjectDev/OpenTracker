import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/aggregation/tracker_ref.dart';
import 'package:opentracker/export/exporter.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';

Tracker _tracker(String id, String name, List<ModuleDef> modules) => Tracker(
      id: id,
      name: name,
      colorValue: 1,
      createdAt: 1,
      modules: modules,
      lastModified: 1,
    );

void main() {
  final meals = _tracker('ct', 'Meals, "main"', const [
    ModuleDef(
        id: 'meal', name: 'Meal', type: ModuleType.choice, choices: [ChoiceOption('Lunch'), ChoiceOption('Dinner')], noteEnabled: true),
    ModuleDef(id: 'ok', name: 'Finished', type: ModuleType.yesNo),
  ]);
  final water = _tracker('ft', 'Water', const [ModuleDef(id: 'ml', name: 'Amount', type: ModuleType.number, unit: 'ml')]);
  final walk = _tracker('wt', 'Walk', const [ModuleDef(id: 'd', name: 'Duration', type: ModuleType.duration)]);

  TrackerEntry e(String tracker, String id, DateTime t, Map<String, Object?> v, {String? note, DateTime? end}) =>
      TrackerEntry(
          id: id,
          trackerId: tracker,
          start: t.millisecondsSinceEpoch,
          endedAt: end?.millisecondsSinceEpoch,
          values: v,
          note: note,
          lastModified: 1);

  final refs = [
    TrackerRef(tracker: meals, entries: [
      e('ct', 'c1', DateTime(2026, 9, 12, 13, 5), {'meal': ['Lunch'], 'ok': true, 'note.meal': 'soup'}, note: 'said "hi", left'),
      e('ct', 'c2', DateTime(2026, 9, 20, 9), {'meal': ['Lunch', 'Dinner']}),
    ]),
    TrackerRef(tracker: water, entries: [e('ft', 'f1', DateTime(2026, 9, 1, 8), {'ml': 250.0})]),
  ];

  test('rows are every entry of every tracker, ordered by time, with ISO-with-offset and Jalali dates', () {
    final rows = buildRows(refs);
    expect(rows.map((r) => r.entryId), ['f1', 'c1', 'c2']);
    expect(jalaliDate(rows[1].start), '1405-06-21'); // 2026-09-12 is 21 Shahrivar 1405
    expect(isoWithOffset(DateTime(2026, 9, 12, 13, 5)), matches(RegExp(r'^2026-09-12T13:05:00[+-]\d\d:\d\d$')));
  });

  test('timed entries export end and duration in minutes', () {
    final timed = [
      TrackerRef(tracker: walk, entries: [
        e('wt', 's', DateTime(2026, 9, 12, 9), {}, end: DateTime(2026, 9, 12, 10, 30)),
      ]),
    ];
    final row = buildRows(timed).single;
    expect(row.durationMinutes, 90);
    expect(row.fields, isEmpty); // the Duration module is the end, not a value
    final sheet = buildSheets(timed).single;
    expect(sheet.rows.single[kSheetLeadColumns.indexOf('duration_minutes')], 90);
    expect(sheet.rows.single[kSheetLeadColumns.indexOf('end')], DateTime(2026, 9, 12, 10, 30));
  });

  test('a sheet per tracker: its modules as columns by name, a note column where any entry has one', () {
    final sheets = buildSheets(refs);
    expect(sheets.map((s) => s.name), ['Meals, "main"', 'Water']);
    final meals = sheets.first;
    expect(meals.columns, [...kSheetLeadColumns, 'Meal', 'Meal note', 'Finished', 'note']);
    final c1 = meals.rows.first;
    final c2 = meals.rows.last;
    Object? at(List<Object?> row, String column) => row[meals.columns.indexOf(column)];
    expect(at(c1, 'start'), DateTime(2026, 9, 12, 13, 5));
    expect(at(c1, 'start_jalali'), '1405-06-21');
    // A Choice's picks as their labels, comma separated, as the entry row
    // shows them.
    expect(at(c1, 'Meal'), 'Lunch');
    expect(at(c2, 'Meal'), 'Lunch, Dinner');
    expect(at(c1, 'Meal note'), 'soup');
    expect(at(c1, 'Finished'), true);
    expect(at(c2, 'Finished'), isNull);
    expect(at(c1, 'note'), 'said "hi", left');
    final water = sheets.last;
    expect(water.columns, [...kSheetLeadColumns, 'Amount', 'note']);
    expect(water.rows.single[water.columns.indexOf('Amount')], 250);
  });

  test("a module's note reaches the export", () {
    final row = buildRows(refs).firstWhere((r) => r.entryId == 'c1');
    expect(row.fields.values.join(' '), contains('soup'));
  });

  test("a module held by a Choice's option is titled 'Option · Title'", () {
    const t = Tracker(
      id: 'x',
      name: 'Exercise',
      colorValue: 1,
      createdAt: 1,
      lastModified: 1,
      modules: [
        ModuleDef(
          id: 'kind',
          name: 'Kind',
          type: ModuleType.choice,
          choices: [
            ChoiceOption('Run', modules: [ModuleDef(id: 'km', name: 'Distance', type: ModuleType.number)]),
            ChoiceOption('Swim'),
          ],
        ),
      ],
    );
    final sheet = buildSheets([
      TrackerRef(tracker: t, entries: [
        TrackerEntry(id: 'r', trackerId: 'x', start: 1000, values: const {'kind': ['Run'], 'km': 5.0}, lastModified: 1),
      ]),
    ]).single;
    expect(sheet.columns, contains('Run · Distance'));
    expect(sheet.rows.single[sheet.columns.indexOf('Run · Distance')], 5.0);
  });
}
