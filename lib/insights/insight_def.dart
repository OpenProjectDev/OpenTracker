/// What to compute over a tracker's entries and how to show it. Stored as JSON
/// on the tracker (`insights_json`), so a person can attach any number of these
/// to a tracker. This is the "general schema" behind things like
/// hours-per-activity, days-since-last-use, or average bedtime, rather than a
/// hardcoded stat per tracker.
enum InsightKind {
  /// Time elapsed since the most recent (matching) entry — live.
  sinceLast,

  /// The most recent (matching) entry's value.
  lastValue,

  /// One number per day/week/month (count, or sum/avg/min/max of a source).
  total,

  /// Like [total] but split by the values of a choice/text module.
  groupTotal,

  /// Histogram of entry start times over the 24 hours of the day.
  timeOfDay,

  /// Circular mean and consistency of a time of day: when entries start, or
  /// (timed trackers) when they end.
  circularTime,

  /// Per day, the first or last entry's time of day, plotted over time.
  dailyFirstLast,

  /// Fraction of entries where a yes/no module is true.
  ratio,

  /// Distinct values of a text/choice module per bucket.
  distinct,

  /// Longest gap between consecutive entries, per day.
  longestGap,

  /// The source value of every entry over time (a trend line).
  trend,

  /// How far a measurement moved, per day/week/month: the bucket's last value
  /// minus the last value before it.
  change,
}

InsightKind insightKindFromName(String name) =>
    InsightKind.values.firstWhere((e) => e.name == name, orElse: () => InsightKind.total);

enum Bucket { day, week, month }

Bucket bucketFromName(String name) =>
    Bucket.values.firstWhere((e) => e.name == name, orElse: () => Bucket.day);

/// How the entries in one bucket combine. [days] counts the distinct calendar
/// days that have at least one entry (e.g. workout *sessions* per week, when
/// several exercises are logged on the same day).
enum Agg { count, sum, avg, min, max, days }

Agg aggFromName(String name) => Agg.values.firstWhere((e) => e.name == name, orElse: () => Agg.count);

/// Where an entry's numeric value comes from.
enum SourceKind {
  /// Each entry is 1.
  count,

  /// The entry's length (timed trackers), in hours.
  duration,

  /// A number module's value.
  field,

  /// A choice module mapped to numbers via [InsightDef.ordinal] (e.g. None=0 … All=4).
  ordinal,

  /// Two number modules multiplied (e.g. sets × reps = volume); an entry
  /// missing either one contributes nothing.
  product,
}

SourceKind sourceKindFromName(String name) =>
    SourceKind.values.firstWhere((e) => e.name == name, orElse: () => SourceKind.count);

/// Keep only entries whose module [fieldId]'s value is one of [anyOf].
class InsightFilter {
  const InsightFilter({required this.fieldId, required this.anyOf});

  final String fieldId;
  final List<Object> anyOf;

  Map<String, Object?> toJson() => {'fieldId': fieldId, 'anyOf': anyOf};

  factory InsightFilter.fromJson(Map<String, Object?> json) => InsightFilter(
        fieldId: json['fieldId'] as String,
        anyOf: (json['anyOf'] as List<dynamic>).cast<Object>(),
      );
}

class InsightDef {
  const InsightDef({
    required this.id,
    required this.kind,
    required this.title,
    this.bucket = Bucket.day,
    this.agg = Agg.sum,
    this.sourceKind = SourceKind.count,
    this.sourceFieldId,
    this.secondFieldId,
    this.ordinal = const {},
    this.groupFieldId,
    this.timeFieldId,
    this.filters = const [],
    this.last = false,
    this.pinToToday = false,
  });

  final String id;
  final InsightKind kind;
  final String title;
  final Bucket bucket;
  final Agg agg;
  final SourceKind sourceKind;
  final String? sourceFieldId; // for SourceKind.field / ordinal / product, and ratio/distinct/lastValue
  final String? secondFieldId; // for SourceKind.product: the second factor
  final Map<String, double> ordinal; // for SourceKind.ordinal: choice -> number
  final String? groupFieldId; // for groupTotal
  final String? timeFieldId; // for circularTime: null = when the entry starts, kEndTime = when it ends
  final List<InsightFilter> filters;
  final bool last; // dailyFirstLast: false = first of the day, true = last
  final bool pinToToday; // also show on the Home "Today" header

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'bucket': bucket.name,
        'agg': agg.name,
        'sourceKind': sourceKind.name,
        'sourceFieldId': sourceFieldId,
        'secondFieldId': secondFieldId,
        'ordinal': ordinal,
        'groupFieldId': groupFieldId,
        'timeFieldId': timeFieldId,
        'filters': filters.map((f) => f.toJson()).toList(),
        'last': last,
        'pinToToday': pinToToday,
      };

  factory InsightDef.fromJson(Map<String, Object?> json) => InsightDef(
        id: json['id'] as String,
        kind: insightKindFromName(json['kind'] as String),
        title: json['title'] as String? ?? '',
        bucket: bucketFromName(json['bucket'] as String? ?? 'day'),
        agg: aggFromName(json['agg'] as String? ?? 'sum'),
        sourceKind: sourceKindFromName(json['sourceKind'] as String? ?? 'count'),
        sourceFieldId: json['sourceFieldId'] as String?,
        secondFieldId: json['secondFieldId'] as String?,
        ordinal: ((json['ordinal'] as Map?) ?? const {})
            .map((k, v) => MapEntry(k as String, (v as num).toDouble())),
        groupFieldId: json['groupFieldId'] as String?,
        timeFieldId: json['timeFieldId'] as String?,
        filters: ((json['filters'] as List?) ?? const [])
            .map((e) => InsightFilter.fromJson((e as Map).cast<String, Object?>()))
            .toList(),
        last: json['last'] as bool? ?? false,
        pinToToday: json['pinToToday'] as bool? ?? false,
      );
}
