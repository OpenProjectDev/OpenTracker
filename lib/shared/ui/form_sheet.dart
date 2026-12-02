// lib/shared/ui/form_sheet.dart
// The add/edit sheets' frame, as OpenFinances's add/edit expense sheet has
// it: a modal sheet on the app background with rounded top corners, lifted
// over the keyboard ([KeyboardInset], which also lets it be pulled down to
// close), its content scrolling, 16 at the sides and 24 above and below.

import 'package:flutter/material.dart';

import 'package:opentracker/shared/ui/keyboard_inset.dart';

/// Height of a sheet's buttons and one-line fields.
const double kSheetButtonHeight = 50;

/// Opens a form sheet with [builder]'s content (a column of rows; the
/// buttons last).
Future<T?> showFormSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  Widget? sheet; // built once: KeyboardInset wants the same child each time
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    // A sheet as tall as the screen stops under the status bar, never
    // behind it (its first rows were out of reach, 2026-11-08).
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => KeyboardInset(
      child: sheet ??= Material(
        color: Theme.of(sheetCtx).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        elevation: 8,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
            child: Builder(builder: builder),
          ),
        ),
      ),
    ),
  );
}

/// A sheet's filled button with no stroke (the base for Save and Cancel).
ButtonStyle sheetButtonStyle(BuildContext context) => OutlinedButton.styleFrom(
  overlayColor: Colors.transparent,
  minimumSize: const Size.fromHeight(kSheetButtonHeight),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  side: BorderSide.none,
  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
  foregroundColor: Theme.of(context).colorScheme.onSurface,
  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
);
