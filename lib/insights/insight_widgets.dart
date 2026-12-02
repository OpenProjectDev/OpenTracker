import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../models/tracker.dart';
import '../pages/tracker/tracker_text.dart';
import '../shared/ui/fold_section.dart';
import '../shared/ui/hold_tip.dart';
import '../shared/ui/ink_text.dart';
import '../shared/ui/surfaces.dart';
import 'engine.dart';
import 'insight_def.dart';

/// Formats one number an insight produced ("3h 12m", "72.5 kg", "14").
typedef ValueFormat = String Function(double value);

/// [v] in Latin digits, two decimals below 10, one above.
String fmtNumber(double v) {
  if (v == v.roundToDouble()) return v.round().toString();
  return v.toStringAsFixed(v.abs() < 10 ? 2 : 1);
}

/// How the bars and lines of every chart are filled: one color for every
/// value (no good/bad coloring), a little lighter than the theme color.
const double kChartFill = .8;

/// Picks how to print an insight's numbers from what it measures, in the
/// app's language and digits. [tracker] supplies module units.
ValueFormat formatFor(BuildContext context, InsightDef d, {Tracker? tracker}) {
  // A minus sign stays before its digits in a Persian line.
  String number(double v) => v < 0 ? isolated(context.digits(fmtNumber(v))) : context.digits(fmtNumber(v));
  String withUnit(String unit, double v) => unit.isEmpty ? number(v) : '${number(v)} $unit';
  String hours(double h) => context.span(Duration(minutes: (h * 60).round()));
  String whole(double v) => context.digits('${v.round()}');
  if (d.kind == InsightKind.longestGap) return hours;
  if (d.agg == Agg.count || d.agg == Agg.days) return whole;
  switch (d.sourceKind) {
    case SourceKind.count:
      return whole;
    case SourceKind.duration:
      return hours;
    case SourceKind.ordinal:
    case SourceKind.product:
      return number;
    case SourceKind.field:
      if (d.sourceFieldId == kAmountField) return (v) => withUnit(tracker?.primaryModule?.unit ?? '', v);
      return (v) => withUnit(tracker?.moduleById(d.sourceFieldId)?.unit ?? '', v);
  }
}

/// Rebuilds every second with the current time, for live "time since" and
/// running-timer readouts.
class LiveBuilder extends StatefulWidget {
  const LiveBuilder({super.key, required this.builder, this.every = const Duration(seconds: 1)});

  final Widget Function(BuildContext context, DateTime now) builder;

  /// How often it builds again (a second; a minute for what changes by the
  /// minute).
  final Duration every;

  @override
  State<LiveBuilder> createState() => _LiveBuilderState();
}

class _LiveBuilderState extends State<LiveBuilder> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.every, (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now());
}

/// One tracker's insight cards, a section's rows apart.
class InsightPanel extends StatelessWidget {
  const InsightPanel({super.key, required this.defs, required this.views, this.tracker});

  final List<InsightDef> defs;
  final List<EntryView> views;
  final Tracker? tracker;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < defs.length; i++) ...[
          if (i > 0) const SizedBox(height: kSectionRowGap),
          InsightCard(def: defs[i], views: views, tracker: tracker),
        ],
      ],
    );
  }
}

/// One insight on a tile a step up: its title, its number large, and its
/// chart under them. Every value in one color.
class InsightCard extends StatelessWidget {
  const InsightCard({super.key, required this.def, required this.views, this.tracker, this.compact = false});

  final InsightDef def;
  final List<EntryView> views;
  final Tracker? tracker;

