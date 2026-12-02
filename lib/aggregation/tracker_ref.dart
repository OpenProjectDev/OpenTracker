import '../pages/tracker/blank_timer.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import '../providers/trackers_provider.dart';
import '../stats/period_stats.dart';
import '../stats/tracker_stats.dart';

/// A handle to one tracker and its entries, so the Home, Statistics and
/// Database tabs can list trackers together, compute their stats and perform
/// their one-tap action.
class TrackerRef {
  const TrackerRef({required this.tracker, required this.entries});

  final Tracker tracker;
  final List<TrackerEntry> entries;

  String get id => tracker.id;
  String get name => tracker.name;
  int get colorValue => tracker.colorValue;
  bool get pinned => tracker.pinned;
  int get sortOrder => tracker.sortOrder;
  DateTime get createdAt => DateTime.fromMillisecondsSinceEpoch(tracker.createdAt);

  /// False for a tracker nothing drives (no primary number module, no primary
  /// source): nothing for the goal/streak engine or correlation to compute.
  bool get supportsStats => tracker.hasStats;

  /// Null when [supportsStats] is false.
  PeriodGoalStats? stats({DateTime? now}) => computeTrackerStats(tracker: tracker, entries: entries, now: now);
}

/// Every tracker, sorted by the person's manual order.
List<TrackerRef> allTrackerRefs(BuildContext context) {
  final provider = context.watch<TrackersProvider>();
  final refs = [
    for (final t in provider.trackers) TrackerRef(tracker: t, entries: provider.entriesFor(t.id)),
  ];
  refs.sort((a, b) {
    final byOrder = a.sortOrder.compareTo(b.sortOrder);
    return byOrder != 0 ? byOrder : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return refs;
}

void deleteTrackerRef(BuildContext context, TrackerRef ref) => context.read<TrackersProvider>().deleteTracker(ref.id);

/// Persists a manual reorder (Database tab drag-reorder): [orderedIds] lists
/// every tracker id in its new order.
void reorderTrackerRefs(BuildContext context, List<String> orderedIds) =>
    context.read<TrackersProvider>().reorder(orderedIds);

/// The Home tab's chip action. A timed tracker toggles its timer; a tracker
/// whose only module is one Yes/No logs "yes", one whose only module is a
/// Flag logs an entry. Anything else returns false so the caller opens the
/// entry form, rather than guessing values.
Future<bool> performQuickAction(BuildContext context, TrackerRef ref) async {
  final provider = context.read<TrackersProvider>();
  final t = ref.tracker;
  if (t.isTimed) {
    // With presets, the preset chips are the fast way to pick *what* is being
    // timed; this chip is start-blank / stop.
    if (provider.runningEntryFor(ref.id) != null) {
      await finishTimer(context, ref.id);
    } else {
      await provider.startTimer(ref.id);
    }
    return true;
  }
  final yesNo = t.soleYesNo;
  if (yesNo != null) {
    await provider.addEntry(ref.id, values: {yesNo.id: true});
    return true;
  }
  if (t.modules.length == 1 && t.modules.single.isFlag) {
    await provider.addEntry(ref.id, values: const {});
    return true;
  }
  return false;
}
