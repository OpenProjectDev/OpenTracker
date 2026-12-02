// lib/shared/ui/hold_sort.dart
// A list sorted by holding a row and moving it (developer, 2026-11-11: no
// handles; "hold and move to sort with live preview"): a long press lifts
// the row, the others move aside as it goes, and it drops where it's let
// go. Until the person has sorted a list by hand once, a list shows how: a
// finger holds its first row, the row lifts and trades places with the
// second, then goes back (kept as a lesson, as ScrollHint's: in prefs, in
// full backups). It stands still with the system's animations off.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:provider/provider.dart';

import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/shared/haptics.dart';

/// [itemCount] rows from [itemBuilder], [gap] apart, each held to move it;
/// [onReorder] gets the row's old index and its new one (as the list will be
/// once it's moved). [keyOf]: each row's key. The rest as a
/// [ReorderableListView]'s.
class HoldSortList extends StatefulWidget {
  const HoldSortList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.keyOf,
    required this.onReorder,
    this.gap = 8,
    this.controller,
    this.padding,
    this.shrinkWrap = false,
    this.physics,
    this.holdWhole = true,
  });

  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final Key Function(int index) keyOf;
  final void Function(int from, int to) onReorder;
  final double gap;
  final ScrollController? controller;
  final EdgeInsets? padding;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  /// A row is held anywhere on it; false: only on its [HoldArea] (a row of
  /// fields, whose own long press selects text). No tutorial then: its
  /// finger would hold the row's middle.
  final bool holdWhole;

  /// The lesson's name among the hints learned.
  static const String lesson = 'holdSort';

  /// Whether the tutorial plays (tests turn it off: it waits on a timer).
  static bool hints = true;

  /// How long the tutorial takes, once.
  static const Duration hintLength = Duration(milliseconds: 2600);

  @override
  State<HoldSortList> createState() => _HoldSortListState();
}

class _HoldSortListState extends State<HoldSortList> with SingleTickerProviderStateMixin {
  late final _hint = AnimationController(vsync: this, duration: HoldSortList.hintLength);
  Timer? _wait;
  bool _played = false;

  /// The first two rows' heights, as laid out (for the tutorial's swap).
  final Map<int, double> _heights = {};

  SettingsProvider? get _settings => Provider.of<SettingsProvider?>(context, listen: false);
  bool get _learned => _settings?.scrollLearned(HoldSortList.lesson) ?? true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_played || _wait != null) return;
    if (!HoldSortList.hints || !widget.holdWhole || widget.itemCount < 2 || _learned || MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    // Once the page has settled (a tab or a section opening).
    _wait = Timer(const Duration(milliseconds: 700), () {
      _wait = null;
      if (!mounted || _played || _learned || _heights.length < 2) return;
      _played = true;
      _hint.forward(from: 0).whenComplete(() {
        if (mounted) _hint.value = 0;
      });
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _hint.dispose();
    super.dispose();
  }

  void _learn() {
    _wait?.cancel();
    _hint.stop();
    _hint.value = 0;
    _settings?.markScrollLearned(HoldSortList.lesson);
  }

  /// The tutorial at [t]: how far the first row has gone toward the
  /// second's place (0 to 1), how lifted it is (0 to 1), and the finger's
  /// strength (0 to 1).
  (double, double, double) _hintAt(double t) {
    double ramp(double a, double b) => Curves.easeInOutCubic.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
    final lift = ramp(.04, .18) - ramp(.86, .98);
    final move = ramp(.22, .48) - ramp(.62, .84);
    final finger = ramp(0, .12) - ramp(.9, 1);
    return (move, lift, finger);
  }

  Widget _slot(BuildContext context, int i, Widget child) {
    if (i > 1) return child;
    final scheme = Theme.of(context).colorScheme;
    return _Measured(
      onHeight: (h) => _heights[i] = h,
      child: AnimatedBuilder(
        animation: _hint,
        child: child,
        builder: (context, child) {
          if (_hint.value == 0) return child!;
          final (move, lift, finger) = _hintAt(_hint.value);
          final h0 = _heights[0] ?? 0, h1 = _heights[1] ?? 0;
          // The first row to where the second ends; the second up to where
          // the first began: their places traded, as a drag shows it.
          final dy = i == 0 ? move * (h1 + widget.gap) : -move * (h0 + widget.gap);
          return Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(
              scale: i == 0 ? lerpDouble(1, 1.03, lift)! : 1,
              child: i != 0
                  ? child
                  : Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        child!,
                        // The finger holding it.
                        IgnorePointer(
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: scheme.onSurface.withValues(alpha: .22 * finger),
                              border: Border.all(
                                color: scheme.onSurface.withValues(alpha: .45 * finger),
                                width: 1.5 + 2 * math.max(0, finger - lift),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ReorderableListView.builder(
        scrollController: widget.controller,
        padding: widget.padding,
        shrinkWrap: widget.shrinkWrap,
        physics: widget.physics,
        buildDefaultDragHandles: false,
        itemCount: widget.itemCount,
        onReorderStart: (_) {
          Haptics.tap(context);
          _learn();
        },
        onReorderItem: widget.onReorder,
        // The row held: lifted a little, as the tutorial shows it, no
        // shadow or tint.
        proxyDecorator: (child, _, animation) => AnimatedBuilder(
          animation: animation,
          builder: (context, child) => Transform.scale(
            scale: lerpDouble(1, 1.03, Curves.easeOut.transform(animation.value))!,
            child: child,
          ),
          child: Material(type: MaterialType.transparency, child: child),
        ),
        itemBuilder: (context, i) => Padding(
          key: widget.keyOf(i),
          padding: EdgeInsets.only(bottom: i == widget.itemCount - 1 ? 0 : widget.gap),
          child: _HoldIndex(
            index: i,
            child: widget.holdWhole
                ? ReorderableDelayedDragStartListener(index: i, child: _slot(context, i, widget.itemBuilder(context, i)))
                : widget.itemBuilder(context, i),
          ),
        ),
      );
}

/// The part of a [HoldSortList] row (with [HoldSortList.holdWhole] false)
/// that a long press lifts: e.g. a module's title band.
class HoldArea extends StatelessWidget {
  const HoldArea({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final index = context.dependOnInheritedWidgetOfExactType<_HoldIndex>()?.index;
    if (index == null) return child;
    return ReorderableDelayedDragStartListener(index: index, child: child);
  }
}

/// Which row of its list this is.
class _HoldIndex extends InheritedWidget {
  const _HoldIndex({required this.index, required super.child});
  final int index;

  @override
  bool updateShouldNotify(_HoldIndex old) => old.index != index;
}

/// [child], telling [onHeight] its height once laid out.
class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({required this.onHeight, super.child});
  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasured(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasured r) => r.onHeight = onHeight;
}

class _RenderMeasured extends RenderProxyBox {
  _RenderMeasured(this.onHeight);
  ValueChanged<double> onHeight;

  @override
  void performLayout() {
    super.performLayout();
    onHeight(size.height);
  }
}
