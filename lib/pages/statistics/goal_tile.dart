// Statistics' goals (developer, 2026-11-19: a tracker's goals, streak and
// success rate live on Statistics, no tracker page), one tracker's at a time,
// picked from a dropdown, each goal a card (developer, 2026-12-01: "a tracker
// drop down and organised cards"): its module, the amount now against the goal
// on a bar, and its streak and success rate as plain numbers (P3: no
// judgement).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../aggregation/tracker_ref.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/module.dart';
import '../../models/tracker.dart';
import '../../models/tracker_entry.dart';
import '../../providers/settings_provider.dart';
import '../../shared/ui/fold_section.dart' show kSectionRowGap;
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/split_chip.dart' show kPartGap;
import '../../shared/ui/surfaces.dart';
import '../../stats/stat_series.dart';
import '../../stats/tracker_stats.dart';
import '../tracker/tracker_text.dart';
import 'series_dropdown.dart';
import 'stat_grid.dart';

/// The picked tracker's key in the settings.
const String kGoalsPick = 'goals';

/// The goals of the tracker picked, among [refs] (those with a goal). Worked
/// out only here, while the section is open: every tracker's, on every change
/// to the page, was most of what a day picked on the calendar cost.
class GoalsSection extends StatelessWidget {
  const GoalsSection({super.key, required this.refs, required this.day});

  final List<TrackerRef> refs;

  /// The app's day; null: today.
  final DateTime? day;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final picked = settings.statsPicks(kGoalsPick)?.firstOrNull;
    final ref = refs.where((r) => r.id == picked).firstOrNull ?? refs.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SeriesDropdown(
          key: const ValueKey('goalsTracker'),
          value: StatSeries(ref: ref),
          options: [for (final r in refs) StatSeries(ref: r)],
          onChanged: (s) => settings.setStatsPicks(kGoalsPick, [s.ref!.id]),
        ),
        for (final m in ref.tracker.modules)
          if (ref.tracker.goalActive(m)) ...[
            const SizedBox(height: kSectionRowGap),
            GoalCard(
              key: ValueKey('goal_${ref.id}_${m.id}'),
              tracker: ref.tracker,
              goal: computeModuleGoal(tracker: ref.tracker, module: m, entries: ref.entries),
              on: day == null ? null : goalOn(ref.tracker, m, ref.entries, day!),
            ),
          ],
      ],
    );
  }
}

/// [m]'s goal as it reads on another day, for its amount: the amount of the
/// span holding [day] (the whole span), or, judged per entry, of the last
/// entry up to that day's end. A running timer counts up to now, and on the
/// day it counts on (for one counted where it ends, today).
ModuleGoal goalOn(Tracker t, ModuleDef m, List<TrackerEntry> entries, DateTime day, {DateTime? clock}) {
  final now = clock ?? DateTime.now();
  final end = DateTime(day.year, day.month, day.day + 1).subtract(const Duration(milliseconds: 1));
  DateTime filed(TrackerEntry entry) {
    // A Duration's goal goes by that Duration's own day.
    final e = m.isDuration ? entry.spanOf(m) : entry;
    final onEnd = m.isDuration ? m.wholeOnEndDay : t.wholeOnEndDay;
    return onEnd && e.running
        ? (e.paused ? DateTime.fromMillisecondsSinceEpoch(e.pausedAt!) : now)
        : e.moment(onEnd: onEnd);
  }

  return computeModuleGoal(
    tracker: t,
    module: m,
    entries: t.judgedPerSpan(m)
        ? entries
        : [
            for (final e in entries)
              if (!filed(e).isAfter(end)) e,
          ],
    now: end,
    clock: now,
  );
}

/// One module's goal: its name, its amount now (this span's, or the last
/// entry's when there is no schedule) against the goal, then its streak and
/// success rate.
class GoalCard extends StatelessWidget {
  const GoalCard({super.key, required this.tracker, required this.goal, this.on});

