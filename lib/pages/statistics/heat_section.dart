// lib/pages/statistics/heat_section.dart
// Statistics' first section (developer, 2026-11-30: "a heat calendar like the
// one OpenFinances has"): what it shows picked from a dropdown (every entry, a
// tracker's, or one module's amount), the month of the app's day with its bar
// as Home's, and under it that day's entries, a row each, a tap opening one.
// Days are toned only for a module (developer, 2026-11-30), in its tracker's
// color, an amount or a reading from the month's lowest to its highest (a
// count from nothing), and there is no day total. A day tapped on it is every page's day,
// and tapped again it goes back to today (developer, 2026-11-29: one date).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../aggregation/tracker_ref.dart';
import '../../app/app_day.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/period.dart';
import '../../providers/settings_provider.dart';
import '../../shared/calendar_text.dart';
import '../../shared/ui/fold_section.dart';
import '../../shared/ui/heat_calendar.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/period_picker.dart';
import '../../shared/ui/scroll_chain.dart';
import '../../shared/ui/surfaces.dart';
import '../../stats/stat_series.dart';
import '../home/calendar_section.dart' show MonthList, kMonthsAhead, monthsOn;
import '../tracker/entry_row.dart' show TrackerTitle;
import '../tracker/entry_sheet.dart' show showEntrySheet;
import '../tracker/sheet_parts.dart' show showTrackerSheet;
import '../tracker/tracker_text.dart';
import 'series_dropdown.dart';
import 'series_text.dart';

/// The pick's key in the settings.
const String kHeatPick = 'calendar';

class HeatSection extends StatelessWidget {
  const HeatSection({super.key, required this.refs, required this.chosen});

  final List<TrackerRef> refs;

  /// The app's day (null: today).
  final DateTime? chosen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final calendar = settings.calendar;
    final fa = isFaUi(context);
    final all = allSeries(refs);
    final picked = settings.statsPicks(kHeatPick)?.firstOrNull;
    final series = seriesById(refs)[picked] ?? all.first;
    final module = series.module;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = chosen ?? today;
    (DateTime, DateTime) monthOf(DateTime d) => spanBounds(StatSpan.month, d);
    final (from, end) = monthOf(day);
    final to = addDays(end, -1);
    final thisMonth = monthOf(today).$1;
    final reach = seriesReach([series], refs, now: now);
    final firstDay = reach == null ? null : DateTime(reach.$1.year, reach.$1.month, reach.$1.day);
    var firstMonth = firstDay == null ? thisMonth : monthOf(firstDay).$1;
    if (from.isBefore(firstMonth)) firstMonth = from;
    // As Home's calendar, days to come are open.
    var listEnd = monthsOn(thisMonth, 3, monthOf);
    for (final d in [from, if (reach != null) reach.$2]) {
      final month = monthOf(d).$1;
      if (month.isAfter(listEnd)) listEnd = month;
    }
    final canNext = from.isBefore(monthsOn(thisMonth, kMonthsAhead, monthOf));

    final days = [for (var d = from; d.isBefore(end); d = addDays(d, 1)) (d, addDays(d, 1))];
    final amounts = seriesValues(series, refs, days, now: now);
    final values = {
      for (var i = 0; i < days.length; i++) days[i].$1: ?amounts[i],
    };

    // To the month holding [d]: its latest day with something, else its last;
    // this month, today (as Home's calendar).
    void goTo(DateTime d) {
      final (start, stop) = monthOf(d);
      if (start == thisMonth) {
        backToToday();
        return;
      }
      final month = [for (var x = start; x.isBefore(stop); x = addDays(x, 1)) (x, addDays(x, 1))];
      final there = seriesValues(series, refs, month, now: now);
      final last = there.lastIndexWhere((v) => v != null);
      setAppDay(last >= 0 ? month[last].$1 : (start.isAfter(today) ? start : addDays(stop, -1)));
    }

