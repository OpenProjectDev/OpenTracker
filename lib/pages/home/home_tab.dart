// Home: folding sections, as OpenFinances's pages (developer, 2026-11-10).
// On top, always, the Now box: the clock, large, on the left (digital or
// analog), the dates on the right (the weekday, the Shamsi and the
// Gregorian date, as the person picks and orders them), a mark of whether
// today is a Friday (the day off) or a workday, then what's being timed and
// what's suggested now. Under it the sections the person keeps, in their
// order, set in Settings' Home section ([HomeSettings]):
// - Latest: every entry, newest first, a wider gap where the day changes,
//   as OpenFinances's History; a tap edits.
// - Calendar: the month, each day toned by its entries; a day picked lists
//   its entries under it (`calendar_section.dart`).
// - A log per tracker, its entries the same way (a Flag tracker's with the
//   time since its last, and each entry's gap from the one before): none by
//   default.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:provider/provider.dart';

import '../../aggregation/tracker_ref.dart';
import '../../app/app_bottom_bar.dart';
import '../../app/app_day.dart';
import '../../app/bare_app_bar.dart';
import '../../insights/insight_widgets.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/tracker.dart';
import '../../models/tracker_entry.dart';
import '../../providers/settings_provider.dart';
import '../../providers/trackers_provider.dart';
import '../../shared/ui/timer_outline.dart';
import '../../shared/ui/fold_section.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/surfaces.dart';
import '../../shared/ui/swipe_row.dart' show confirmDeleteSheet;
import '../tracker/entry_row.dart';
import '../tracker/blank_timer.dart';
import '../tracker/tracker_chips.dart';
import '../tracker/tracker_text.dart';
import 'calendar_section.dart';

const double _kGutter = 12;


/// Between the rows of a log, and where its day changes.
const double kLogRowGap = 8, kLogDayGap = 20;

/// Entries newest first: by their day, then, within a day, the one added
/// last first (as OpenFinances's History).
List<(Tracker, TrackerEntry)> newestFirst(Iterable<(Tracker, TrackerEntry)> items) {
  // Each entry's day worked out once, not in every comparison: a local
  // DateTime is slow to make, and sorting a thousand entries that way took
  // 0.4 s in a debug build, on every change (a timer paused: the line
  // stuttered before it moved; developer, 2026-11-11).
  final keyed = [
    for (final x in items)
      (x, () {
        final d = x.$2.day(onEnd: x.$1.wholeOnEndDay);
        return d.year * 10000 + d.month * 100 + d.day;
      }()),
  ];
  keyed.sort((a, b) {
    final byDay = b.$2.compareTo(a.$2);
    return byDay != 0 ? byDay : b.$1.$2.createdAt.compareTo(a.$1.$2.createdAt);
  });
  return [for (final k in keyed) k.$1];
}

/// [items] (newest first) as rows, a wider gap where the day changes: row
/// [i] with the gap under it. [ghost]: a log of one tracker, a faint bar
/// between two entries saying how long between them ([GhostGap]) in place of
/// the gap. [widths]: the list's ([LogChipWidths.of]).
Widget logRow(List<(Tracker, TrackerEntry)> items, int i,
    {bool showTracker = false,
    bool ghost = false,
    double? ghostWidth,
    LogChipWidths widths = LogChipWidths.none}) {
  final (t, e) = items[i];
  final next = i + 1 < items.length ? items[i + 1] : null;
  final tile = EntryRow(tracker: t, entry: e, showTracker: showTracker, widths: widths);
  final dayEnd = next != null && e.day(onEnd: t.wholeOnEndDay) != next.$2.day(onEnd: next.$1.wholeOnEndDay);
  if (ghost && next != null) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [tile, ghostBetween(t, e, next.$2, empty: dayEnd ? kLogDayGap : kLogRowGap, width: ghostWidth)],
    );
  }
  return Padding(
    padding: EdgeInsets.only(bottom: next == null ? 0 : (dayEnd ? kLogDayGap : kLogRowGap)),
    child: tile,
  );
}

