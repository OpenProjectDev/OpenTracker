import 'package:opentracker/data/tracker_repository.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';

/// In-memory stand-in for [TrackerRepository]: real sqflite and path_provider
/// need native plumbing that `flutter test` lacks. Injected through
/// TrackersProvider's `repository` parameter.
class FakeTrackerRepository implements TrackerRepository {
  final Map<String, Tracker> _trackers = {};
  final Map<String, TrackerEntry> _entries = {};

  @override
  Future<List<Tracker>> getTrackers() async => _trackers.values.toList()
    ..sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      return byOrder != 0 ? byOrder : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  @override
  Future<void> upsertTracker(Tracker tracker) async {
    _trackers[tracker.id] = tracker;
  }

  @override
  Future<void> deleteTracker(String id) async {
    _trackers.remove(id);
    _entries.removeWhere((_, e) => e.trackerId == id);
  }

  @override
  Future<List<TrackerEntry>> getEntriesForTracker(String trackerId) async =>
      _entries.values.where((e) => e.trackerId == trackerId).toList()..sort((a, b) => a.start.compareTo(b.start));

  @override
  Future<void> addEntry(TrackerEntry entry) async {
    _entries[entry.id] = entry;
  }

  @override
  Future<void> deleteEntry(String id) async {
    _entries.remove(id);
  }
}
