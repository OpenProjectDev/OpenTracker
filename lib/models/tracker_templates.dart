// lib/models/tracker_templates.dart
// Premade trackers (developer, 2026-11-19): "New tracker" offers them so a
// person need not go through the advanced setup. A template is data, a draft
// of a tracker in the person's language: a name, an icon, a color and its
// modules (P5: no tracker types, no per-tracker code). Picking one opens the
// editor prefilled, with one Save; nothing is created until then. Wording is
// neutral (P3): no targets, no good or bad. All manual entry (P4).

import 'package:uuid/uuid.dart';

import '../l10n/generated/app_localizations.dart';
import 'module.dart';
import 'numeric_aggregation.dart';
import 'tracker.dart';

const _uuid = Uuid();

class TrackerTemplate {
  const TrackerTemplate({
    required this.id,
    required this.icon,
    required this.colorValue,
    required this.name,
    required this.modules,
    this.withTime = false,
  });

  /// A stable name for tests and keys: "sleep", "water"...
  final String id;
  final String icon;
  final int colorValue;

  /// The tracker's name in the language of [l].
  final String Function(AppLocalizations l) name;

  /// Its modules in the language of [l], with new ids on every call, so two
  /// trackers made from one template never share a module id.
  final List<ModuleDef> Function(AppLocalizations l) modules;

  /// Whether an entry records the time of day too.
  final bool withTime;

  /// The tracker as the editor starts from it: no id, not saved.
  Tracker draft(AppLocalizations l) => Tracker(
        id: '',
        name: name(l),
        colorValue: colorValue,
        icon: icon,
        withTime: withTime,
        modules: modules(l),
        createdAt: 0,
        lastModified: 0,
      );
}

String _id() => _uuid.v4();

/// The templates, in the gallery's order (developer, 2026-11-19).
final List<TrackerTemplate> kTrackerTemplates = [
  TrackerTemplate(
    id: 'teeth',
    icon: 'tooth',
    colorValue: 0xFF26C6DA,
    name: (l) => l.tplTeeth,
    modules: (l) => [
      ModuleDef(id: _id(), name: l.tplDone, type: ModuleType.yesNo, primary: true),
    ],
  ),
  TrackerTemplate(
    id: 'weight',
    icon: 'scale',
    colorValue: 0xFF78909C,
    name: (l) => l.tplWeight,
    withTime: true,
    modules: (l) => [
      ModuleDef(
        id: _id(),
        name: l.tplWeight,
        type: ModuleType.number,
        unit: 'kg',
        decimals: 1,
        primary: true,
        aggregation: NumericAggregation.latest,
      ),
    ],
  ),
  TrackerTemplate(
    id: 'workout',
    icon: 'dumbbell-fitness',
    colorValue: 0xFFFFA726,
    name: (l) => l.tplWorkout,
    modules: (l) => [
      ModuleDef(id: _id(), name: '', type: ModuleType.duration, primary: true, goalUnit: GoalUnit.minutes),
      ModuleDef(
        id: _id(),
        name: l.tplWorkoutType,
        type: ModuleType.choice,
        choices: [ChoiceOption(l.tplStrength), ChoiceOption(l.tplCardio), ChoiceOption(l.tplStretching)],
      ),
    ],
  ),
  TrackerTemplate(
    id: 'sleep',
    icon: 'moon',
    colorValue: 0xFF5C6BC0,
    name: (l) => l.tplSleep,
    // A night counts on the day it ends (the one you wake on); its length
    // is start to end on wheels.
    modules: (l) => [
      ModuleDef(
        id: _id(),
        name: '',
        type: ModuleType.duration,
        primary: true,
        wholeOnEndDay: true,
        goalUnit: GoalUnit.hoursMinutes,
      ),
      ModuleDef(id: _id(), name: l.tplSleepQuality, type: ModuleType.number, aggregation: NumericAggregation.average),
    ],
  ),
  TrackerTemplate(
    id: 'mood',
    icon: 'face-smile-halo',
    colorValue: 0xFFAB47BC,
    name: (l) => l.tplMood,
    withTime: true,
    // Five levels with a score each, so Statistics averages them.
    modules: (l) => [
      ModuleDef(
        id: _id(),
        name: l.tplMoodLevel,
        type: ModuleType.choice,
        primary: true,
        aggregation: NumericAggregation.average,
        choices: [
          ChoiceOption(l.tplMood1, weight: 1),
          ChoiceOption(l.tplMood2, weight: 2),
          ChoiceOption(l.tplMood3, weight: 3),
          ChoiceOption(l.tplMood4, weight: 4),
          ChoiceOption(l.tplMood5, weight: 5),
        ],
      ),
    ],
  ),
  TrackerTemplate(
    id: 'water',
    icon: 'glass-water-droplet',
    colorValue: 0xFF29B6F6,
    name: (l) => l.tplWater,
    modules: (l) => [
      ModuleDef(id: _id(), name: l.tplWaterAmount, type: ModuleType.number, unit: 'ml', primary: true),
    ],
  ),
];
