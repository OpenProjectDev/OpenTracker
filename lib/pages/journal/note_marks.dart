// lib/pages/journal/note_marks.dart
// What stands at the start of a line on the Journal's page, in place of the
// mark's characters (developer, 2026-12-01): a checkbox, a small squircle for
// a dotted line, a number, a time stamp's chip with its hour and minute on
// wheels. Each in the color it was written with, else the theme's. A tap ticks
// a box and shows that a stamp's wheels turn; on the others it is the page's
// (developer, 2026-12-01: no colors from a mark; a tool's color is set by
// holding the tool).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/haptics.dart';
import '../../shared/ui/check_box.dart';
import '../../shared/ui/day_wheel.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/justified_chips.dart' show inkTextWidth;
import '../tracker/tracker_text.dart';
import 'note_format.dart';

/// The color a mark holds: 0 is the theme's.
Color markColor(BuildContext context, int color) =>
    color == 0 ? Theme.of(context).colorScheme.primary : Color(color);

/// The height of a mark: under a line of writing's.
const double _kHeight = 26;

/// A mark's widths: a box's, a dotted line's, a time stamp's (with the room
/// after it), and the room after a number.
const double _kBox = 32, _kBullet = 32, _kWheel = 24, _kColon = 8, _kStampPad = 6, _kAfter = 8;
const double _kStamp = 2 * _kStampPad + 2 * _kWheel + _kColon + _kAfter;

const TextStyle _numberStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.2);

class NoteMark extends StatelessWidget {
  const NoteMark({super.key, required this.mark, required this.onTick, required this.onTime});

  final LineMark mark;

  /// A box tapped.
  final VoidCallback onTick;

  /// A time stamp's wheels settled on a time.
  final void Function(int hour, int minute) onTime;

  /// The room [mark] takes at the start of its line, at the app's text size
  /// (the page scales it with the words).
  static Size sizeOf(BuildContext context, LineMark mark) => Size(
        switch (mark.kind) {
          LineKind.box => _kBox,
          LineKind.bullet => _kBullet,
          LineKind.time => _kStamp,
          LineKind.number =>
            math.max(_kBullet, inkTextWidth(context, '${context.digits('${mark.number}')}.', _numberStyle) + 1) + _kAfter,
          LineKind.header => 0,
        },
        _kHeight,
      );

  @override
  Widget build(BuildContext context) {
    final color = markColor(context, mark.color);
    // A color pale or dark enough to be lost on the page is shaded until it
    // reads.
    final ink = readableOn(color, Theme.of(context).colorScheme.surface, minContrast: 2.2);
    final l = AppLocalizations.of(context)!;

    return switch (mark.kind) {
      LineKind.box => Semantics(
          button: true,
          label: l.toolCheckbox,
          checked: mark.checked,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTick,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: CheckBoxMark(
                on: mark.checked,
                color: ink,
                checkColor: onColor(ink),
                outline: ink,
              ),
            ),
          ),
        ),
      // Nothing of its own to tap: the touch goes on to the page.
      LineKind.bullet => IgnorePointer(
          child: Semantics(
            label: l.toolList,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 5),
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: ShapeDecoration(
                    color: ink,
                    shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.all(Radius.circular(3.6))),
                  ),
                ),
              ),
            ),
          ),
        ),
      LineKind.number => IgnorePointer(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: _kAfter),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: InkText(
                '${context.digits('${mark.number}')}.',
                maxLines: 1,
                softWrap: false,
                style: _numberStyle.copyWith(color: ink),
              ),
            ),
          ),
        ),
      LineKind.time => _Stamp(mark: mark, color: ink, onTime: onTime),
      LineKind.header => const SizedBox.shrink(),
    };
  }

}

/// A time stamp's chip: its hour and minute on wheels. A tap anywhere on it
/// shows that both turn (developer, 2026-12-01).
class _Stamp extends StatefulWidget {
  const _Stamp({required this.mark, required this.color, required this.onTime});

  final LineMark mark;
  final Color color;
  final void Function(int hour, int minute) onTime;

  @override
  State<_Stamp> createState() => _StampState();
}

class _StampState extends State<_Stamp> {
  final ValueNotifier<int> _tapped = ValueNotifier(0);

  @override
  void dispose() {
    _tapped.dispose();
    super.dispose();
  }

  void _nudge() {
    Haptics.tap(context);
    _tapped.value++;
  }

  @override
  Widget build(BuildContext context) {
    final mark = widget.mark;
    final style = TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.2, color: onColor(widget.color));
    Widget wheel(String key, int value, int count, ValueChanged<int> onChanged) => SizedBox(
          width: _kWheel,
          child: DayWheel(
            key: ValueKey(key),
            value: value,
            count: count,
            loop: true,
            step: _kHeight,
            labelOf: (i) => context.digits(i.toString().padLeft(2, '0')),
            onChanged: (v) {
              Haptics.tap(context);
              onChanged(v);
            },
            onTap: _nudge,
            hints: _tapped,
            style: style,
          ),
        );
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: _kAfter),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: _kStampPad),
        decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(8)),
        // A time reads left to right in both languages.
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              wheel('stampHour', mark.hour, 24, (h) => widget.onTime(h, mark.minute)),
              SizedBox(
                width: _kColon,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _nudge,
                  child: Center(child: InkText(':', style: style)),
                ),
              ),
              wheel('stampMinute', mark.minute, 60, (m) => widget.onTime(mark.hour, m)),
            ],
          ),
        ),
      ),
    );
  }
}
