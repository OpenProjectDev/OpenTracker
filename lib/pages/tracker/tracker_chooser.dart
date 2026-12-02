// Which tracker a new entry is for, when there are several (the bar's "+").
// Its title, then every tracker, each a row with
// its icon in its color and its name (developer, 2026-11-10: a plain list of
// names, with no icons, didn't scale), with a search field once it's long
// and a sort row, last added first unless the person picks another order;
// at the bottom, always in view, a strip of the trackers the person usually
// adds to about now (`lib/stats/suggestions.dart`, off in Settings), chips
// scrolling sideways as OpenFinances's suggestion strip. No sections
// (developer, 2026-11-11: "get rid of the sections ... the recent is
// redundant now"; the strip at the bottom and a title, the same day).

import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../models/tracker.dart';
import '../../models/tracker_entry.dart';
import '../../providers/trackers_provider.dart';
import '../../stats/suggestions.dart';
import '../../shared/ui/entry_fields.dart';
import '../../shared/ui/fold_section.dart' show kSectionRowGap;
import '../../shared/ui/icon_picker_page.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/scroll_hint.dart';
import '../../shared/ui/surfaces.dart';
import '../../shared/ui/tinted_dropdown.dart';
import '../../providers/settings_provider.dart';
import 'package:provider/provider.dart';
import 'entry_sheet.dart' show entryInCurrentSpan;
import 'sheet_parts.dart';
import '../../shared/ui/device_text_menu.dart';

/// What All can be sorted by: the trackers' own order, their names, when
/// each was last added to, how many entries each has.
const kTrackerSorts = ['custom', 'name', 'lastAdded', 'entries'];

/// [trackers] (in their own order) sorted by [sort] ("field:asc" or
/// "field:desc"; custom keeps their order). Ties keep their order.
List<Tracker> sortTrackers(List<Tracker> trackers, String sort, List<TrackerEntry> Function(String id) entriesFor) {
  final [field, ...rest] = sort.split(':');
  if (field == 'custom' || !kTrackerSorts.contains(field)) return trackers;
  final desc = rest.isNotEmpty && rest.first == 'desc';
  int last(Tracker t) => entriesFor(t.id).fold(0, (a, e) => e.createdAt > a ? e.createdAt : a);
  final keyed = [
    for (final (i, t) in trackers.indexed)
      (
        i,
        t,
        switch (field) {
          'name' => t.name.toLowerCase(),
          'lastAdded' => last(t),
          _ => entriesFor(t.id).length,
        } as Comparable,
      ),
  ];
  keyed.sort((a, b) {
    final c = desc ? b.$3.compareTo(a.$3) : a.$3.compareTo(b.$3);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final k in keyed) k.$2];
}

/// The sort row's height: the search field's.
const double _kSortHeight = kSheetButtonHeight;

/// All shows its search field once it holds more than this.
const int kSearchFrom = 8;

/// The trackers to suggest now ([suggestTrackers]), leaving out one being
/// timed and one whose one-entry span is already filled.
List<Tracker> suggestedNow(TrackersProvider provider, List<Tracker> trackers, {DateTime? now}) => suggestTrackers(
      trackers,
      provider.entriesFor,
      now: now ?? DateTime.now(),
      skip: (t) =>
          provider.runningEntryFor(t.id) != null || entryInCurrentSpan(t, provider.entriesFor(t.id), now: now) != null,
    );

/// The chooser's content (in a sheet); pops the tracker tapped.
class TrackerChooser extends StatefulWidget {
  const TrackerChooser({super.key, this.suggested = const [], required this.trackers, this.onNewTracker, this.onNote, this.title});

  /// Its heading: "New entry" unless it picks something else.
  final String? title;

  /// The first option, before every tracker: a new tracker instead (the sheet
  /// closes first; developer, 2026-11-11, first since 2026-11-29).
  final VoidCallback? onNewTracker;

  /// A note for the Journal, with no entry (developer, 2026-11-19).
  final VoidCallback? onNote;

  /// On the strip: the trackers suggested now.
  final List<Tracker> suggested;

  /// Every tracker, in their own order (the list sorts them).
  final List<Tracker> trackers;

  @override
  State<TrackerChooser> createState() => _TrackerChooserState();
}