    Future<void> openList() async {
      final months = <DateTime>[];
      for (var m = listEnd; !m.isBefore(firstMonth); m = monthOf(addDays(m, -1)).$1) {
        months.add(m);
      }
      await showTrackerSheet<void>(context, MonthList(months: months, shown: from, calendar: calendar, onPick: goTo));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SeriesDropdown(
          key: const ValueKey('heatSeries'),
          value: series,
          options: all,
          onChanged: (s) => settings.setStatsPicks(kHeatPick, [s.id]),
          // Back to every entry.
          onReset: series.ref == null ? null : () => settings.setStatsPicks(kHeatPick, [StatSeries.allId]),
        ),
        const SizedBox(height: kSectionRowGap),
        PeriodPicker(
          key: const ValueKey('heatMonth'),
          label: monthWithYear(from, calendar, fa),
          labelDirection: uiTextDirection(fa),
          canPrev: from.isAfter(firstMonth),
          canNext: canNext,
          onPrev: () => goTo(addDays(from, -1)),
          onNext: () => goTo(end),
          onOpenList: openList,
          prevTooltip: l.prevMonth,
          nextTooltip: l.nextMonth,
          color: context.raised,
        ),
        const SizedBox(height: 14),
        HeatCalendar(
          from: from,
          to: to,
          values: values,
          calendar: calendar,
          floating: series.kind != SeriesKind.count,
          toned: module != null,
          color: module == null ? null : seriesColors(context, [series]).single,
          activeFrom: firstDay,
          selected: day,
          amount: (v) => seriesAmount(context, series, v),
          // The framed day tapped again: back to today.
          onPick: (d) => d == day || d == today ? backToToday() : setAppDay(d),
        ),
        const SizedBox(height: 14),
        _DayPreview(refs: refs, series: series, day: day),
      ],
    );
  }
}

/// The day under the calendar: what it holds of the series, an entry a row,
/// the newest first; more than four scroll in a box of that many. Nothing: a
/// row saying so.
class _DayPreview extends StatelessWidget {
  const _DayPreview({required this.refs, required this.series, required this.day});

  final List<TrackerRef> refs;
  final StatSeries series;
  final DateTime day;

  static const int _maxRows = 4;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final next = addDays(day, 1);
    final rows = [
      for (final c in countedBy(series, refs))
        if (!c.at.isBefore(day) && c.at.isBefore(next)) c,
    ]..sort((a, b) => b.at.compareTo(a.at));

    final scaler = MediaQuery.textScalerOf(context);
    final rowH = math.max(56.0, scaler.scale(16) * 1.5 + 22);
    const strong = TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.2);

    Widget tile(Widget child) => Container(
          constraints: BoxConstraints(minHeight: rowH),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
          child: child,
        );

    if (rows.isEmpty) {
      return tile(Center(
        child: InkText(
          l.statsDayEmpty,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant.withValues(alpha: .7)),
        ),
      ));
    }

    Widget row(Counted c) {
      final t = c.tracker;
      return GestureDetector(
        key: ValueKey('heatEntry_${c.entry.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => showEntrySheet(context, trackerId: t.id, existing: c.entry),
        child: tile(Row(
          children: [
            Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: TrackerTitle(tracker: t))),
            if (t.withTime) ...[
              const SizedBox(width: 8),
              InkText(
                context.time(c.at),
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
              ),
            ],
            if (series.module != null && series.kind != SeriesKind.count) ...[
              const SizedBox(width: 12),
              InkText(seriesAmount(context, series, c.part), style: strong),
            ],
          ],
        )),
      );
    }

    if (rows.length <= _maxRows) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, x) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: kSectionRowGap),
            row(x),
          ],
        ],
      );
    }
    return SizedBox(
      height: _maxRows * (rowH + kSectionRowGap) - kSectionRowGap,
      // At its ends the drag goes on in the page.
      child: ScrollChain(
        // Built as they scroll into view: a day may hold dozens.
        child: ListView.separated(
          key: ValueKey(day),
          padding: EdgeInsets.zero,
          primary: false,
          physics: const ClampingScrollPhysics(),
          itemCount: rows.length,
          separatorBuilder: (_, _) => const SizedBox(height: kSectionRowGap),
          itemBuilder: (_, i) => row(rows[i]),
        ),
      ),
    );
  }
}
