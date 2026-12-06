import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../data/tracker_repository.dart';
import '../models/module.dart';
import '../models/schedule.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import '../stats/tracker_stats.dart';

/// A timer started with no tracker yet (the "+" held down, with more than one
/// tracker that can be timed): the tracker is set while it runs or when it's
/// done (developer, 2026-11-14). Kept in the app's preferences, not in the
/// entries, so nothing in a backup or an export holds a timer with nobody's
/// name on it; it isn't restored from a backup either.
class LooseTimer {
  const LooseTimer({required this.start, this.pausedAt, this.pausedMs = 0});

  final int start; // epoch ms
  final int? pausedAt; // epoch ms, while paused
  final int pausedMs;

  bool get paused => pausedAt != null;

  /// How long it has run, less its pauses.
  Duration length({DateTime? now}) {
    final end = pausedAt ?? (now ?? DateTime.now()).millisecondsSinceEpoch;
    return Duration(milliseconds: (end - start - pausedMs).clamp(0, 1 << 62));
  }

  Map<String, Object?> toJson() => {'start': start, 'pausedAt': pausedAt, 'pausedMs': pausedMs};

  static LooseTimer? fromJson(Object? raw) {
    if (raw is! Map || raw['start'] is! int) return null;
    return LooseTimer(
      start: raw['start'] as int,
      pausedAt: raw['pausedAt'] as int?,
      pausedMs: (raw['pausedMs'] as int?) ?? 0,
    );
  }
}

/// The preference that holds a [LooseTimer] (restoring a backup leaves it
/// alone).
const String kLooseTimerPrefsKey = 'timer.loose';

/// Every tracker and its entries, loaded eagerly (fine at personal-app
/// volumes). Takes an optional [repository] so tests can inject an in-memory one.
class TrackersProvider extends ChangeNotifier {
  TrackersProvider({TrackerRepository? repository}) : _repository = repository ?? TrackerRepository();

  final TrackerRepository _repository;
  final _uuid = const Uuid();

  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;

  List<Tracker> _trackers = [];
  List<Tracker> get trackers => List.unmodifiable(_trackers);

  final Map<String, List<TrackerEntry>> _entriesByTracker = {};

  /// Each tracker's entries as the read-only list [entriesFor] hands out: one
  /// per list (the same object until the entries change), so a widget can tell
  /// that nothing changed, and a build doesn't copy every entry (audit
  /// 2026-11-18: with 3,500 entries each call copied them all, many times a
  /// frame). A list is always replaced when its entries change, never
  /// changed in place.
  final Map<String, List<TrackerEntry>> _entryViews = {};

  void _setEntries(String trackerId, List<TrackerEntry> list) {
    _entriesByTracker[trackerId] = list;
    _entryViews[trackerId] = UnmodifiableListView(list);
  }

  LooseTimer? _loose;

  /// A timer running with no tracker yet, if any.
  LooseTimer? get looseTimer => _loose;

