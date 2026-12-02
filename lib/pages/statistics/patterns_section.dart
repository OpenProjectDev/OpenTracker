// lib/pages/statistics/patterns_section.dart
// Statistics' patterns (developer, 2026-11-30: "a new section for pattern
// recognition"), for the series picked: how often each answer of its Yes/No or
// Choice came, how it goes by weekday, when in the day its entries begin (the
// tracking spec's time of day), and how far apart its days are, with the time
// since the last. All over one time frame up to today, picked and said once at
// the top (developer, 2026-12-01). Plain numbers (P3).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../aggregation/tracker_ref.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/module.dart';
import '../../models/period.dart';
import '../../providers/settings_provider.dart';
import '../../shared/calendar_text.dart';
import '../../shared/ui/fold_section.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/justified_chips.dart' show inkTextWidth;
import '../../shared/ui/percent_text.dart';
import '../../shared/ui/surfaces.dart';
import '../../stats/module_periods.dart';
import '../../stats/series_analysis.dart';
import '../../stats/stat_series.dart';
import '../tracker/tracker_text.dart';
import 'series_dropdown.dart';
import 'series_section.dart' show digitsIn;
import 'series_text.dart';
import 'stat_grid.dart';

/// The pick's key in the settings, and the time frame's.
const String kPatternsPick = 'patterns';
const String kPatternsFrame = 'patternsFrame';

class PatternsSection extends StatelessWidget {
  const PatternsSection({super.key, required this.refs});

  final List<TrackerRef> refs;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final all = [
      for (final s in allSeries(refs))
        if (s.ref != null) s,
    ];
    final byId = seriesById(refs);
    final kept = byId[settings.statsPicks(kPatternsPick)?.firstOrNull];
    // Every entry together is the calendar's alone (developer, 2026-12-01).
    final series = kept != null && kept.ref != null ? kept : byId[defaultSeriesId(refs)] ?? all.first;
    final color = seriesColors(context, [series]).single;
    final now = DateTime.now();
    final days = statFrame(settings, kPatternsFrame);
    final gaps = gapPattern(series, refs, now: now, days: days);
    // From the frame's first day up to now (what's dated ahead isn't in it).
    final period = (
      days == null ? DateTime(1) : addDays(DateTime(now.year, now.month, now.day), -days),
      DateTime(now.year, now.month, now.day + 1),
    );
    // The picked Yes/No or Choice; for a tracker's entries, every one of its.
    bool answers(ModuleDef m) => m.type == ModuleType.yesNo || m.type == ModuleType.choice;
    final asked = [
      if (series.module case final m?)
        if (answers(m)) m,
      if (series.module == null && series.ref != null)
        for (final n in series.ref!.tracker.tree)
          if (answers(n.module)) n.module,
    ];

    // Some answer shows: with none, each says "Not enough data" itself.
    final answered = asked.any((m) {
      final t = series.ref!.tracker, entries = series.ref!.entries;
      if (m.type != ModuleType.yesNo) return choiceCounts(t, m, entries, period).$2 > 0;
      final (yes, no) = yesNoCounts(t, m, entries, period);
      return yes + no > 0;
    });

    const gap = SizedBox(height: kSectionRowGap);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FramePills(pick: kPatternsFrame),
        gap,
        SeriesDropdown(
          key: const ValueKey('patternsSeries'),
          value: series,
          options: all,
          onChanged: (s) => settings.setStatsPicks(kPatternsPick, [s.id]),
        ),
        if (asked.isNotEmpty) ...[
          gap,
          StatBox(title: l.statsAnswers),
          gap,
          _Answers(ref: series.ref!, modules: asked, period: period, color: color),
        ],
        if (gaps == null && (asked.isEmpty || answered)) ...[
          gap,
          const NotEnough(),
        ] else if (gaps != null) ...[
          gap,
          StatBox(
            title: l.statsByWeekday,
            child: _Weekdays(series: series, values: weekdayPattern(series, refs, now: now, days: days), color: color),
          ),
          if (seriesHasTimes(series, refs)) ...[
            gap,
            StatBox(
              title: l.statsTimeOfDay,
              child: _HourBars(hours: hourPattern(series, refs, now: now, days: days), color: color),
            ),
          ],
          gap,
          _GapRows(series: series, refs: refs, gaps: gaps, now: now),
        ],
      ],
    );
  }
}

/// How often each answer came in [period]: for each module a row an answer, its
/// count, its share of the entries that answered, and a bar of that share.
class _Answers extends StatelessWidget {
  const _Answers({required this.ref, required this.modules, required this.period, required this.color});

