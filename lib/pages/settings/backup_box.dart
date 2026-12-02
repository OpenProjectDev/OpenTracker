// lib/pages/settings/backup_box.dart
// Settings > Data, as OpenFinances's: Backup and Restore, each a full-width
// button. Backup opens upward into a box with its choices (the format, JSON
// or Excel, nothing chosen at first; the folder; the file's name) and Cancel above it; under them, "Allow Android to back up
// my data". A backup is always everything: no "expenses only"
// here, no dates, no trackers to pick. The work itself is in
// backup_section.dart.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/period.dart';
import '../../providers/settings_provider.dart';
import '../../shared/haptics.dart';
import '../../shared/ui/app_icons.dart';
import '../../shared/ui/app_notice.dart';
import '../../shared/ui/entry_fields.dart' show cancelButtonStyle;
import '../../shared/ui/fold_section.dart' show kSectionAnim;
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/keep_in_view.dart';
import '../../shared/ui/segmented_pills.dart';
import '../../shared/ui/square_chip.dart';
import '../../shared/ui/check_box.dart';
import '../../shared/ui/surfaces.dart';
import '../../shared/ui/tips.dart' show showTipBy;
import '../../shared/ui/uicons.g.dart' show kUIconsSolid;
import 'about_box.dart' show kSettingsChipRadius;
import 'backup_prefs.dart';
import 'backup_section.dart';
import '../../shared/ui/device_text_menu.dart';

/// The Data section's rows' height: Backup and Restore alike.
const double kDataRowHeight = 52;

/// Gap between rows of one group.
const double _kRowGap = 8;

/// The longest a backup's name can be (it stays on its chip's one line).
const int _kBackupNameMax = 24;

/// Backup and Restore, each a full-width button. Backup opens upward into a
/// box with the choices (which format: nothing chosen at first) and Cancel
/// above it; the button is grey until the format is chosen (tapping it then
/// pulses the format red, stopping once one is chosen), the theme color when
/// ready. Pressed: the box closes, the backup runs, and the button turns green (saved) or red,
/// fading back.
class BackupOptions extends StatefulWidget {
  const BackupOptions({super.key, this.onBackup, this.onRestore});

  /// [name]: the file's, without its extension (null: today's default).
  /// Null: [runBackup].
  final Future<bool> Function(bool excel, String? name)? onBackup;

  /// Null: [runRestore].
  final VoidCallback? onRestore;

  @override
  State<BackupOptions> createState() => _BackupOptionsState();
}

class _BackupOptionsState extends State<BackupOptions> with TickerProviderStateMixin {
  bool? _excel; // false = JSON, true = Excel
  String? _name; // the file's name, if renamed (this backup only)

  /// Bumped as the box opens and closes: the name row starts afresh (an
  /// unsaved edit in it is dropped).
  int _session = 0;
  bool? _result; // the last backup: saved or not, shown for a moment

  late final _formatPulse = _pulse();
  late final _open = AnimationController(vsync: this, duration: kSectionAnim)..addListener(_growing);
  late final _openCurve = CurvedAnimation(parent: _open, curve: Curves.easeInOutCubic);

  bool _isOpen = false; // the box (choices) is open

  /// Backups go straight into Download or the picked folder (Android 10+),
  /// so the box shows the folder row; else the system's save screen asks.
  bool _direct = false;

  @override
  void initState() {
    super.initState();
    BackupPrefs.instance.load();
    canSaveDirect().then((v) {
      if (mounted && v != _direct) setState(() => _direct = v);
    });
  }

  /// The box (the choices and the Backup button at its end): kept in view
  /// as it opens above the button, frame by frame, the button first.
  final _box = GlobalKey();

  /// The choices at their full height (they're laid out whole, shown in
  /// part), and how far open the box was at the last tick.
  final _choices = GlobalKey();
  double _lastT = 0;

  /// As the box opens, on each tick (before the frame is laid out): the
  /// page moves by what this frame will add, so the button lands in view on
  /// every frame, not a frame late.
  void _growing() {
    final t = _openCurve.value;
    final dt = t - _lastT;
    _lastT = t;
    if (_open.status != AnimationStatus.forward || dt <= 0) return;
    final c = _box.currentContext;
    final choices = _choices.currentContext?.findRenderObject() as RenderBox?;
    if (c == null || choices == null || !choices.hasSize) return;
    // The choices' share of their height, and the box's padding (8 a
    // side at full).
    keepInView(c, bottomFirst: true, grow: (choices.size.height + 16) * dt);
  }

