import 'dart:convert';

import 'module.dart';
import 'period.dart' show localDay;

/// Under this key in an entry's values: which of its Duration's start and end
/// the person chose, when [TrackerEntry.endedAt] doesn't say (developer,
/// 2026-11-30: both optional). Without it an ended entry has both and any
/// other has neither (a running one its start). [kRangeNone]: a length with
/// neither; [kRangeStart], [kRangeEnd]: that one alone, with no length, its
/// time in [TrackerEntry.start]. No module's id: nothing else reads it.
const String kRangeKey = '~range';
const String kRangeNone = 'none', kRangeStart = 'start', kRangeEnd = 'end';

/// The entry's own time, epoch ms, when the person chose one that its
/// Duration's start or end doesn't say (developer, 2026-11-30: the time and
/// the Duration are two things).
const String kTimeKey = '~at';

/// On a running entry: the separate Duration the timer is timing (absent: the
/// entry's own).
const String kTimerKey = '~timer';

/// While a separate Duration is timed: the entry's own Duration as it was
/// (`start`, `end`, `range`), put back when the timer ends.
const String kStashKey = '~stash';

/// A separate Duration's chosen start and end (`from`, `to`, epoch ms); its
/// length, in minutes, is under its module's id.
String spanKey(String moduleId) => '~span.$moduleId';

/// One logged entry of a tracker. [values] is keyed by module id (stable
/// across renames), for every module but Duration: `number` a double, `yesNo`
/// a bool, `choice` a list of option labels. A module's note is under
/// [noteKey]; the whole entry's is [note]. Modules left blank have no key.
///
/// [start] is the entry's own time, editable. On a timed tracker the length
/// is `endedAt - start` less the time it was paused ([pausedMs]): a timer has
/// [running] true and no [endedAt] while it runs (and [pausedAt] while it's
/// paused), a typed length sets `endedAt = start + length` with no pause, and
/// an optional Duration module left empty means no [endedAt] and not running.
/// Its start and end are each optional to the person ([kRangeKey]).
class TrackerEntry {
  final String id;
  final String trackerId;
  final int start; // epoch ms
  final int? endedAt; // epoch ms
  final bool running;
  final Map<String, Object?> values;
  final String? note;
  final int lastModified;

  /// While a running timer is paused: since when (epoch ms).
  final int? pausedAt;

  /// How long the timer has been paused in all, before [pausedAt] (ms).
  final int pausedMs;

  /// When it was added (epoch ms), whatever its own time: a backdated entry
  /// or last night's sleep is added later than it starts. Suggestions learn
  /// from it. Never changes once set.
  final int createdAt;

  const TrackerEntry({
    required this.id,
    required this.trackerId,
    required this.start,
    this.endedAt,
    this.running = false,
    required this.values,
    this.note,
    required this.lastModified,
    int? createdAt,
    this.pausedAt,
    this.pausedMs = 0,
  }) : createdAt = createdAt ?? lastModified;

  /// A running timer that is paused.
  bool get paused => running && pausedAt != null;

  DateTime get startDateTime => DateTime.fromMillisecondsSinceEpoch(start);
  DateTime? get endedAtDateTime => endedAt == null ? null : DateTime.fromMillisecondsSinceEpoch(endedAt!);

  /// The entry's length: start to end, or "so far" while running (up to
  /// the pause while paused), less the time it was paused. Null when it has
  /// neither an end nor a running timer.
  Duration? length({DateTime? now}) {
    final endMs = endedAt ?? (running ? (pausedAt ?? (now ?? DateTime.now()).millisecondsSinceEpoch) : null);
    if (endMs == null) return null;
    return Duration(milliseconds: (endMs - start - pausedMs).clamp(0, 1 << 62));
  }

  /// The moment the entry belongs to: the time chosen for it ([kTimeKey]),
  /// else its end when [onEnd] and it has ended (sleep belongs to the day you
  /// wake up), otherwise its start.
  DateTime moment({required bool onEnd}) {
    final kept = onEnd ? _endMoments : _startMoments;
    return kept[this] ??= () {
      final chosen = values[kTimeKey];
      if (chosen is int) return DateTime.fromMillisecondsSinceEpoch(chosen);
      return (onEnd && endedAt != null) ? endedAtDateTime! : startDateTime;
    }();
  }