  final Tracker tracker;
  final ModuleGoal goal;

  /// The goal as it reads on a day gone by: the amount shown is its; the
  /// streak and success rate stay [goal]'s. Null: today.
  final ModuleGoal? on;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final m = goal.module;
    // A value keeps its own direction: "250 ml" in Persian too.
    String v(double x) => isolated(context.goalAmount(m, x));
    // Per span with a schedule, else per entry.
    final perSpan = tracker.judgedPerSpan(m);
    final goalText = m.goalMin != null && m.goalMax != null
        ? (perSpan ? l.goalBetween : l.goalBetweenEntry)(v(m.goalMin!), v(m.goalMax!))
        : m.goalMin != null
            ? (perSpan ? l.goalAtLeast : l.goalAtLeastEntry)(v(m.goalMin!))
            : (perSpan ? l.goalAtMost : l.goalAtMostEntry)(v(m.goalMax!));
    final span = goal.span;
    final then = on ?? goal;
    final amount = then.span?.currentPeriod.amount.toDouble() ?? then.latest;
    final rate = span?.successRate ?? goal.successRate;
    final figures = [
      if (span != null) (l.streak, context.number(span.currentStreak)),
      if (rate != null) (l.successRate, context.digits('${(rate * 100).round()}%')),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A Flag says nothing of itself: the tracker's name is over it
          // (developer, 2026-12-01).
          if (!m.isFlag) ...[
            Container(
              color: context.raisedBy(2),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: InkText(moduleName(l, m),
                  textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: kPartGap),
          ],
          Container(
            color: context.raised,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // With no amount, no figure and no bar.
                if (amount == null)
                  const NotEnough()
                else ...[
                  InkText(
                    v(amount),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.2),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 12,
                    child: CustomPaint(
                      painter: _GoalBar(
                        amount: amount,
                        min: m.goalMin,
                        max: m.goalMax,
                        color: Color(tracker.colorValue),
                        track: context.raisedBy(2),
                        mark: scheme.onSurface,
                        rtl: Directionality.of(context) == TextDirection.rtl,
                    ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                InkText(goalText, textAlign: TextAlign.center, style: statLabelStyle(context)),
              ],
            ),
          ),
          if (figures.isNotEmpty) ...[
            const SizedBox(height: kPartGap),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (name, figure)) in figures.indexed) ...[
                    if (i > 0) const SizedBox(width: kPartGap),
                    Expanded(
                      child: Container(
                        color: context.raised,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            InkText(figure, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                            InkText(name, textAlign: TextAlign.center, style: statLabelStyle(context)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The amount as a bar from nothing, with a mark where each end of the goal
/// stands. The bar's end is the furthest of the three.
class _GoalBar extends CustomPainter {
  const _GoalBar({
    required this.amount,
    required this.min,
    required this.max,
    required this.color,
    required this.track,
    required this.mark,
    required this.rtl,
  });

  final double amount;
  final double? min, max;
  final Color color, track, mark;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    const r = Radius.circular(4);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, r), Paint()..color = track);
    final end = [amount, min ?? 0, max ?? 0].reduce(math.max);
    if (end <= 0) return;
    double left(double from, double width) => rtl ? size.width - from - width : from;
    if (amount > 0) {
      final w = math.max(4.0, size.width * (amount / end).clamp(0.0, 1.0));
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(left(0, w), 0, w, size.height), r), Paint()..color = color);
    }
    for (final at in [?min, ?max]) {
      if (at <= 0) continue;
      const w = 3.0;
      final x = (size.width * at / end - w / 2).clamp(0.0, size.width - w);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left(x, w), -2, w, size.height + 4), const Radius.circular(1.5)),
        Paint()..color = mark,
      );
    }
  }

  @override
  bool shouldRepaint(_GoalBar old) =>
      old.amount != amount ||
      old.min != min ||
      old.max != max ||
      old.color != color ||
      old.track != track ||
      old.mark != mark ||
      old.rtl != rtl;
}