class _TrackerChooserState extends State<TrackerChooser> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Tracker> _shown(String sort) {
    final q = _search.text.trim().toLowerCase();
    final sorted = sortTrackers(widget.trackers, sort, context.read<TrackersProvider>().entriesFor);
    if (q.isEmpty) return sorted;
    return [for (final t in sorted) if (t.name.toLowerCase().contains(q)) t];
  }

  /// Under the search field, OpenFinances's budget sort made for trackers:
  /// what to sort by on a dropdown with the sort mark, and beside it which
  /// way (custom has no way: the dropdown takes the row).
  Widget _sortRow(BuildContext context, String sort) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final settings = context.read<SettingsProvider>();
    final [field, ...rest] = sort.split(':');
    final desc = rest.isEmpty || rest.first == 'desc';
    String withWay(String f, bool d) => f == 'custom' ? 'custom' : '$f:${d ? 'desc' : 'asc'}';
    return SizedBox(
      height: _kSortHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: TintedDropdown<String>(
              key: const ValueKey('chooserSortField'),
              value: kTrackerSorts.contains(field) ? field : 'custom',
              leading: trackerIconData('sort-alt'),
              height: _kSortHeight,
              items: {
                'custom': l.sortCustom,
                'name': l.sortName,
                'lastAdded': l.sortLastAdded,
                'entries': l.sortEntryCount,
              },
              // Names start from A; the rest from the most.
              onChanged: (f) => settings.setChooserSort(withWay(f, f != 'name')),
            ),
          ),
          if (field != 'custom' && kTrackerSorts.contains(field)) ...[
            const SizedBox(width: kSectionRowGap),
            Expanded(
              child: GestureDetector(
                key: const ValueKey('chooserSortWay'),
                behavior: HitTestBehavior.opaque,
                onTap: () => settings.setChooserSort(withWay(field, !desc)),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      TrackerIcon(desc ? 'arrow-small-down' : 'arrow-small-up', size: 14, color: scheme.onSurface),
                      const SizedBox(width: 6),
                      Expanded(
                        child: InkText(
                          desc ? l.sortDescending : l.sortAscending,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: scheme.onSurface),
                        ),
                      ),
                      const SizedBox(width: 20),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final sort = context.select<SettingsProvider, String>((s) => s.chooserSort);
    final rows = [for (final t in _shown(sort)) _TrackerRow(tracker: t)];
    final searchable = widget.trackers.length > kSearchFrom;
    // Its title, then the list, scrolling; the suggestions' strip under it
    // at the sheet's bottom, always in view (developer, 2026-11-11). Opened
    // with `showTrackerSheet(pinned: true)`.
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkText(
          widget.title ?? l.addEntry,
          key: const ValueKey('chooserTitle'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: kSheetTitleSize, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: kSheetRowGap * 2),
        if (searchable) ...[
          SizedBox(
            height: kSheetButtonHeight,
            child: InkField(
              controller: _search,
              hint: l.searchTrackers,
              builder: (shown) => TextField(
                contextMenuBuilder: deviceTextMenu,
                key: const ValueKey('searchTrackers'),
                controller: _search,
                decoration: entryFieldDecoration(
                  context,
                  shown: shown,
                  fill: context.raised,
                  suffixIcon: ClearWhenFilled(controller: _search, onClear: _search.clear),
                ),
              ),
            ),
          ),
          const SizedBox(height: kSectionRowGap),
          _sortRow(context, sort),
          if (rows.isNotEmpty) const SizedBox(height: kSectionRowGap),
        ],
        ..._spaced([
          // First (developer, 2026-11-29).
          if (widget.onNewTracker != null && _search.text.trim().isEmpty)
            _NewTrackerRow(label: l.addTracker, onTap: () {
              Navigator.of(context).pop();
              widget.onNewTracker!();
            }),
          ...rows,
          if (widget.onNote != null && _search.text.trim().isEmpty)
            _NewTrackerRow(
              icon: 'pencil',
              label: l.newNote,
              onTap: () {
                Navigator.of(context).pop();
                widget.onNote!();
              },
            ),
        ]),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 24, 16, widget.suggested.isEmpty ? 24 : 0),
            child: list,
          ),
        ),
        if (widget.suggested.isNotEmpty)
          // Always a gap above, whatever the list scrolled to (as Save's).
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: _SuggestedStrip(trackers: widget.suggested, label: l.suggestedTrackers),
          ),
      ],
    );
  }

  static List<Widget> _spaced(List<Widget> rows) => [
        for (final (i, r) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: kSectionRowGap),
          r,
        ],
      ];
}

/// The trackers suggested now, as OpenFinances's suggestion strip
/// (`SuggestionChipsRow`): chips in a row that scrolls sideways, each the
/// tracker's icon in its color and its name; a tap picks it. More than fit:
/// it shows that it scrolls ([ScrollHint]).
class _SuggestedStrip extends StatelessWidget {
  const _SuggestedStrip({required this.trackers, required this.label});

  final List<Tracker> trackers;
  final String label;

  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: label,
      container: true,
      child: SizedBox(
        key: const ValueKey('chooserSuggested'),
        height: height,
        child: HintedScroll(
          id: ScrollHint.chooserStrip,
          builder: (context, scroll) => ListView.separated(
            controller: scroll,
            scrollDirection: Axis.horizontal,
            itemCount: trackers.length,
            separatorBuilder: (_, _) => const SizedBox(width: kSectionRowGap),
            itemBuilder: (context, i) {
              final t = trackers[i];
              return Semantics(
                button: true,
                label: t.name,
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey('suggestTracker_${t.id}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(t),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TrackerIcon(t.iconName, size: 18, color: Color(t.colorValue)),
                        const SizedBox(width: 8),
                        InkText(
                          t.name,
                          maxLines: 1,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A new tracker, or a note: a row as the trackers' are, a plus (or a pencil)
/// where their icon is.
class _NewTrackerRow extends StatelessWidget {
  const _NewTrackerRow({required this.label, required this.onTap, this.icon = 'plus'});

  final String label;
  final String icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey(icon == 'plus' ? 'chooserNewTracker' : 'chooserNote'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: kSheetButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              TrackerIcon(icon, size: 20, color: scheme.onSurface),
              const SizedBox(width: 12),
              Expanded(
                child: InkText(
                  label,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: scheme.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tracker on its own row, a step up: its icon in its color, then its
/// name (the person's own words: they wrap). A tap picks it.
class _TrackerRow extends StatelessWidget {
  const _TrackerRow({required this.tracker});

  final Tracker tracker;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: tracker.name,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('chooseTracker_${tracker.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(tracker),
        child: Container(
          constraints: const BoxConstraints(minHeight: kSheetButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              TrackerIcon(tracker.iconName, size: 22, color: Color(tracker.colorValue)),
              const SizedBox(width: 12),
              Expanded(
                child: InkText(
                  tracker.name,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: scheme.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
