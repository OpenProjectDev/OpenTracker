// lib/pages/statistics/relations_section.dart
// Statistics' relation checks (developer, 2026-11-30: "next day, with and
// without, and the like"; two to four picked, from two empty dropdowns at the
// least, developer, 2026-12-01), said so that it reads (developer,
// 2026-12-01: "just too vague"; their pick: bars and a sentence). The first
// filled dropdown is what is looked at, up to three more are what it is
// compared with. For each, a card: the looked-at one's daily average with and
// without it (higher and lower for a reading), the same day and the day after,
// each as two bars with their days and a sentence saying the difference; with
// two or more, also all of them against none. Plain numbers, no good or bad
// (P3). Over the time frame picked at the top (developer, 2026-12-01); a pair
// of bars with too few days is left out and said so.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../aggregation/tracker_ref.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../shared/ui/fold_section.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/justified_chips.dart' show inkTextWidth;
import '../../shared/ui/split_chip.dart' show kPartGap;
import '../../shared/ui/surfaces.dart';
import '../../stats/series_relations.dart';
import '../../stats/stat_series.dart';
import 'series_dropdown.dart';
import 'series_section.dart' show digitsIn;
import 'series_text.dart';
import 'stat_grid.dart';

/// The picks' key in the settings, how many it takes and how many dropdowns
/// there are at the least. A dropdown left empty before a filled one is kept as
/// an empty id, so a pick stays where it was made.
const String kRelationsPick = 'relations';
const String kRelationsFrame = 'relationsFrame';
const int kMaxRelated = 4, kMinRelatedSlots = 2;

/// The days each side needs before a sentence says a difference: one day
/// against eighty says nothing.
const int kMinSideDays = 3;

class RelationsSection extends StatelessWidget {
  const RelationsSection({super.key, required this.refs});

  final List<TrackerRef> refs;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    // Every entry holds the others: nothing to relate it to.
    final all = [
      for (final s in allSeries(refs))
        if (s.ref != null) s,
    ];
    final byId = seriesById(refs);
    // Each dropdown's pick, none to begin with.
    final picks = <StatSeries?>[];
    final seen = <String>{};
    for (final id in (settings.statsPicks(kRelationsPick) ?? const <String>[]).take(kMaxRelated)) {
      final s = byId[id];
      picks.add(s != null && s.ref != null && seen.add(s.id) ? s : null);
    }
    while (picks.isNotEmpty && picks.last == null) {
      picks.removeLast();
    }
    final series = [for (final s in picks) ?s];
    final colors = seriesColors(context, series);

    void keep(int slot, StatSeries? s) {
      final next = [for (var i = 0; i < math.max(picks.length, slot + 1); i++) i < picks.length ? picks[i] : null];
      next[slot] = s;
      while (next.isNotEmpty && next.last == null) {
        next.removeLast();
      }
      settings.setStatsPicks(kRelationsPick, [for (final s in next) s?.id ?? '']);
    }

    // Two at the least, and one more to fill after the last pick.
    final slots = math.min(kMaxRelated, math.max(kMinRelatedSlots, picks.length + 1));
    // What each dropdown is, beside it, all one width.
    String roleOf(int slot) => slot == 0 ? l.relLookAt : (slot == 1 ? l.relCompareWith : l.relAnd);
    final roleStyle = statLabelStyle(context);
    final roleWidth = [for (var i = 0; i < kMaxRelated; i++) inkTextWidth(context, roleOf(i), roleStyle)]
            .reduce(math.max)
            .ceilToDouble() +
        22;
    final height = seriesRowHeight(context);

    Widget picker(int slot) {
      final here = slot < picks.length ? picks[slot] : null;
      final taken = {for (final s in series) s.id}..remove(here?.id);
      return Row(
        children: [
          Container(
            width: roleWidth,
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: context.raisedBy(2), borderRadius: BorderRadius.circular(12)),
            child: InkText(roleOf(slot), textAlign: TextAlign.center, style: roleStyle),
          ),
          const SizedBox(width: kSectionRowGap),
          Expanded(
            child: SeriesDropdown(
              key: ValueKey('relationsSeries_$slot'),
              value: here,
              color: here == null ? null : colors[series.indexOf(here)],
              onReset: here == null ? null : () => keep(slot, null),
              options: [
                for (final s in all)
                  if (!taken.contains(s.id)) s,
              ],
              onChanged: (s) => keep(slot, s),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FramePills(pick: kRelationsFrame),
        const SizedBox(height: kSectionRowGap),
        for (var slot = 0; slot < slots; slot++) ...[
          if (slot > 0) const SizedBox(height: kSectionRowGap),
          picker(slot),
        ],
        if (series.length > 1)
          for (final (i, check) in relationChecks(series.first, series.sublist(1), refs,
                  days: statFrame(settings, kRelationsFrame))
              .indexed) ...[
            const SizedBox(height: kSectionRowGap),
            _CheckCard(
              key: ValueKey('relation_${check.other?.id ?? 'all'}'),
              measured: series.first,
              measuredColor: colors.first,
              check: check,
              others: series.sublist(1),
              colors: colors.sublist(1),
              index: i,
            ),
          ],
      ],
    );
  }
}

/// One thing compared with (or all of them): the same day and the day after.
class _CheckCard extends StatelessWidget {
  const _CheckCard({
    super.key,
    required this.measured,
    required this.measuredColor,
    required this.check,
    required this.others,
    required this.colors,
    required this.index,
  });

