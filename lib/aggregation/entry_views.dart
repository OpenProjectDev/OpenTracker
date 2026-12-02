import '../insights/engine.dart';
import '../insights/insight_def.dart';
import '../models/numeric_aggregation.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import '../pages/tracker/tracker_text.dart' show isUntitled;
import 'tracker_ref.dart';

/// Flattens a tracker's entries into the tracker-agnostic [EntryView]s the
/// insights engine works on. A recorded No ([Tracker.isMiss]) is left out
/// unless [withMisses], so counts and "since last" are about Yes.
List<EntryView> entryViewsFor(TrackerRef ref, {bool withMisses = false}) {
  final t = ref.tracker;
  // Whose start and end the entry shows: the primary Duration's, else the
  // entry's own one's; with neither, the entry's time.
  final length = (t.primary?.isDuration ?? false) ? t.primary : t.durationModule;
  EntryView view(TrackerEntry e) {
    final s = length == null ? null : e.spanOf(length);
    return EntryView(
      id: e.id,
      start: s?.startDateTime ?? e.moment(onEnd: false),
      // A paused timer stands still at its pause, still running.
      end: s?.endedAtDateTime ?? (s != null && s.paused ? DateTime.fromMillisecondsSinceEpoch(s.pausedAt!) : null),
      running: s?.running ?? false,
      paused: Duration(milliseconds: s?.pausedMs ?? 0),
      onEnd: length?.wholeOnEndDay ?? false,
      amount: e.primaryValue(t.primaryModule?.id),
      fields: e.values,
      note: e.note,
    );
  }

  return [
    for (final e in ref.entries)
      if (withMisses || !t.isMiss(e.values)) view(e),
  ];
}

/// The insights every tracker gets with no configuration: how long since the
/// last entry, day/week/month totals, and when in the day entries happen (an
/// average by hour for a measurement), plus a trend line for a measurement.
/// The tracker's own [Tracker.insights] are shown in addition.
List<InsightDef> universalInsights(TrackerRef ref) {
  final (source, sourceField, agg, totalLabel) = _source(ref.tracker);

  InsightDef total(Bucket b) => InsightDef(
        id: 'u_total_${b.name}',
        kind: InsightKind.total,
        title: '$totalLabel per ${b.name}',
        bucket: b,
        agg: agg,
        sourceKind: source,
        sourceFieldId: sourceField,
      );

  final hasAmount = source == SourceKind.field;
  return [
    const InsightDef(id: 'u_since', kind: InsightKind.sinceLast, title: 'Since last entry'),
    total(Bucket.day),
    total(Bucket.week),
    total(Bucket.month),
    InsightDef(
      id: 'u_tod',
      kind: InsightKind.timeOfDay,
      // A measurement (weight, dB...) is averaged by hour; events are counted by hour.
      title: hasAmount ? 'Average by hour of day' : 'Time of day',
      sourceKind: hasAmount ? SourceKind.field : SourceKind.count,
      sourceFieldId: hasAmount ? sourceField : null,
    ),
    if (hasAmount)
      InsightDef(
        id: 'u_trend',
        kind: InsightKind.trend,
        title: 'Trend',
        sourceKind: SourceKind.field,
        sourceFieldId: sourceField,
      ),
  ];
}

(SourceKind, String?, Agg, String) _source(Tracker t) {
  final primary = t.primaryModule;
  if (primary != null) {
    return (SourceKind.field, kAmountField, _aggFor(t.aggregation), isUntitled(primary) ? 'Number' : primary.name.trim());
  }
  if (t.primarySource == PrimarySource.duration) {
    return (SourceKind.duration, null, Agg.sum, 'Hours');
  }
  return (SourceKind.count, null, Agg.count, 'Count');
}

Agg _aggFor(NumericAggregation a) => switch (a) {
      NumericAggregation.sum => Agg.sum,
      NumericAggregation.average || NumericAggregation.latest => Agg.avg,
      NumericAggregation.min => Agg.min,
      NumericAggregation.max => Agg.max,
    };
