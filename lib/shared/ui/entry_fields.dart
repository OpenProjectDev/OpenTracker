// lib/shared/ui/entry_fields.dart
// Pieces of the add/edit sheets' fields: the faint centered placeholder
// decoration, the red clear button, the date field, the note, and the
// buttons. (OpenFinances's amount row, calculator and title suggestions
// aren't here: they're about money.)

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show Bidi;
import 'package:opentracker/shared/ui/split_chip.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/app/theme.dart';

import 'package:opentracker/l10n/generated/app_localizations.dart';
import 'package:opentracker/shared/ui/app_icons.dart';
import 'package:opentracker/shared/haptics.dart';
import 'device_text_menu.dart';
import '../keyboard_keeper.dart';

/// Space between a sheet's sections, and between rows inside one (every
/// add/edit sheet uses these).
const double kSheetSectionGap = 28.8;
const double kSheetRowGap = 8;

/// A sheet's heading (its title, or whose it is and its amount): read at a
/// glance, with air under it before the form (the owner, 2026-10-25: 16
/// with a row gap was too small and tight).
const double kSheetTitleSize = 18;
const double kSheetTitleGap = 16;

/// A payment sheet's heading: whose it is at the start; its amount at the
/// end, and at the very edge what that amount is, in a chip (a debt's
/// "Total": not what's left; the owner, 2026-10-25), all centered on one
/// line. The sheets a tap on a row opens (not the editors) start it with a
/// red close square instead of a Cancel button ([onClose]; the owner,
/// 2026-10-25).
class SheetAmountHeader extends StatelessWidget {
  const SheetAmountHeader({
    super.key,
    required this.title,
    this.amount,
    this.onEdit,
    this.onClose,
  });

  final String title;

  /// Already formatted (digits in the user's language); none: just the
  /// title.
  final String? amount;

  /// The red close square at the row's start.
  final VoidCallback? onClose;

  /// An edit square (the pencil) right after the close square, before the
  /// title (the owner, 2026-10-27; the pay sheets: what it pays is edited
  /// from there).
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Close, Edit, then the title.
    final titleRow = Row(
      children: [
        if (onClose != null) ...[
          SheetCloseChip(onTap: onClose!),
          const SizedBox(width: 10),
        ],
        if (onEdit != null) ...[
          EditSquare(onTap: onEdit!, background: scheme.surfaceContainerHigh),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: InkText(
            title,
            style: const TextStyle(
              fontSize: kSheetTitleSize,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
    if (amount == null) return titleRow;
    // The amount, a row of its own (beside it the title had little room: the
    // owner, 2026-11-02), in a simple chip (no word by it, no second tone: the
    // owner, 2026-11-03).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        titleRow,
        const SizedBox(height: kSheetTitleGap),
        Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
          ),
          child: InkText(
            amount!,
            style: const TextStyle(
              fontSize: kSheetTitleSize,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

/// The pencil in a square (no word; the owner, 2026-10-26): edits what it
/// sits by (a pay sheet's debt or item, a budget), as tall as the chips
/// beside it.
class EditSquare extends StatelessWidget {
  const EditSquare({
    super.key,
    required this.onTap,
    required this.background,
    this.addLabel,
  });
  final VoidCallback onTap;
  final Color background;

  /// Nothing to edit yet: a plus instead of the pencil, saying this (the owner,
  /// 2026-11-04: a category with no budget).
  final String? addLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: addLabel ?? AppLocalizations.of(context)!.edit,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
        ),
        child: addLabel == null
            ? ImageIcon(AppIcons.edit, size: 15, color: context.primaryInk)
            // In the text's color: in the theme's it would read as the bottom
            // bar's "+", which adds an entry.
            : CustomPaint(
                size: const Size.square(14),
                painter: _PlusPainter(Theme.of(context).colorScheme.onSurface),
              ),
      ),
    ),
  );
}

/// The plus of the bottom bar's "+" (its bars 212 long and 32 thick, round
/// ended), filling its box.
class _PlusPainter extends CustomPainter {
  const _PlusPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final thick = size.width * 32 / 212;
    final mid = size.width / 2, end = size.width - thick / 2;
    final paint = Paint()
      ..color = color
      ..strokeWidth = thick
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(thick / 2, mid), Offset(end, mid), paint);
    canvas.drawLine(Offset(mid, thick / 2), Offset(mid, end), paint);
  }

  @override
  bool shouldRepaint(_PlusPainter old) => old.color != color;
}

/// A red square with an x: closes the sheet it heads ([SheetAmountHeader]),
/// as tall as the chips beside it.
class SheetCloseChip extends StatelessWidget {
  const SheetCloseChip({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: AppLocalizations.of(context)!.close,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: kStrongRed,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const ImageIcon(AppIcons.close, size: 14, color: Colors.white),
      ),
    ),
  );
}

