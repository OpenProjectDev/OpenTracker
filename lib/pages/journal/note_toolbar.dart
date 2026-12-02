// lib/pages/journal/note_toolbar.dart
// The Journal's writing tools (developer, 2026-12-01), a row over the
// keyboard, or over the bar while it is away: checkboxes, dotted lines,
// numbered lines, a header, a time stamp and the eraser. The eraser clears the
// caret's line on a tap; held, it goes on a line at a time until let go. A
// light vibration for each line cleared.
//
// A writing tool held opens the color picker: the color it takes is its icon's
// and that of the marks it writes from then on, and is remembered.
//
// At the row's start, a checkmark puts the keyboard away: in the theme color
// while it is up, greyed while it is not. After it, a calendar: a tap goes to
// today (greyed while the page is today's), held it opens the date picker.
//
// The icons are one set: a squircle each, empty for the checkbox, filled for
// the others with what the tool writes in its middle. They stand as far from
// each other as from the row's four edges.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../shared/haptics.dart';
import '../../shared/ui/app_icons.dart';
import '../../shared/ui/color_picker_page.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/surfaces.dart';
import '../tracker/tracker_text.dart';

/// What a tool does to the page being written.
enum NoteTool {
  checkbox,
  bullet,
  number,
  header,
  time,
  erase;

  /// Its color is the person's to set (the eraser's hold erases on).
  bool get colored => this != erase;

  String label(AppLocalizations l) => switch (this) {
        checkbox => l.toolCheckbox,
        bullet => l.toolList,
        number => l.toolNumbered,
        header => l.toolHeader,
        time => l.toolTime,
        erase => l.toolErase,
      };
}

class NoteToolbar extends StatefulWidget {
  const NoteToolbar({
    super.key,
    required this.onTool,
    required this.keyboardUp,
    required this.onDone,
    required this.onToday,
    required this.onPickDate,
  });

  /// [NoteTool] used; whether it did something.
  final bool Function(NoteTool tool) onTool;

  /// A page is being written on with the keyboard up.
  final bool keyboardUp;

  /// The checkmark tapped: the keyboard is to go.
  final VoidCallback onDone;

  /// Back to today; null while the page is today's.
  final VoidCallback? onToday;

  /// The calendar held: a day to be picked.
  final VoidCallback onPickDate;

  /// An icon's side, where the row has the room.
  static const double iconSize = 32;

  /// The least room between two icons (a narrow screen takes smaller icons
  /// before closer ones) and the most (on a wide screen the row is only as wide
  /// as it needs, in the middle).
  static const double _minGap = 8, _maxGap = 24;

  /// Beside the row, and above and under it.
  static const double _side = 12, _edge = 6;

  /// Between the lines a held eraser clears.
  static const Duration eraseEvery = Duration(milliseconds: 220);

  @override
  State<NoteToolbar> createState() => _NoteToolbarState();
}

class _NoteToolbarState extends State<NoteToolbar> {
  Timer? _erasing;

  @override
  void dispose() {
    _erasing?.cancel();
    super.dispose();
  }

  void _use(NoteTool tool) {
    final did = widget.onTool(tool);
    // The eraser is felt only for a line it cleared.
    if (did || tool != NoteTool.erase) Haptics.tap(context);
  }

  void _hold() {
    _erasing?.cancel();
    _use(NoteTool.erase);
    _erasing = Timer.periodic(NoteToolbar.eraseEvery, (_) => _use(NoteTool.erase));
  }

  void _letGo() {
    _erasing?.cancel();
    _erasing = null;
  }

