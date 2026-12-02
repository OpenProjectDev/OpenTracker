// Statistics, in sections (developer, 2026-11-30: "a section system like
// OpenFinances"):
//  1. the heatmap calendar of what is picked (heat_section.dart);
//  2. the graph of up to three series, areas and points (series_section.dart);
//  3. the bars of up to three series side by side;
//  4. relation checks between two to four picked series
//     (relations_section.dart);
//  5. the patterns of one picked series (patterns_section.dart);
// then the goals of the tracker picked, with their streaks and success rates
// (goal_tile.dart; developer, 2026-11-19: no tracker page). Plain numbers only:
// no judgement (P3).
//
// Only what belongs to a period follows the app's day (developer, 2026-11-29):
// the calendar's month and day, the charts' tinted span and the spans compared,
// the answers counted, and a goal's amount for it. Streaks, success rates, the
// other patterns and relations are always as of now.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../aggregation/tracker_ref.dart';
import '../../app/app_bottom_bar.dart';
import '../../app/app_day.dart';
import '../../app/bare_app_bar.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/period.dart';
import '../../providers/settings_provider.dart';
import '../../shared/ui/fold_section.dart';
import 'goal_tile.dart';
import 'heat_section.dart';
import 'patterns_section.dart';
import 'relations_section.dart';
import 'series_section.dart';

export 'goal_tile.dart' show goalOn;

class StatisticsTab extends StatelessWidget {
  const StatisticsTab({super.key});

  @override
  Widget build(BuildContext context) => AppDayBuilder(tab: 1, builder: _page);

  Widget _page(BuildContext context, DateTime? chosen) {
    final l = AppLocalizations.of(context)!;
    final refs = allTrackerRefs(context);
    // Dates follow the calendar.
    context.select<SettingsProvider, AppCalendar>((s) => s.calendar);
    if (refs.isEmpty) {
      // Empty with no trackers: no sentence (developer, 2026-11-13).
      return Scaffold(appBar: bareAppBar(), body: const SizedBox.expand());
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = chosen ?? today;
    final goals = [
      for (final r in refs)
        if (r.tracker.modules.any(r.tracker.goalActive)) r,
    ];

    return Scaffold(
      appBar: bareAppBar(),
      resizeToAvoidBottomInset: false,
      body: TabScrollTop(
        tab: 1,
        builder: (list) => ListView(
          controller: list,
          // Under the bottom bar: its height is the bottom padding here.
          padding: EdgeInsets.fromLTRB(12, 8, 12, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            _Section(
              id: 'stats.calendar',
              title: l.statsHeat,
              child: HeatSection(refs: refs, chosen: chosen),
            ),
            _Section(
              id: 'stats.graph',
              title: l.statsGraph,
              child: SeriesSection(refs: refs, chosen: chosen, bars: false),
            ),
            _Section(
              id: 'stats.bars',
              title: l.statsBars,
              child: SeriesSection(refs: refs, chosen: chosen, bars: true),
            ),
            // How series go together, kept apart from comparing them: they
            // answer different questions.
            _Section(
              id: 'stats.relations',
              title: l.statsRelations,
              startOpen: false,
              child: RelationsSection(refs: refs),
            ),
            _Section(
              id: 'stats.patterns',
              title: l.statsPatterns,
              startOpen: false,
              child: PatternsSection(refs: refs),
            ),
            // A tracker's goals: each with its amount, streak and success rate
            // as plain numbers (P3).
            if (goals.isNotEmpty)
              _Section(
                id: 'stats.goals',
                title: l.sectionGoals,
                startOpen: false,
                child: GoalsSection(refs: goals, day: day == today ? null : day),
              ),
          ],
        ),
      ),
    );
  }
}

/// A titled section, open to start unless [startOpen] is false.
class _Section extends StatelessWidget {
  const _Section({required this.id, required this.title, required this.child, this.startOpen = true});

  final String id;
  final String title;
  final Widget child;
  final bool startOpen;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: kSectionRowGap),
        child: FoldSection(
          key: ValueKey(id),
          id: id,
          title: title,
          initiallyOpen: startOpen,
          child: child,
        ),
      );
}