  /// Home's pinned cards show just the headline number.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkText(def.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 6),
          _body(context, formatFor(context, def, tracker: tracker)),
        ],
      ),
    );
  }

  Widget _headline(String text) =>
      InkText(text, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.2));

  Widget _quiet(BuildContext context, String text) =>
      InkText(text, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13));

  Widget _body(BuildContext context, ValueFormat fmt) {
    final l = AppLocalizations.of(context)!;
    final bars = Theme.of(context).colorScheme.primary.withValues(alpha: kChartFill);
    final notYet = _quiet(context, l.notEnoughData);
    switch (def.kind) {
      case InsightKind.sinceLast:
        return LiveBuilder(builder: (context, now) {
          final d = sinceLast(views, def.filters, now);
          if (d == null) return _quiet(context, l.noEntriesYet);
          return _headline(d.inHours >= 48 ? l.daysCount(context.digits('${d.inDays}')) : context.span(d));
        });

      case InsightKind.lastValue:
        final e = latestEntry(views, def.filters);
        if (e == null) return _quiet(context, l.noEntriesYet);
        // With nothing to measure ("Just the time"), the time is the value.
        if (def.sourceKind == SourceKind.count) return _headline(context.dateTime(e.lastMoment));
        final v = sourceValue(e, def, DateTime.now());
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _headline(v == null ? l.logged : fmt(v)),
          _quiet(context, context.dateTime(e.lastMoment)),
        ]);

      case InsightKind.total:
        final series = bucketSeries(views, def, DateTime.now(), buckets: compact ? 1 : 14);
        final cur = series.last.value;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          cur == null ? notYet : _headline(fmt(cur)),
          if (!compact) ...[
            const SizedBox(height: 10),
            MiniBars(
              values: [for (final b in series) b.value],
              color: bars,
              label: (i) => '${context.date(series[i].start)}  ${series[i].value == null ? '' : fmt(series[i].value!)}',
            ),
          ],
        ]);

      case InsightKind.groupTotal:
        final groups = groupSeries(views, def, DateTime.now(), buckets: compact ? 1 : 14);
        if (groups.isEmpty) return _quiet(context, l.noEntriesYet);
        final keys = groups.keys.toList()
          ..sort((a, b) => (groups[b]!.last.value ?? 0).compareTo(groups[a]!.last.value ?? 0));
        return Column(children: [
          for (final k in keys)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 96, child: InkText(k)),
                if (!compact)
                  Expanded(
                    child: MiniBars(
                      height: 28,
                      values: [for (final b in groups[k]!) b.value],
                      color: bars,
                      label: (i) =>
                          '$k  ${context.date(groups[k]![i].start)}  ${groups[k]![i].value == null ? '' : fmt(groups[k]![i].value!)}',
                    ),
                  )
                else
                  const Spacer(),
                const SizedBox(width: 8),
                InkText(groups[k]!.last.value == null ? '' : fmt(groups[k]!.last.value!),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
        ]);

      case InsightKind.timeOfDay:
        final axis = [for (final h in const ['00', '06', '12', '18']) context.digits(h)];
        String hour(int h) => context.digits('${h.toString().padLeft(2, '0')}:00');
        if (def.sourceKind == SourceKind.field) {
          final avg = hourlyAverage(views, def, DateTime.now());
          if (avg.every((v) => v == null)) return notYet;
          return MiniBars(
            values: avg,
            color: bars,
            label: (h) => '${hour(h)}  ${avg[h] == null ? '' : fmt(avg[h]!)}',
            axis: axis,
          );
        }
        final bins = timeOfDayHistogram(views, def.filters);
        if (bins.every((b) => b == 0)) return notYet;
        return MiniBars(
          values: [for (final b in bins) b == 0 ? null : b.toDouble()],
          color: bars,
          label: (h) => '${hour(h)}  ${context.digits('${bins[h]}')}',
          axis: axis,
        );

      case InsightKind.circularTime:
        final r = circularStats(timesOfDay(views, def));
        if (r == null) return _quiet(context, l.noEntriesYet);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _headline(context.digits(_minutesOfDay(r.meanMinutes))),
          _quiet(context, l.spreadOver(context.digits('${r.sdMinutes.round()}'), context.digits('${r.n}'))),
        ]);

      case InsightKind.dailyFirstLast:
        final points = dailyFirstLast(views, def);
        if (points.length < 2) return notYet;
        return LineChart(
          points: [for (final p in points) (p.day, p.value)],
          color: bars,
          format: (m) => context.digits(_minutesOfDay(m)),
          dateLabel: context.date,
        );

      case InsightKind.ratio:
        final r = ratio(views, def);
        if (r.overall == null) return _quiet(context, l.noEntriesYet);
        String pct(double v) => context.digits('${(v * 100).round()}%');
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _headline('${pct(r.overall!)}  ${l.takenOf(context.number(r.matching), context.number(r.total))}'),
          for (final g in (r.byGroup.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
            _quiet(context, '${g.key}  ${pct(g.value)}'),
        ]);

      case InsightKind.distinct:
        final series = distinctSeries(views, def, DateTime.now(), buckets: compact ? 1 : 12);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          series.last.value == null ? notYet : _headline(context.number(series.last.value!)),
          if (!compact) ...[
            const SizedBox(height: 10),
            MiniBars(
              values: [for (final b in series) b.value],
              color: bars,
              label: (i) =>
                  '${context.date(series[i].start)}  ${series[i].value == null ? '' : context.number(series[i].value!)}',
            ),
          ],
        ]);

      case InsightKind.longestGap:
        final points = longestGapPerDay(views, def);
        if (points.isEmpty) return notYet;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _headline(fmt(points.last.value)),
          if (!compact) ...[
            const SizedBox(height: 10),
            MiniBars(
              values: [for (final p in points) p.value],
              color: bars,
              label: (i) => '${context.date(points[i].day)}  ${fmt(points[i].value)}',
            ),
          ],
        ]);

      case InsightKind.trend:
        final pts = trend(views, def, DateTime.now());
        if (pts.length < 2) return pts.isEmpty ? _quiet(context, l.noEntriesYet) : notYet;
        return LineChart(points: pts, color: bars, format: fmt, dateLabel: context.date);

      case InsightKind.change:
        final series = changeSeries(views, def, DateTime.now(), buckets: compact ? 1 : 14);
        final cur = series.last.value;
        String signed(double v) => v > 0 ? isolated('+${fmt(v)}') : fmt(v);
        final moves = [
          for (final b in series)
            if (b.value != null) (b.start, b.value!)
        ];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          cur == null ? notYet : _headline(signed(cur)),
          if (!compact && moves.length >= 2) ...[
            const SizedBox(height: 10),
            LineChart(points: moves, color: bars, format: signed, dateLabel: context.date),
          ],
        ]);
    }
  }

  /// Minutes after midnight as a 24-hour time.
  static String _minutesOfDay(double minutes) {
    final m = minutes.round() % 1440;
    return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
  }
}

