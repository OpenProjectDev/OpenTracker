// What starts and ends a timer from outside a tracker's own sheet
// (developer, 2026-11-14): the bar's "+" held down starts a blank timer, and
// a timer that is done opens its entry sheet, its start and end filled in.
//
// A blank timer belongs to the one tracker that can be timed (one with a
// Duration module), if there is exactly one; otherwise it runs with no
// tracker yet ([LooseTimer]) and the person gives it one while it runs or
// when it's done.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../models/tracker.dart';
import '../../providers/trackers_provider.dart';
import '../../shared/haptics.dart';
import '../../shared/ui/app_notice.dart';
import 'entry_sheet.dart';
import 'sheet_parts.dart';
import 'tracker_chooser.dart';

/// The trackers that can be timed: those with a Duration module.
List<Tracker> timedTrackers(TrackersProvider provider) => [
      for (final t in provider.trackers)
        if (t.durations.isNotEmpty) t,
    ];

/// The "+" held down: a timer starts now. With exactly one tracker that can
/// be timed it is that tracker's; otherwise it has no tracker yet.
Future<void> startBlankTimer(BuildContext context) async {
  final provider = context.read<TrackersProvider>();
  final l = AppLocalizations.of(context)!;
  final notice = AppNotice.of(context);
  Haptics.tap(context);
  final timed = timedTrackers(provider);
  if (timed.length == 1) {
    if (provider.runningEntryFor(timed.single.id) == null) await provider.startTimer(timed.single.id);
  } else {
    await provider.startLooseTimer();
  }
  notice.show(l.timerStarted, kind: NoticeKind.success);
}

/// Ends [trackerId]'s running timer and opens its entry sheet on what it
/// recorded: its start and end as the timer had them, its length without the
/// pauses (turning a wheel or typing a length replaces the pause, as editing
/// an entry does). Leaving the sheet keeps the entry as it is.
Future<void> finishTimer(BuildContext context, String trackerId) async {
  final provider = context.read<TrackersProvider>();
  // The sheet opens from the page: the row or button that was tapped is
  // gone once the timer ends.
  final host = Navigator.of(context).overlay!.context;
  final entry = await provider.stopTimer(trackerId);
  if (entry == null || !host.mounted) return;
  await showEntrySheet(host, trackerId: trackerId, existing: entry);
}

/// The sheet that picks, among the trackers that can be timed, the one a
/// timer with no tracker yet goes to. Null: none picked.
Future<Tracker?> pickTimedTracker(BuildContext context) {
  final provider = context.read<TrackersProvider>();
  final timed = timedTrackers(provider)
    ..sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      return byOrder != 0 ? byOrder : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  final l = AppLocalizations.of(context)!;
  if (timed.isEmpty) {
    AppNotice.of(context).show(l.noTimedTracker, kind: NoticeKind.failure);
    return Future.value(null);
  }
  return showTrackerSheet<Tracker>(
    context,
    TrackerChooser(trackers: timed, title: l.chooseTrackerForTimer),
    pinned: true,
  );
}

/// A timer with no tracker yet is given one while it runs.
Future<void> giveLooseTimer(BuildContext context) async {
  final provider = context.read<TrackersProvider>();
  final tracker = await pickTimedTracker(context);
  if (tracker == null) return;
  await provider.assignLooseTimer(tracker.id);
}

/// A timer with no tracker yet is done: the tracker is picked, then its
/// entry sheet opens on what was timed. Nothing picked: it keeps running.
Future<void> finishLooseTimer(BuildContext context) async {
  final provider = context.read<TrackersProvider>();
  final host = Navigator.of(context).overlay!.context;
  final tracker = await pickTimedTracker(context);
  if (tracker == null) return;
  final entry = await provider.assignLooseTimer(tracker.id, finish: true);
  if (entry == null || !host.mounted) return;
  await showEntrySheet(host, trackerId: tracker.id, existing: entry);
}
