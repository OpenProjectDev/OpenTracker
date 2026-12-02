// lib/pages/trackers/trackers_page.dart
// The trackers, to manage (developer, 2026-11-19): one list of every tracker
// in the person's order, as OpenFinances's category list is built. Reached
// from Settings, not a tab: it is rarely needed. A tile each, held and moved
// to sort ([HoldSortList]), swiped start to end to delete (after a confirm
// sheet) and end to start to edit; a tap sends the person to Home filtered
// to that tracker. Each tile is a cut chip (developer, 2026-11-11): the
// tracker's icon in its color on its own square, and its name. No statistics
// here: they are on Statistics. New trackers come from the bar's "+".

import 'package:flutter/material.dart';

import '../../aggregation/tracker_ref.dart';
import '../../app/app_bottom_bar.dart';
import '../../app/main_page.dart' show kHomeTab;
import '../../app/nav_icons.dart' show AddSheet;
import '../../l10n/generated/app_localizations.dart';
import '../../shared/ui/entry_fields.dart';
import '../../shared/ui/hold_sort.dart';
import '../../shared/ui/icon_picker_page.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/split_chip.dart';
import '../../shared/ui/surfaces.dart';
import '../../shared/ui/swipe_row.dart';
import '../home/home_tab.dart' show filterHomeTo, homeFilterShown;
import '../tracker/edit_tracker_page.dart';
import '../tracker/template_gallery.dart';

class TrackersPage extends StatefulWidget {
  const TrackersPage({super.key, this.offset = 0});

  /// Where its list starts (Back to it after a jump to a tab).
  final double offset;

  @override
  State<TrackersPage> createState() => _TrackersPageState();
}

class _TrackersPageState extends State<TrackersPage> {
  late final ScrollController _list = ScrollController(initialScrollOffset: widget.offset);

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  /// To tab [index], this page remembered where it is: Back brings it back,
  /// and Home's filter as it was ([OpenFinances]'s way).
  void _leave(int index) {
    final at = _list.hasClients ? _list.offset : 0.0;
    final before = homeFilterShown;
    goToMainTab(context, index, reopen: (_) => TrackersPage(offset: at), onBack: () => filterHomeTo(before));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: InkText(l.trackers),
        leading: Center(child: SheetCloseChip(onTap: () => Navigator.of(context).pop())),
      ),
      extendBody: true,
      bottomNavigationBar: AppBottomBar(
        selected: -1,
        onTab: _leave,
        onAdd: () => showNewTracker(context),
        adds: AddSheet.tracker,
      ),
      body: TrackersList(
        controller: _list,
        onOpen: (id) {
          // Read before the filter changes.
          _leave(kHomeTab);
          filterHomeTo(id);
        },
      ),
    );
  }
}

/// The list itself: every tracker, sortable, swipeable; empty with none.
class TrackersList extends StatelessWidget {
  const TrackersList({super.key, this.controller, required this.onOpen});

  final ScrollController? controller;

  /// A tracker tapped: to its entries on Home.
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final refs = allTrackerRefs(context);
    // Empty with no trackers: no sentence (developer, 2026-11-13).
    if (refs.isEmpty) return const SizedBox.expand();
    return HoldSortList(
      controller: controller,
      // Clear of the bottom bar it runs under (the Scaffold's padding has its
      // height).
      padding: EdgeInsets.fromLTRB(12, 12, 12, MediaQuery.paddingOf(context).bottom + 16),
      itemCount: refs.length,
      keyOf: (i) => ValueKey(refs[i].id),
      onReorder: (fromIndex, toIndex) {
        final ids = refs.map((r) => r.id).toList();
        final id = ids.removeAt(fromIndex);
        ids.insert(toIndex, id);
        reorderTrackerRefs(context, ids);
      },
      itemBuilder: (context, i) => _TrackerRow(ref: refs[i], onOpen: () => onOpen(refs[i].id)),
    );
  }
}

class _TrackerRow extends StatelessWidget {
  const _TrackerRow({required this.ref, required this.onOpen});

  final TrackerRef ref;
  final VoidCallback onOpen;

  static const double _radius = 12, _height = 56;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    // A tap sends the person to Home filtered to this tracker (developer,
    // 2026-11-19: no tracker page; its history is Home's list).
    final tile = SplitChip(
      radius: _radius,
      parts: [
        // The tracker's icon in its color, on its own square: which one it
        // is, never a judgement.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: Container(
            width: _height,
            constraints: const BoxConstraints(minHeight: _height),
            color: context.raisedBy(2),
            alignment: Alignment.center,
            child: TrackerIcon(ref.tracker.iconName, size: 24, color: Color(ref.colorValue)),
          ),
        ),
        // The person's own words: they wrap.
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            child: Container(
              constraints: const BoxConstraints(minHeight: _height),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: context.raised,
              alignment: AlignmentDirectional.centerStart,
              child: InkText(
                ref.name,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: scheme.onSurface),
              ),
            ),
          ),
        ),
      ],
    );

    // Like every list: start to end deletes, end to start edits.
    return SwipeRow.editDelete(
      context: context,
      dismissKey: ValueKey('swipe_${ref.id}'),
      radius: _radius,
      confirmDelete: () => confirmDeleteSheet(
        context,
        title: l.deleteTracker,
        message: l.deleteTrackerMessage(ref.name),
      ),
      onDelete: () async => deleteTrackerRef(context, ref),
      onEdit: () => showTrackerEditor(context, existing: ref.tracker),
      child: tile,
    );
  }
}
