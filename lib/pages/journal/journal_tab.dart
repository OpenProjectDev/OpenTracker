// lib/pages/journal/journal_tab.dart
// The Journal (developer, 2026-11-19): a notebook for tracking, one page per
// date (developer, 2026-11-29). The date large at the top; under it the day's
// page to write on and the notes the day's entries hold (`simple_journal.dart`);
// at the bottom, the writing tools, over the keyboard or the bar (developer,
// 2026-11-30: one view, the advanced one gone). A sideways swipe turns to the
// day before or after; the page is the app's day ([appDay]): turning it takes
// every page there. The bar's "+" writes on it.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_bottom_bar.dart';
import '../../app/app_day.dart';
import '../../app/bare_app_bar.dart';
import '../../models/journal_note.dart';
import '../../models/tracker.dart';
import '../../models/tracker_entry.dart';
import '../../providers/journal_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/trackers_provider.dart';
import '../../shared/date_picker.dart';
import '../../shared/ui/fold_section.dart' show kSectionRowGap;
import 'note_toolbar.dart';
import 'simple_journal.dart';

/// The tab's index in the bar (the same as [kJournalTab] in main_page.dart;
/// kept here so this file needs not import the shell).
const int _kTab = 2;

const double _kGutter = 12;

/// How far past today the pages run.
const int _kDaysAhead = 3660;

/// A day's page number: the days since 1900 (counted in UTC, so a clock change
/// never makes two days one).
int journalPageOf(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day).difference(DateTime.utc(1900)).inDays;

DateTime _dayOfPage(int page) {
  final d = DateTime.utc(1900, 1, 1 + page);
  return DateTime(d.year, d.month, d.day);
}

class JournalTab extends StatefulWidget {
  const JournalTab({super.key});

  @override
  State<JournalTab> createState() => _JournalTabState();
}

class _JournalTabState extends State<JournalTab> with WidgetsBindingObserver {
  late final PageController _pages = PageController(initialPage: journalPageOf(appDay.value ?? DateTime.now()));

  /// The pages are being swiped by hand: only then does turning them move the
  /// app's day, never when they are being brought to it.
  bool _byHand = false;

  /// Each day's notes and tracker notes, and what they were gathered from: a
  /// turn of the day read every entry again (audit 2026-12-01).
  List<Object?>? _from;
  Map<DateTime, List<JournalNote>> _byDay = const {};
  Map<DateTime, List<(Tracker, TrackerEntry)>> _tracked = const {};

  void _gather(List<JournalNote> notes, TrackersProvider provider) {
    final trackers = provider.trackers;
    final from = <Object?>[
      for (final t in trackers) ...[t, provider.entriesFor(t.id)],
      for (final n in notes) n,
    ];
    final had = _from;
    if (had != null && had.length == from.length) {
      var same = true;
      for (var i = 0; same && i < from.length; i++) {
        same = identical(from[i], had[i]);
      }
      if (same) return;
    }
    _from = from;
    // Each day's notes, from the morning on (the provider's run newest first).
    final byDay = <DateTime, List<JournalNote>>{};
    for (final n in notes.reversed) {
      (byDay[DateUtils.dateOnly(n.moment)] ??= []).add(n);
    }
    // The entries holding a note, their own or a module's, by day, from the
    // morning on.
    final tracked = <DateTime, List<(Tracker, TrackerEntry)>>{};
    for (final t in trackers) {
      for (final e in provider.entriesFor(t.id)) {
        if (entryNoteLines(t, e).isEmpty) continue;
        (tracked[e.day(onEnd: t.wholeOnEndDay)] ??= []).add((t, e));
      }
    }
    for (final list in tracked.values) {
      list.sort((a, b) => a.$2.moment(onEnd: a.$1.wholeOnEndDay).compareTo(b.$2.moment(onEnd: b.$1.wholeOnEndDay)));
    }
    _byDay = byDay;
    _tracked = tracked;
  }

  /// A page here is being written on: only then is a keyboard the Journal's.
  bool _writing = false;