/// A sheet row in two parts, a little apart ([SplitChip]): [label] at the
/// start on a lighter step, [child] centered in the rest (the debt pay sheet's Remaining and
/// repayment date). [labelWidth]: the same for rows that stack, so their
/// values line up.
class SheetSplitRow extends StatelessWidget {
  const SheetSplitRow({
    super.key,
    required this.label,
    required this.child,
    this.onTap,
    this.labelWidth,
  });

  final String label;
  final Widget child;
  final VoidCallback? onTap;
  final double? labelWidth;

  /// The label's style (to measure [labelWidth] with).
  static TextStyle labelStyle(BuildContext context) => TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );

  /// The width that holds each of [labels] (and its padding).
  static double widthFor(BuildContext context, List<String> labels) {
    final style = DefaultTextStyle.of(context).style.merge(labelStyle(context));
    var w = 0.0;
    for (final t in labels) {
      final tp = TextPainter(
        text: TextSpan(text: t, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      if (tp.width > w) w = tp.width;
    }
    return w.ceilToDouble() + 2 * 14;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SplitChip(
        height: 50,
        parts: [
          Container(
            width: labelWidth,
            color: scheme.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: InkText(label, maxLines: 1, style: labelStyle(context)),
          ),
          Expanded(
            child: ColoredBox(
              color: scheme.surfaceContainerHigh,
              child: Center(child: child),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cancel buttons are red everywhere (white text), keeping [base]'s shape
/// and size.
ButtonStyle cancelButtonStyle([ButtonStyle? base]) =>
    (base ?? const ButtonStyle()).copyWith(
      backgroundColor: const WidgetStatePropertyAll(kStrongRed),
      foregroundColor: const WidgetStatePropertyAll(Colors.white),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    );

/// Save, and every button that confirms a sheet (Save changes, Pay, Done,
/// …), is filled in the app's color everywhere, keeping [base]'s shape and
/// size: it pairs with the red Cancel beside it. Grey while it can't save
/// yet ([ready] false: something required is missing, or an edit changed
/// nothing) and while disabled. [color]: a different fill (the theme color
/// picker shows the color being picked).
ButtonStyle saveButtonStyle(
  BuildContext context, [
  ButtonStyle? base,
  bool ready = true,
  Color? color,
]) {
  final scheme = Theme.of(context).colorScheme;
  final fill = color ?? scheme.primary;
  final onFill = color == null ? context.textOnStrong : onColor(color);
  return (base ?? const ButtonStyle()).copyWith(
    backgroundColor: WidgetStateProperty.resolveWith(
      (s) => !ready || s.contains(WidgetState.disabled)
          ? scheme.surfaceContainerHigh
          : fill,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (s) => !ready || s.contains(WidgetState.disabled)
          ? scheme.onSurfaceVariant.withValues(alpha: .5)
          : onFill,
    ),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
  );
}

/// A date in a field: before it a calendar, or, when there's a date to undo,
/// what undoes it in the app's red, in the calendar's place: the reset when the
/// field can't be empty ([reset]: back to today), the eraser when it can
/// ([clear]; the owner, 2026-11-04).
class DateFieldLabel extends StatelessWidget {
  const DateFieldLabel({
    super.key,
    required this.label,
    this.reset,
    this.clear,
  });

  final String label;
  final VoidCallback? reset, clear;

  @override
  Widget build(BuildContext context) {
    final undo = reset ?? clear;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (undo == null)
          const Padding(
            padding: EdgeInsetsDirectional.only(start: 12, end: 8),
            child: ImageIcon(AppIcons.calendar, size: 18),
          )
        else
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Haptics.tap(context);
              undo();
            },
            child: SizedBox(
              width: 38,
              height: 44,
              child: Center(
                child: ImageIcon(
                  reset != null ? AppIcons.undo : AppIcons.eraser,
                  size: reset != null ? 17 : 20,
                  color: kStrongRed,
                ),
              ),
            ),
          ),
        Flexible(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: InkText(
              label,
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: false,
                applyHeightToLastDescent: false,
              ),
              style: const TextStyle(height: 1.2),
            ),
          ),
        ),
      ],
    );
  }
}

/// A [DateFieldLabel] as a field of its own: a tap picks the date.
class SheetDateField extends StatelessWidget {
  const SheetDateField({
    super.key,
    required this.label,
    required this.style,
    required this.onTap,
    this.reset,
    this.clear,
  });

  final String label;
  final ButtonStyle style;
  final VoidCallback onTap;
  final VoidCallback? reset, clear;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: style.copyWith(
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
    ),
    onPressed: onTap,
    child: DateFieldLabel(label: label, reset: reset, clear: clear),
  );
}

