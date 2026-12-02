// lib/app/app_day.dart
// The app's date (developer, 2026-11-29: "that date selection needs to be
// universal in the app, so If I choose a date every page goes to that date").
// One day, shared: Home's calendar and list, the Journal's page, Statistics
// and the bar's "+" all read it. It is whatever Home's ring stands on, picked
// or scrolled to. Never saved: the app starts on today.

import 'package:flutter/material.dart';

import 'app_bottom_bar.dart' show mainTab;

/// The day every page shows (local midnight); null: today.
final ValueNotifier<DateTime?> appDay = ValueNotifier(null);

/// Bumped by [backToToday], even when the day was today already: Home's list
/// goes back to its top.
final ValueNotifier<int> todayAsked = ValueNotifier(0);

/// Every page back to today (the framed day tapped, the Home or Journal icon
/// again, the month arrows to this month).
void backToToday() {
  appDay.value = null;
  todayAsked.value++;
}

/// Goes to [day]. Today is kept as no day at all, so an app left open past
/// midnight moves on with the date instead of staying on yesterday.
void setAppDay(DateTime? day) =>
    appDay.value = day == null || DateUtils.isSameDay(day, DateTime.now()) ? null : day;

/// What a new entry or note is dated: the app's day at this time of day; null:
/// now.
DateTime? appMoment() {
  final day = appDay.value;
  if (day == null) return null;
  final now = DateTime.now();
  return DateTime(day.year, day.month, day.day, now.hour, now.minute);
}

/// Builds only while tab [tab] shows: the pages are all kept alive, and one
/// that isn't seen was rebuilt on every change anywhere (audit 2026-12-01:
/// saving an entry from Home rebuilt all of Statistics behind it). Hidden, it
/// gives back what it built last; it builds afresh when its tab comes up.
class ShownBuilder extends StatefulWidget {
  const ShownBuilder({super.key, required this.tab, required this.builder, this.follows});

  final int tab;

  /// Given a context of its own: what it watches through it rebuilds this
  /// alone.
  final WidgetBuilder builder;

  /// Built afresh when this notifies, too (the app's day).
  final Listenable? follows;

  @override
  State<ShownBuilder> createState() => _ShownBuilderState();
}

class _ShownBuilderState extends State<ShownBuilder> {
  Widget? _built;

  /// It was asked to build while hidden.
  bool _owed = false;

  @override
  void initState() {
    super.initState();
    mainTab.addListener(_shown);
    widget.follows?.addListener(_changed);
  }

  @override
  void didUpdateWidget(ShownBuilder old) {
    super.didUpdateWidget(old);
    if (old.follows != widget.follows) {
      old.follows?.removeListener(_changed);
      widget.follows?.addListener(_changed);
    }
  }

  @override
  void dispose() {
    mainTab.removeListener(_shown);
    widget.follows?.removeListener(_changed);
    super.dispose();
  }

  void _shown() {
    if (mounted && _owed && mainTab.value == widget.tab) setState(() {});
  }

  void _changed() {
    if (!mounted) return;
    if (mainTab.value != widget.tab) {
      _owed = true;
      return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final kept = _built;
    if (kept != null && mainTab.value != widget.tab) {
      _owed = true;
      return kept;
    }
    _owed = false;
    return _built = widget.builder(context);
  }
}

/// Builds with the app's day, and, as [ShownBuilder], only while tab [tab]
/// shows: a page that isn't seen must not be rebuilt on every day Home's list
/// scrolls past, nor on every change to what it reads. It catches up when its
/// tab comes up.
class AppDayBuilder extends StatelessWidget {
  const AppDayBuilder({super.key, required this.tab, required this.builder});

  final int tab;
  final Widget Function(BuildContext context, DateTime? day) builder;

  @override
  Widget build(BuildContext context) =>
      ShownBuilder(tab: tab, follows: appDay, builder: (context) => builder(context, appDay.value));
}