  final TrackerRef ref;
  final List<ModuleDef> modules;
  final (DateTime, DateTime) period;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final t = ref.tracker;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    const strong = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700);

    Widget row(String key, String label, int n, int of) => Container(
          key: ValueKey(key),
          margin: const EdgeInsets.only(top: kSectionRowGap),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  // The person's own words: they wrap.
                  Expanded(child: InkText(label, style: const TextStyle(fontWeight: FontWeight.w600))),
                  const SizedBox(width: 12),
                  InkText(context.number(n), style: strong),
                  const SizedBox(width: 14),
                  PercentText(of == 0 ? 0 : (n * 1000 / of).round(),
                      style: strong.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 8,
                child: CustomPaint(
                  painter: _BarPainter(part: of == 0 ? 0 : n / of, color: color, track: context.raisedBy(2), rtl: rtl),
                ),
              ),
            ],
          ),
        );
    // With no answer in the frame, no rows of zeros.
    List<Widget> rows(ModuleDef m) {
      if (m.type == ModuleType.yesNo) {
        final (yes, no) = yesNoCounts(t, m, ref.entries, period);
        if (yes + no == 0) return const [NotEnough()];
        return [row('answer_${m.id}_yes', l.yes, yes, yes + no), row('answer_${m.id}_no', l.no, no, yes + no)];
      }
      final (counts, answered) = choiceCounts(t, m, ref.entries, period);
      if (answered == 0) return const [NotEnough()];
      return [for (final (i, (label, n)) in counts.indexed) row('answer_${m.id}_$i', label, n, answered)];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, m) in modules.indexed) ...[
          // Which module, where the picker above doesn't say.
          if (modules.length > 1) ...[
            if (i > 0) const SizedBox(height: kSectionRowGap),
            Center(
              child: InkText(
                valueTitle(t, m) ?? moduleName(l, m),
                key: ValueKey('answers_${m.id}'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
          ...rows(m),
        ],
      ],
    );
  }
}

/// The last time, how long ago, and the usual and longest gap between days.
class _GapRows extends StatelessWidget {
  const _GapRows({required this.series, required this.refs, required this.gaps, required this.now});

  final StatSeries series;
  final List<TrackerRef> refs;
  final Gaps gaps;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final last = gaps.last;
    // A tracker that keeps only the day says days.
    final timed = (series.ref == null ? refs : [series.ref!]).every((r) => r.tracker.withTime);
    final ago = daysBetween(last, now);
    final since = timed
        ? context.since(now.difference(last))
        : (ago == 0 ? l.today : digitsIn(context, l.daysAgo(ago)));
    StatRow row(String key, String label, String? value) => StatRow(
        key: ValueKey(key),
        label: label,
        cells: [value == null ? StatText(l.notEnoughData, faint: true) : StatText(value)]);
    String? days(int? n) => n == null ? null : digitsIn(context, l.daysValue(n));
    return StatGrid(
      title: InkText(l.statsGaps, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
      rows: [
        row('patternLast', l.statsLast, timed ? context.dateTime(last) : context.date(last)),
        row('patternSince', l.sinceLastEntry, since),
        row('patternUsualGap', l.statsUsualGap, days(gaps.usual)),
        row('patternLongestGap', l.statsLongestGap, days(gaps.longest)),
      ],
    );
  }
}

/// A row a weekday, from the calendar's first: its name, a bar and its value.
/// A reading's bars run from near its lowest weekday, so the days read against
/// each other; the rest from nothing.
class _Weekdays extends StatelessWidget {
  const _Weekdays({required this.series, required this.values, required this.color});

  final StatSeries series;

