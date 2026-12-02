// A tap anywhere outside [child] (developer, 2026-11-10: the open calendar
// folds back on a tap elsewhere). A tap, not a touch: a finger that moves
// (a scroll) doesn't count, so scrolling the page leaves it as it is. Only
// while its page is the one in front: a tap inside a sheet over it doesn't
// count either.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

class TapOutside extends StatefulWidget {
  const TapOutside({super.key, required this.enabled, required this.onTapOutside, required this.child, this.except});

  /// A pointer that isn't "outside" wherever it lands (the Home icon over
  /// Home's calendar).
  final bool Function(int pointer)? except;

  /// Listening only while true (the calendar while it's open).
  final bool enabled;
  final VoidCallback onTapOutside;
  final Widget child;

  @override
  State<TapOutside> createState() => _TapOutsideState();
}

class _TapOutsideState extends State<TapOutside> {
  bool _listening = false;

  /// The pointer that went down outside, and where.
  int? _pointer;
  Offset? _down;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(TapOutside old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    if (_listening) GestureBinding.instance.pointerRouter.removeGlobalRoute(_route);
    super.dispose();
  }

  void _sync() {
    if (widget.enabled == _listening) return;
    _listening = widget.enabled;
    _pointer = null;
    if (_listening) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_route);
    } else {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_route);
    }
  }

  bool _inside(Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return true;
    return (Offset.zero & box.size).contains(box.globalToLocal(global));
  }

  void _route(PointerEvent e) {
    if (!mounted) return;
    if (e is PointerDownEvent) {
      final front = ModalRoute.of(context)?.isCurrent ?? true;
      if (front && !_inside(e.position) && !(widget.except?.call(e.pointer) ?? false)) {
        _pointer = e.pointer;
        _down = e.position;
      } else {
        _pointer = null;
      }
    } else if (e.pointer == _pointer) {
      // Moved: a scroll, not a tap.
      if (e is PointerMoveEvent && (e.position - _down!).distance >= kTouchSlop) _pointer = null;
      if (e is PointerUpEvent && (e.position - _down!).distance < kTouchSlop) widget.onTapOutside();
      if (e is PointerUpEvent || e is PointerCancelEvent) _pointer = null;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