/// Home (developer, 2026-11-17): the calendar at the very top, folded to its
/// week and always there; under it, with three trackers or more, a row of
/// tracker chips to filter by; then every entry in one list, newest first,
/// with what's being timed as live entries at its head. No clock, no dates,
/// no sections: "a page full of entries", as OpenFinances's History. A day
/// picked (here or on another page) scrolls the list to it, and scrolling the
/// list by hand moves the app's day ([appDay]).
/// Home filtered to one tracker from elsewhere (a tap on a tracker in the
/// trackers list; developer, 2026-11-19: no tracker page, send the person to
/// Home filtered). Use [filterHomeTo]; Home listens.
final ValueNotifier<HomeFilterAsk?> homeTrackerFilter = ValueNotifier<HomeFilterAsk?>(null);

/// One ask for a filter (null: no filter): each is its own, so asking for the
/// filter asked before still tells Home (the person may have cleared it since).
class HomeFilterAsk {
  HomeFilterAsk(this.trackerId);

  final String? trackerId;
}

/// What Home's list is filtered to now (null: nothing).
String? homeFilterShown;

/// Filters Home to [trackerId]. The caller switches to the Home tab.
void filterHomeTo(String? trackerId) => homeTrackerFilter.value = HomeFilterAsk(trackerId);

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  /// The tracker the list is filtered to; null: every tracker's.
  String? _tracker;

  /// The list as last worked out, and what from: sorting and reading every
  /// entry again on each day gone to cost hundreds of ms with a few thousand
  /// (audit 2026-12-01).
  List<Object?>? _made;
  List<(Tracker, TrackerEntry)> _sorted = const [];

  /// Each shown entry's tile, by its id, and the day it's filed on: how the
  /// list tells which day it has scrolled to (the calendar's ring follows).
  final Map<String, GlobalKey> _rowKeys = {};
  Map<String, DateTime> _dayOf = const {};

  /// The running ones, pinned at the head whatever their day.
  Set<String> _running = const {};

  /// The list as shown (every tracker's or one's, newest first), and its
  /// scroll controller.
  List<(Tracker, TrackerEntry)> _items = const [];
  ScrollController? _listCtl;

  /// The entry the list is laid out from (null: its first). A lazy list
  /// builds every row between where it stands and where it jumps to: a day far
  /// back built thousands of tiles in one frame (developer, 2026-12-01: the
  /// endless list). Laid out from the entry gone to instead, only what shows
  /// is built, newer entries upward from it, older ones downward.
  String? _anchor;

  /// A new layout of the list for each new anchor.
  int _layout = 0;
  final GlobalKey _center = GlobalKey();

  /// Rows that surely fill a screen: nearer than this to the head, the list is
  /// laid out from its first; the anchor stays this far from the end.
  static const int _kFill = 14;

  /// The list laid out from [id], standing on it.
  void _anchorAt(String? id) {
    if (id == _anchor) return;
    setState(() {
      _anchor = id;
      _layout++;
    });
    final c = _listCtl;
    if (c != null && c.hasClients) c.jumpTo(0);
  }

  bool _atTop(ScrollController c) => c.offset <= c.position.minScrollExtent + .5;

  /// The list is being scrolled by a hand (a fling it let go of counts):
  /// only then does the app's day follow it, never a scroll the page makes.
  bool _byHand = false;

  /// The list scrolled by hand: the app's day goes to the day of the entry at
  /// the top (developer, 2026-11-17; every page's day since 2026-11-29).
  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollStartNotification) {
      _byHand = n.dragDetails != null;
      return false;
    }
    if (n is! ScrollUpdateNotification || !_byHand) return false;
    // After the frame: the tiles have moved by then.
    final ctx = n.context;
    if (ctx != null && !_following) {
      _following = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _following = false;
        if (mounted && ctx.mounted && _byHand && mainTab.value == 0) _followDay(ctx);
      });
    }
    return false;
  }

  bool _following = false;

  /// Set while this page is the one moving the app's day: the list is there.
  bool _telling = false;

  /// The first day to come that heads the list, if one does (a flag set
  /// ahead).
  DateTime? get _ahead {
    for (final (_, e) in _items) {
      if (e.running) continue;
      final day = _dayOf[e.id];
      return day != null && day.isAfter(DateUtils.dateOnly(DateTime.now())) ? day : null;
    }
    return null;
  }

  /// At the top it is today (or the day to come that heads the list); else the
  /// day of the first tile still showing at the top of the list [ctx] is in.
  void _followDay(BuildContext ctx) {
    final view = ctx.findRenderObject();
    if (view is! RenderBox || !view.attached) return;
    final c = _listCtl;
    if (c != null && c.hasClients && _atTop(c)) {
      _tell(_ahead);
      return;
    }
    final top = view.localToGlobal(Offset.zero).dy;
    String? id;
    var best = double.infinity;
    for (final e in _rowKeys.entries) {
      // A timer sits at the head whatever its day: it isn't where the list is.
      if (_running.contains(e.key)) continue;
      final box = e.value.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y + box.size.height > top + 1 && y < best) {
        best = y;
        id = e.key;
      }
    }
    final day = id == null ? null : _dayOf[id];
    if (day != null) _tell(day);
  }

  void _tell(DateTime? day) {
    _telling = true;
    setAppDay(day);
    _telling = false;
  }

  /// The list has yet to go to the app's day (it was changed elsewhere).
  bool _owed = false;

  @override
  void initState() {
    super.initState();
    appDay.addListener(_dayChanged);
    todayAsked.addListener(_dayChanged);
    mainTab.addListener(_shown);
    homeTrackerFilter.addListener(_filterFromElsewhere);
    mainTabReselected.addListener(_stepBack);
    // Built with a day already chosen: the list goes to it.
    if (appDay.value != null) _syncAfterFrame();
  }

  @override
  void dispose() {
    appDay.removeListener(_dayChanged);
    todayAsked.removeListener(_dayChanged);
    mainTab.removeListener(_shown);
    homeTrackerFilter.removeListener(_filterFromElsewhere);
    mainTabReselected.removeListener(_stepBack);
    super.dispose();
  }

  /// The day was changed by the calendar or another page.
  void _dayChanged() {
    if (_telling) return;
    _owed = true;
    _sync();
  }

  /// Home comes up: a day chosen while it was away is gone to now. With "keep
  /// place" off the list was put back at its top, so it goes to the day again.
  void _shown() {
    if (mainTab.value != 0) return;
    final lost = appDay.value != null && !context.read<SettingsProvider>().rememberScroll;
    if (_owed || lost) _syncAfterFrame();
  }

  /// The list goes to the app's day. Only while Home shows: a hidden page
  /// runs no animation.
  void _sync() {
    if (!mounted || !_owed || mainTab.value != 0) return;
    _owed = false;
    _byHand = false;
    _go(appDay.value);
  }

  /// To [day]; null, today: the list's top, unless days to come head it.
  Future<void> _go(DateTime? day) => day == null && _ahead == null ? _toTop() : _scrollToDay(day);

  void _syncAfterFrame() {
    _owed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Another page asked for one tracker's entries: the list is filtered to
  /// it, at the app's day.
  void _filterFromElsewhere() {
    final ask = homeTrackerFilter.value;
    if (ask == null) return;
    _anchorAt(null);
    // Told here, not only when the page is built: hidden, it isn't (audit
    // 2026-12-01: Back from the trackers page left the list filtered).
    homeFilterShown = ask.trackerId;
    setState(() => _tracker = ask.trackerId);
    _syncAfterFrame();
  }

  /// The Home icon tapped on Home: one step back toward its start each tap, as
  /// OpenFinances's (developer, 2026-11-30): the list to its top (and so to
  /// today), the filter off, the day back to today, the calendar folded.
  void _stepBack() {
    if (!mounted || mainTab.value != 0) return;
    final c = _listCtl;
    if (c != null && c.hasClients && (_anchor != null || !_atTop(c))) {
      _byHand = false;
      if (appDay.value != null) {
        backToToday();
      } else {
        _toTop();
      }
    } else if (_tracker != null) {
      _filter(null);
    } else if (appDay.value != null) {
      backToToday();
    } else {
      homeCalendar.close();
    }
  }

  /// The list of [tracker]'s entries (null: every tracker's), at the app's
  /// day.
  void _filter(String? tracker) {
    _anchorAt(null);
    homeFilterShown = tracker;
    setState(() => _tracker = tracker);
    // The other list, at the same day.
    if (appDay.value != null) _syncAfterFrame();
  }

  /// The list was made afresh ([was], with its entries' days [days]): the
  /// entry it is laid out from may be gone, or on another day, and the list
  /// would jump to its newest or follow it away (audit 2026-12-01).
  void _keepAnchor(List<(Tracker, TrackerEntry)> was, Map<String, DateTime> days) {
    final id = _anchor;
    if (id == null) return;
    final old = was.indexWhere((x) => x.$2.id == id);
    if (old < 0) return;
    final day = days[id]!;
    final c = _listCtl;
    // Standing at the top of its day: whatever tops that day now (or the
    // nearest before it) takes the place, a new entry too.
    final atDayTop =
        c != null && c.hasClients && c.offset.abs() < .5 && (old == 0 || days[was[old - 1].$2.id] != day);
    // Else the anchor stays while it is on its day; gone, the one that stood
    // after it takes its place, else the one before.
    bool stayed((Tracker, TrackerEntry) x) => _dayOf[x.$2.id] == days[x.$2.id];
    final next = atDayTop
        ? _sorted.where((x) => !x.$2.running && !_dayOf[x.$2.id]!.isAfter(day)).firstOrNull
        : was.skip(old).where(stayed).firstOrNull ?? was.take(old).toList().reversed.where(stayed).firstOrNull;
    final to = next?.$2.id ?? _sorted.lastOrNull?.$2.id;
    if (to == id) return;
    _anchor = to;
    _layout++;
  }

  Future<void> _toTop() async {
    final c = _listCtl;
    if (c == null || !c.hasClients) return;
    final view = c.position.viewportDimension;
    // From far down, a screen short of the top and glide the rest: no row on
    // the way is built.
    if (_anchor != null || c.offset > 2.5 * view) {
      if (_anchor != null) {
        _anchorAt(null);
      } else {
        setState(() => _layout++);
        c.jumpTo(0);
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !c.hasClients) return;
      c.jumpTo(math.min(view * .8, c.position.maxScrollExtent));
    }
    await c.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
  }

  bool _scrolling = false;

  /// The list scrolls to the first entry on [chosen] (null: today), else the
  /// nearest before it (the newest first: the first one on or before it). One
  /// not built is not scrolled to row by row: the list is laid out afresh from
  /// near it, a screen and a bit short, and glides the rest, so a long way
  /// neither lags nor is a blur.
  Future<void> _scrollToDay(DateTime? chosen) async {
    final c = _listCtl;
    if (_scrolling || c == null || !c.hasClients || _items.isEmpty) return;
    _scrolling = true;
    final day = chosen ?? DateUtils.dateOnly(DateTime.now());
    try {
      var idx = _items.indexWhere((x) => !x.$2.running && !(_dayOf[x.$2.id] ?? day).isAfter(day));
      if (idx < 0) idx = _items.length - 1;
      final id = _items[idx].$2.id;
      BuildContext? tile() => _rowKeys[id]?.currentContext;
      if (tile() == null) {
        // Which way it lies: past the first row built, or before it.
        final first = _items.indexWhere((x) => _rowKeys[x.$2.id]?.currentContext != null);
        final older = first < 0 || idx > first;
        final from = idx < _kFill ? 0 : math.max(0, math.min(idx, _items.length - _kFill));
        _anchorAt(from == 0 ? null : _items[from].$2.id);
        // The same anchor as before: back to it, nothing between built.
        c.jumpTo(0);
        await WidgetsBinding.instance.endOfFrame;
        // Near the list's head or end the anchor is short of it: on from the
        // nearest tile that is built, until the day's own is.
        for (var tries = 0; tries < 12 && tile() == null && mounted && appDay.value == chosen && !_byHand; tries++) {
          int? near;
          RenderBox? nearBox;
          var sum = 0.0, n = 0;
          for (var i = 0; i < _items.length; i++) {
            final box = _rowKeys[_items[i].$2.id]?.currentContext?.findRenderObject();
            if (box is! RenderBox || !box.attached) continue;
            sum += box.size.height;
            n++;
            if (near == null || (i - idx).abs() < (near - idx).abs()) {
              near = i;
              nearBox = box;
            }
          }
          if (near == null) break;
          // From where that one really is, by the heights around it.
          final at = RenderAbstractViewport.of(nearBox!).getOffsetToReveal(nearBox, 0).offset;
          final pos = c.position;
          final next = (at + (idx - near) * (sum / n)).clamp(pos.minScrollExtent, pos.maxScrollExtent);
          if ((next - pos.pixels).abs() < 1) break;
          c.jumpTo(next);
          await WidgetsBinding.instance.endOfFrame;
        }
        final box = tile()?.findRenderObject();
        if (box is RenderBox && box.attached && mounted) {
          final pos = c.position;
          final at = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
          final short = at + (older ? -1 : 1) * pos.viewportDimension * .6;
          c.jumpTo(short.clamp(pos.minScrollExtent, pos.maxScrollExtent));
          await WidgetsBinding.instance.endOfFrame;
          // By its place, not the tile: that far off it may not be built.
          if (!mounted || appDay.value != chosen || _byHand) return;
          await c.animateTo(at.clamp(c.position.minScrollExtent, c.position.maxScrollExtent),
              duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
        }
      }
      final t = tile();
      // Not if another day was asked for on the way.
      if (t != null && t.mounted && appDay.value == chosen) {
        await Scrollable.ensureVisible(t, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
      }
    } finally {
      _scrolling = false;
    }
    // Another day was picked on the way (not scrolled to by hand): on to it.
    final next = appDay.value;
    if (!mounted || mainTab.value != 0 || next == chosen || _byHand) return;
    await _go(next);
  }

  /// Both made of the very same things.
  static bool _same(List<Object?> a, List<Object?>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  // Built only while Home shows: what it reads changes on every other page.
  @override
  Widget build(BuildContext context) => ShownBuilder(tab: 0, builder: _page);

  Widget _page(BuildContext context) {
    final provider = context.watch<TrackersProvider>();
    final refs = allTrackerRefs(context);
    // A filter on a tracker that's gone is no filter.
    final ref = refs.where((r) => r.id == _tracker).firstOrNull;
    homeFilterShown = ref?.id;
    // What's being timed is an entry at the head, its controls where its
    // date would be; a timer with no tracker yet above them. A day picked on
    // the calendar is scrolled to, not filtered to.
    final loose = ref == null && provider.looseTimer != null;
    // A tracker's list and its entries are each replaced when they change.
    final made = <Object?>[
      ref?.id,
      for (final r in refs) ...[r.tracker, r.entries],
    ];
    if (!_same(made, _made)) {
      // The same list, changed (another filter lays itself out afresh).
      final changed = _made != null && _made!.first == made.first;
      final was = _sorted;
      final days = _dayOf;
      _made = made;
      final found = newestFirst([
        for (final r in refs)
          if (ref == null || r == ref)
            for (final e in r.entries) (r.tracker, e),
      ]);
      _sorted = [
        for (final x in found)
          if (x.$2.running) x,
        for (final x in found)
          if (!x.$2.running) x,
      ];
      // A log of one tracker runs by when each happened, not by when it was
      // added (audit 2026-11-10: a backdated entry showed a negative gap).
      if (ref != null) {
        _sorted.sort((a, b) => b.$2.moment(onEnd: b.$1.wholeOnEndDay).compareTo(a.$2.moment(onEnd: a.$1.wholeOnEndDay)));
      }
      _running = {
        for (final (_, e) in _sorted)
          if (e.running) e.id,
      };
      _dayOf = {for (final (t, e) in _sorted) e.id: e.day(onEnd: t.wholeOnEndDay)};
      if (changed) _keepAnchor(was, days);
    }
    final items = _sorted;
    // Filtered to a tracker, every entry is of one kind: a faint bar between
    // them says how long between (a Flag's list has the time since its last on
    // top too). Never unfiltered, with only one tracker either (developer,
    // 2026-11-30).
    final solo = ref;
    final flag = solo != null && solo.tracker.flagModule != null;
    final widths = LogChipWidths.of(context, items);
    final ghostWidth = solo != null ? ghostLabelWidth(context, items) : null;
    _items = items;

    const gap = SliverToBoxAdapter(child: SizedBox(height: kSectionRowGap));
    final head = <Widget>[
      if (loose) ...[
        const SliverToBoxAdapter(child: _LooseTile(key: ValueKey('looseTimer'))),
        gap,
      ],
      if (flag)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: kLogRowGap),
            child: SinceLastRow(tracker: solo.tracker, entries: solo.entries),
          ),
        ),
    ];
    // Where the list is laid out from; an entry gone since: its first.
    var from = _anchor == null ? 0 : items.indexWhere((x) => x.$2.id == _anchor);
    if (from < 0) from = 0;
    Widget row(int i) => KeyedSubtree(
          key: _rowKeys.putIfAbsent(items[i].$2.id, GlobalKey.new),
          child: logRow(items, i, showTracker: true, ghost: solo != null, ghostWidth: ghostWidth, widths: widths),
        );
    Widget gutter(Widget sliver, {Key? key}) =>
        SliverPadding(key: key, padding: const EdgeInsets.symmetric(horizontal: _kGutter), sliver: sliver);
    // Nothing to say with no entries at all (developer, 2026-11-13).
    final list = KeyedSubtree(
      key: const ValueKey('homeEntries'),
      child: SliverList.builder(
        key: ValueKey(_layout),
        itemCount: items.length - from,
        itemBuilder: (context, i) => row(from + i),
      ),
    );
    final slivers = <Widget>[
      // Over the anchor: laid out upward from it.
      if (from > 0) ...[
        for (final s in head) gutter(s),
        gutter(SliverList.builder(
          key: ValueKey('homeNewer_$_layout'),
          itemCount: from,
          itemBuilder: (context, i) => row(from - 1 - i),
        )),
      ],
      gutter(SliverMainAxisGroup(slivers: [if (from == 0) ...head, list]), key: _center),
      // Under the bottom bar: its height is the bottom padding here.
      SliverToBoxAdapter(child: SizedBox(height: 16 + MediaQuery.paddingOf(context).bottom)),
    ];

    return Scaffold(
      appBar: bareAppBar(),
      resizeToAvoidBottomInset: false,
      body: Column(
        children: [
          // Pinned over the list: the calendar, folded to its week, then
          // the tracker chips (three or more).
          Padding(
            padding: const EdgeInsets.fromLTRB(_kGutter, 8, _kGutter, 0),
            child: HomeCalendar(trackerId: ref?.id),
          ),
          // With a filter on (even from elsewhere, with fewer trackers) the
          // chips show, so it can be taken off.
          if (refs.length >= 3 || ref != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(_kGutter, kSectionRowGap, _kGutter, 0),
              child: TrackerChips(
                key: const ValueKey('homeTrackerChips'),
                prefix: 'homeChip',
                refs: refs,
                picked: {?ref?.id},
                onPick: (id) => _filter(id == _tracker ? null : id),
              ),
            ),
          const SizedBox(height: kSectionRowGap),
          Expanded(
            child: TabScrollTop(
              tab: 0,
              reselect: false,
              builder: (list) {
                _listCtl = list;
                list.savable = () => _anchor == null;
                list.onReset = () {
                  _anchorAt(null);
                  if (list.hasClients) list.jumpTo(0);
                };
                return NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                // A drag on the list moves the calendar's fold too.
                child: CalendarPull(
                  controller: homeCalendar,
                  scroll: () => list,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: homeCalendar.open,
                    builder: (context, open, _) => CustomScrollView(
                      controller: list,
                      // Pullable even when the list is short: the pull opens the calendar.
                      physics: open
                          ? const NeverScrollableScrollPhysics()
                          : const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                      center: _center,
                      slivers: slivers,
                    ),
                  ),
                ),
              );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A timer with no tracker yet (the bar's "+" held down, with more than one
/// tracker that can be timed; developer, 2026-11-14): a chip that says so and
/// gives it a tracker when tapped, the time with play/pause, Discard, and
/// Done, which asks which tracker it was for and opens that tracker's entry
/// sheet on what was timed.
class _LooseTile extends StatefulWidget {
  const _LooseTile({super.key});

  @override
  State<_LooseTile> createState() => _LooseTileState();
}

class _LooseTileState extends State<_LooseTile> {
  Future<void> _discard() async {
    final l = AppLocalizations.of(context)!;
    final provider = context.read<TrackersProvider>();
    final ok = await confirmDeleteSheet(context, title: l.discardTimer, message: l.discardTimerMessage);
    if (!ok || !mounted) return;
    await provider.discardLooseTimer();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final provider = context.watch<TrackersProvider>();
    final timer = provider.looseTimer;
    if (timer == null) return const SizedBox.shrink();
    final paused = timer.paused;
    // An entry's tile: a chip that says it has no tracker yet (a tap gives
    // it one) where the tracker's goes, the controls where the date's go,
    // its length so far under them with the running line round it.
    final chip = GestureDetector(
      key: const ValueKey('looseChoose'),
      behavior: HitTestBehavior.opaque,
      onTap: () => giveLooseTimer(context),
      child: Container(
        constraints: const BoxConstraints(minHeight: kLogChip),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: context.raisedBy(3), borderRadius: BorderRadius.circular(10)),
        child: InkText(l.chooseTrackerForTimer, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      ),
    );
    return Container(
      decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: chip),
              const SizedBox(width: kLogChipGap),
              TimerControls(
                paused: paused,
                pauseKey: 'loosePause',
                doneKey: 'looseDone',
                discardKey: 'looseDiscard',
                onPause: provider.toggleLoosePause,
                onDone: () => finishLooseTimer(context),
                onDiscard: _discard,
              ),
            ],
          ),
          const SizedBox(height: kLogChipGap),
          TimerOutline(
            mark: paused ? TimerMark.paused : TimerMark.running,
            child: Container(
              constraints: const BoxConstraints(minHeight: kLogChip),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: context.raisedBy(2), borderRadius: BorderRadius.circular(10)),
              alignment: Alignment.center,
              child: RepaintBoundary(
                child: LiveBuilder(
                  builder: (context, now) => InkText(
                    context.span(timer.length(now: now)),
                    key: const ValueKey('looseTime'),
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
