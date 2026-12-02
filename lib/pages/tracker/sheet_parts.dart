// Parts the tracker sheets share, after OpenFinances's add/edit sheets: the
// sheet itself (rounded top, pulled down to close, above the keyboard), a
// word on a field's tile, a pick of one with its name beside it, a row of
// chips, a chip that does something, and [Cancel | Save].

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/tracker.dart';
import '../../shared/ui/entry_fields.dart';
import '../../shared/ui/icon_picker_page.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/keyboard_inset.dart';
import '../../shared/ui/split_chip.dart';
import '../../shared/ui/surfaces.dart';

const double kSheetButtonHeight = 50;

/// Shows [child] as an add/edit sheet: no title, the app background, the
/// keyboard pushing it up. The sheet widget is built once and handed back
/// on every frame of the keyboard animation. [pinned]: [child] scrolls its
/// own rows over actions that always show ([PinnedActionsSheet]).
Future<T?> showTrackerSheet<T>(BuildContext context, Widget child, {bool pinned = false}) {
  final sheet = SheetFrame(scrolls: !pinned, child: child);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    // A sheet as tall as the screen stops under the status bar, never
    // behind it (its first rows were out of reach, 2026-11-08).
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => KeyboardInset(child: sheet),
  );
}

/// The sheet's own surface: rounded top, pulled down to close, its rows
/// scrolling when they're taller than the screen.
class SheetFrame extends StatelessWidget {
  const SheetFrame({super.key, required this.child, this.scrolls = true});

  final Widget child;

  /// The frame scrolls [child]; false: [child] scrolls itself.
  final bool scrolls;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SheetPull(
          child: SafeArea(
            top: false,
            child: scrolls
                ? SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                    child: child,
                  )
                : child,
          ),
        ),
      );
}

/// Whose sheet it is: the tracker's icon in its color, then its name, at a
/// sheet heading's size (developer, 2026-11-10: the entry sheet names its
/// tracker). The name is the person's own words: it wraps.
class TrackerHeading extends StatelessWidget {
  const TrackerHeading({super.key, required this.tracker});

  final Tracker tracker;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          TrackerIcon(tracker.iconName, size: 22, color: Color(tracker.colorValue)),
          const SizedBox(width: 12),
          Expanded(
            child: InkText(
              tracker.name,
              key: const ValueKey('sheetTracker'),
              style: const TextStyle(fontSize: kSheetTitleSize, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
}

/// A word on a field's tile, not tappable: a module's name or a unit. Red
/// while what it names is required and missing.
class NameTile extends StatelessWidget {
  const NameTile({super.key, required this.text, this.error = false, this.squareBottom = false});

  final String text;
  final bool error;

  /// Square at the bottom: another part sits under it.
  final bool squareBottom;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      alignment: Alignment.center,
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: error ? kStrongRed.withValues(alpha: .35) : context.raised,
        borderRadius: chipCorners(12, squareBottom: squareBottom),
      ),
      child: InkText(text,
          maxLines: 2, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface)),
    );
  }
}

/// A pick of one with its name on its own tile at the start: a pick has no
/// placeholder to carry the name.
class NamedChoice extends StatelessWidget {
  const NamedChoice({
    super.key,
    required this.name,
    required this.child,
    this.error = false,
    this.trailing,
    this.squareBottom = false,
  });

  final String name;
  final bool error;

  /// The name tile square at the bottom (the pick is built square by the
  /// caller): another part sits under the row.
  final bool squareBottom;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NameTile(text: name, error: error, squareBottom: squareBottom),
            const SizedBox(width: kSheetRowGap),
            // As tall as the row: the pick and the name meet what's under
            // them alike, and a row's parts are one height.
            Expanded(child: child),
            ?trailing,
          ],
        ),
      );
}

/// A module's description in the entry sheet: a full-width chip, faint,
/// the person's own words wrapping. [joined]: a part of the module's chip
/// above it, [kPartGap] under the module's input and square where they
/// meet (developer, 2026-11-10: it read as orphaned text).
class DescriptionChip extends StatelessWidget {
  const DescriptionChip({super.key, required this.text, this.joined = false});

  final String text;
  final bool joined;

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(12);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: context.raised,
        borderRadius: joined ? const BorderRadius.vertical(bottom: r) : const BorderRadius.all(r),
      ),
      child: InkText(
        text,
        style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// Chips in a row that scrolls sideways (presets, past values): a tap fills
/// one in.
class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.labels, required this.onTap});

  final List<String> labels;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: kSheetRowGap),
        itemBuilder: (context, i) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(i),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
            child: InkText(labels[i], maxLines: 1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}

/// A chip a step up that does something when tapped (add a module, a
/// filter, a rhythm).
class ActionChipTile extends StatelessWidget {
  const ActionChipTile({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
            child: InkText(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ),
      );
}

/// An add/edit sheet's rows ([children]) scrolling over its [actions]
/// ([SheetActions]), which always show (developer, 2026-11-08): a long form
/// never hides Save. Opened with `showTrackerSheet(pinned: true)`. [above]:
/// a button (Delete) that belongs with them, pinned over them 12 apart as
/// the two are, so the buttons read as one section whatever the rows hold
/// (developer, 2026-11-17).
class PinnedActionsSheet extends StatelessWidget {
  const PinnedActionsSheet({super.key, required this.children, required this.actions, this.above});

  final List<Widget> children;
  final Widget actions;
  final Widget? above;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [...children, const SizedBox(height: kSheetSectionGap - 12)],
              ),
            ),
          ),
          // Always a gap above, whatever the rows scrolled to.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (above != null) ...[above!, const SizedBox(height: 12)],
                actions,
              ],
            ),
          ),
        ],
      );
}

/// [Cancel | Save], left to right in both languages, Save in the theme color
/// once [ready] (grey before, still taking the tap so it can point at what's
/// missing; disabled with [onSave] null).
class SheetActions extends StatelessWidget {
  const SheetActions({
    super.key,
    required this.saveLabel,
    required this.ready,
    required this.onSave,
    this.saveKey,
  });

  final String saveLabel;
  final bool ready;
  final VoidCallback? onSave;
  final Key? saveKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          Expanded(child: CancelButton(height: kSheetButtonHeight, onCancel: () => Navigator.of(context).pop())),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton(
              key: saveKey,
              style: saveButtonStyle(
                context,
                OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(kSheetButtonHeight),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  side: BorderSide.none,
                  backgroundColor: scheme.surfaceContainerHigh,
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                ),
                ready,
              ),
              onPressed: onSave,
              child: InkText(saveLabel),
            ),
          ),
        ],
      ),
    );
  }
}
