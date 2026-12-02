// lib/pages/statistics/series_section.dart
// Statistics' graph and bars sections (developer, 2026-11-30): spans picked on
// chips (the graph: days, months or years; the bars: days, weeks, months or
// years), up to three series picked from dropdowns, each a module of a tracker,
// a tracker's entries or every entry. On the graph an amount is an area and a
// count is a point per span; the bars stand side by side. Under the chart the
// dropdowns, each in its series' color: they are its legend. The app's day is
// the tinted span the chart opens on.
//
// Under the dropdowns each series' span of the app's day against the one before
// (developer, 2026-11-30). No averages: their row of pills read as nothing
// (developer, 2026-12-01).

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../aggregation/tracker_ref.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/period.dart';
import '../../providers/settings_provider.dart';
import '../../shared/calendar_text.dart';
import '../../shared/ui/fold_section.dart';
import '../../shared/ui/scroll_hint.dart';
import '../../shared/ui/segmented_pills.dart';
import '../../shared/ui/series_chart.dart';
import '../../stats/series_analysis.dart';
import '../../stats/stat_series.dart';
import '../tracker/tracker_text.dart';
import 'series_dropdown.dart';
import 'series_text.dart';
import 'stat_grid.dart';

/// How many series a chart takes.
const int kMaxSeries = 3;

/// The picks' keys in the settings; their span, their rolling average's days
/// (by days) and whether longer spans show the average a day.
const String kGraphPick = 'graph', kBarsPick = 'bars';
String _spanKey(String pick) => '${pick}Span';

/// [pick]'s series: those kept that still exist, else the first tracker's main
/// amount until the person picks. Every entry together is the calendar's alone
/// (developer, 2026-12-01).
List<StatSeries> pickedSeries(SettingsProvider settings, List<TrackerRef> refs, String pick) {
  final all = seriesById(refs);
  final ids = settings.statsPicks(pick) ?? [defaultSeriesId(refs)];
  final found = <String, StatSeries>{};
  for (final id in ids) {
    final s = all[id];
    if (s != null && s.ref != null) found[s.id] = s;
  }
  return found.values.take(kMaxSeries).toList();
}

/// "Last 90 days" with the person's digits.
String digitsIn(BuildContext context, String text) =>
    text.replaceAllMapped(RegExp(r'\d+'), (m) => context.digits(m[0]!));

class SeriesSection extends StatelessWidget {
  const SeriesSection({super.key, required this.refs, required this.chosen, required this.bars});

  final List<TrackerRef> refs;

  /// The app's day (null: today).
  final DateTime? chosen;

  /// Bars side by side, else the graph.
  final bool bars;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final pick = bars ? kBarsPick : kGraphPick;
    final spans = [StatSpan.day, if (bars) StatSpan.week, StatSpan.month, StatSpan.year];
    final kept = settings.statsPicks(_spanKey(pick))?.firstOrNull;
    final span = spans.firstWhere((s) => s.name == kept, orElse: () => bars ? StatSpan.week : StatSpan.day);
    final series = pickedSeries(settings, refs, pick);
    final colors = seriesColors(context, series);
    final all = [
      for (final s in allSeries(refs))
        if (s.ref != null) s,
    ];

    void keep(List<String> ids) => settings.setStatsPicks(pick, ids);

    Widget picker(int slot) {
      final here = slot < series.length ? series[slot] : null;
      final taken = {for (final s in series) s.id}..remove(here?.id);
      return SeriesDropdown(
        key: ValueKey('${pick}Series_$slot'),
        value: here,
        color: here == null ? null : colors[slot],
        onReset: here == null
            ? null
            : () => keep([
                  for (final s in series)
                    if (s.id != here.id) s.id,
                ]),
        options: [
          for (final s in all)
            if (!taken.contains(s.id)) s,
        ],
        onChanged: (s) {
          final ids = [for (final s in series) s.id];
          if (slot < ids.length) {
            ids[slot] = s.id;
          } else {
            ids.add(s.id);
          }
          keep(ids);
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedPills<StatSpan>(
          key: ValueKey('${pick}Span'),
          radius: 12,
          options: {
            for (final s in spans)
              s: switch (s) {
                StatSpan.day => l.spanDays(1),
                StatSpan.week => l.spanWeeks(1),
                StatSpan.month => l.spanMonths(1),
                StatSpan.year => l.spanYears(1),
              },
          },
          selected: span,
          onChanged: (s) => settings.setStatsPicks(_spanKey(pick), [s.name]),
        ),
        if (series.isNotEmpty)
          _chart(context, series, colors, span, pick)
        else
          const SizedBox(height: kSectionRowGap),
        // The dropdowns: one per series, then one to add another.
        for (var slot = 0; slot < kMaxSeries && slot <= series.length; slot++) ...[
          if (slot > 0) const SizedBox(height: kSectionRowGap),
          picker(slot),
        ],
        if (series.isNotEmpty) ...[
          const SizedBox(height: kSectionRowGap),
          _Comparison(
            key: ValueKey('${pick}Compare'),
            refs: refs,
            series: series,
            colors: colors,
            span: span,
            day: chosen,
          ),
        ],
      ],
    );
  }

