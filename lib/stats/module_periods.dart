// Statistics, per module (developer, 2026-11-10: every module of a tracker
// has its own numbers, not only the tracker's first one): a module's amount in
// a period of the person's calendar.

import '../models/module.dart';
import '../models/numeric_aggregation.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import 'tracker_stats.dart' show hoursInWindow;

bool _inside(DateTime t, (DateTime, DateTime) p) => !t.isBefore(p.$1) && t.isBefore(p.$2);

/// The entries filed in period [p]: by their end for a tracker that counts
/// on the day it ends (sleep), else by their start.
List<TrackerEntry> entriesIn(Tracker t, List<TrackerEntry> entries, (DateTime, DateTime) p) =>
    [for (final e in entries) if (_inside(e.moment(onEnd: t.wholeOnEndDay), p)) e];

/// [m]'s amount in period [p] (null: nothing to show for it):
/// - Number: its entries' values, combined by its aggregation;
/// - Duration: the hours (split across periods by overlap, or whole on the
///   day it ends);
/// - Yes/No: how many entries hold its target answer (Yes with none);
/// - Choice: its picks' weights summed by its aggregation when it has
///   weights, else how many entries pick something;
/// - Flag: how many entries.
double? moduleAmount(Tracker t, ModuleDef m, List<TrackerEntry> entries, (DateTime, DateTime) p, {DateTime? now}) {
  final nowDt = now ?? DateTime.now();
  // A Duration an option holds: the sum of its typed lengths, in hours.
  // (Its typed value only: an entry that didn't fill it has none, not the
  // entry's own length; audit 2026-11-13.)
  if (m.isDuration && t.isNested(m.id)) {
    final values = [
      for (final e in entriesIn(t, entries, p))
        if (e.values[m.id] case final num v) v / 60,
    ];
    return values.isEmpty ? null : values.fold<double>(0, (a, b) => a + b);
  }
  if (m.isDuration) {
    final spans = [for (final e in entries) e.spanOf(m)];
    final h = hoursInWindow(spans, p.$1, p.$2, nowDt, m.wholeOnEndDay).toDouble();
    return h;
  }
  final inP = entriesIn(t, entries, p);
  switch (m.type) {
    case ModuleType.number:
      final values = [for (final e in inP) ?e.amountOf(m)];
      return values.isEmpty ? null : aggregate(m.aggregation, values).toDouble();
    case ModuleType.yesNo:
      return inP.where((e) => e.amountOf(m) == 1).length.toDouble();
    case ModuleType.choice:
      final weighted = m.choices.any((c) => c.weight != null);
      if (!weighted) return inP.where((e) => e.picks(m.id).isNotEmpty).length.toDouble();
      final values = [for (final e in inP) ?e.amountOf(m)];
      return values.isEmpty ? null : aggregate(m.aggregation, values).toDouble();
    case ModuleType.flag:
      return inP.length.toDouble();
    case ModuleType.duration:
      return null;
  }
}

/// A Yes/No's answers in period [p]: how many Yes, how many No.
(int, int) yesNoCounts(Tracker t, ModuleDef m, List<TrackerEntry> entries, (DateTime, DateTime) p) {
  var yes = 0, no = 0;
  for (final e in entriesIn(t, entries, p)) {
    final v = e.values[m.id];
    if (v == true) yes++;
    if (v == false) no++;
  }
  return (yes, no);
}

/// A Choice's picks in period [p]: each option, in its order, with how many
/// entries picked it (options no longer listed but picked, after), and how
/// many entries picked anything.
(List<(String, int)>, int) choiceCounts(Tracker t, ModuleDef m, List<TrackerEntry> entries, (DateTime, DateTime) p) {
  final counts = <String, int>{for (final c in m.choices) c.label: 0};
  var answered = 0;
  for (final e in entriesIn(t, entries, p)) {
    final picks = e.picks(m.id);
    if (picks.isNotEmpty) answered++;
    for (final pick in picks) {
      counts[pick] = (counts[pick] ?? 0) + 1;
    }
  }
  return ([for (final e in counts.entries) (e.key, e.value)], answered);
}
