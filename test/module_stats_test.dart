// Statistics per module (developer, 2026-11-10): each module of a tracker
// has its own numbers per period.

import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/numeric_aggregation.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/stats/module_periods.dart';


const _yes = ModuleDef(id: 'y', name: 'Fasted', type: ModuleType.yesNo);
const _kg = ModuleDef(id: 'kg', name: 'Weight', type: ModuleType.number, aggregation: NumericAggregation.average);
const _meal = ModuleDef(id: 'meal', name: 'Meal', type: ModuleType.choice, choices: [ChoiceOption('Lunch'), ChoiceOption('Dinner')]);
const _flag = ModuleDef(id: 'f', name: '', type: ModuleType.flag);

final _tracker = Tracker(
  id: 't',
  name: 'Food',
  colorValue: 0xFF2196F3,
  createdAt: 0,
  lastModified: 0,
  modules: const [_yes, _kg, _meal, _flag],
);

TrackerEntry _e(DateTime at, Map<String, Object?> values) =>
    TrackerEntry(id: '${at.millisecondsSinceEpoch}', trackerId: 't', start: at.millisecondsSinceEpoch, values: values, lastModified: 1);

void main() {
  setUp(() => activeCalendar = AppCalendar.gregorian);

  final entries = [
    _e(DateTime(2026, 11, 10, 8), {'y': true, 'kg': 52.0, 'meal': ['Lunch']}),
    _e(DateTime(2026, 11, 11, 9), {'y': false, 'kg': 53.0, 'meal': ['Lunch', 'Dinner']}),
    // The week before.
    _e(DateTime(2026, 11, 4, 9), {'y': true}),
  ];

  test('each module has its own amount per period', () {
    final week = [
      (DateTime(2026, 11, 2), DateTime(2026, 11, 9)),
      (DateTime(2026, 11, 9), DateTime(2026, 11, 16)),
    ];
    expect(moduleAmount(_tracker, _yes, entries, week.last), 1, reason: 'Yes counted, No not');
    expect(moduleAmount(_tracker, _kg, entries, week.last), 52.5, reason: 'its own aggregation');
    expect(moduleAmount(_tracker, _kg, entries, week.first), isNull);
    expect(moduleAmount(_tracker, _meal, entries, week.last), 2, reason: 'entries that pick something');
    expect(moduleAmount(_tracker, _flag, entries, week.last), 2);
    expect(moduleAmount(_tracker, _flag, entries, week.first), 1);
    expect(yesNoCounts(_tracker, _yes, entries, week.last), (1, 1));
    expect(choiceCounts(_tracker, _meal, entries, week.last).$1, [('Lunch', 2), ('Dinner', 1)]);
    expect(choiceCounts(_tracker, _meal, entries, week.last).$2, 2);
  });
}