/// An add sheet's note: its text, whether it's open, and its focus, shared by
/// the chip at the end of the amount's row ([NoteRow]; by the title, it sat
/// over the title's suggestions) and the field under it ([NoteSection]; the
/// owner, 2026-11-04: the sheets ran too tall). Open while there's a note, or
/// from a tap on the chip until a tap outside it.
class NoteFold extends ChangeNotifier {
  NoteFold(this.controller) : open = controller.text.isNotEmpty {
    controller.addListener(_onText);
    focus.addListener(_onFocus);
  }

  final TextEditingController controller;
  final focus = FocusNode();
  Timer? _afterTap;

  /// The chip and the field: taps in either aren't "outside".
  final tapGroup = Object();
  bool open;

  void _onText() {
    if (controller.text.isNotEmpty && !open) {
      open = true;
      notifyListeners();
    }
  }

  /// Focus gone to another field: folds, the keyboard handed over. Gone
  /// elsewhere (a picker opened over it), it waits: the focus comes back.
  void _onFocus() {
    if (!focus.hasFocus && writtenField() != null) closeIfEmpty();
  }

  /// A tap outside has ended. A note being written stays, and the keyboard
  /// with it, unless another field takes the focus.
  void tappedOutside() {
    _afterTap?.cancel();
    _afterTap = foldUnlessWritten(focus, closeIfEmpty);
  }

  /// The chip: opens, ready to type; empty, open and not being written, folds;
  /// with a note, to it.
  void tapChip() {
    if (open && controller.text.isEmpty) {
      if (!focus.hasFocus) closeIfEmpty();
      return;
    }
    if (!open) {
      open = true;
      notifyListeners();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus());
  }

  void closeIfEmpty() {
    if (!open || controller.text.trim().isNotEmpty) return;
    if (focus.hasFocus) focus.unfocus();
    controller.clear();
    open = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _afterTap?.cancel();
    controller.removeListener(_onText);
    focus.removeListener(_onFocus);
    focus.dispose();
    super.dispose();
  }
}

/// [field] (the amount) and, at the end of its row, as tall as it and as wide as
/// its word, the note's chip, tinted while it's open. With no [field] the chip
/// has the whole row, [height] tall (the entry sheet's date and time take the
/// row above; developer, 2026-11-18).
class NoteRow extends StatelessWidget {
  const NoteRow({super.key, required this.fold, required Widget this.field}) : height = null;

  /// The note's chip alone on its row.
  const NoteRow.alone({super.key, required this.fold, required double this.height}) : field = null;

  final NoteFold fold;
  final Widget? field;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final alone = field == null;
    final chip = TapRegion(
            groupId: fold.tapGroup,
            child: GestureDetector(
              key: const ValueKey('noteChip'),
              behavior: HitTestBehavior.opaque,
              onTap: fold.tapChip,
              child: ListenableBuilder(
                listenable: fold,
                builder: (context, _) => AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: fold.open
                        ? scheme.primary.withValues(alpha: .22)
                        : scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: InkText(
                    AppLocalizations.of(context)!.noteLabel,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          );
    if (alone) return SizedBox(height: height, width: double.infinity, child: chip);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Expanded(child: field!), const SizedBox(width: kSheetRowGap), chip],
      ),
    );
  }
}

/// The note's field, under the amount's row, while [fold] is open, with the gap
/// after it; a tap outside it and the chip folds it if it's empty.
class NoteSection extends StatelessWidget {
  const NoteSection({super.key, required this.fold});
  final NoteFold fold;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: fold,
    builder: (context, _) => AnimatedSize(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: !fold.open
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: kSheetRowGap),
              child: TapRegion(
                groupId: fold.tapGroup,
                onTapUpOutside: (_) => fold.tappedOutside(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MultiLineField(
                      fieldKey: const ValueKey('noteField'),
                      controller: fold.controller,
                      focusNode: fold.focus,
                      followLanguage: true,
                      hint: AppLocalizations.of(context)!.noteLabel,
                    ),
                  ],
                ),
              ),
            ),
    ),
  );
}