  final StatSeries measured;
  final Color measuredColor;
  final RelationCheck check;
  final List<StatSeries> others;
  final List<Color> colors;
  final int index;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final other = check.other;
    final reading = other?.kind == SeriesKind.measure;
    final id = other?.id ?? 'all';
    final name = other == null ? '' : seriesLabel(context, other);
    final on = other == null ? l.relWithAll : (reading ? l.relHigher(name) : l.relWith(name));
    final off = other == null ? l.relWithNone : (reading ? l.relLower(name) : l.relWithout(name));

    // Both sides of a pair hold enough days to be set against each other.
    bool enough(Sides sides) =>
        sides.on.average != null &&
        sides.off.average != null &&
        sides.on.days >= kMinSideDays &&
        sides.off.days >= kMinSideDays;

    // The sentence under a pair of bars: the difference, and when.
    String says(Sides sides, String when) {
      final a = sides.on.average!, b = sides.off.average!;
      final size = seriesAmount(context, measured, (a - b).abs());
      // A difference that shows as nothing is none.
      if (size == seriesAmount(context, measured, 0)) return l.relSame(when);
      return a > b ? l.relMore(size, when) : l.relLess(size, when);
    }

    Widget block(String key, String heading, Sides sides, String when) {
      // Too few days: no bars and no sentence, only that.
      if (!enough(sides)) {
        return Container(
          key: ValueKey('${key}_none_$id'),
          color: context.raised,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [InkText(heading, style: statLabelStyle(context)), const NotEnough()],
          ),
        );
      }
      final high = math.max(sides.on.average!, sides.off.average!);
      final low = math.min(sides.on.average!, sides.off.average!);
      // A reading's bars run from under the lower one, so they read against
      // each other; the rest from nothing.
      final floor = measured.kind == SeriesKind.measure ? math.max(0.0, low - (high - low) * .5) : 0.0;
      Widget bar(String side, String label, Group g, Color color) {
        final v = g.average!;
        final part = high <= floor ? (high <= 0 ? 0.0 : 1.0) : (v - floor) / (high - floor);
        return _SideBar(
          key: ValueKey('${key}_${side}_$id'),
          label: label,
          value: seriesAmount(context, measured, v),
          days: digitsIn(context, l.daysValue(g.days)),
          part: part,
          color: color,
        );
      }

      return Container(
        color: context.raised,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkText(heading, style: statLabelStyle(context)),
            const SizedBox(height: 10),
            bar('on', on, sides.on, measuredColor),
            const SizedBox(height: 10),
            bar('off', off, sides.off, measuredColor.withValues(alpha: .4)),
            const SizedBox(height: 12),
            InkText(
              says(sides, when),
              key: ValueKey('${key}_says_$id'),
              style: const TextStyle(fontWeight: FontWeight.w700, height: 1.35),
            ),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // What it is compared with: its mark and name, or every other's.
          Container(
            color: context.raisedBy(2),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (other != null) ...[
                  SeriesMark(other, color: colors[index]),
                  const SizedBox(width: 8),
                  Flexible(
                    child:
                        InkText(name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ] else
                  for (final (i, s) in others.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    SeriesMark(s, color: colors[i]),
                  ],
              ],
            ),
          ),
          const SizedBox(height: kPartGap),
          // Neither pair has the days: said once, with no headings.
          if (!enough(check.same) && !enough(check.next))
            Container(key: ValueKey('none_$id'), color: context.raised, child: const NotEnough())
          else ...[
            block('same', l.statsSameDay, check.same,
                other == null ? l.relOnAll : (reading ? l.relOnHigher(name) : l.relOnDays(name))),
            const SizedBox(height: kPartGap),
            block('next', l.statsNextDay, check.next,
                other == null ? l.relAfterAll : (reading ? l.relAfterHigher(name) : l.relAfter(name))),
          ],
        ],
      ),
    );
  }
}

/// A side of the days: its name and its average, over its bar, and how many
/// days it is.
class _SideBar extends StatelessWidget {
  const _SideBar({
    super.key,
    required this.label,
    required this.value,
    required this.days,
    required this.part,
    required this.color,
  });

  final String label, value, days;
  final double part;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final small = statLabelStyle(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The name wraps; the figure stays whole at the end.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            InkText(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            InkText(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 10,
            child: ColoredBox(
              color: context.raisedBy(2),
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: part <= 0 ? 0 : math.max(.02, math.min(1, part)),
                child: ColoredBox(color: color),
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        InkText(days, style: small),
      ],
    );
  }
}
