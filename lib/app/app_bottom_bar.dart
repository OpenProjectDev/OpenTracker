// lib/app/app_bottom_bar.dart
// The bottom nav bar, from OpenFinances: four tabs (Home, Statistics,
// Database, Settings) and the center "+". MainPage shows it; pages pushed
// over it may too, when they have something to add: there a tab tap goes
// back to the main page on that tab, and the "+" adds what that page
// manages.

import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:opentracker/app/theme.dart';
import 'package:opentracker/shared/ui/fold_section.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/app/nav_icons.dart';
import 'package:opentracker/l10n/generated/app_localizations.dart';

/// The main page's current tab. Pushed pages set it (after popping back)
/// to switch tabs; MainPage listens.
final ValueNotifier<int> mainTab = ValueNotifier<int>(0);

/// Bumped when the tab already showing is tapped again: that page steps
/// back toward its start (its list scrolls to the top, [TabScrollTop]).
final ValueNotifier<int> mainTabReselected = ValueNotifier<int>(0);

/// The last finger put down on the bar's Home icon: a tap there steps Home
/// back, so it isn't a tap outside what's open on Home (its calendar).
int? homeIconPointer;

/// Bumped on every tap of a tab (by index): its icon plays (Home's lights
/// flash, Statistics' cuts move, the Journal carves a line, Settings' shape
/// turns).
final List<ValueNotifier<int>> tabTapped = List.generate(
  4,
  (_) => ValueNotifier<int>(0),
);

/// From a page pushed over MainPage: back to it, on tab [index]. [reopen]
/// builds the page being left, so Back can bring it back (it's popped here);
/// only when this really goes to another tab (the page's own tab is just
/// Back).
void goToMainTab(BuildContext context, int index, {WidgetBuilder? reopen, VoidCallback? onBack}) {
  if (reopen != null && index != mainTab.value) {
    recordNavStop(NavStop(mainTab.value, reopen, onBack));
  }
  Navigator.of(context).popUntil((r) => r.isFirst);
  mainTab.value = index;
}

/// Scrolls [list] back to its top (no-op when it's there or not shown).
void scrollToTop(ScrollController? list) {
  if (list == null || !list.hasClients || list.offset <= 0) return;
  list.animateTo(
    0,
    duration: const Duration(milliseconds: 380),
    curve: Curves.easeOutCubic,
  );
}

/// A main tab's page list: [builder] gets its controller, and tapping tab
/// [tab] again while it shows scrolls the list to the top.
class TabScrollTop extends StatefulWidget {
  const TabScrollTop({super.key, required this.tab, required this.builder, this.reselect = true});

  /// False where the page answers the tab's second tap itself (Home, a step a
  /// tap).
  final bool reselect;
  final int tab;
  final Widget Function(RememberedScroll list) builder;

  @override
  State<TabScrollTop> createState() => _TabScrollTopState();
}

class _TabScrollTopState extends State<TabScrollTop> {
  // Where it was left, while "keep place" is on.
  late final RememberedScroll _list;

  @override
  void initState() {
    super.initState();
    _list = RememberedScroll(
      'tab${widget.tab}',
      context.read<SettingsProvider>(),
    );
    mainTabReselected.addListener(_reselected);
  }

  void _reselected() {
    if (widget.reselect && mainTab.value == widget.tab) scrollToTop(_list);
  }

  @override
  void dispose() {
    mainTabReselected.removeListener(_reselected);
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_list);
}

class AppBottomBar extends StatelessWidget {
  /// The bar's height (above the system's own bottom inset) and the "+"'s
  /// square, in the middle of it like the tabs' icons.
  static const double _height = 72, _addSquare = 48;

  const AppBottomBar({
    super.key,
    required this.selected,
    required this.onTab,
    required this.onAdd,
    this.onAddHold,
    this.adds = AddSheet.entry,
  });

  /// Highlighted tab (the one this screen belongs to).
  final int selected;
  final ValueChanged<int> onTab;

  /// What "+" adds here.
  final VoidCallback onAdd;

  /// "+" held down: a blank timer starts (developer, 2026-11-14).
  final VoidCallback? onAddHold;

  /// The sheet [onAdd] opens (not what's preset in it): when it changes,
  /// the plus tilts ([AddNavIcon]).
  final AddSheet adds;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final labels = [l.home, l.statistics, l.journal, l.settings];

    // Each icon's size, and the share of it that's ink across (their boxes
    // have margins of their own): the gaps are measured between the inks.
    const sizes = [30.0, 30.0, 30.0, 30.0];
    final inkShare = [for (final g in NavGlyph.tabs) g.inkShare];