  Future<void> _saveLoose() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _loose == null ? await prefs.remove(kLooseTimerPrefsKey) : await prefs.setString(kLooseTimerPrefsKey, jsonEncode(_loose!.toJson()));
    } catch (_) {
      // No preferences (a test without any): it lives for the session.
    }
  }

  /// Starts one with no tracker, now; one already there is left as it is.
  Future<void> startLooseTimer() async {
    if (_loose != null) return;
    _loose = LooseTimer(start: DateTime.now().millisecondsSinceEpoch);
    notifyListeners();
    await _saveLoose();
  }

  Future<void> toggleLoosePause() async {
    final t = _loose;
    if (t == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    _loose = t.paused
        ? LooseTimer(start: t.start, pausedMs: t.pausedMs + (now - t.pausedAt!))
        : LooseTimer(start: t.start, pausedAt: now, pausedMs: t.pausedMs);
    notifyListeners();
    await _saveLoose();
  }

  Future<void> discardLooseTimer() async {
    if (_loose == null) return;
    _loose = null;
    notifyListeners();
    await _saveLoose();
  }

  /// Gives the timer with no tracker to [trackerId]: it runs on as that
  /// tracker's own (its start and its pauses kept), or, with [finish], is
  /// ended there (now, or where it was paused) and returned as the entry.
  Future<TrackerEntry?> assignLooseTimer(String trackerId, {bool finish = false}) async {
    final t = _loose;
    if (t == null) return null;
    // One timer a tracker: one already running there ends first.
    await stopTimer(trackerId);
    final now = DateTime.now().millisecondsSinceEpoch;
    // On a tracker with no Duration of the entry's own, its first one.
    final tracker = trackerById(trackerId);
    final module = tracker?.durationModule == null ? tracker?.durations.firstOrNull : null;
    var entry = TrackerEntry(
      id: _uuid.v4(),
      trackerId: trackerId,
      start: t.start,
      endedAt: finish ? (t.pausedAt ?? now) : null,
      running: !finish,
      values: {if (module != null) kTimerKey: module.id},
      lastModified: now,
      createdAt: now,
      pausedAt: finish ? null : t.pausedAt,
      pausedMs: t.pausedMs,
    ).settleTimer();
    await _repository.addEntry(entry);
    _setEntries(trackerId, [...entriesFor(trackerId), entry]..sort((a, b) => a.start.compareTo(b.start)));
    _loose = null;
    notifyListeners();
    await _saveLoose();
    return entry;
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kLooseTimerPrefsKey);
      _loose = raw == null ? null : LooseTimer.fromJson(jsonDecode(raw));
    } catch (_) {
      _loose = null;
    }
    _trackers = await _repository.getTrackers();
    _entriesByTracker.clear();
    _entryViews.clear();
    for (final tracker in _trackers) {
      _setEntries(tracker.id, await _repository.getEntriesForTracker(tracker.id));
    }
    _isLoaded = true;
    notifyListeners();
  }

  Tracker? trackerById(String id) => _trackers.where((t) => t.id == id).firstOrNull;

  List<TrackerEntry> entriesFor(String trackerId) => _entryViews[trackerId] ?? const [];

  TrackerStats? statsFor(String trackerId, {DateTime? now}) {
    final tracker = _trackers.firstWhere((t) => t.id == trackerId);
    return computeTrackerStats(tracker: tracker, entries: entriesFor(trackerId), now: now);
  }

  /// The running timer of a tracker, if any (at most one per tracker).
  TrackerEntry? runningEntryFor(String trackerId) {
    for (final e in entriesFor(trackerId).reversed) {
      if (e.running) return e;
    }
    return null;
  }

  Future<Tracker> createTracker({
    required String name,
    required int colorValue,
    required List<ModuleDef> modules,
    String? icon,
    bool withTime = false,
    bool noteEnabled = false,
    String description = '',
    TrackerSchedule? schedule,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final tracker = Tracker(
      id: _uuid.v4(),
      name: name,
      colorValue: colorValue,
      icon: icon,
      withTime: withTime,
      noteEnabled: noteEnabled,
      description: description,
      createdAt: now,
      modules: modules,
      schedule: schedule,
      lastModified: now,
    );
    await _repository.upsertTracker(tracker);
    _trackers = [..._trackers, tracker];
    _setEntries(tracker.id, []);
    notifyListeners();
    return tracker;
  }

  /// Replaces the tracker with [updated] (stamping `lastModified`). The edit
  /// page builds the whole new definition, so there's no per-module plumbing.
  /// [renamed] holds the Choice options given new words, by module id, old
  /// words to new: every entry that picked one now picks the new words.
  Future<void> saveTracker(Tracker updated, {Map<String, Map<String, String>> renamed = const {}}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final stamped = updated.copyWith(lastModified: now);
    await _repository.upsertTracker(stamped);
    if (renamed.isNotEmpty) await _renamePicks(stamped.id, renamed, now);
    _trackers = [
      for (final t in _trackers) if (t.id == stamped.id) stamped else t,
    ];
    notifyListeners();
  }

  /// Rewrites the picks of tracker [id]'s entries by [renamed] (see
  /// [saveTracker]): a pick is a string, or a list of them for a Choice
  /// taking several. All the renames apply at once, so two options may swap
  /// words.
  Future<void> _renamePicks(String id, Map<String, Map<String, String>> renamed, int now) async {
    final changed = <String, TrackerEntry>{};
    for (final entry in entriesFor(id)) {
      Map<String, Object?>? values;
      for (final r in renamed.entries) {
        final v = entry.values[r.key];
        Object? next;
        if (v is String && r.value.containsKey(v)) {
          next = r.value[v];
        } else if (v is List && v.any((e) => r.value.containsKey('$e'))) {
          next = <Object?>{for (final e in v) r.value['$e'] ?? e}.toList();
        } else {
          continue;
        }
        values ??= {...entry.values};
        values[r.key] = next;
      }
      if (values != null) changed[entry.id] = entry.copyWith(values: values, lastModified: now);
    }
    if (changed.isEmpty) return;
    for (final e in changed.values) {
      await _repository.addEntry(e);
    }
    _setEntries(id, [for (final e in entriesFor(id)) changed[e.id] ?? e]);
  }

  Future<void> deleteTracker(String id) async {
    await _repository.deleteTracker(id);
    _trackers = _trackers.where((t) => t.id != id).toList();
    _entriesByTracker.remove(id);
    _entryViews.remove(id);
    notifyListeners();
  }

  Future<void> setPinned(String id, bool pinned) async {
    final tracker = _trackers.firstWhere((t) => t.id == id);
    await saveTracker(tracker.copyWith(pinned: pinned));
  }

  /// Persists a new manual order (Database tab drag-reorder): [orderedIds]
  /// lists every tracker id in its new display order.
  /// The new order shows at once, then is written: waiting for the writes
  /// first showed the old order for a moment after a drop (developer,
  /// 2026-11-13; OpenFinances's categories had the same cause).
  Future<void> reorder(List<String> orderedIds) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final byId = {for (final t in _trackers) t.id: t};
    final updated = <Tracker>[];
    for (var i = 0; i < orderedIds.length; i++) {
      final tracker = byId.remove(orderedIds[i]);
      if (tracker == null) continue;
      updated.add(tracker.copyWith(sortOrder: i, lastModified: now));
    }
    // Any not named keep their place after the rest.
    _trackers = [...updated, ...byId.values];
    notifyListeners();
    for (final t in updated) {
      await _repository.upsertTracker(t);
    }
  }

  Future<TrackerEntry> addEntry(
    String trackerId, {
    required Map<String, Object?> values,
    DateTime? start,
    DateTime? endedAt,
    bool running = false,
    String? note,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final entry = TrackerEntry(
      id: _uuid.v4(),
      trackerId: trackerId,
      start: (start ?? DateTime.now()).millisecondsSinceEpoch,
      endedAt: running ? null : endedAt?.millisecondsSinceEpoch,
      running: running,
      values: values,
      note: (note == null || note.trim().isEmpty) ? null : note.trim(),
      lastModified: now,
      createdAt: now,
    );
    await _repository.addEntry(entry);
    _setEntries(trackerId, [...entriesFor(trackerId), entry]..sort((a, b) => a.start.compareTo(b.start)));
    notifyListeners();
    return entry;
  }

  /// Rewrites an existing entry (edit / backdate). Uses the same
  /// insert-or-replace path as adding, keyed by id.
  Future<void> updateEntry(TrackerEntry entry) async {
    final stamped = entry.copyWith(lastModified: DateTime.now().millisecondsSinceEpoch);
    await _repository.addEntry(stamped);
    _setEntries(entry.trackerId, [
      for (final e in entriesFor(entry.trackerId)) if (e.id == stamped.id) stamped else e,
    ]..sort((a, b) => a.start.compareTo(b.start)));
    notifyListeners();
  }

  /// Starts a timer with [values] prefilled (e.g. a preset). If one is already
  /// running it's stopped first: one running timer per tracker, so switching
  /// activity is a single tap.
  Future<void> startTimer(String trackerId, {Map<String, Object?> values = const {}}) async {
    await stopTimer(trackerId);
    final tracker = trackerById(trackerId);
    final module = tracker?.durationModule == null ? tracker?.durations.firstOrNull : null;
    await addEntry(trackerId, values: {if (module != null) kTimerKey: module.id, ...values}, running: true);
  }

  /// Ends the running timer: now, or, while it's paused, when it was paused
  /// (it stopped then).
  /// Resolves to the entry it ended (null: none was running).
  Future<TrackerEntry?> stopTimer(String trackerId) async {
    final running = runningEntryFor(trackerId);
    if (running == null) return null;
    final ended = running
        .copyWith(
          endedAt: running.pausedAt ?? DateTime.now().millisecondsSinceEpoch,
          running: false,
          clearPausedAt: true,
        )
        .settleTimer();
    await updateEntry(ended);
    return ended;
  }

  /// Pauses the running timer, or carries it on if it's paused: the time
  /// in between isn't part of its length.
  Future<void> togglePause(String trackerId) async {
    final running = runningEntryFor(trackerId);
    if (running == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    await updateEntry(running.paused
        ? running.copyWith(clearPausedAt: true, pausedMs: running.pausedMs + (now - running.pausedAt!))
        : running.copyWith(pausedAt: now));
  }

  Future<void> deleteEntry(String trackerId, String entryId) async {
    await _repository.deleteEntry(entryId);
    _setEntries(trackerId, entriesFor(trackerId).where((e) => e.id != entryId).toList());
    notifyListeners();
  }
}