/// A filled field with no stroke (an error tints the fill; [fill] another
/// tone, e.g. a step up inside a [SurfaceBox]); typed text
/// keeps the field's own alignment. Its faint, centered placeholder is
/// [InkField]'s.
///
/// [shown] is what the field holds (its controller's text): what's typed
/// moves up or down by its letters' ink ([InkMetrics]), so it sits in the
/// middle like all other text.
InputDecoration entryFieldDecoration(
  BuildContext context, {
  String? shown,
  TextStyle? textStyle,
  bool error = false,
  Widget? prefixIcon,
  Widget? suffixIcon,
  Color? fill,
  double radius = 12,
  bool squareBottom = false,
}) {
  final scheme = Theme.of(context).colorScheme;
  final noStroke = OutlineInputBorder(
    borderRadius: chipCorners(radius, squareBottom: squareBottom),
    borderSide: BorderSide.none,
  );
  final dy = shown == null || shown.isEmpty
      ? 0.0
      : InkMetrics.instance.offset(
          shown,
          Theme.of(context).textTheme.bodyLarge!.merge(textStyle),
          MediaQuery.textScalerOf(context),
        );
  return InputDecoration(
    isDense: true,
    contentPadding: EdgeInsets.fromLTRB(14, 14 + dy, 14, 14 - dy),
    filled: true,
    fillColor: error
        ? kStrongRed.withValues(alpha: .35)
        : (fill ?? scheme.surfaceContainerHigh),
    border: noStroke,
    enabledBorder: noStroke,
    focusedBorder: noStroke,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    // Icons take only their own size (the clear button is 0 wide while the
    // field is empty).
    prefixIconConstraints: const BoxConstraints(),
    suffixIconConstraints: const BoxConstraints(),
  );
}

/// A field ([builder], given what it holds) that follows its text: it
/// rebuilds as it's typed in (so [entryFieldDecoration] centers what's
/// typed), and while it's empty shows [hint], faint, in the middle of the
/// field by its letters' ink. (A field's own placeholder would sit on the
/// typed text's line instead, a little off.)
class InkField extends StatelessWidget {
  const InkField({
    super.key,
    required this.controller,
    this.hint,
    this.hintStyle,
    this.hintOnFirstLine = false,
    required this.builder,
  });

  /// A field of several lines: the placeholder at the start of its first
  /// line, where the caret is, not in the middle (developer, 2026-11-08).
  final bool hintOnFirstLine;

  final TextEditingController controller;
  final String? hint;

