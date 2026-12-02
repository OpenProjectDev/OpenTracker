import 'package:flutter/widgets.dart';

/// App-specific glyphs (single-color PNGs, tinted via [ImageIcon]), from
/// OpenFinances: only the ones in use here (artists in ICONS.md).
/// Use like icons: `const ImageIcon(AppIcons.calendar)` picks up the
/// surrounding IconTheme's size and color.
abstract final class AppIcons {
  static const calendar = AssetImage('assets/icons/calendar.png');

  /// Back to the default (a date field's reset): KP Arts' "Undo", Flaticon.
  static const undo = AssetImage('assets/icons/undo.png');

  /// Edit (the pencil square, swipe-to-edit panels).
  static const edit = AssetImage('assets/icons/edit.png');

  /// Clearing a field (red).
  static const eraser = AssetImage('assets/icons/eraser.png');

  /// Close / remove (notices, a sheet's close square).
  static const close = AssetImage('assets/icons/close.png');

  /// A notice's status before its close square: done (Maxim Basinski
  /// Premium's "Check") and failed (Magnific's "Danger").
  static const check = AssetImage('assets/icons/check.png');
  static const danger = AssetImage('assets/icons/danger.png');

  /// Delete (on every delete button and swipe panel).
  static const trash = AssetImage('assets/icons/trash.png');

  /// The percent sign after a percentage (meaicon's "Percent", Flaticon).
  static const percent = AssetImage('assets/icons/percent.png');

  /// Theme colors (Settings; Google's "Palette", Flaticon).
  static const palette = AssetImage('assets/icons/palette.png');

  /// The app lock chip (riajulislam's "Fingerprint", Flaticon).
  static const fingerprint = AssetImage('assets/icons/fingerprint.png');

  /// Chevrons: dropdowns open (down), period steps (left / right).
  static const chevronDown = AssetImage('assets/icons/chevron_down.png');
  static const chevronUp = AssetImage('assets/icons/chevron_up.png');
  static const chevronLeft = AssetImage('assets/icons/chevron_left.png');
  static const chevronRight = AssetImage('assets/icons/chevron_right.png');

  /// Backup format: JSON (Assetwave's curly braces, Flaticon).
  static const json = AssetImage('assets/icons/json.png');

  /// Backup format: Excel (moniruldislam's "Xls", Flaticon). Full-color
  /// artwork: draw with `Image`, not [ImageIcon] (tinting would flatten it).
  static const xls = AssetImage('assets/icons/xls.png');

  /// A backup's file name, to rename it (ekays.dsgn's title tag, Flaticon).
  static const titleTag = AssetImage('assets/icons/title_tag.png');

  /// Where backups are saved (kmg design's folder, Flaticon).
  static const folder = AssetImage('assets/icons/folder.png');

  /// About: email the developer (Hilmy Abiyyu A.'s headset, Flaticon).
  static const support = AssetImage('assets/icons/support.png');

  /// About: report a bug (Wiwin Winaldi's, Flaticon).
  static const bug = AssetImage('assets/icons/bug.png');

  /// About: the project on GitHub (riajulislam's, Flaticon).
  static const github = AssetImage('assets/icons/github.png');

  /// Something being worked out; turns while it is (wind's, Flaticon).
  static const loading = AssetImage('assets/icons/loading.png');
}
