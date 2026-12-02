import 'dart:convert';

import 'module.dart';
import 'numeric_aggregation.dart';
import 'period.dart';
import 'schedule.dart';

export 'period.dart' show PeriodUnit, PeriodBasis, periodUnitFromName, periodBasisFromName;

/// What a tracker's overall number counts when it has no Number module: how
/// many entries, or how much time they cover. Derived, never chosen.
enum PrimarySource { count, duration }

/// The icon a tracker has until the person picks another (developer,
/// 2026-11-08): plain bars, which say nothing about the data.
const String kDefaultTrackerIcon = 'chart-simple';

/// A tracker: a title, a color and an icon, plus at least one module, chosen
/// by the person (developer, 2026-11-08). There are no tracker types.
///
/// - [withTime]: entries keep their time, hour and minute; off (the default),
///   only the day.
/// - [noteEnabled]: no longer read: every entry takes a note (developer,
///   2026-11-10). Kept in the table and backups.
/// - [description]: the person's own words on what it tracks ('' for none).
/// - [schedule]: null (the default) lets entries come freely and judges each
///   module's goal per entry; set, goals are judged per span.
///
/// A tracker is timed exactly when it has a Duration module; its entries
/// then have a length, filled by a live timer or typed.
class Tracker {
  final String id;
  final String name;
  final int colorValue;

  /// The icon's name in the app's icon set (null: none picked; it shows
  /// [kDefaultTrackerIcon]).
  final String? icon;

  /// The icon to draw.
  String get iconName => icon ?? kDefaultTrackerIcon;
  final bool withTime;
  final bool noteEnabled;
  final String description;
  final int createdAt;
  final List<ModuleDef> modules;
  final TrackerSchedule? schedule;
  final int lastModified;
  final bool pinned;
  final int sortOrder;

  const Tracker({
    required this.id,
    required this.name,
    required this.colorValue,
    this.icon,
    this.withTime = false,
    this.noteEnabled = false,
    this.description = '',
    required this.createdAt,
    required this.modules,
    this.schedule,
    required this.lastModified,
    this.pinned = false,
    int? sortOrder,
  }) : sortOrder = sortOrder ?? createdAt;

  ModuleDef? moduleById(String? id) => id == null ? null : allModules.where((m) => m.id == id).firstOrNull;

  /// Every module, those its options hold too, each followed by the ones
  /// its options hold, in order.
  List<ModuleDef> get allModules => [for (final n in tree) n.module];

  /// Every module with where it sits: the option holding it (null: the
  /// tracker's own) and the module that option belongs to.
  List<NestedModule> get tree => _trees[this] ??= _tree();

  /// Worked out once per tracker (it's read for every value of every row).
  static final Expando<List<NestedModule>> _trees = Expando();

  List<NestedModule> _tree() {
    final out = <NestedModule>[];
    void walk(ModuleDef m, ModuleDef? parent, String? option, int depth) {
      out.add(NestedModule(m, parent, option, depth));
      if (m.type != ModuleType.choice) return;
      for (final o in m.choices) {
        for (final c in o.modules) {
          walk(c, m, o.label, depth + 1);
        }
      }
    }

    for (final m in modules) {
      walk(m, null, null, 0);
    }
    return List.unmodifiable(out);
  }

  /// Whether [id] is a module an option holds.
  bool isNested(String id) => tree.any((n) => n.module.id == id && n.depth > 0);

  /// [values] without the values of modules held by options not picked in
  /// them (an option unpicked drops what it held).
  Map<String, Object?> activeValues(Map<String, Object?> values) {
    final off = <String>{};
    for (final n in tree) {
      final parent = n.parent;
      if (parent == null) continue;
      final v = values[parent.id];
      final picks = v is List ? v.map((e) => '$e').toList() : (v == null ? const <String>[] : ['$v']);
      // A pick no option has any more (the option was renamed): which one
      // held what can't be told, so nothing it may have held is dropped
      // (audit 2026-11-13: a rename lost them on the entry's next save).
      final labels = {for (final c in parent.choices) c.label};
      if (!off.contains(parent.id) && picks.any((p) => !labels.contains(p))) continue;
      final picked = off.contains(parent.id) ? false : picks.contains(n.option);
      if (!picked) off.add(n.module.id);
    }
    return {
      for (final e in values.entries)
        if (!off.contains(e.key) && !off.any((id) => e.key == noteKey(id))) e.key: e.value,
    };
  }

  /// The tracker's own Durations, in order.
  List<ModuleDef> get durations => [for (final m in modules) if (m.isDuration) m];

  /// The Duration that is an entry's own start and end, if there is one (the
  /// others keep theirs in the entry's values: [ModuleDef.separate]).
  ModuleDef? get durationModule => modules.where((m) => m.isDuration && !m.separate).firstOrNull;

  /// Timed exactly when it has that Duration.
  bool get isTimed => durationModule != null;

  /// Whether an entry counts whole on the day it ends (sleep), rather than
  /// split across days by overlap.
  bool get wholeOnEndDay => durationModule?.wholeOnEndDay ?? false;

  /// The modules whose values live in an entry's `values` (all but the
  /// Duration that is the entry's own length, and Flag, the entry itself),
  /// those options hold among them, after the module holding them.
  List<ModuleDef> get valueModules => [
        for (final n in tree)
          if (!n.module.isFlag && (n.depth > 0 || !n.module.isDuration || n.module.separate)) n.module,
      ];

  /// The option holding [id], if an option holds it.
  String? optionOf(String id) => tree.where((n) => n.module.id == id).firstOrNull?.option;

