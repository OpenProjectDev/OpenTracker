import 'dart:convert';

import 'numeric_aggregation.dart';

/// The building blocks a tracker is made of. A tracker is a title plus at
/// least one module, chosen by the person (developer, 2026-11-08).
///
/// - `yesNo`: a yes or a no, with an optional target answer.
/// - `number`: a number with its own count of decimals and an optional unit.
/// - `duration`: how long the entry lasted. It isn't stored in an entry's
///   values: it is the entry's own `start` to `endedAt`, filled with a live
///   timer or typed afterwards. A tracker has at most one.
/// - `choice`: one or several of a list of options, each with an optional
///   weight; an entry's score is the sum of its picks' weights.
/// - `flag`: only that it happened (developer, 2026-11-10). It takes no
///   input and stores nothing: the entry is the record, and counts one. Its
///   goal is a count per span. A tracker has at most one.
enum ModuleType { yesNo, number, duration, choice, flag }

/// A type from its saved name; null for a kind that no longer exists (the
/// Text module of the first model), so it's dropped on reading.
ModuleType? moduleTypeFromName(String name) => ModuleType.values.where((e) => e.name == name).firstOrNull;

/// A Duration's format, hh, mm or hh:mm: how its goal is picked and shown
/// (developer, 2026-11-08). The goal itself is always kept in hours.
enum GoalUnit { hours, minutes, hoursMinutes }

/// Null for none saved: hh:mm ([ModuleDef.format]).
GoalUnit? goalUnitFromName(String? name) => GoalUnit.values.where((e) => e.name == name).firstOrNull;

/// What a module's goal is judged on (developer, 2026-11-08): each entry on
/// its own, or each span of the tracker's schedule. A per-span goal counts
/// only while the schedule is on ([Tracker.goalActive]).
enum GoalBasis { perEntry, perSpan }

GoalBasis goalBasisFromName(String? name) =>
    GoalBasis.values.where((e) => e.name == name).firstOrNull ?? GoalBasis.perEntry;

/// One option of a Choice module, its weight toward the goal, and the
/// modules it holds: asked in an entry once the option is picked (developer,
/// 2026-11-13: nested tracking, "Treadmill" holding a Duration and a Speed).
/// Up to [kMaxModuleDepth] levels: a Choice held by an option may hold more,
/// one held by that may not. Their values sit in the entry's values beside
/// the others', by their own ids.
class ChoiceOption {
  const ChoiceOption(this.label, {this.weight, this.modules = const []});

  final String label;
  final double? weight;
  final List<ModuleDef> modules;

  Map<String, Object?> toJson() => {
        'label': label,
        'weight': weight,
        if (modules.isNotEmpty) 'modules': [for (final m in modules) m.toJson()],
      };

