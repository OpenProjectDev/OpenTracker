// lib/app/main_page.dart
// The app shell, from OpenFinances: the four tabs (Home, Statistics,
// Journal, Settings) kept alive once visited, the custom bottom bar with
// its "+", and Back walking back through the tabs visited (a second Back
// within 2 seconds leaves, after a notice).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:provider/provider.dart';

import 'package:opentracker/app/app_bottom_bar.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/app/nav_icons.dart';
import 'package:opentracker/l10n/generated/app_localizations.dart';
import 'package:opentracker/models/period.dart' show forgetLocalDaysIfMoved;
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/pages/home/home_tab.dart';
import 'package:opentracker/pages/journal/journal_tab.dart';
import 'package:opentracker/pages/journal/simple_journal.dart' show askToWrite;
import 'package:opentracker/pages/settings/settings_tab.dart';
import 'package:opentracker/pages/statistics/statistics_tab.dart';
import 'package:opentracker/pages/tracker/blank_timer.dart';
import 'package:opentracker/pages/tracker/entry_sheet.dart';
import 'package:opentracker/pages/tracker/sheet_parts.dart';
import 'package:opentracker/pages/tracker/template_gallery.dart';
import 'package:opentracker/pages/tracker/tracker_chooser.dart';
import 'package:opentracker/providers/journal_provider.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/app_notice.dart';
import 'package:opentracker/shared/ui/fold_section.dart';

/// The tabs, in the bar's order.
const int kHomeTab = 0, kStatisticsTab = 1, kJournalTab = 2, kSettingsTab = 3;

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> with WidgetsBindingObserver {
  int _index = kHomeTab;

  /// Tabs built so far. A tab is built on first visit and then kept alive,
  /// so switching back doesn't rebuild the page (and reload its data).
  final Set<int> _visited = {kHomeTab};

  @override
  void initState() {
    super.initState();
    mainTab.value = _index;
    // Pushed pages (with their own bottom bar) switch tabs through this.
    mainTab.addListener(_onMainTab);
    WidgetsBinding.instance.addObserver(this);
    forgetLocalDaysIfMoved();
  }

  /// Back in front in another time zone: every day worked out was the old
  /// one's, so the entries and notes are read again and the app is on today.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !forgetLocalDaysIfMoved()) return;
    backToToday();
    context.read<TrackersProvider>().load();
    context.read<JournalProvider>().load();
  }

  @override
  void dispose() {
    mainTab.removeListener(_onMainTab);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onMainTab() {
    if (mainTab.value != _index) _select(mainTab.value);
  }

  void _select(int index, {bool record = true}) {
    if (index == _index) {
      mainTabReselected.value++;
      // The Journal's icon again: back to today. Home steps back itself, a
      // step a tap.
      if (index == kJournalTab) backToToday();
    }
    // Another page: its sections as they start ("keep folds" off), its
    // lists at their tops ("keep place" off).
    if (index != _index) {
      final settings = context.read<SettingsProvider>();
      FoldSection.resetUnlessKept(settings);
      RememberedScroll.toTopUnlessKept(settings);
    }
    if (record && index != _index) recordNavStop(NavStop(_index));
    setState(() {
      _index = index;
      _visited.add(index);
    });
    mainTab.value = index;
  }

  /// What the "+" opens here.
  AddSheet get _adds => _index == kJournalTab ? AddSheet.note : AddSheet.entry;

  /// The "+": what the current page adds ([addFromBar]).
  Future<void> _add() => addFromBar(context, _adds);

  // Page widgets are cached: the same instances on every MainPage build means
  // a tab tap doesn't rebuild the (kept-alive) pages behind it.
  static const List<Widget> _pages = [
    HomeTab(),
    StatisticsTab(),
    JournalTab(),
    SettingsTab(),
  ];

  /// When Back was last pressed with nowhere to go back to.
  DateTime? _exitAskedAt;

  /// Back on the main page: to the previous tab (the last 10 kept); with
  /// none left, a notice first, and a second Back within 2 seconds leaves
  /// the app.
  void _back() {
    while (navTrail.isNotEmpty) {
      final stop = navTrail.removeLast();
      // Where we already are would make Back look dead: skip it.
      if (stop.page == null && stop.tab == _index) continue;
      if (stop.tab != _index) _select(stop.tab, record: false);
      stop.onBack?.call();
      final page = stop.page;
      if (page != null) {
        // The page left by a tab jump, back over its tab: at once, so the tab
        // under it is never seen sliding by (its own Back still slides out).
        Navigator.of(context).push(_InstantInRoute(builder: page));
      }
      return;
    }
    final now = DateTime.now();
    final asked = _exitAskedAt;
    if (asked != null && now.difference(asked) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _exitAskedAt = now;
    showAppNotice(
      context,
      AppLocalizations.of(context)!.backAgainToExit,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        // Lets the body paint under the bottom bar.
        extendBody: true,
        // Pages have no inline text fields; resizing them for the keyboard of
        // an add sheet just relayouts the whole tab every keyboard frame.
        resizeToAvoidBottomInset: false,
        body: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < _pages.length; i++)
              // Hidden tabs keep their state but run no animations.
              TickerMode(
                enabled: i == _index,
                child: _visited.contains(i) ? _pages[i] : const SizedBox.shrink(),
              ),
          ],
        ),
        bottomNavigationBar: AppBottomBar(
          selected: _index,
          onTab: _select,
          onAdd: _add,
          onAddHold: () => startBlankTimer(context),
          adds: _adds,
        ),
      ),
    );
  }
}

/// What the bar's "+" does ([adds]): the trackers page's a new tracker, the
/// Journal's a new note; the other
/// tabs' (and the pages pushed over them) a new entry, once a tracker is
/// chosen when there are several ([TrackerChooser]); with none yet, a
/// tracker first. An entry or note is dated the app's day ([appDay]).
Future<void> addFromBar(BuildContext context, AddSheet adds) async {
  if (adds == AddSheet.tracker) {
    await showNewTracker(context);
    return;
  }
  if (adds == AddSheet.note) {
    askToWrite();
    return;
  }
  final trackers = [...context.read<TrackersProvider>().trackers]
    ..sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      return byOrder != 0 ? byOrder : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  if (trackers.isEmpty) {
    await showNewTracker(context);
    return;
  }
  final Tracker? tracker;
  // Even with one tracker: the chooser holds "New tracker" too (developer,
  // 2026-11-14: don't jump straight in).
  {
    final provider = context.read<TrackersProvider>();
    final suggested = context.read<SettingsProvider>().suggestionsOn ? suggestedNow(provider, trackers) : const <Tracker>[];
    tracker = await showTrackerSheet<Tracker>(
        context,
        TrackerChooser(
          suggested: suggested,
          trackers: trackers,
          onNewTracker: () => showNewTracker(context),
          // The Journal's page of the day, to write on.
          onNote: () {
            mainTab.value = kJournalTab;
            // Once the page shows: a hidden tab takes no keyboard.
            WidgetsBinding.instance.addPostFrameCallback((_) => askToWrite());
          },
        ),
        pinned: true);
  }
  if (tracker == null || !context.mounted) return;
  await showEntrySheet(context, trackerId: tracker.id, day: appDay.value);
}

/// A page that is there at once when pushed, and leaves as any other does.
class _InstantInRoute extends MaterialPageRoute<void> {
  _InstantInRoute({required super.builder});

  @override
  Duration get transitionDuration => Duration.zero;
}