  /// An entry never changes, so what is worked out from it is kept beside it
  /// (audit 2026-12-01: statistics asked each entry thousands of times).
  static final Expando<DateTime> _startMoments = Expando(), _endMoments = Expando();

  /// The day [moment] falls on (local midnight). Worked out once for an
  /// entry: a local DateTime is slow to make, and a list of thousands asked
  /// for each one's day several times on every change.
  DateTime day({required bool onEnd}) {
    final kept = onEnd ? _endDays : _startDays;
    return kept[this] ??= () {
      final m = moment(onEnd: onEnd);
      return localDay(m.year, m.month, m.day);
    }();
  }

  static final Expando<DateTime> _startDays = Expando(), _endDays = Expando();

  /// This entry as the tracker's Duration [m] sees it: that Duration's own
  /// start, end, pauses and timer in [start], [endedAt], [running] and the
  /// rest, so everything that reads a length or counts hours reads [m]'s.
  TrackerEntry spanOf(ModuleDef m) => (_spans[m] ??= Expando())[this] ??= _spanOf(m);

  /// By the module's own definition: an edited one is another object.
  static final Expando<Expando<TrackerEntry>> _spans = Expando();

  TrackerEntry _spanOf(ModuleDef m) {
    final timed = values[kTimerKey];
    final plain = {...values}..remove(kTimeKey);
    TrackerEntry as(int start, int? end, Map<String, Object?> values, [int pausedMs = 0]) => TrackerEntry(
          id: id,
          trackerId: trackerId,
          start: start,
          endedAt: end,
          pausedMs: pausedMs,
          values: values,
          note: note,
          lastModified: lastModified,
          createdAt: createdAt,
        );
    if (!m.separate) {
      // The timer is another's: the entry's own is as it was put aside.
      if (running && timed != null) return _unstashed(plain);
      return copyWith(values: plain);
    }
    if (running && timed == m.id) return copyWith(values: plain);
    final span = values[spanKey(m.id)];
    final from = span is Map ? (span['from'] as num?)?.toInt() : null;
    final to = span is Map ? (span['to'] as num?)?.toInt() : null;
    // The entry's time, where a length alone belongs.
    final chosen = values[kTimeKey];
    final at = chosen is int ? chosen : start;
    final minutes = values[m.id];
    if (minutes is! num) return as(from ?? to ?? at, null, plain);
    final length = (minutes * 60000).round();
    // Start and end further apart than the length: a timer's pauses are
    // between them, and it ended at [to] (audit 2026-11-30: it read as ended
    // that much earlier, on the day before at times).
    if (from != null && to != null && to - from > length) return as(from, to, plain, to - from - length);
    final begin = from ?? (to != null ? to - length : (m.wholeOnEndDay ? at - length : at));
    return as(begin, begin + length, plain);
  }

  /// Whether the person chose [m]'s start, and its end: the rest of what
  /// [spanOf] says was only placed by a length (or the entry's time).
  ({bool start, bool end}) chosenEnds(ModuleDef m) {
    final span = spanOf(m);
    if (span.running) return (start: true, end: false);
    if (m.separate) {
      final kept = values[spanKey(m.id)];
      return (start: kept is Map && kept['from'] != null, end: kept is Map && kept['to'] != null);
    }
    return switch (span.values[kRangeKey]) {
      kRangeNone => (start: false, end: false),
      kRangeStart => (start: true, end: false),
      kRangeEnd => (start: false, end: true),
      _ => (start: span.endedAt != null, end: span.endedAt != null),
    };
  }

  /// The entry's own Duration as [kStashKey] holds it, not running.
  TrackerEntry _unstashed(Map<String, Object?> from) {
    final stash = from[kStashKey];
    final kept = {...from}
      ..remove(kStashKey)
      ..remove(kTimerKey)
      ..remove(kRangeKey);
    final range = stash is Map ? stash['range'] : null;
    if (range != null) kept[kRangeKey] = range;
    return TrackerEntry(
      id: id,
      trackerId: trackerId,
      start: (stash is Map ? (stash['start'] as num?)?.toInt() : null) ?? start,
      endedAt: stash is Map ? (stash['end'] as num?)?.toInt() : null,
      values: kept,
      note: note,
      lastModified: lastModified,
      createdAt: createdAt,
    );
  }