  factory ChoiceOption.fromJson(Object? json) {
    // The first model kept plain strings.
    if (json is String) return ChoiceOption(json);
    final m = (json as Map).cast<String, Object?>();
    return ChoiceOption(
      m['label'] as String,
      weight: (m['weight'] as num?)?.toDouble(),
      modules: [
        for (final e in (m['modules'] as List<dynamic>? ?? const [])) ?ModuleDef.fromJson((e as Map).cast<String, Object?>()),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChoiceOption &&
      other.label == label &&
      other.weight == weight &&
      encodeModuleDefs(other.modules) == encodeModuleDefs(modules);

  @override
  int get hashCode => Object.hash(label, weight, modules.length);
}

/// What a module's content is limited to, so two values fit one row of an
/// entry tile, each title over its value (developer, 2026-11-17): an
/// option's words, a Number's unit, the characters of a typed number.
const int kOptionMaxChars = 14, kUnitMaxChars = 5, kNumberMaxChars = 8;

/// How deep modules go: a tracker's own (0), those an option holds (1), and
/// those an option of those holds (2).
const int kMaxModuleDepth = 2;

/// One module of a tracker, e.g. "Weight" (number, kg), "Mood" (choice),
/// "Taken" (yes/no), "Sleep" (duration). [id] is stable once created: entries
/// key their values by it, not by [name], so renaming a module doesn't
/// orphan existing data.
///
/// Its goal ([goalMin], [goalMax], either or both) is its own, never the
/// tracker's, judged per [goalBasis]: on each entry, or on each span's
/// [aggregation] of the entries (a Yes/No counts the entries with its
/// [target] answer; a Choice sums its picks' weights).
class ModuleDef {
  final String id;
  final String name;
  final ModuleType type;

  /// A note field beside this module in an entry.
  final bool noteEnabled;

  /// The person's own words on what this module records ('' for none).
  final String description;
  final double? goalMin;
  final double? goalMax;

  /// What the goal is judged on: each entry, or each span of the schedule.
  final GoalBasis goalBasis;

  /// Yes/No: the answer aimed for (null: none).
  final bool? target;

  /// Number: how many decimals an entry takes (0 to 3).
  final int decimals;

  /// Number: a label such as "kg" or "ml".
  final String unit;

  /// Choice: the options, in order.
  final List<ChoiceOption> choices;

  /// Choice: several options may be picked in one entry.
  final bool multiSelect;

  /// How a span's entries combine toward the goal (Number, Duration, Choice).
  final NumericAggregation aggregation;

  /// Duration: count the whole span on the day it ends, the way sleep
  /// belongs to the day you wake up. Off, a span is split across days.
  final bool wholeOnEndDay;

  /// Duration: its format; null (saved before the editor always saved one,
  /// when "Default" followed a setting) is hh:mm ([format]).
  final GoalUnit? goalUnit;

  /// The tracker's primary module, at most one per tracker (developer,
  /// 2026-11-11): its amount is the tracker's overall number, and it comes
  /// first in Statistics and in an entry's values ([Tracker.primary]).
  final bool primary;

  /// Duration: a tracker's second or later one (developer, 2026-11-30: as
  /// many as needed). Its timing lives in the entry's values; the one without
  /// this is the entry's own start and end.
  final bool separate;

  /// The format it's recorded and shown in: its own, else hh:mm (developer,
  /// 2026-11-18: Settings' Durations and the editor's Default are gone).
  GoalUnit get format => goalUnit ?? GoalUnit.hoursMinutes;

  const ModuleDef({
    required this.id,
    required this.name,
    required this.type,
    this.noteEnabled = false,
    this.description = '',
    this.goalMin,
    this.goalMax,
    this.goalBasis = GoalBasis.perEntry,
    this.target,
    this.decimals = 0,
    this.unit = '',
    this.choices = const [],
    this.multiSelect = false,
    this.aggregation = NumericAggregation.sum,
    this.wholeOnEndDay = false,
    this.goalUnit,
    this.primary = false,
    this.separate = false,
  });

  bool get isNumber => type == ModuleType.number;
  bool get isDuration => type == ModuleType.duration;
  bool get isFlag => type == ModuleType.flag;
  bool get hasGoal => goalMin != null || goalMax != null;

  /// The weight of [label], 0 when it has none.
  double weightOf(String label) => choices.where((c) => c.label == label).firstOrNull?.weight ?? 0;

  /// Whether [amount] sits inside the goal (null: no goal).
  bool? meets(num amount) {
    if (!hasGoal) return null;
    return (goalMin == null || amount >= goalMin!) && (goalMax == null || amount <= goalMax!);
  }

  ModuleDef copyWith({
    String? name,
    bool? noteEnabled,
    String? description,
    double? goalMin,
    bool clearGoalMin = false,
    double? goalMax,
    bool clearGoalMax = false,
    GoalBasis? goalBasis,
    bool? target,
    bool clearTarget = false,
    int? decimals,
    String? unit,
    List<ChoiceOption>? choices,
    bool? multiSelect,
    NumericAggregation? aggregation,
    bool? wholeOnEndDay,
    GoalUnit? goalUnit,
    bool? primary,
    bool? separate,
  }) =>
      ModuleDef(
        id: id,
        name: name ?? this.name,
        type: type,
        noteEnabled: noteEnabled ?? this.noteEnabled,
        description: description ?? this.description,
        goalMin: clearGoalMin ? null : (goalMin ?? this.goalMin),
        goalMax: clearGoalMax ? null : (goalMax ?? this.goalMax),
        goalBasis: goalBasis ?? this.goalBasis,
        target: clearTarget ? null : (target ?? this.target),
        decimals: decimals ?? this.decimals,
        unit: unit ?? this.unit,
        choices: choices ?? this.choices,
        multiSelect: multiSelect ?? this.multiSelect,
        aggregation: aggregation ?? this.aggregation,
        wholeOnEndDay: wholeOnEndDay ?? this.wholeOnEndDay,
        goalUnit: goalUnit ?? this.goalUnit,
        primary: primary ?? this.primary,
        separate: separate ?? this.separate,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'noteEnabled': noteEnabled,
        'description': description,
        'goalMin': goalMin,
        'goalMax': goalMax,
        'goalBasis': goalBasis.name,
        'target': target,
        'decimals': decimals,
        'unit': unit,
        'choices': [for (final c in choices) c.toJson()],
        'multiSelect': multiSelect,
        'aggregation': aggregation.name,
        'wholeOnEndDay': wholeOnEndDay,
        'goalUnit': goalUnit?.name,
        if (primary) 'primary': true,
        if (separate) 'separate': true,
      };

  /// Null for a module of a kind that no longer exists.
  static ModuleDef? fromJson(Map<String, Object?> json) {
    final type = moduleTypeFromName(json['type'] as String);
    if (type == null) return null;
    return ModuleDef(
      id: json['id'] as String,
      name: json['name'] as String,
      type: type,
      noteEnabled: json['noteEnabled'] as bool? ?? false,
      description: json['description'] as String? ?? '',
      goalMin: (json['goalMin'] as num?)?.toDouble(),
      goalMax: (json['goalMax'] as num?)?.toDouble(),
      goalBasis: goalBasisFromName(json['goalBasis'] as String?),
      target: json['target'] as bool?,
      decimals: json['decimals'] as int? ?? 0,
      unit: json['unit'] as String? ?? '',
      choices: [for (final c in (json['choices'] as List<dynamic>? ?? const [])) ChoiceOption.fromJson(c)],
      multiSelect: json['multiSelect'] as bool? ?? false,
      aggregation: numericAggregationFromName(json['aggregation'] as String? ?? 'sum'),
      wholeOnEndDay: json['wholeOnEndDay'] as bool? ?? false,
      goalUnit: goalUnitFromName(json['goalUnit'] as String?),
      primary: json['primary'] as bool? ?? false,
      separate: json['separate'] as bool? ?? false,
    );
  }
}

String encodeModuleDefs(List<ModuleDef> modules) => jsonEncode(modules.map((m) => m.toJson()).toList());

List<ModuleDef> decodeModuleDefs(String json) => [
      for (final e in jsonDecode(json) as List<dynamic>) ?ModuleDef.fromJson((e as Map).cast<String, Object?>()),
    ];

/// The key of a module's note in an entry's values.
String noteKey(String moduleId) => 'note.$moduleId';