  @override
  void initState() {
    super.initState();
    appDay.addListener(_dayChanged);
    mainTab.addListener(_dayChanged);
    // The "+" with a page other than the app's day showing (the date moved on
    // overnight): to that day's page.
    journalWriteAsked.addListener(_dayChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    appDay.removeListener(_dayChanged);
    mainTab.removeListener(_dayChanged);
    journalWriteAsked.removeListener(_dayChanged);
    WidgetsBinding.instance.removeObserver(this);
    _pages.dispose();
    super.dispose();
  }

  /// The app's day changed (or the Journal came up): to that day's page, once
  /// the pages reach it. A hidden Journal waits until it shows.
  void _dayChanged() {
    if (!mounted || mainTab.value != _kTab) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // A swipe in hand is the one moving the day.
      if (!mounted || !_pages.hasClients || _byHand) return;
      final target = journalPageOf(appDay.value ?? DateTime.now());
      if (_pages.page?.round() != target) _pages.jumpToPage(target);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Back in front: today may be another day by now.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _dayChanged();
  }

  /// The date picker over the page: the day picked is the app's.
  Future<void> _pickDate() async {
    final calendar = context.read<SettingsProvider>().calendar;
    final shown = appDay.value ?? DateTime.now();
    final picked = await pickDateForCalendar(context: context, initial: shown, calendar: calendar);
    if (picked == null || !mounted || DateUtils.isSameDay(picked, shown)) return;
    setAppDay(picked);
    // The keyboard goes back to the field left (KeyboardKeeper), which is now
    // a day that isn't showing: it lets go again.
    WidgetsBinding.instance.addPostFrameCallback((_) => FocusManager.instance.primaryFocus?.unfocus());
  }

  void _turned(int page) {
    if (!_byHand || mainTab.value != _kTab) return;
    setAppDay(_dayOfPage(page));
  }

  // Built only while the Journal shows (every entry's note is gathered).
  @override
  Widget build(BuildContext context) => ShownBuilder(tab: _kTab, builder: _page);

  Widget _page(BuildContext context) {
    final notes = context.watch<JournalProvider>().notes;
    final provider = context.watch<TrackersProvider>();
    // Dates follow the calendar.
    context.select<SettingsProvider, Object>((s) => s.calendar);
    final away = appDay.value != null && !DateUtils.isSameDay(appDay.value, DateTime.now());
    _gather(notes, provider);
    final byDay = _byDay, tracked = _tracked;
    // The pages run on into the days to come (developer, 2026-12-01), past a
    // later day that has something or is the app's.
    var last = journalPageOf(DateTime.now()) + _kDaysAhead;
    for (final d in [?appDay.value, if (notes.isNotEmpty) notes.first.moment, ...tracked.keys]) {
      last = math.max(last, journalPageOf(d));
    }
    // The tools stand on the keyboard while a page is written on, else on the
    // bar: coming here with another page's keyboard still reported up left them
    // in the middle of the screen (developer, 2026-12-01).
    final bar = MediaQuery.paddingOf(context).bottom;
    final keyboard = _writing ? MediaQuery.viewInsetsOf(context).bottom : 0.0;
    final bottom = math.max(keyboard, bar);
    return Scaffold(
      appBar: bareAppBar(),
      resizeToAvoidBottomInset: false,
      body: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (writing) => setState(() => _writing = writing),
        child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(_kGutter, 8, _kGutter, 0),
            child: SimpleJournalDate(today: DateUtils.dateOnly(DateTime.now())),
          ),
          const SizedBox(height: kSectionRowGap),
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.depth == 0) {
                  if (n is ScrollStartNotification) _byHand = n.dragDetails != null;
                  if (n is ScrollEndNotification) _byHand = false;
                }
                return false;
              },
              child: PageView.builder(
                key: const ValueKey('journalPages'),
                controller: _pages,
                itemCount: last + 1,
                onPageChanged: _turned,
                itemBuilder: (context, i) {
                  final day = _dayOfPage(i);
                  return SimpleDayPage(
                    key: ValueKey('journalPage_$i'),
                    day: day,
                    notes: byDay[day] ?? const [],
                    entries: tracked[day] ?? const [],
                  );
                },
              ),
            ),
          ),
          NoteToolbar(
            onTool: useNoteTool,
            keyboardUp: keyboard > 0,
            // The page being written on lets go, as on Back: the keyboard goes.
            onDone: () => FocusManager.instance.primaryFocus?.unfocus(),
            onToday: away ? backToToday : null,
            onPickDate: _pickDate,
          ),
          SizedBox(height: bottom),
        ],
        ),
      ),
    );
  }
}