    Widget tab(int i) {
      final color = i == selected ? context.primaryInk : cs.onSurfaceVariant;
      // Icon-only; the label survives as screen-reader text (and a tooltip,
      // see [tappable]).
      return Center(
        // The icon may be wider than its ink's slot: it overhangs it.
        child: OverflowBox(
          maxWidth: double.infinity,
          child: Semantics(
            label: labels[i],
            child: ValueListenableBuilder<int>(
              valueListenable: tabTapped[i],
              builder: (context, bounce, _) => NavTabIcon(tab: i, color: color, size: sizes[i], bounce: bounce),
            ),
          ),
        ),
      );
    }

    // A tab's whole slot (its icon and the gaps around it) takes the tap.
    Widget tappable(int i, Widget child) => Semantics(
      key: ValueKey('mainTab$i'),
      button: true,
      label: labels[i],
      child: InkWell(
        onTap: () {
          tabTapped[i].value++;
          onTab(i);
        },
        borderRadius: BorderRadius.circular(12),
        child: child,
      ),
    );

    // The "+": its square (69% of its box) in the theme color, the plus on
    // it in the bar's own color.
    const addBox = _addSquare / (352 / 512);
    final add = SizedBox.square(
      dimension: addBox,
      child: GestureDetector(
        key: const ValueKey('mainAdd'),
        behavior: HitTestBehavior.opaque,
        onTap: onAdd,
        onLongPress: adds == AddSheet.entry ? onAddHold : null,
        child: Semantics(
          button: true,
          label: switch (adds) {
            AddSheet.tracker => l.addTracker,
            AddSheet.note => l.newNote,
            AddSheet.entry => l.addEntry,
          },
          child: AddNavIcon(
            adds: adds,
            size: addBox,
            color: cs.primary,
            // The plus in the bar's color (a cut-out look), unless that
            // doesn't read on the theme color (a pale one in light mode).
            plusColor: contrastOf(cs.surfaceContainerHigh, cs.primary) >= 3
                ? cs.surfaceContainerHigh
                : onColor(cs.primary),
          ),
        ),
      ),
    );

    final bottom = MediaQuery.paddingOf(context).bottom;
    // Its own layer: the page scrolling under it doesn't repaint it, nor
    // its icons' animations the page.
    return RepaintBoundary(
      child: ColoredBox(
        color: cs.surfaceContainerHigh,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: SizedBox(
            height: _height,
            child: LayoutBuilder(
              builder: (context, box) {
                // The five inks in a row, the same gap between each two
                // and at both ends.
                final inks = [
                  sizes[0] * inkShare[0],
                  sizes[1] * inkShare[1],
                  _addSquare,
                  sizes[2] * inkShare[2],
                  sizes[3] * inkShare[3],
                ];
                final gap =
                    (box.maxWidth - inks.fold(0.0, (a, b) => a + b)) / 6;
                Widget slot(int k, Widget child) => Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: k == 0 ? gap : gap / 2,
                    end: k == 4 ? gap : gap / 2,
                  ),
                  child: SizedBox(width: inks[k], child: child),
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (k, i) in [
                      (0, 0),
                      (1, 1),
                      (2, -1),
                      (3, 2),
                      (4, 3),
                    ])
                      // The "+" overhangs its square's slot (its box
                      // is wider than its ink).
                      i < 0
                          ? slot(
                              k,
                              // Loose both ways: the box may be
                              // wider than the slot and shorter or
                              // taller than the bar (a min above the
                              // max is an invalid layout).
                              OverflowBox(
                                minWidth: 0,
                                maxWidth: addBox,
                                minHeight: 0,
                                maxHeight: addBox,
                                child: add,
                              ),
                            )
                          : i == 0
                          ? Listener(
                              onPointerDown: (e) => homeIconPointer = e.pointer,
                              child: tappable(i, slot(k, tab(i))),
                            )
                          : tappable(i, slot(k, tab(i))),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// One place to come back to: a main tab, and [page] when the user was on a
/// page pushed over it (Back pushes it again).
class NavStop {
  const NavStop(this.tab, [this.page, this.onBack]);

  final int tab;
  final WidgetBuilder? page;

  /// Undoes what the jump did to the page it went to, when Back comes here.
  final VoidCallback? onBack;

  bool samePlace(NavStop o) => tab == o.tab;
}

/// Where the user has been on the main page, oldest first, the last 10:
/// Back walks it back (see MainPage).
final List<NavStop> navTrail = [];

/// Remembers [stop] as a place to come back to. The same place again adds
/// nothing (nor does the main page under a pushed page just remembered).
void recordNavStop(NavStop stop) {
  if (navTrail.isNotEmpty &&
      navTrail.last.samePlace(stop) &&
      stop.page == null) {
    return;
  }
  navTrail.add(stop);
  if (navTrail.length > 10) navTrail.removeAt(0);
}