  /// A timer that has ended ([endedAt] set, not running) on a separate
  /// Duration: its length and span move to that module, and the entry's own
  /// Duration comes back. Any other entry is itself.
  TrackerEntry settleTimer() {
    final timed = values[kTimerKey];
    final end = endedAt;
    if (timed is! String || running || end == null) return this;
    final length = this.length()!;
    final own = _unstashed(values);
    final kept = {
      ...own.values,
      timed: length.inMilliseconds / 60000,
      spanKey(timed): {'from': start, 'to': end},
    };
    // The entry's time stays when the timer started.
    if (own.start != start) kept.putIfAbsent(kTimeKey, () => start);
    return TrackerEntry(
      id: id,
      trackerId: trackerId,
      start: own.start,
      endedAt: own.endedAt,
      values: kept,
      note: note,
      lastModified: lastModified,
      createdAt: createdAt,
    );
  }

  /// The primary module's value for this entry, if the tracker has one and
  /// this entry filled it in.
  double? primaryValue(String? primaryModuleId) {
    if (primaryModuleId == null) return null;
    final raw = values[primaryModuleId];
    return raw is num ? raw.toDouble() : null;
  }

  /// A Choice module's picks in this entry, in any form it was saved in (a
  /// single option was a plain string in the first model).
  List<String> picks(String moduleId) {
    final raw = values[moduleId];
    if (raw is String) return [raw];
    if (raw is List) return [for (final v in raw) '$v'];
    return const [];
  }

  /// [module]'s amount in this entry, toward its goal: a Yes/No's 1 when it
  /// holds the target answer (Yes, when none is set), else 0; a Number's
  /// value; a Duration's hours; a Choice's summed weights; a Flag's 1. Null
  /// when the entry has nothing for it.
  double? amountOf(ModuleDef module, {DateTime? now}) {
    switch (module.type) {
      case ModuleType.yesNo:
        final v = values[module.id];
        if (v is! bool) return null;
        return v == (module.target ?? true) ? 1 : 0;
      case ModuleType.number:
        final v = values[module.id];
        return v is num ? v.toDouble() : null;
      case ModuleType.duration:
        // One an option holds: its typed minutes. One of the tracker's own:
        // its length as it sees the entry.
        final v = values[module.id];
        if (!module.separate && v is num) return v / 60;
        final l = spanOf(module).length(now: now);
        return l == null ? null : l.inMicroseconds / Duration.microsecondsPerHour;
      case ModuleType.choice:
        final p = picks(module.id);
        if (p.isEmpty) return null;
        return p.fold<double>(0, (sum, label) => sum + module.weightOf(label));
      case ModuleType.flag:
        // The entry is the record: it counts one.
        return 1;
    }
  }

  TrackerEntry copyWith({
    int? start,
    int? endedAt,
    bool clearEndedAt = false,
    bool? running,
    Map<String, Object?>? values,
    String? note,
    bool clearNote = false,
    int? lastModified,
    int? pausedAt,
    bool clearPausedAt = false,
    int? pausedMs,
  }) =>
      TrackerEntry(
        id: id,
        trackerId: trackerId,
        start: start ?? this.start,
        endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
        running: running ?? this.running,
        values: values ?? this.values,
        note: clearNote ? null : (note ?? this.note),
        lastModified: lastModified ?? this.lastModified,
        createdAt: createdAt,
        pausedAt: clearPausedAt ? null : (pausedAt ?? this.pausedAt),
        pausedMs: pausedMs ?? this.pausedMs,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'tracker_id': trackerId,
        'start': start,
        'ended_at': endedAt,
        'running': running ? 1 : 0,
        'values_json': jsonEncode(values),
        'note': note,
        'last_modified': lastModified,
        'created_at': createdAt,
        'paused_at': pausedAt,
        'paused_ms': pausedMs,
      };

  factory TrackerEntry.fromMap(Map<String, Object?> map) => TrackerEntry(
        id: map['id'] as String,
        trackerId: map['tracker_id'] as String,
        start: map['start'] as int,
        endedAt: map['ended_at'] as int?,
        running: ((map['running'] as int?) ?? 0) != 0,
        values: (jsonDecode(map['values_json'] as String) as Map<String, dynamic>).cast<String, Object?>(),
        note: map['note'] as String?,
        lastModified: map['last_modified'] as int,
        createdAt: map['created_at'] as int?,
        pausedAt: map['paused_at'] as int?,
        pausedMs: (map['paused_ms'] as int?) ?? 0,
      );
}