  /// Merged over the placeholder's faint style (a larger field's size).
  final TextStyle? hintStyle;
  final Widget Function(String shown) builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, InkMetrics.instance]),
    builder: (context, _) {
      final scheme = Theme.of(context).colorScheme;
      final empty = controller.text.isEmpty;
      // Always the same tree around the field (only the placeholder comes
      // and goes after it): a different one at the first letter or the
      // last erased would make a new field, which drops the focus and
      // closes the keyboard.
      return Stack(
        alignment: hintOnFirstLine ? AlignmentDirectional.topStart : Alignment.center,
        children: [
          builder(controller.text),
          if (hint != null && empty)
            IgnorePointer(
              child: Padding(
                padding: EdgeInsets.fromLTRB(14, hintOnFirstLine ? 14 : 0, 14, 0),
                child: InkText(
                  hint!,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant.withValues(alpha: .55),
                    fontWeight: FontWeight.w400,
                  ).merge(hintStyle),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// A field of several lines: its eraser in its bottom corner, not halfway
/// down its side, and, given [onClose], a red ✕ in its top corner
/// (developer, 2026-11-08). [hintAtStart]: the placeholder at the start of
/// the first line (a field that opens three lines tall); else centered, as
/// a one-line field's.
class MultiLineField extends StatelessWidget {
  const MultiLineField({
    super.key,
    required this.controller,
    required this.hint,
    required this.fieldKey,
    this.focusNode,
    this.minLines = 1,
    this.maxLines = 3,
    this.hintAtStart = false,
    this.fill,
    this.onClose,
    this.closeKey,
    this.followLanguage = false,
  });

  /// A note: the field reads and aligns by the language of the line being
  /// typed.
  /// A text field lays its whole text out in one direction, so it follows the
  /// line the caret is on.
  final bool followLanguage;

  final TextEditingController controller;
  final String hint;
  final Key fieldKey;
  final FocusNode? focusNode;
  final int minLines;
  final int maxLines;
  final bool hintAtStart;
  final Color? fill;
  final VoidCallback? onClose;
  final Key? closeKey;

  /// The eraser's width (and the ✕'s, with its margin): text stays clear.
  static const double _cornerWidth = 44;

  @override
  Widget build(BuildContext context) => InkField(
    controller: controller,
    hint: hint,
    hintOnFirstLine: hintAtStart,
    builder: (shown) {
      final base = entryFieldDecoration(context, shown: shown, fill: fill);
      final pad = base.contentPadding! as EdgeInsets;
      // The same tree whatever the text: the eraser hides itself when empty.
      Widget field(TextDirection? direction) => TextField(
            contextMenuBuilder: deviceTextMenu,
            key: fieldKey,
            controller: controller,
            focusNode: focusNode,
            minLines: minLines,
            maxLines: maxLines,
            textCapitalization: TextCapitalization.sentences,
            textAlignVertical: TextAlignVertical.top,
            textDirection: direction,
            decoration: base.copyWith(
              contentPadding: EdgeInsetsDirectional.fromSTEB(14, pad.top, _cornerWidth, pad.bottom),
            ),
          );
      return Stack(
        children: [
          followLanguage ? LanguageOfLine(controller: controller, builder: field) : field(null),
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: ClearWhenFilled(controller: controller, onClear: controller.clear),
          ),
          if (onClose != null)
            PositionedDirectional(
              end: 7,
              top: 7,
              child: SheetCloseChip(key: closeKey, onTap: onClose!),
            ),
        ],
      );
    },
  );
}

/// The direction of the line the caret is on, by its first strong letter:
/// kept while the line has none yet (a fresh line keeps the one before it,
/// the first letter typed then sets it). Rebuilds [builder] when it changes.
class LanguageOfLine extends StatefulWidget {
  const LanguageOfLine({super.key, required this.controller, required this.builder});

  final TextEditingController controller;
  final Widget Function(TextDirection direction) builder;

  static const _newline = '\n';

  /// The direction of the line [selection] is in within [text], null when it
  /// has no letters yet.
  static TextDirection? of(String text, TextSelection selection) {
    final at = selection.isValid ? selection.extentOffset.clamp(0, text.length) : text.length;
    final start = at == 0 ? 0 : text.lastIndexOf(_newline, at - 1) + 1;
    final end = text.indexOf(_newline, at);
    final line = text.substring(start, end == -1 ? text.length : end);
    if (Bidi.startsWithRtl(line)) return TextDirection.rtl;
    if (Bidi.startsWithLtr(line)) return TextDirection.ltr;
    return null;
  }

  @override
  State<LanguageOfLine> createState() => _LanguageOfLineState();
}

class _LanguageOfLineState extends State<LanguageOfLine> {
  TextDirection? _direction;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_follow);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _direction ??= LanguageOfLine.of(widget.controller.text, widget.controller.selection) ?? Directionality.of(context);
  }

  void _follow() {
    final next = LanguageOfLine.of(widget.controller.text, widget.controller.selection);
    if (next != null && next != _direction) setState(() => _direction = next);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_follow);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_direction ?? Directionality.of(context));
}

/// A red eraser, shown only while [controller] has text.
class ClearWhenFilled extends StatelessWidget {
  const ClearWhenFilled({
    super.key,
    required this.controller,
    required this.onClear,
  });
  final TextEditingController controller;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (_, _) {
        if (controller.text.isEmpty) return const SizedBox.shrink();
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Haptics.tap(context);
            onClear();
          },
          child: SizedBox(
            width: 44,
            height: 44,
            // An eraser, in the app's one red.
            child: const Center(
              child: ImageIcon(AppIcons.eraser, size: 20, color: kStrongRed),
            ),
          ),
        );
      },
    );
  }
}

/// Cancel for an add/edit sheet: red, closes at once (what was typed is
/// kept for next time when "remember entered data" is on, [SheetDrafts]).
class CancelButton extends StatelessWidget {
  const CancelButton({super.key, required this.onCancel, this.height = 50});

  final VoidCallback onCancel;
  final double height;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: cancelButtonStyle(
      OutlinedButton.styleFrom(
        fixedSize: Size.fromHeight(height),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    onPressed: onCancel,
    child: InkText(AppLocalizations.of(context)!.cancel),
  );
}