  bool get _ready => _excel != null;

  AnimationController _pulse() => AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  /// Three pulses, unless the row gets its choice (which stops it).
  Future<void> _run(AnimationController c) async {
    try {
      for (var i = 0; i < 3; i++) {
        await c.forward(from: 0).orCancel;
        await c.reverse().orCancel;
      }
    } on TickerCanceled {
      // stopped by a choice
    }
  }

  void _stop(AnimationController c) {
    c.stop();
    c.value = 0;
  }

  void _close() {
    _stop(_formatPulse);
    _open.reverse();
    setState(() {
      _isOpen = false;
      _session++;
    });
  }

  Future<void> _press() async {
    if (!_isOpen) {
      // The last choices stay (asked once, as OpenFinances keeps them), the
      // name starts afresh.
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _excel = prefs.getBool(kBackupExcelPrefsKey);
        _name = null;
        _session++;
        _isOpen = true;
      });
      await _open.forward();
      return;
    }
    if (!_ready) {
      Haptics.alert(context);
      _run(_formatPulse);
      return;
    }
    final excel = _excel!;
    final name = _name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kBackupExcelPrefsKey, excel);
    if (!mounted) return;
    _close();
    final ok = await (widget.onBackup?.call(excel, name) ??
        runBackup(context, excel: excel, name: name));
    if (!mounted) return;
    setState(() => _result = ok);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) setState(() => _result = null);
  }

  @override
  void dispose() {
    _formatPulse.dispose();
    _openCurve.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w600);

    void pickFormat(bool excel) {
      _stop(_formatPulse);
      setState(() => _excel = excel);
    }

    // The Backup button: green/red for a moment after a backup, grey while
    // the box is open without its choice, else the theme color.
    final (Color bg, Color fg) = switch (_result) {
      true => (kSuccessGreen, Colors.white),
      false => (kStrongRed, Colors.white),
      _ when _isOpen && !_ready => (context.raisedBy(2), scheme.onSurfaceVariant.withValues(alpha: .6)),
      _ => (scheme.primary, context.textOnStrong),
    };

    Widget bigButton({
      Key? key,
      required Color bg,
      required Color fg,
      required String label,
      required VoidCallback onTap,
    }) =>
        Semantics(
          button: true,
          child: GestureDetector(
            key: key,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOut,
              constraints: const BoxConstraints(minHeight: kDataRowHeight),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(kSettingsChipRadius)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [Flexible(child: InkText(label, style: textStyle?.copyWith(color: fg)))],
              ),
            ),
          ),
        );

    final boxTone = context.raised;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The backup box: just the button when closed; open, a step above
        // the section, with the choices and Cancel above the button (it
        // opens upward: the button stays where it was tapped, at the end).
        AnimatedBuilder(
          key: _box,
          animation: _openCurve,
          builder: (context, child) {
            final t = _openCurve.value;
            return Container(
              padding: EdgeInsets.all(8 * t),
              decoration: BoxDecoration(
                color: boxTone.withValues(alpha: t),
                borderRadius: BorderRadius.circular(kSettingsChipRadius + 4 * t),
              ),
              child: child,
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizeTransition(
                sizeFactor: _openCurve,
                // Grows upward: the button stays at the bottom, under its choices.
                alignment: AlignmentDirectional.bottomCenter,
                child: FadeTransition(
                  key: _choices,
                  opacity: _openCurve,
                  // What's in the box sits a step above it.
                  child: SurfaceDepth(
                    depth: SurfaceDepth.of(context) + 1,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: _kRowGap),
                      child: Builder(
                        builder: (context) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // One of the two: one track (like every choice).
                            _FormatTrack(
                              attention: _formatPulse,
                              children: [
                                Expanded(
                                  child: _FormatChoice(
                                    key: const ValueKey('backup.json'),
                                    label: 'JSON',
                                    selected: _excel == false,
                                    onTap: () => pickFormat(false),
                                    icon: (size) => ImageIcon(AppIcons.json, size: size),
                                  ),
                                ),
                                const SizedBox(width: _FormatTrack.inset),
                                Expanded(
                                  child: _FormatChoice(
                                    key: const ValueKey('backup.excel'),
                                    label: 'Excel',
                                    selected: _excel == true,
                                    onTap: () => pickFormat(true),
                                    // Full-color artwork, not tinted.
                                    icon: (size) => Image(
                                      image: AppIcons.xls,
                                      width: size,
                                      height: size,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: _kRowGap),
                            if (_direct) ...[
                              const SizedBox(height: _kRowGap),
                              const _BackupFolderButton(),
                            ],
                            const SizedBox(height: _kRowGap),
                            _BackupNameChip(
                              key: ValueKey(_session),
                              name: _name,
                              onChanged: (n) => setState(() => _name = n),
                            ),
                            const SizedBox(height: _kRowGap),
                            OutlinedButton(
                              style: cancelButtonStyle(
                                OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                  side: BorderSide.none,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(kSettingsChipRadius),
                                  ),
                                ),
                              ),
                              onPressed: _close,
                              child: InkText(l.cancel),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              bigButton(key: const ValueKey('settings.backup'), bg: bg, fg: fg, label: l.backup, onTap: _press),
            ],
          ),
        ),
        const SizedBox(height: _kRowGap),
        bigButton(
          key: const ValueKey('settings.restore'),
          bg: scheme.primary,
          fg: context.textOnStrong,
          label: l.restore,
          onTap: widget.onRestore ?? () => runRestore(context),
        ),
        const SizedBox(height: _kRowGap),
        // Android's own backup, to Google only end to end encrypted; off by
        // default (OpenFinances's). AppBackupAgent.kt reads the pref.
        const AndroidBackupRow(),
        // Room for the keyboard while the backup's name is typed.
        const BackupKeyboardRoom(),
      ],
    );
  }
}

/// The JSON / Excel choice's track: one piece a step above the box (red
/// while [attention] pulses: "pick one here"), the two options inside it.
class _FormatTrack extends StatelessWidget {
  const _FormatTrack({required this.children, this.attention});
  final List<Widget> children;
  final Animation<double>? attention;

  /// From the track's edge to the options, and between them.
  static const double inset = 3;

  @override
  Widget build(BuildContext context) {
    final base = context.raised;
    Widget track(Color color) => Container(
          padding: const EdgeInsets.all(inset),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(kSettingsChipRadius)),
          child: Row(children: children),
        );
    final a = attention;
    return a == null
        ? track(base)
        : AnimatedBuilder(animation: a, builder: (_, _) => track(SegmentedPills.attentionColor(base, a)));
  }
}

/// One format in [_FormatTrack]: a large icon with its name under it, the
/// same padding on the sides, above and below; no fill of its own, tinted
/// when picked.
class _FormatChoice extends StatelessWidget {
  const _FormatChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget Function(double size) icon;

  /// OpenFinances's old fixed padding; the icon is 15% smaller than the
  /// space it left.
  static const double _basePad = 24;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The track sits a step above the box: its picked option is tinted
    // against the track's tone.
    final color = selected ? SegmentedPills.selectedColor(scheme, context.raised) : Colors.transparent;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(kSettingsChipRadius - _FormatTrack.inset),
          ),
          child: LayoutBuilder(
            builder: (context, c) {
              // One padding on the sides, the top and under the label; half
              // of it between the icon and the label.
              final size = (c.maxWidth - 2 * _basePad) * .85;
              final pad = (c.maxWidth - size) / 2;
              return Padding(
                padding: EdgeInsets.all(pad),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconTheme.merge(
                      data: IconThemeData(color: scheme.onSurface),
                      child: SizedBox.square(dimension: size, child: icon(size)),
                    ),
                    SizedBox(height: pad / 2),
                    InkText(
                      label,
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: scheme.onSurface),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The marks of the folder and name rows (kmg design's folder and
/// ekays.dsgn's title tag, as OpenFinances draws them): both PNGs are
/// trimmed to their drawing, which fills the width and 81% of the height in
/// each, so one size draws them alike.
const double _kMarkSize = 21;

/// Both rows from the start: a slot as wide as the marks, so the marks and
/// the texts after them line up.
const double _kMarkInset = 14, _kMarkSlot = _kMarkSize, _kMarkGap = 12;

/// The red mark at the end of the folder and name rows when they aren't the
/// default: back to it (KP Arts' undo).
class _ResetMark extends StatelessWidget {
  const _ResetMark(this.tooltip, this.onTap);
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: tooltip,
        child: IconButton(
          style: IconButton.styleFrom(overlayColor: Colors.transparent),
          onPressed: onTap,
          icon: const ImageIcon(AppIcons.undo, size: 17, color: kStrongRed),
        ),
      );
}

/// The box's folder row: where the backup will be saved, as a path. A tap
/// picks another folder (remembered); its red reset mark, shown for a
/// picked one, goes back to Download, the default.
class _BackupFolderButton extends StatelessWidget {
  const _BackupFolderButton();

  Future<void> _pick(BuildContext context) async {
    final notice = AppNotice.of(context);
    final l = AppLocalizations.of(context)!;
    try {
      final old = BackupPrefs.instance.folder;
      final uri = await pickBackupFolder(orThrow: true);
      if (uri == null) return;
      if (old != null && old != uri) await releaseBackupFolder(old);
    } catch (e) {
      notice.show(l.backupError(e.toString()), kind: NoticeKind.failure);
    }
  }

  Future<void> _reset() async {
    final old = BackupPrefs.instance.folder;
    await BackupPrefs.instance.setFolder(null, null);
    if (old != null) await releaseBackupFolder(old);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: BackupPrefs.instance,
      builder: (context, _) {
        final place = BackupPrefs.instance;
        final custom = place.folder != null;
        // A path reads left to right, in both languages; the folder only
        // (the file's name has its own chip under it).
        return GestureDetector(
          key: const ValueKey('backup.folder'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _pick(context),
          child: Container(
            decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(kSettingsChipRadius)),
            child: Directionality(
              textDirection: TextDirection.ltr,
              // At least as tall as the name row; a long path takes more
              // lines (never cut).
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    const SizedBox(width: _kMarkInset),
                    SizedBox(
                      width: _kMarkSlot,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ImageIcon(AppIcons.folder, size: _kMarkSize, color: scheme.onSurfaceVariant),
                      ),
                    ),
                    const SizedBox(width: _kMarkGap),
                    // The whole path; it breaks after a "\" when it must.
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: InkText(
                          backupFolderPath(place.folder, place.folderName).replaceAll(r'\', '\\\u200B'),
                          textDirection: TextDirection.ltr,
                          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurface,
                              ),
                        ),
                      ),
                    ),
                    if (custom)
                      _ResetMark(l.backupFolderReset, _reset)
                    else
                      const SizedBox(width: _kMarkInset),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "Allow Android to back up my data": a chip as tall as Backup and
/// Restore, its checkbox at the start, and an info square after it whose tap
/// shows on the tips' card that the data stays encrypted and comes back on
/// a new phone (OpenFinances's row).
class AndroidBackupRow extends StatelessWidget {
  const AndroidBackupRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600);
    return ListenableBuilder(
      listenable: BackupPrefs.instance,
      builder: (context, _) {
        final on = BackupPrefs.instance.androidBackup;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Semantics(
                  checked: on,
                  child: GestureDetector(
                    key: const ValueKey('settings.androidBackup'),
                    onTap: () => BackupPrefs.instance.setAndroidBackup(!on),
                    child: Container(
                      // Taller only if the words need a second line.
                      constraints: const BoxConstraints(minHeight: kDataRowHeight),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: context.raised,
                        borderRadius: BorderRadius.circular(kSettingsChipRadius),
                      ),
                      child: Row(
                        children: [
                          CheckBoxMark(
                            on: on,
                            color: scheme.primary,
                            checkColor: context.textOnStrong,
                            outline: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: InkText(l.androidBackup, style: style)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: _kRowGap),
              SizedBox(
                width: kDataRowHeight,
                child: Builder(
                  builder: (square) => SquareChip(
                    key: const ValueKey('settings.androidBackupInfo'),
                    tooltip: l.androidBackupAbout,
                    onTap: () => showTipBy(square, l.androidBackupInfo),
                    child: Icon(kUIconsSolid['info'], color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// While the backup's name is being typed: the page makes room for the
/// keyboard ([BackupKeyboardRoom]; pages don't resize for it).
final _nameEditing = ValueNotifier<bool>(false);

/// Under Backup and Restore: as tall as the keyboard while the
/// backup's name is typed, so the field can scroll above it (as
/// OpenFinances's page end does); nothing otherwise.
class BackupKeyboardRoom extends StatelessWidget {
  const BackupKeyboardRoom({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: _nameEditing,
        builder: (context, on, _) => SizedBox(height: on ? MediaQuery.viewInsetsOf(context).bottom : 0),
      );
}

/// The backup box's name row: the file's name (without its extension: the
/// format may not be chosen yet), by default today's
/// (OpenTracker-14050814). A tap turns it into an empty field with save
/// (green) and cancel (red) marks. Saved, the name is this backup's; empty,
/// the default (as its red reset mark does). Leaving it any other way
/// (cancel, the box's Cancel, the box or its section closing) drops what
/// was typed.
class _BackupNameChip extends StatefulWidget {
  const _BackupNameChip({super.key, required this.name, required this.onChanged});

  /// The name chosen; null: the default.
  final String? name;
  final ValueChanged<String?> onChanged;

  @override
  State<_BackupNameChip> createState() => _BackupNameChipState();
}

class _BackupNameChipState extends State<_BackupNameChip> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  bool _editing = false;

  @override
  void dispose() {
    if (_editing) _nameEditing.value = false;
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _edit() {
    _field.clear();
    _nameEditing.value = true;
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing) _focus.requestFocus();
    });
  }

  void _cancel() {
    _focus.unfocus();
    _nameEditing.value = false;
    setState(() => _editing = false);
  }

  /// What can't be in a file's name goes; nothing left: the default.
  void _save() {
    final name = _field.text.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '').trim();
    _focus.unfocus();
    _nameEditing.value = false;
    setState(() => _editing = false);
    widget.onChanged(name.isEmpty ? null : name);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final calendar = context.select<SettingsProvider, AppCalendar>((s) => s.calendar);
    final stem = backupStem(DateTime.now(), calendar);
    final shown = widget.name ?? stem;
    final style = Theme.of(context).textTheme.bodyMedium!.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        );
    Widget mark(AssetImage image, double size, String tip, VoidCallback onTap, {Color? color}) => Semantics(
          button: true,
          label: tip,
          child: IconButton(
            onPressed: onTap,
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(overlayColor: Colors.transparent),
            icon: ImageIcon(image, size: size, color: color ?? scheme.onSurfaceVariant),
          ),
        );
    // The whole chip renames; while editing, the field and its marks take
    // the taps.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _editing ? null : _edit,
      child: Container(
        decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(kSettingsChipRadius)),
        // A file's name reads left to right, in both languages.
        child: Directionality(
          textDirection: TextDirection.ltr,
          // At least 48 tall; a long name takes more lines (never cut).
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                const SizedBox(width: _kMarkInset),
                // The mark's slot.
                SizedBox(
                  width: _kMarkSlot,
                  child: _editing
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: ImageIcon(AppIcons.titleTag, size: _kMarkSize, color: scheme.onSurfaceVariant),
                        ),
                ),
                const SizedBox(width: _kMarkGap),
                Expanded(
                  child: _editing
                      // Empty, the default's name faint in it.
                      ? ListenableBuilder(
                          listenable: _field,
                          // Empty, the default's name faint in it, where
                          // the text starts (the field stays first, so it
                          // keeps its focus as the placeholder comes and
                          // goes).
                          builder: (context, _) => Stack(
                            alignment: AlignmentDirectional.centerStart,
                            children: [
                              TextField(
                                contextMenuBuilder: deviceTextMenu,
                                key: const ValueKey('backup.nameField'),
                                controller: _field,
                                focusNode: _focus,
                                textInputAction: TextInputAction.done,
                                // Short enough to stay on the chip's one
                                // line; no counter.
                                maxLength: _kBackupNameMax,
                                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                                // Kept above the keyboard as it rises (the
                                // section grows by it: [BackupKeyboardRoom]).
                                scrollPadding: EdgeInsets.fromLTRB(
                                  20,
                                  20,
                                  20,
                                  MediaQuery.viewInsetsOf(context).bottom + 24,
                                ),
                                style: style,
                                onSubmitted: (_) => _save(),
                                decoration: const InputDecoration(
                                  isCollapsed: true,
                                  filled: false,
                                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                ),
                              ),
                              if (_field.text.isEmpty)
                                IgnorePointer(
                                  child: InkText(
                                    stem,
                                    maxLines: 1,
                                    style: style.copyWith(color: scheme.onSurfaceVariant.withValues(alpha: .45)),
                                  ),
                                ),
                            ],
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: InkText(shown, style: style),
                        ),
                ),
                if (_editing) ...[
                  mark(AppIcons.check, 18, l.save, _save, color: kSuccessGreen),
                  mark(AppIcons.close, 13, l.cancel, _cancel, color: kStrongRed),
                  const SizedBox(width: 4),
                ] else if (widget.name != null)
                  _ResetMark(l.backupNameReset, () => widget.onChanged(null))
                else
                  const SizedBox(width: _kMarkInset),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