  Widget _chart(BuildContext context, List<StatSeries> series, List<Color> colors, StatSpan span, String pick) {
    final calendar = context.read<SettingsProvider>().calendar;
    final fa = isFaUi(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = chosen ?? today;
    // From the first thing recorded to today, further on where something is
    // dated later or the app's day is.
    final reach = seriesReach(series, refs, now: now);
    var first = reach?.$1 ?? today;
    if (day.isBefore(first)) first = day;
    var last = day.isAfter(today) ? day : today;
    // A chart holds only so many spans: something dated far ahead doesn't push
    // the app's day or today off it, and an app day further back than it
    // reaches ends it (audit 2026-11-30).
    final ahead = reach?.$2;
    if (ahead != null && ahead.isAfter(last)) {
      final longer = spansBetween(span, first, ahead);
      if (spanIndex(longer, day) >= 0 && spanIndex(longer, today) >= 0) last = ahead;
    }
    var periods = spansBetween(span, first, last);
    if (spanIndex(periods, day) < 0) periods = spansBetween(span, first, day);
    final severalYears = _yearOf(periods.first.$1, calendar) != _yearOf(periods.last.$1, calendar);

    return SeriesChart(
      key: ValueKey('${pick}Chart.${span.name}'),
      lines: [
        for (final (i, s) in series.indexed)
          ChartLine(
            id: s.id,
            color: colors[i],
            values: seriesValues(s, refs, periods, now: now),
            mark: bars ? ChartMark.bar : (s.kind == SeriesKind.count ? ChartMark.points : ChartMark.area),
            reading: s.kind == SeriesKind.measure,
            whole: s.kind == SeriesKind.count,
            axis: (v) => seriesAxis(context, s, v),
            amount: (v) => seriesAmount(context, s, v),
          ),
      ],
      // The chart reads left to right: each date keeps its own direction.
      labels: [
        for (final p in periods) isolated(_label(context, span, p.$1, calendar, fa, withYear: severalYears)),
      ],
      titleOf: (i) {
        final p = periods[i];
        return isolated(switch (span) {
          StatSpan.day => dayWithYear(p.$1, calendar, fa),
          StatSpan.week => rangeText(p.$1, addDays(p.$2, -1), calendar, fa),
          StatSpan.month => monthWithYear(p.$1, calendar, fa),
          StatSpan.year => context.digits('${_yearOf(p.$1, calendar)}'),
        });
      },
      selected: spanIndex(periods, day),
      now: spanIndex(periods, today),
      hintId: bars ? ScrollHint.statsBars : ScrollHint.statsGraph,
    );
  }
}

int _yearOf(DateTime d, AppCalendar calendar) =>
    calendar == AppCalendar.jalali ? Jalali.fromDateTime(d).year : d.year;

/// A span's short date: its first day, its month or its year.
String _label(BuildContext context, StatSpan span, DateTime d, AppCalendar calendar, bool fa,
        {required bool withYear}) =>
    switch (span) {
      StatSpan.day || StatSpan.week => dayShort(d, calendar, fa),
      StatSpan.month => withYear
          ? monthWithYear(d, calendar, fa)
          : monthNames(calendar, fa)[(calendar == AppCalendar.jalali ? Jalali.fromDateTime(d).month : d.month) - 1],
      StatSpan.year => context.digits('${_yearOf(d, calendar)}'),
    };

/// Each series' span of the app's day, the one before, and the change: plain
/// numbers (P3). A span still going is set against the one before to the same
/// day, and says so.
class _Comparison extends StatelessWidget {
  const _Comparison({
    super.key,
    required this.refs,
    required this.series,
    required this.colors,
    required this.span,
    required this.day,
  });

  final List<TrackerRef> refs;
  final List<StatSeries> series;
  final List<Color> colors;
  final StatSpan span;
  final DateTime? day;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final calendar = context.select<SettingsProvider, AppCalendar>((s) => s.calendar);
    final fa = isFaUi(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final c = comparedSpans(span, day ?? today, today);
    // Only totals are taken to the same day: a reading's span before is whole.
    final whole = comparedSpans(span, day ?? today, today, sameDays: false);
    final totals = series.any((s) => s.kind != SeriesKind.measure);
    final withYear = _yearOf(c.current.$1, calendar) != _yearOf(c.before.$1, calendar);

    // A row's three amounts, saying where there is none.
    List<StatText> row(int i) {
      final s = series[i];
      final past = s.kind == SeriesKind.measure ? whole.before : c.before;
      final values = [
        seriesValues(s, refs, [past], now: now).single,
        seriesValues(s, refs, [c.current], now: now).single,
      ];
      var before = values[0], current = values[1];
      // A count's nothing is 0; an amount or a reading without one says nothing.
      if (s.kind == SeriesKind.count && (before != null || current != null)) {
        before ??= 0;
        current ??= 0;
      }
      StatText shown(double? v) =>
          v == null ? StatText(l.statsNoData, faint: true) : StatText(seriesAmount(context, s, v));
      var change = StatText(l.statsNoData, faint: true);
      if (before != null && current != null) {
        final d = current - before;
        // A difference that shows as nothing has no sign (a Number may have
        // three decimals).
        final size = seriesAmount(context, s, d.abs()), none = seriesAmount(context, s, 0);
        change = StatText(size == none ? none : isolated('${d > 0 ? '+' : '−'}$size'));
      }
      return [shown(current), shown(before), change];
    }

    final rows = [for (var i = 0; i < series.length; i++) row(i)];
    // Nothing to set against anything: no table.
    if (rows.every((r) => r[0].faint && r[1].faint)) return const NotEnough();

    return StatGrid(
      heads: [
        _label(context, span, c.current.$1, calendar, fa, withYear: withYear),
        _label(context, span, c.before.$1, calendar, fa, withYear: withYear),
        l.statsChange,
      ],
      rows: [
        for (var i = 0; i < series.length; i++)
          StatRow(mark: SeriesMark(series[i], color: colors[i]), cells: rows[i]),
      ],
      foot: c.soFar && totals ? l.statsSoFar : null,
    );
  }
}