  /// Monday first.
  final List<double?> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final calendar = context.select<SettingsProvider, AppCalendar>((s) => s.calendar);
    final names = weekdayNames(isFaUi(context));
    // Saturday starts a Jalali week.
    final first = calendar == AppCalendar.jalali ? 5 : 0;
    final order = [for (var i = 0; i < 7; i++) (first + i) % 7];
    final there = [for (final v in values) ?v];
    final high = there.isEmpty ? 0.0 : there.reduce(math.max);
    final low = there.isEmpty ? 0.0 : there.reduce(math.min);
    final floor = series.kind == SeriesKind.measure ? math.max(0.0, low - (high - low) * .25) : 0.0;
    const style = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
    if (there.isEmpty) return const NotEnough();
    String shown(double? v) => v == null ? '' : seriesAmount(context, series, v);
    double widest(Iterable<String> texts) =>
        texts.fold<double>(0, (m, t) => math.max(m, inkTextWidth(context, t, style))).ceilToDouble() + 1;
    final nameW = widest(names);
    final valueW = widest([for (final v in values) shown(v)]);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return LayoutBuilder(builder: (context, box) {
      // The bar between the name and the value where it has room for itself;
      // else under them (large text overflowed).
      final beside = nameW + valueW + 20 + 60 <= box.maxWidth;
      Widget bar(int d) => SizedBox(
            height: 18,
            child: CustomPaint(
              painter: _BarPainter(
                part: values[d] == null || high <= floor
                    ? (values[d] == null || high <= 0 ? 0 : 1)
                    : (values[d]! - floor) / (high - floor),
                color: color,
                track: context.raisedBy(2),
                rtl: rtl,
              ),
            ),
          );
      Widget value(int d) => InkText(shown(values[d]), textAlign: TextAlign.end, style: style);
      // A day with nothing to show: its name and the words, no bar.
      Widget none(int d) => Row(
            key: ValueKey('patternWeekday_$d'),
            children: [
              SizedBox(width: nameW, child: InkText(names[d], style: style)),
              const SizedBox(width: 10),
              Expanded(
                child: InkText(
                  l.notEnoughData,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant.withValues(alpha: .7)),
                ),
              ),
            ],
          );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, d) in order.indexed) ...[
            if (i > 0) const SizedBox(height: kSectionRowGap),
            if (values[d] == null)
              none(d)
            else if (beside)
              Row(
                key: ValueKey('patternWeekday_$d'),
                children: [
                  SizedBox(width: nameW, child: InkText(names[d], style: style)),
                  const SizedBox(width: 10),
                  Expanded(child: bar(d)),
                  const SizedBox(width: 10),
                  SizedBox(width: valueW, child: value(d)),
                ],
              )
            else
              Column(
                key: ValueKey('patternWeekday_$d'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 12,
                    children: [InkText(names[d], style: style), value(d)],
                  ),
                  const SizedBox(height: 4),
                  bar(d),
                ],
              ),
          ],
        ],
      );
    });
  }
}

/// A track and the bar on it, from the reading's start: flat ends, rounded
/// corners.
class _BarPainter extends CustomPainter {
  _BarPainter({required this.part, required this.color, required this.track, required this.rtl});

  final double part;
  final Color color, track;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    const r = Radius.circular(4);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, r), Paint()..color = track);
    if (part <= 0) return;
    final w = math.max(4.0, size.width * part.clamp(0.0, 1.0));
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(rtl ? size.width - w : 0, 0, w, size.height), r), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.part != part || old.color != color || old.track != track || old.rtl != rtl;
}

/// When in the day entries begin: 24 bars, one an hour, the hours 0, 6, 12 and
/// 18 under them.
class _HourBars extends StatelessWidget {
  const _HourBars({required this.hours, required this.color});

  final List<int> hours;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    if (hours.every((h) => h == 0)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: InkText(l.notEnoughData, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
      );
    }
    final small = Theme.of(context).textTheme.bodySmall;
    return Directionality(
      // Hours run left to right in both languages, as a clock's do.
      textDirection: TextDirection.ltr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            key: const ValueKey('hourBars'),
            height: 120,
            child: CustomPaint(painter: _HourPainter(hours, color, context.raisedBy(2))),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final h in const [0, 6, 12, 18])
                Expanded(child: InkText(context.digits(h.toString().padLeft(2, '0')), style: small)),
            ],
          ),
        ],
      ),
    );
  }
}

class _HourPainter extends CustomPainter {
  _HourPainter(this.hours, this.color, this.track);

  final List<int> hours;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final maxV = hours.fold<int>(1, math.max);
    const gap = 2.0;
    final w = (size.width - gap * 23) / 24;
    final bar = Paint()..color = color;
    final empty = Paint()..color = track;
    for (var h = 0; h < 24; h++) {
      final x = h * (w + gap);
      // Each hour's track, then its bar on it: flat ends, rounded corners.
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, 0, w, size.height), const Radius.circular(3)), empty);
      if (hours[h] == 0) continue;
      final hgt = size.height * hours[h] / maxV;
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - hgt, w, hgt), const Radius.circular(3)), bar);
    }
  }

  @override
  bool shouldRepaint(_HourPainter old) => old.hours != hours || old.color != color || old.track != track;
}