  /// [tool]'s color from the picker; the theme's own is kept as none, so it
  /// goes on following the theme.
  Future<void> _pickColor(NoteTool tool) async {
    Haptics.tap(context);
    final settings = context.read<SettingsProvider>();
    final theme = Theme.of(context).colorScheme.primary;
    final kept = settings.toolColor(tool.name);
    final picked = await Navigator.of(context).push<Color>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ColorPickerPage(
          initial: kept == null ? theme : Color(kept),
          standard: theme,
          mark: (ink, size) => SizedBox.square(dimension: size, child: _ToolIcon(tool, color: ink)),
        ),
      ),
    );
    if (picked == null) return;
    await settings.setToolColor(tool.name, picked.toARGB32() == theme.toARGB32() ? null : picked.toARGB32());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final settings = context.watch<SettingsProvider>();
    // A color too close to the row's own is shaded until it reads.
    Color shown(Color c) => readableOn(c, context.raised, minContrast: 2.2);
    final theme = shown(scheme.primary);
    final grey = scheme.onSurface.withValues(alpha: .28);
    Color colorOf(NoteTool tool) {
      final own = tool.colored ? settings.toolColor(tool.name) : null;
      return own == null ? theme : shown(Color(own));
    }

    // A tap on a tool is part of writing: the field keeps the keyboard.
    return TextFieldTapRegion(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: NoteToolbar._side, vertical: NoteToolbar._edge),
        child: LayoutBuilder(
          builder: (context, box) {
            // The checkmark, the calendar and the tools, and the one gap
            // between them and from each of the row's edges.
            final count = NoteTool.values.length + 2;
            final size = math.max(
              0.0,
              math.min(NoteToolbar.iconSize, (box.maxWidth - (count + 1) * NoteToolbar._minGap) / count),
            );
            final gap = math.max(0.0, math.min(NoteToolbar._maxGap, (box.maxWidth - count * size) / (count + 1)));

            Widget cell({
              required Key key,
              required String label,
              required Widget icon,
              bool enabled = true,
              VoidCallback? onTap,
              VoidCallback? onLongPress,
              bool erases = false,
            }) =>
                Semantics(
                  button: true,
                  enabled: enabled,
                  label: label,
                  excludeSemantics: true,
                  onTap: onTap,
                  onLongPress: onLongPress,
                  child: GestureDetector(
                    key: key,
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap,
                    onLongPress: onLongPress,
                    onLongPressStart: erases ? (_) => _hold() : null,
                    onLongPressEnd: erases ? (_) => _letGo() : null,
                    onLongPressCancel: erases ? _letGo : null,
                    // Half the gap each side: a touch between two icons is the
                    // nearer one's.
                    child: SizedBox(
                      width: size + gap,
                      height: size + 2 * gap,
                      child: Center(child: SizedBox.square(dimension: size, child: icon)),
                    ),
                  ),
                );

            return Center(
              heightFactor: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ColoredBox(
                  key: const ValueKey('noteToolbar'),
                  color: context.raised,
                  // A cell carries half a gap on each side; the ends take the
                  // other half.
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: gap / 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        cell(
                          key: const ValueKey('noteDone'),
                          label: l.closeKeyboard,
                          enabled: widget.keyboardUp,
                          onTap: widget.keyboardUp
                              ? () {
                                  Haptics.tap(context);
                                  widget.onDone();
                                }
                              : null,
                          icon: CustomPaint(painter: _CheckPainter(widget.keyboardUp ? theme : grey)),
                        ),
                        cell(
                          key: const ValueKey('noteToday'),
                          label: l.today,
                          enabled: widget.onToday != null,
                          onTap: widget.onToday == null
                              ? null
                              : () {
                                  Haptics.tap(context);
                                  widget.onToday!();
                                },
                          onLongPress: () {
                            Haptics.tap(context);
                            widget.onPickDate();
                          },
                          icon: _CalendarIcon(color: widget.onToday == null ? grey : theme),
                        ),
                        for (final tool in NoteTool.values)
                          cell(
                            key: ValueKey('noteTool_${tool.name}'),
                            label: tool.label(l),
                            onTap: () => _use(tool),
                            onLongPress: tool.colored ? () => _pickColor(tool) : null,
                            erases: !tool.colored,
                            icon: _ToolIcon(tool, color: colorOf(tool)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The set's squircle at [side].
ShapeBorder _squircle(double side, [BorderSide line = BorderSide.none]) =>
    RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(side * .33), side: line);

/// Words in a squircle's middle, whatever the system's text size.
class _Letters extends StatelessWidget {
  const _Letters(this.text, {required this.size, required this.color});

  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Center(
        child: InkText(
          text,
          ownInk: true,
          maxLines: 1,
          softWrap: false,
          textScaler: TextScaler.noScaling,
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, height: 1.2, color: color),
        ),
      );
}

/// A tool's icon, filling the square it is given.
class _ToolIcon extends StatelessWidget {
  const _ToolIcon(this.tool, {required this.color});

  final NoteTool tool;
  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final side = box.biggest.shortestSide;
          // The eraser in the app's one red, as every eraser is.
          if (tool == NoteTool.erase) return ImageIcon(AppIcons.eraser, size: side, color: kStrongRed);
          final ink = onColor(color);
          final filled = tool != NoteTool.checkbox;
          return DecoratedBox(
            key: ValueKey('noteIcon_${tool.name}'),
            decoration: ShapeDecoration(
              color: filled ? color : null,
              shape: _squircle(side, filled ? BorderSide.none : BorderSide(color: color, width: side * .094)),
            ),
            child: switch (tool) {
              NoteTool.number => _Letters('${context.digits('1')}.', size: side * .53, color: ink),
              NoteTool.header => _Letters('H', size: side * .53, color: ink),
              NoteTool.time => CustomPaint(painter: _HandsPainter(ink)),
              _ => null,
            },
          );
        },
      );
}

/// A calendar's page in the set's squircle: a band at its head (developer,
/// 2026-12-01: no day's number).
class _CalendarIcon extends StatelessWidget {
  const _CalendarIcon({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final side = box.biggest.shortestSide;
          return DecoratedBox(
            decoration: ShapeDecoration(shape: _squircle(side, BorderSide(color: color, width: side * .08))),
            child: ClipPath(
              clipper: ShapeBorderClipper(shape: _squircle(side)),
              child: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(width: side, height: side * .3, child: ColoredBox(color: color)),
              ),
            ),
          );
        },
      );
}

/// A clock's two hands on their hub: the long one up, the short one towards
/// four (at three they read as the letter L). The same in both languages, as a
/// clock is.
class _HandsPainter extends CustomPainter {
  const _HandsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    // A little under the middle: the long hand reaches further than the short.
    final hub = size.center(Offset(0, s * .08));
    final hand = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * .1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(hub.dx, hub.dy - s * .34)
        ..lineTo(hub.dx, hub.dy)
        ..lineTo(hub.dx + s * .21, hub.dy + s * .12),
      hand,
    );
    canvas.drawCircle(hub, s * .09, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HandsPainter old) => old.color != color;
}

/// A checkmark with round tips and a round joint, as wide as the squircles.
class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final stroke = w * .16;
    // The tips' round ends reach the box's sides.
    final r = stroke / 2;
    canvas.drawPath(
      Path()
        ..moveTo(r, h * .53)
        ..lineTo(w * .37, h * .79)
        ..lineTo(w - r, h * .21),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.color != color;
}
