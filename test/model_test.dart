// The second tracker model (developer, 2026-11-08): modules and their JSON,
// what an entry holds toward a module's goal, the miss rule, the schedule,
// and what a tracker derives from its modules. The first model's stored
// forms are read tolerantly or dropped.
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/numeric_aggregation.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/tracker_text.dart';

Tracker _tracker(List<ModuleDef> modules, {TrackerSchedule? schedule}) => Tracker(
      id: 't',
      name: 'T',
      colorValue: 1,
      createdAt: 1,
      modules: modules,
      schedule: schedule,
      lastModified: 1,
    );

TrackerEntry _entry(Map<String, Object?> values, {int start = 0, int? end, bool running = false}) =>
    TrackerEntry(id: 'e', trackerId: 't', start: start, endedAt: end, running: running, values: values, lastModified: 1);

void main() {
  group('ChoiceOption', () {
    test('reads the first model\'s plain strings as options with no weight', () {
      expect(ChoiceOption.fromJson('Home'), const ChoiceOption('Home'));
      expect(ChoiceOption.fromJson('Home').weight, isNull);
    });

    test('round-trips a label and a weight; a whole-number weight reads as a double', () {
      const o = ChoiceOption('Good', weight: 2.5);
      expect(ChoiceOption.fromJson(o.toJson()), o);
      expect(ChoiceOption.fromJson({'label': 'Fine', 'weight': 1}).weight, 1.0);
      expect(ChoiceOption.fromJson({'label': 'Low'}), const ChoiceOption('Low'));
    });

    test('a first-model Choice module reads its plain-string options', () {
      final m = ModuleDef.fromJson({
        'id': 'c',
        'name': 'Where',
        'type': 'choice',
        'choices': ['Home', 'Away'],
        'allowNewChoices': true,
        'required': true,
      })!;
      expect(m.choices, const [ChoiceOption('Home'), ChoiceOption('Away')]);
      expect(m.weightOf('Home'), 0);
    });
  });

  group('ModuleDef', () {
    test('a module of a kind that no longer exists (Text) is dropped on reading', () {
      expect(ModuleDef.fromJson({'id': 'x', 'name': 'Note', 'type': 'text'}), isNull);
      expect(moduleTypeFromName('text'), isNull);
      expect(moduleTypeFromName('yesNo'), ModuleType.yesNo);
      final decoded = decodeModuleDefs(
          '[{"id":"a","name":"A","type":"number"},{"id":"x","name":"Note","type":"text"},{"id":"b","name":"B","type":"yesNo"}]');
      expect(decoded.map((m) => m.id), ['a', 'b']);
    });

    test('round-trips through JSON with every attribute', () {
      const all = [
        ModuleDef(id: 'y', name: 'Taken', type: ModuleType.yesNo, target: false, goalMin: 5, noteEnabled: true),
        ModuleDef(
          id: 'n',
          name: 'Weight',
          type: ModuleType.number,
          unit: 'kg',
          decimals: 2,
          goalMin: 60,
          goalMax: 80.5,
          aggregation: NumericAggregation.average,
        ),
        ModuleDef(
          id: 'd',
          name: 'Sleep',
          type: ModuleType.duration,
          wholeOnEndDay: true,
          goalMin: 7,
          goalUnit: GoalUnit.hoursMinutes,
          description: 'Nights only',
        ),
        ModuleDef(
          id: 'c',
          name: 'Mood',
          type: ModuleType.choice,
          choices: [ChoiceOption('Good', weight: 2), ChoiceOption('Low')],
          multiSelect: true,
          goalMax: 3,
          aggregation: NumericAggregation.max,
        ),
      ];
      final back = decodeModuleDefs(encodeModuleDefs(all));
      expect(back.map((m) => m.toJson()).toList(), all.map((m) => m.toJson()).toList());
      expect(back[0].target, isFalse);
      expect(back[1].decimals, 2);
      expect(back[2].wholeOnEndDay, isTrue);
      expect(back[2].goalUnit, GoalUnit.hoursMinutes);
      expect(back[2].description, 'Nights only');
      expect(back[3].choices.first.weight, 2);
    });

    test('attributes left out of the JSON take their defaults', () {
      final bare = ModuleDef.fromJson({'id': 'x', 'name': 'X', 'type': 'number'})!;
      expect(bare.noteEnabled, isFalse);
      expect(bare.description, '');
      expect(bare.goalUnit, isNull, reason: 'the app default');
      expect(bare.goalMin, isNull);
      expect(bare.goalMax, isNull);
      expect(bare.target, isNull);
      expect(bare.decimals, 0);
      expect(bare.multiSelect, isFalse);
      expect(bare.aggregation, NumericAggregation.sum);
      expect(bare.wholeOnEndDay, isFalse);
    });

    test('a goal: min, max, both, or none', () {
      const m = ModuleDef(id: 'n', name: 'N', type: ModuleType.number);
      expect(m.hasGoal, isFalse);
      expect(m.meets(5), isNull);
      expect(m.copyWith(goalMin: 3).meets(3), isTrue);
      expect(m.copyWith(goalMin: 3).meets(2.9), isFalse);
      expect(m.copyWith(goalMax: 3).meets(3), isTrue);
      expect(m.copyWith(goalMax: 3).meets(3.1), isFalse);
      final both = m.copyWith(goalMin: 1, goalMax: 2);
      expect([both.meets(0.5), both.meets(1.5), both.meets(2.5)], [false, true, false]);
      expect(both.copyWith(clearGoalMin: true).goalMin, isNull);
    });

    test('a module\'s note lives under its own key', () {
      expect(noteKey('kg'), 'note.kg');
    });
  });

  group('what an entry holds toward a module (amountOf)', () {
    test('Yes/No: 1 for the target answer (Yes when none is set), 0 for the other, null when blank', () {
      const yes = ModuleDef(id: 'y', name: 'Y', type: ModuleType.yesNo);
      const no = ModuleDef(id: 'y', name: 'Y', type: ModuleType.yesNo, target: false);
      expect(_entry({'y': true}).amountOf(yes), 1);
      expect(_entry({'y': false}).amountOf(yes), 0);
      expect(_entry({'y': false}).amountOf(no), 1);
      expect(_entry({'y': true}).amountOf(no), 0);
      expect(_entry({}).amountOf(yes), isNull);
    });

    test('Number: its value', () {
      const n = ModuleDef(id: 'n', name: 'N', type: ModuleType.number);
      expect(_entry({'n': 3}).amountOf(n), 3.0);
      expect(_entry({}).amountOf(n), isNull);
    });

    test('Duration: the entry\'s hours; a running one up to now; none without an end', () {
      const d = ModuleDef(id: 'd', name: 'D', type: ModuleType.duration);
      expect(_entry({}, start: 0, end: 90 * 60 * 1000).amountOf(d), 1.5);
      expect(_entry({}, start: 0, running: true).amountOf(d, now: DateTime.fromMillisecondsSinceEpoch(30 * 60 * 1000)), 0.5);
      expect(_entry({}, start: 0).amountOf(d), isNull);
    });

    test('Choice: the picks\' summed weights; an unknown pick or one with no weight adds 0', () {
      const c = ModuleDef(
        id: 'c',
        name: 'C',
        type: ModuleType.choice,
        choices: [ChoiceOption('A', weight: 2), ChoiceOption('B', weight: 0.5), ChoiceOption('C')],
      );
      expect(_entry({'c': ['A']}).amountOf(c), 2);
      expect(_entry({'c': ['A', 'B', 'C']}).amountOf(c), 2.5);
      expect(_entry({'c': ['Gone']}).amountOf(c), 0);
      expect(_entry({'c': <String>[]}).amountOf(c), isNull);
      expect(_entry({}).amountOf(c), isNull);
    });

    test('picks reads a first-model single pick (a plain string) as one pick', () {
      expect(_entry({'c': 'A'}).picks('c'), ['A']);
      expect(_entry({'c': ['A', 'B']}).picks('c'), ['A', 'B']);
      expect(_entry({}).picks('c'), isEmpty);
      const c = ModuleDef(id: 'c', name: 'C', type: ModuleType.choice, choices: [ChoiceOption('A', weight: 4)]);
      expect(_entry({'c': 'A'}).amountOf(c), 4);
    });
  });

  group('the miss rule (isMiss), relative to a Yes/No\'s target', () {
    test('a sole Yes/No with no target: a No is a miss', () {
      final t = _tracker(const [ModuleDef(id: 'y', name: 'Taken', type: ModuleType.yesNo)]);
      expect(t.isMiss(const {'y': false}), isTrue);
      expect(t.isMiss(const {'y': true}), isFalse);
      expect(t.isMiss(const {}), isFalse, reason: 'no answer is not a miss');
    });

    test('a sole Yes/No aiming for No: a Yes is the miss', () {
      final t = _tracker(const [ModuleDef(id: 'y', name: 'Smoked', type: ModuleType.yesNo, target: false)]);
      expect(t.isMiss(const {'y': true}), isTrue);
      expect(t.isMiss(const {'y': false}), isFalse);
    });

    test('a tracker with more than one Yes/No module has no misses', () {
      final t = _tracker(const [
        ModuleDef(id: 'y', name: 'Paid', type: ModuleType.yesNo),
        ModuleDef(id: 'n', name: 'Cost', type: ModuleType.number),
      ]);
      expect(t.soleYesNo, isNull);
      expect(t.isMiss(const {'y': false}), isFalse);
    });
  });

  group('numbers written back into a field', () {
    test('exactly as they were', () {
      expect(exactNumber(3), '3');
      expect(exactNumber(0.25), '0.25');
      expect(exactNumber(80.5), '80.5');
      expect(exactNumber(1 / 3), '${1 / 3}');
      expect(double.parse(exactNumber(1e20)), 1e20, reason: 'audit F6: no int overflow');
      expect(double.parse(exactNumber(0.123456789)), 0.123456789);
    });
  });

  group('TrackerSchedule', () {
    test('round-trips through JSON, and its defaults', () {
      const s = TrackerSchedule(unit: PeriodUnit.custom, length: 10, basis: PeriodBasis.rolling, onePerSpan: true);
      expect(TrackerSchedule.fromJson(s.toJson()), s);
      const d = TrackerSchedule();
      expect([d.unit, d.length, d.basis, d.onePerSpan], [PeriodUnit.week, 1, PeriodBasis.calendar, false]);
      expect(TrackerSchedule.fromJson({'unit': 'day'}), const TrackerSchedule(unit: PeriodUnit.day));
    });

    test('refuses the first model\'s phased form', () {
      expect(TrackerSchedule.fromJson({'startMs': 5, 'phases': [{'everyDays': 1}]}), isNull);
      expect(TrackerSchedule.fromJson({}), isNull);
    });

    test('a length below 1 reads as 1', () {
      expect(TrackerSchedule.fromJson({'unit': 'custom', 'length': 0})!.length, 1);
    });

    test('a tracker row with a phased schedule reads with none', () {
      final row = _tracker(const [ModuleDef(id: 'y', name: 'Y', type: ModuleType.yesNo)]).toMap()
        ..['schedule_json'] = '{"startMs":5,"phases":[{"everyDays":1}]}';
      expect(Tracker.fromMap(row).schedule, isNull);
    });
  });

  group('what a tracker derives from its modules', () {
    test('timed exactly when it has a Duration; its first Number is the overall number', () {
      final t = _tracker(const [
        ModuleDef(id: 'y', name: 'Y', type: ModuleType.yesNo),
        ModuleDef(id: 'a', name: 'A', type: ModuleType.number, aggregation: NumericAggregation.max),
        ModuleDef(id: 'b', name: 'B', type: ModuleType.number),
        ModuleDef(id: 'd', name: 'D', type: ModuleType.duration, wholeOnEndDay: true),
      ]);
      expect(t.isTimed, isTrue);
      expect(t.durationModule!.id, 'd');
      expect(t.wholeOnEndDay, isTrue);
      expect(t.valueModules.map((m) => m.id), ['y', 'a', 'b']);
      expect(t.primaryModule!.id, 'a');
      expect(t.aggregation, NumericAggregation.max);
      // None marked: its first Number is the primary, its number the overall.
      expect(t.primary!.id, 'a');
      expect(t.primarySource, PrimarySource.count);
      // No Number: its Duration's time; neither: its first module, counted.
      expect(_tracker(const [
        ModuleDef(id: 'y', name: 'Y', type: ModuleType.yesNo),
        ModuleDef(id: 'd', name: 'D', type: ModuleType.duration),
      ]).primarySource, PrimarySource.duration);
      expect(_tracker(const [ModuleDef(id: 'y', name: 'Y', type: ModuleType.yesNo)]).primarySource, PrimarySource.count);
      // Marked: that one.
      expect(_tracker(const [
        ModuleDef(id: 'a', name: 'A', type: ModuleType.number),
        ModuleDef(id: 'd', name: 'D', type: ModuleType.duration, primary: true),
      ]).primarySource, PrimarySource.duration);
    });

    test('its span is the schedule\'s, else a day', () {
      final free = _tracker(const []);
      expect([free.periodUnit, free.periodLength, free.periodBasis], [PeriodUnit.day, 1, PeriodBasis.calendar]);
      final s = _tracker(const [], schedule: const TrackerSchedule(unit: PeriodUnit.month, length: 3, basis: PeriodBasis.rolling));
      expect([s.periodUnit, s.periodLength, s.periodBasis], [PeriodUnit.month, 3, PeriodBasis.rolling]);
    });

    test('copyWith clears the icon and the schedule only when asked', () {
      final t = _tracker(const [], schedule: const TrackerSchedule()).copyWith(icon: 'bed');
      expect(t.copyWith(name: 'x').icon, 'bed');
      expect(t.copyWith(name: 'x').schedule, isNotNull);
      expect(t.copyWith(clearIcon: true).icon, isNull);
      expect(t.copyWith(clearSchedule: true).schedule, isNull);
    });
  });
}