/// A small bar chart: one bar per value in one color, flat-ended with
/// rounded corners; a missing value is no bar at all (an absence of data).
/// A touch on a bar shows its [label] above it.
class MiniBars extends StatelessWidget {
  const MiniBars({super.key, required this.values, required this.color, this.label, this.height = 64, this.axis});

  final List<double?> values;
  final Color color;
  final String Function(int index)? label;
  final double height;

  /// Labels spread evenly under the bars, each where its share starts.
  final List<String>? axis;

  @override
  Widget build(BuildContext context) {
    final maxV = values.whereType<double>().fold<double>(0, (a, b) => b > a ? b : a);
    final safeMax = maxV <= 0 ? 1.0 : maxV;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: _bar(i, safeMax),
                ),
              ),
          ],
        ),
      ),
      if (axis != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          // Each label starts where its share of the bars starts, so "12" sits
          // at the middle of a 24-hour chart.
          child: Row(
            children: [
              for (final a in axis!)
                Expanded(
                  child: InkText(
                    a,
                    style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
    ]);
  }

  Widget _bar(int i, double max) {
    final v = values[i];
    final bar = v == null
        ? const SizedBox.expand()
        : FractionallySizedBox(
            alignment: Alignment.bottomCenter,
            heightFactor: (v / max).clamp(0.04, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
            ),
          );
    final text = label?.call(i);
    return text == null || v == null ? bar : HoldTip(message: text, child: bar);
  }
}

/// A small line chart over (time, value) points, running from the lowest
/// value to the highest exactly; the range and the dates under it.
class LineChart extends StatelessWidget {
  const LineChart({super.key, required this.points, required this.color, required this.format, required this.dateLabel});

  final List<(DateTime, double)> points;
  final Color color;
  final ValueFormat format;
  final String Function(DateTime) dateLabel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final ys = points.map((p) => p.$2);
    final lo = ys.reduce((a, b) => a < b ? a : b);
    final hi = ys.reduce((a, b) => a > b ? a : b);
    final small = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 96,
        child: Directionality(
          // Time runs left to right on a chart in both languages.
          textDirection: TextDirection.ltr,
          child: CustomPaint(painter: _LinePainter(points, color, lo, hi)),
        ),
      ),
      const SizedBox(height: 4),
      Row(children: [
        Expanded(child: InkText(l.rangeTo(format(lo), format(hi)), style: small)),
        InkText(l.rangeTo(dateLabel(points.first.$1), dateLabel(points.last.$1)), style: small),
      ]),
    ]);
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.color, this.lo, this.hi);

  final List<(DateTime, double)> points;
  final Color color;
  final double lo;
  final double hi;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final t0 = points.first.$1.millisecondsSinceEpoch.toDouble();
    final span = (points.last.$1.millisecondsSinceEpoch - t0).clamp(1, double.infinity);
    final range = (hi - lo) == 0 ? 1.0 : hi - lo;
    Offset at(int i) => Offset(
          (points[i].$1.millisecondsSinceEpoch - t0) / span * size.width,
          size.height - ((points[i].$2 - lo) / range) * (size.height - 8) - 4,
        );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = color;
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(at(i), 2.5, dot);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.points != points || old.color != color;
}