  /// The tracker's one Flag module, if it has one.
  ModuleDef? get flagModule => modules.where((m) => m.isFlag).firstOrNull;

  /// [m]'s goal is judged on each span: it says so, and the schedule is on.
  bool judgedPerSpan(ModuleDef m) => m.goalBasis == GoalBasis.perSpan && schedule != null;

  /// [m] has a goal that counts now: a per-span one needs the schedule on.
  bool goalActive(ModuleDef m) => m.hasGoal && (m.goalBasis == GoalBasis.perEntry || schedule != null);

  /// The tracker's only module is one Yes/No.
  ModuleDef? get soleYesNo =>
      (modules.length == 1 && modules.single.type == ModuleType.yesNo) ? modules.single : null;

  /// On a tracker whose only module is one Yes/No: an answer other than its
  /// target (Yes, when none is set). It is kept and shown, but counts and the
  /// like count only the target, which tells a miss apart from a span with no
  /// entry. (developer, 2026-11-07)
  bool isMiss(Map<String, Object?> values) {
    final yesNo = soleYesNo;
    if (yesNo == null) return false;
    final v = values[yesNo.id];
    return v is bool && v != (yesNo.target ?? true);
  }

  // The tracker's overall number, for goals and the universal insights: its
  // primary module's (a Number's amount, a Duration's time, any other's
  // entries).

  /// The primary module: the one marked (developer, 2026-11-11: one per
  /// tracker, never none; 2026-11-13); a tracker saved before marking had
  /// one: its first Number, else its Duration, else its first module.
  ModuleDef? get primary =>
      modules.where((m) => m.primary).firstOrNull ??
      modules.where((m) => m.isNumber).firstOrNull ??
      modules.where((m) => m.isDuration).firstOrNull ??
      modules.firstOrNull;

  /// The Number module the tracker's overall number follows: the primary,
  /// when it's a Number.
  ModuleDef? get primaryModule {
    final p = primary;
    return p != null && p.isNumber ? p : null;
  }

  PrimarySource get primarySource => primary?.isDuration ?? false ? PrimarySource.duration : PrimarySource.count;

  /// [list] with the primary module first (and what its options hold right
  /// after it), the rest in their order.
  List<ModuleDef> primaryFirst(List<ModuleDef> list) {
    final p = primary;
    if (p == null) return list;
    final ids = {p.id};
    for (final n in tree) {
      if (n.parent != null && ids.contains(n.parent!.id)) ids.add(n.module.id);
    }
    return [...list.where((m) => ids.contains(m.id)), ...list.where((m) => !ids.contains(m.id))];
  }

  NumericAggregation get aggregation => primaryModule?.aggregation ?? NumericAggregation.sum;

  /// Every tracker has an overall number.
  bool get hasStats => true;

  /// The span goals are judged over: the schedule's, else a day (which the
  /// overall number uses when there is no schedule).
  PeriodUnit get periodUnit => schedule?.unit ?? PeriodUnit.day;
  int get periodLength => schedule?.length ?? 1;
  PeriodBasis get periodBasis => schedule?.basis ?? PeriodBasis.calendar;

  Tracker copyWith({
    String? name,
    int? colorValue,
    String? icon,
    bool clearIcon = false,
    bool? withTime,
    bool? noteEnabled,
    String? description,
    List<ModuleDef>? modules,
    TrackerSchedule? schedule,
    bool clearSchedule = false,
    int? lastModified,
    bool? pinned,
    int? sortOrder,
  }) {
    return Tracker(
      id: id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      icon: clearIcon ? null : (icon ?? this.icon),
      withTime: withTime ?? this.withTime,
      noteEnabled: noteEnabled ?? this.noteEnabled,
      description: description ?? this.description,
      createdAt: createdAt,
      modules: modules ?? this.modules,
      schedule: clearSchedule ? null : (schedule ?? this.schedule),
      lastModified: lastModified ?? this.lastModified,
      pinned: pinned ?? this.pinned,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'color_value': colorValue,
        'icon': icon,
        'with_time': withTime ? 1 : 0,
        'note_enabled': noteEnabled ? 1 : 0,
        'description': description.isEmpty ? null : description,
        'created_at': createdAt,
        'modules_json': encodeModuleDefs(modules),
        'schedule_json': schedule == null ? null : jsonEncode(schedule!.toJson()),
        'last_modified': lastModified,
        'pinned': pinned ? 1 : 0,
        'sort_order': sortOrder,
      };

  factory Tracker.fromMap(Map<String, Object?> map) => Tracker(
        id: map['id'] as String,
        name: map['name'] as String,
        colorValue: map['color_value'] as int,
        icon: map['icon'] as String?,
        withTime: (map['with_time'] as int? ?? 0) != 0,
        noteEnabled: (map['note_enabled'] as int? ?? 0) != 0,
        description: map['description'] as String? ?? '',
        createdAt: map['created_at'] as int,
        modules: decodeModuleDefs(map['modules_json'] as String),
        schedule: map['schedule_json'] == null
            ? null
            : TrackerSchedule.fromJson((jsonDecode(map['schedule_json'] as String) as Map).cast<String, Object?>()),
        lastModified: map['last_modified'] as int,
        pinned: (map['pinned'] as int) != 0,
        sortOrder: map['sort_order'] as int,
      );
}

/// A module and where it sits in its tracker ([Tracker.tree]).
class NestedModule {
  const NestedModule(this.module, this.parent, this.option, this.depth);

  final ModuleDef module;

  /// The Choice whose option holds it; null for the tracker's own.
  final ModuleDef? parent;

  /// That option's label.
  final String? option;

  /// 0 for the tracker's own, 1 under an option, 2 under one of those.
  final int depth;
}
