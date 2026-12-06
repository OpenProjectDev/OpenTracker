// Create or edit a tracker: a sheet in three tabs (developer, 2026-11-08),
// after OpenFinances's add/edit sheets. General: the title, color and icon,
// whether entries record the day or the day and time, and a description
// (every entry takes a note: no switch for it, developer 2026-11-10).
// Modules: what each entry records, each module a folding section titled
// by its type, added in steps (Add, then its type). Targets: "In a time
// span" off by default; on, the span (a number of days, weeks or months),
// fixed or rolling, and one entry or several per span; then each module's
// goal, under its title: off, per entry or per span (per span needs a time
// span), and its bounds. [Cancel | Save] always show under the scrolling
// rows, Save grey until there is a title and a module; Delete in General
// when editing. The word "schedule" isn't shown (developer, 2026-11-08).
//
// No explanation lines anywhere, and text never shrinks or loses its end:
// a shorter label, else a second line (developer, 2026-11-08). A step
// opened (the module types, a new choice's field) goes back to its first
// step on a tap anywhere else, and so does an open description.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/module.dart';
import '../../models/numeric_aggregation.dart';
import '../../models/schedule.dart';
import '../../models/tracker.dart';
import '../../providers/trackers_provider.dart';
import '../../shared/haptics.dart';
import '../../shared/ui/app_icons.dart';
import '../../shared/ui/app_notice.dart';
import '../../shared/ui/color_picker_page.dart';
import '../../shared/ui/day_wheel.dart';
import '../../shared/ui/dual_cut_chip.dart';
import '../../shared/ui/entry_fields.dart';
import '../../shared/ui/fold_section.dart';
import '../../shared/ui/icon_picker_page.dart';
import '../../shared/ui/hold_sort.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/justified_chips.dart' show inkTextWidth;
import '../../shared/ui/pills_cut_chip.dart';
import '../../shared/ui/check_cut_chip.dart';
import '../../shared/ui/segmented_pills.dart';
import '../../shared/ui/split_chip.dart';
import '../../shared/ui/surfaces.dart';
import '../../shared/ui/swipe_row.dart';
import '../../shared/ui/tinted_dropdown.dart';
import 'entry_row.dart' show trackerNameFits;
import 'sheet_parts.dart';
import 'tracker_text.dart';
import '../../shared/ui/device_text_menu.dart';
import '../../shared/keyboard_keeper.dart';

/// The default color of a new tracker: the brand blue.
const int _kDefaultColor = 0xFF2196F3;

/// How long a scroll to something new takes.
const Duration _kScroll = Duration(milliseconds: 250);

/// Opens the editor: [existing] to edit a tracker, else a new one, blank or
/// starting from [template] (nothing is created until Save).
Future<void> showTrackerEditor(BuildContext context, {Tracker? existing, Tracker? template}) =>
    showTrackerSheet<void>(context, EditTrackerPage(existing: existing, template: template), pinned: true);

/// Whether a module's goal is off, or judged per entry or per span.
enum _GoalMode { off, perEntry, perSpan }

/// One option of a Choice module while it's being edited.
class _OptionDraft {
  _OptionDraft(ChoiceOption o, this.depth)
      : original = o.label,
        label = TextEditingController(text: o.label),
        weight = TextEditingController(text: o.weight == null ? '' : exactNumber(o.weight!)),
        modules = [for (final m in o.modules) _ModuleDraft(m, depth: depth + 1)];

  /// Its words as it was opened ('' for a new option): entries that picked it
  /// are changed to its new words when it is renamed.
  final String original;

  /// The depth of the Choice it belongs to (0: the tracker's own).
  final int depth;

  /// The modules it holds, asked once it's picked (developer, 2026-11-13).
  final List<_ModuleDraft> modules;

  /// Its Add chip shows the module types.
  bool adding = false;

  /// It may hold modules: they'd be no deeper than [kMaxModuleDepth].
  bool get canHold => depth + 1 <= kMaxModuleDepth;

  final TextEditingController label;
  final TextEditingController weight;

  /// Its text's focus: a new option's field takes it at once.
  final FocusNode focus = FocusNode();

  void dispose() {
    label.dispose();
    weight.dispose();
    focus.dispose();
    for (final m in modules) {
      m.dispose();
    }
  }

  ChoiceOption? toOption() {
    final l = label.text.trim();
    return l.isEmpty
        ? null
        : ChoiceOption(l, weight: parseNumber(weight.text), modules: [for (final m in modules) m.toDef()]);
  }
}

/// One module while it's being edited.
class _ModuleDraft {
  _ModuleDraft(ModuleDef m, {bool fresh = false, this.depth = 0})
      : id = m.id,
        isNew = fresh,
        type = m.type,
        // A module saved untitled (or, before, with its type's name) shows an
        // empty title: its type is its section's title already.
        name = TextEditingController(text: isUntitled(m) ? '' : m.name),
        unit = TextEditingController(text: m.unit),
        goalUnit = m.goalUnit,
        // A Yes/No or Flag amount is a count: only a span can hold a goal on
        // it (developer, 2026-11-14: "min and max per entry makes no sense").
        goalMode = !m.hasGoal
            ? _GoalMode.off
            : m.goalBasis == GoalBasis.perSpan
                ? _GoalMode.perSpan
                : (m.type == ModuleType.yesNo || m.type == ModuleType.flag)
                    ? _GoalMode.off
                    : _GoalMode.perEntry,
        minValue = m.goalMin,
        maxValue = m.goalMax,
        goalMin = TextEditingController(text: m.goalMin == null ? '' : exactNumber(m.goalMin!)),
        goalMax = TextEditingController(text: m.goalMax == null ? '' : exactNumber(m.goalMax!)),
        description = TextEditingController(text: m.description),
        noteEnabled = m.noteEnabled,
        target = m.target,
        decimals = m.decimals,
        // A new Choice starts with two empty options: it needs at least two.
        options = [
          for (final c in m.choices) _OptionDraft(c, depth),
          if (fresh && m.type == ModuleType.choice) ...[
            _OptionDraft(const ChoiceOption(''), depth),
            _OptionDraft(const ChoiceOption(''), depth),
          ],
        ],
        multiSelect = m.multiSelect,
        aggregation = m.aggregation,
        wholeOnEndDay = m.wholeOnEndDay,
        separate = m.separate,
        primary = m.primary;

  final String id;
  final ModuleType type;

  /// 0: the tracker's own; 1 and 2: held by an option.
  final int depth;

  /// Added in this editor (a held one starts open, to be named).
  final bool isNew;
  final TextEditingController name;
  final TextEditingController unit;
  /// Duration: its own format, null for the app's default.
  GoalUnit? goalUnit;
  _GoalMode goalMode;

  /// Yes/No and Duration: the bounds, from their wheels (hours, for a
  /// Duration). Number and Choice type theirs in [goalMin] and [goalMax].
  double? minValue;
  double? maxValue;
  final TextEditingController goalMin;
  final TextEditingController goalMax;
  final TextEditingController description;

  /// The description's box is open (else it's its chip).
  bool descriptionOpen = false;

  bool noteEnabled;
  bool? target;
  int decimals;
  final List<_OptionDraft> options;

  /// Adds to [out], by module id, each option of this Choice (and of the
  /// Choices its options hold) now worded differently than when opened:
  /// its old words to its new.
  void collectRenames(Map<String, Map<String, String>> out) {
    if (type != ModuleType.choice) return;
    for (final o in options) {
      final now = o.label.text.trim();
      if (o.original.isNotEmpty && now.isNotEmpty && now != o.original) (out[id] ??= {})[o.original] = now;
      for (final m in o.modules) {
        m.collectRenames(out);
      }
    }
  }
  bool multiSelect;
  NumericAggregation aggregation;
  bool wholeOnEndDay;

  /// Duration: not the entry's own start and end ([ModuleDef.separate]).
  /// Set when it's added, never changed: it says where its data is.
  final bool separate;

  /// The tracker's primary module (one at most: marking one unmarks the
  /// others).
  bool primary;

  /// Its bounds come from a wheel (a count, or a length), not typed.
  bool get wheelGoal => type == ModuleType.yesNo || type == ModuleType.duration || type == ModuleType.flag;

  /// Its amount is a count of entries (a Yes/No's target answers, a Flag's
  /// entries).
  bool get countGoal => type == ModuleType.yesNo || type == ModuleType.flag;

  /// Some option has a score: its picks add up to an amount. Without one, a
  /// Choice's amount is only whether it picked something.
  bool get scored => options.any((o) => o.weight.text.trim().isNotEmpty && parseNumber(o.weight.text) != null);

  /// A goal judged on each entry says something only when an entry's amount
  /// can vary: a Number, a Duration, a scored Choice. A Yes/No's, a Flag's
  /// and an unscored Choice's is 1 or 0.
  bool get perEntryAllowed => switch (type) {
        ModuleType.yesNo || ModuleType.flag => false,
        ModuleType.choice => scored,
        _ => true,
      };

  /// The goal as it will be saved: per entry falls to off where it means
  /// nothing.
  _GoalMode get mode => goalMode == _GoalMode.perEntry && !perEntryAllowed ? _GoalMode.off : goalMode;

  /// Both bounds are set and the least is above the most.
  bool get goalConflict {
    if (mode == _GoalMode.off) return false;
    final lo = wheelGoal ? minValue : parseNumber(goalMin.text);
    final hi = wheelGoal ? maxValue : parseNumber(goalMax.text);
    return lo != null && hi != null && lo > hi;
  }

  /// A typed bound holds something that isn't a number.
  bool get goalUnreadable =>
      mode != _GoalMode.off &&
      !wheelGoal &&
      [goalMin, goalMax].any((c) => c.text.trim().isNotEmpty && parseNumber(c.text) == null);

  /// Shown red until it's typed again.
  bool goalError = false;

  void dispose() {
    for (final c in [name, unit, goalMin, goalMax, description]) {
      c.dispose();
    }
    for (final o in options) {
      o.dispose();
    }
  }

  /// A module left untitled is saved with no name: wherever it needs one, it
  /// shows its type's, in the app's language ([moduleName]).
  ModuleDef toDef() {
    final on = mode != _GoalMode.off;
    return ModuleDef(
      id: id,
      name: name.text.trim(),
      type: type,
      noteEnabled: noteEnabled,
      description: description.text.trim(),
      goalMin: !on ? null : (wheelGoal ? minValue : parseNumber(goalMin.text)),
      goalMax: !on ? null : (wheelGoal ? maxValue : parseNumber(goalMax.text)),
      goalBasis: mode == _GoalMode.perSpan ? GoalBasis.perSpan : GoalBasis.perEntry,
      target: type == ModuleType.yesNo ? target : null,
      decimals: type == ModuleType.number ? decimals : 0,
      unit: type == ModuleType.number ? unit.text.trim() : '',
      choices: type == ModuleType.choice ? [for (final o in options) ?o.toOption()] : const [],
      multiSelect: type == ModuleType.choice && multiSelect,
      aggregation: aggregation,
      wholeOnEndDay: type == ModuleType.duration && wholeOnEndDay,
      goalUnit: type == ModuleType.duration ? goalUnit : null,
      primary: primary,
      separate: type == ModuleType.duration && separate,
    );
  }
}

enum _Tab { general, modules, targets }

/// The editor's content (in the sheet [showTrackerEditor] opens).
class EditTrackerPage extends StatefulWidget {
  const EditTrackerPage({super.key, this.existing, this.template});

  final Tracker? existing;

  /// A new tracker starting from this draft (a premade template); ignored
  /// when [existing] is set.
  final Tracker? template;

  @override
  State<EditTrackerPage> createState() => _EditTrackerPageState();
}

class _EditTrackerPageState extends State<EditTrackerPage> with SingleTickerProviderStateMixin {
  final _uuid = const Uuid();
  _Tab _tab = _Tab.general;
  late final TextEditingController _name;
  final _nameFocus = FocusNode();
  late int _colorValue;
  String? _icon;
  late bool _withTime;
  late final TextEditingController _description;
  bool _descriptionOpen = false;
  late final List<_ModuleDraft> _modules;
  TrackerSchedule? _schedule;
  /// The span's length, in its unit, from its wheel.
  late int _spanLength;
  bool _nameError = false;

  /// The Add chip pulsing red: Save tapped with no module (three pulses, as
  /// OpenFinances points at a row; developer, 2026-11-13: not red for good).
  late final _addPulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  /// The module types show in place of the Add chip.
  bool _adding = false;

  /// A module was just added: the Add chip under it fades in.
  bool _justAdded = false;

  /// The Add chip (or the type chips), brought into view under a new module.
  final _addKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final t = widget.existing ?? widget.template;
    _name = TextEditingController(text: t?.name ?? '');
    _colorValue = t?.colorValue ?? _kDefaultColor;
    _icon = t?.icon ?? kDefaultTrackerIcon;
    _withTime = t?.withTime ?? false;
    _description = TextEditingController(text: t?.description ?? '');
    _modules = [for (final m in t?.modules ?? const <ModuleDef>[]) _ModuleDraft(m)];
    // One primary, always: a tracker saved before marking gets the one its
    // number already followed.
    final primary = t?.primary?.id;
    if (_modules.isNotEmpty && !_modules.any((m) => m.primary)) {
      (_modules.where((m) => m.id == primary).firstOrNull ?? _modules.first).primary = true;
    }
    // The first editor's custom N-day spans show as that many days, and
    // stay custom (anchored to the tracker's creation) until the unit is
    // changed.
    final s = t?.schedule;
    _schedule = s;
    _spanLength = (s?.length ?? 1).clamp(1, kMaxSpanLength);
    _name.addListener(_rebuild);
    // A blank one starts with the keyboard on its name; a template is read
    // first.
    if (t == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nameFocus.requestFocus();
      });
    }
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    _description.dispose();
    _addPulse.dispose();
    for (final m in _modules) {
      m.dispose();
    }
    super.dispose();
  }

  bool get _flagged => _modules.any((m) => m.type == ModuleType.flag);
  bool get _ready => _name.text.trim().isNotEmpty && _modules.isNotEmpty;

  void _addModule(ModuleType type) {
    Haptics.tap(context);
    _addPulse
      ..stop()
      ..value = 0;
    setState(() {
      _adding = false;
      _justAdded = true;
      // The first module is the primary (developer, 2026-11-13).
      // A Duration counts on the day it ends by default (developer, 2026-11-14).
      // A second Duration (or one added where the entry's own was removed,
      // whose times the entries still hold) keeps its own.
      final old = widget.existing;
      // Saved earlier without it too: an entry with an end still holds them.
      final held = old != null &&
          context.read<TrackersProvider>().entriesFor(old.id).any((e) => e.endedAt != null || e.running);
      final separate = type == ModuleType.duration &&
          (old?.durationModule != null || held || _modules.any((m) => m.type == ModuleType.duration && !m.separate));
      _modules.add(_ModuleDraft(
          ModuleDef(
              id: _uuid.v4(),
              name: '',
              type: type,
              primary: _modules.isEmpty,
              wholeOnEndDay: type == ModuleType.duration,
              separate: separate),
          fresh: true));
    });
    // Down to the new module and the Add chip under it.
    _showAfterFrame(_addKey);
  }

  /// Scrolls [key]'s box into view once it's laid out (its end, when it's
  /// below what shows).
  void _showAfterFrame(GlobalKey key) => WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = key.currentContext;
        if (c == null || !c.mounted) return;
        Scrollable.ensureVisible(
          c,
          duration: _kScroll,
          curve: Curves.easeOut,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });

  void _removeModule(_ModuleDraft m) => setState(() {
        _modules.remove(m);
        m.dispose();
        // Never without a primary: the first left takes it.
        if (m.primary && _modules.isNotEmpty) _modules.first.primary = true;
      });

  /// Three red pulses on the Add chip, unless a module is added meanwhile.
  Future<void> _pointAtAdd() async {
    try {
      for (var i = 0; i < 3 && _modules.isEmpty; i++) {
        await _addPulse.forward(from: 0).orCancel;
        await _addPulse.reverse().orCancel;
      }
    } on TickerCanceled {
      // Added, or the sheet closed.
    }
  }

  /// OpenFinances's color picker, as its categories use it: the tracker's
  /// icon on each color, and the other trackers in a row as they look.
  Future<void> _pickColor() async {
    final others = [
      for (final t in context.read<TrackersProvider>().trackers)
        if (t.id != widget.existing?.id) t,
    ];
    final picked = await Navigator.of(context).push<Color>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ColorPickerPage(
          initial: Color(_colorValue),
          mark: (ink, size) => TrackerIcon(_icon, color: ink, size: size),
          // Each icon once, however many trackers wear it.
          others: [
            for (final t in {for (final t in others) t.iconName: t}.values)
              ColorPickerCategory(Color(t.colorValue), (ink, size) => TrackerIcon(t.iconName, color: ink, size: size)),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _colorValue = picked.toARGB32());
  }

  Future<void> _pickIcon() async {
    final picked = await showIconPicker(context, initial: _icon);
    if (picked != null && mounted) setState(() => _icon = picked);
  }

  int get _length => _spanLength;

  /// The schedule as the tab shows it, with its typed length.
  TrackerSchedule? get _scheduleNow => _schedule?.copyWith(length: _length);

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _modules.isEmpty) {
      setState(() {
        _nameError = name.isEmpty;
        // To the tab with what's missing.
        _tab = name.isEmpty ? _Tab.general : _Tab.modules;
      });
      Haptics.alert(context);
      if (name.isEmpty) {
        _nameFocus.requestFocus();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _pointAtAdd();
        });
      }
      return;
    }
    // A typed bound that isn't a number: to it, rather than saving no goal.
    final unreadable = _modules.where((m) => m.goalUnreadable).toList();
    if (unreadable.isNotEmpty) {
      setState(() {
        for (final m in unreadable) {
          m.goalError = true;
        }
        _tab = _Tab.targets;
      });
      Haptics.alert(context);
      return;
    }
    // A least above its most: to the Targets tab, saying so.
    if (_modules.any((m) => m.goalConflict)) {
      setState(() => _tab = _Tab.targets);
      Haptics.alert(context);
      AppNotice.of(context).show(AppLocalizations.of(context)!.goalBoundsConflict, kind: NoticeKind.failure);
      return;
    }
    final defs = [for (final m in _modules) m.toDef()];
    final description = _description.text.trim();
    final provider = context.read<TrackersProvider>();
    final base = widget.existing;
    if (base == null) {
      await provider.createTracker(
        name: name,
        colorValue: _colorValue,
        icon: _icon,
        withTime: _withTime,
        description: description,
        modules: defs,
        schedule: _scheduleNow,
      );
    } else {
      // An option renamed changes in every entry that picked it.
      final renamed = <String, Map<String, String>>{};
      for (final m in _modules) {
        m.collectRenames(renamed);
      }
      await provider.saveTracker(
        base.copyWith(
          name: name,
          colorValue: _colorValue,
          icon: _icon,
          clearIcon: _icon == null,
          withTime: _withTime,
          description: description,
          modules: defs,
          schedule: _scheduleNow,
          clearSchedule: _schedule == null,
        ),
        renamed: renamed,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final l = AppLocalizations.of(context)!;
    final t = widget.existing!;
    final ok = await confirmDeleteSheet(context, title: l.deleteTracker, message: l.deleteTrackerMessage(t.name));
    if (!ok || !mounted) return;
    final navigator = Navigator.of(context);
    await context.read<TrackersProvider>().deleteTracker(t.id);
    // Its own page is gone too.
    navigator.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return PinnedActionsSheet(
      actions: SheetActions(saveKey: const ValueKey('saveTracker'), saveLabel: l.save, ready: _ready, onSave: _save),
      // Delete belongs with Cancel and Save: one section of buttons.
      above: widget.existing == null || _tab != _Tab.general
          ? null
          : OutlinedButton.icon(
              key: const ValueKey('deleteTracker'),
              icon: const ImageIcon(AppIcons.trash, size: 18),
              style: OutlinedButton.styleFrom(
                overlayColor: Colors.transparent,
                minimumSize: const Size.fromHeight(kSheetButtonHeight),
                foregroundColor: Colors.white,
                backgroundColor: kStrongRed,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _delete,
              label: InkText(l.delete),
            ),
      children: [
        SegmentedPills<_Tab>(
          key: const ValueKey('editorTabs'),
          radius: 12,
          options: {_Tab.general: l.tabGeneral, _Tab.modules: l.sectionModules, _Tab.targets: l.tabTargets},
          selected: _tab,
          onChanged: (t) => setState(() {
            _tab = t;
            _justAdded = false;
            _adding = false;
          }),
        ),
        const SizedBox(height: kSheetSectionGap),
        ...switch (_tab) {
          _Tab.general => _general(l),
          _Tab.modules => _modulesTab(),
          _Tab.targets => _targetsTab(l),
        },
      ],
    );
  }

  /// The title, the color and icon squares beside it, the day or the day
  /// and time, and the description chip with its field while it's on.
  List<Widget> _general(AppLocalizations l) {
    final scheme = Theme.of(context).colorScheme;
    final color = Color(_colorValue);
    Widget square(String label, String key, VoidCallback onTap, Widget child) => Semantics(
          button: true,
          label: label,
          child: GestureDetector(
            key: ValueKey(key),
            onTap: onTap,
            child: Container(
              width: kSheetButtonHeight,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
              child: child,
            ),
          ),
        );
    return [
      SizedBox(
        height: kSheetButtonHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: InkField(
                controller: _name,
                hint: l.trackerName,
                builder: (shown) => TextField(
                  contextMenuBuilder: deviceTextMenu,
                  key: const ValueKey('trackerName'),
                  controller: _name,
                  focusNode: _nameFocus,
                  textCapitalization: TextCapitalization.sentences,
                  // As long as fits beside the widest date and time on this
                  // screen (developer, 2026-11-18).
                  inputFormatters: [_NameFits(context)],
                  onChanged: (_) {
                    if (_nameError) setState(() => _nameError = false);
                  },
                  decoration: entryFieldDecoration(
                    context,
                    shown: shown,
                    error: _nameError,
                    suffixIcon: ClearWhenFilled(controller: _name, onClear: _name.clear),
                  ),
                ),
              ),
            ),
            const SizedBox(width: kSheetRowGap),
            // The palette in the tracker's color, as Settings' theme color.
            square(l.color, 'trackerColor', _pickColor, ImageIcon(AppIcons.palette, color: color)),
            const SizedBox(width: kSheetRowGap),
            square(l.icon, 'trackerIcon', _pickIcon, TrackerIcon(_icon, size: 24, color: color)),
          ],
        ),
      ),
      const SizedBox(height: kSheetRowGap),
      // What an entry records: its day, or its day and time (hour and
      // minute). One chip naming the one in use, a tap the other
      // (developer, 2026-11-13).
      _FlipChip(
        key: const ValueKey('withTime'),
        labels: (l.recordDay, l.recordDayTime),
        value: _withTime,
        onChanged: (v) => setState(() => _withTime = v),
      ),
      const SizedBox(height: kSheetRowGap),
      _DescriptionBox(
        controller: _description,
        open: _descriptionOpen,
        chipKey: 'trackerDescriptionChip',
        fieldKey: 'trackerDescription',
        onOpen: () => setState(() => _descriptionOpen = true),
        onClose: () => setState(() => _descriptionOpen = false),
      ),
    ];
  }

  List<Widget> _modulesTab() => [
        // Held by its type's band and moved to sort (developer, 2026-11-13).
        if (_modules.isNotEmpty) ...[
          HoldSortList(
            key: const ValueKey('moduleList'),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            holdWhole: false,
            gap: kSheetRowGap,
            itemCount: _modules.length,
            keyOf: (i) => ValueKey(_modules[i].id),
            onReorder: (from, to) => setState(() => _modules.insert(to, _modules.removeAt(from))),
            itemBuilder: (context, i) {
              final m = _modules[i];
              return _ModuleTile(
                draft: m,
                onChanged: _rebuild,
                onRemove: () => _removeModule(m),
                // One primary, always: marking one unmarks the rest; the
                // primary itself stays (developer, 2026-11-13).
                onPrimary: () {
                  if (m.primary) return;
                  setState(() {
                    for (final d in _modules) {
                      d.primary = false;
                    }
                    m.primary = true;
                  });
                },
              );
            },
          ),
          const SizedBox(height: kSheetRowGap),
        ],
        KeyedSubtree(
          key: _addKey,
          child: _AddModule(
            adding: _adding,
            fadeIn: _justAdded,
            // Keyed by the count, so the chip under a new module fades in anew.
            addKey: ValueKey('addChip_${_modules.length}'),
            flagged: _flagged,
            attention: _addPulse,
            onOpen: () {
              Haptics.tap(context);
              setState(() => _adding = true);
              _showAfterFrame(_addKey);
            },
            onClose: () => setState(() => _adding = false),
            onAdd: _addModule,
          ),
        ),
      ];

  List<Widget> _targetsTab(AppLocalizations l) {
    final s = _schedule;
    final n = _length;
    return [
      // As tall as a section's title band (developer, 2026-11-10).
      _SwitchChip(
        key: const ValueKey('scheduleOn'),
        label: l.onSchedule,
        on: s != null,
        check: true,
        height: kSectionTitleHeight,
        onTap: () => setState(() => _schedule = s == null ? const TrackerSchedule() : null),
      ),
      if (s != null) ...[
        const SizedBox(height: kSheetRowGap),
        // How many: a wheel at the row's start, then days, weeks or months.
        // (A fixed height: the wheel can't be measured ahead of layout.)
        SizedBox(
          height: kSheetButtonHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LengthWheel(value: _spanLength, onChanged: (v) => setState(() => _spanLength = v)),
              const SizedBox(width: kSheetRowGap),
              Expanded(
                child: SegmentedPills<PeriodUnit>(
                  key: const ValueKey('spanUnit'),
                  radius: 12,
                  verticalPadding: 15,
                  options: {
                    PeriodUnit.day: l.spanDays(n),
                    PeriodUnit.week: l.spanWeeks(n),
                    PeriodUnit.month: l.spanMonths(n),
                  },
                  selected: s.unit == PeriodUnit.custom ? PeriodUnit.day : s.unit,
                  onChanged: (u) => setState(() => _schedule = s.copyWith(unit: u)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: kSheetRowGap),
        SegmentedPills<PeriodBasis>(
          key: const ValueKey('spanBasis'),
          radius: 12,
          options: {PeriodBasis.calendar: l.basisFixed, PeriodBasis.rolling: l.basisRolling},
          selected: s.basis,
          onChanged: (b) => setState(() => _schedule = s.copyWith(basis: b)),
        ),
        const SizedBox(height: kSheetRowGap),
        SegmentedPills<bool>(
          key: const ValueKey('perSpan'),
          radius: 12,
          options: {false: l.severalPerSpan, true: l.onePerSpan},
          selected: s.onePerSpan,
          onChanged: (one) => setState(() => _schedule = s.copyWith(onePerSpan: one)),
        ),
      ],
      // Each module's goal.
      for (final m in _modules) ...[
        const SizedBox(height: kSheetRowGap),
        _GoalSection(
          key: ValueKey('goal_${m.id}'),
          draft: m,
          schedule: _scheduleNow,
          onChanged: _rebuild,
        ),
      ],
    ];
  }
}

/// An on-or-off chip ([on]: tinted): as wide as its label needs, or the
/// whole width it's given ([expand]). Its label takes a second line rather
/// than shrinking.
class _SwitchChip extends StatelessWidget {
  const _SwitchChip({super.key, required this.label, required this.on, required this.onTap, this.height, this.check = false});

  final String label;
  final bool on;
  final VoidCallback onTap;
  final double? height;

  /// It takes a whole row to itself: a cut chip with a theme-colored check
  /// while on, not a tint (developer, 2026-11-17: beside something else it
  /// stays tinted).
  final bool check;

  @override
  Widget build(BuildContext context) {
    if (check) {
      return CheckCutChip(label: label, on: on, onTap: onTap, height: height ?? 44);
    }
    final scheme = Theme.of(context).colorScheme;
    final base = context.raised;
    return Semantics(
      button: true,
      toggled: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          // At least [height]: a label on two lines grows it, never cut
          // (audit 2026-11-13).
          constraints: BoxConstraints(minHeight: height ?? 40),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: on ? SegmentedPills.selectedColor(scheme, base) : base,
            borderRadius: BorderRadius.circular(12),
          ),
          child: InkText(
            label,
            textAlign: TextAlign.center,
            // Full width ([height] given): alone in its box, nothing to share
            // a line with, so centered by its own letters.
            ownInk: height != null,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: scheme.onSurface),
          ),
        ),
      ),
    );
  }
}

/// One of two as one chip, naming the one in use; a tap turns it to the
/// other (developer, 2026-11-13: "basically a switch chip"). Untinted: both
/// are equal choices, neither "on". [labels]: (false's, true's).
class _FlipChip extends StatelessWidget {
  const _FlipChip({
    super.key,
    required this.labels,
    required this.value,
    required this.onChanged,
  });

  final (String, String) labels;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) =>
      DualCutChip(labels: labels, value: value, onChanged: onChanged, height: kSheetButtonHeight);
}

/// [main] across the row, and the Note chip after it, as wide as its word.
class _WithNote extends StatelessWidget {
  const _WithNote({required this.draft, required this.main, required this.onChanged});

  final _ModuleDraft draft;
  final Widget main;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: main),
        const SizedBox(width: kSectionRowGap),
        _SwitchChip(
          key: ValueKey('note_${draft.id}'),
          label: AppLocalizations.of(context)!.noteLabel,
          on: draft.noteEnabled,
          onTap: () {
            draft.noteEnabled = !draft.noteEnabled;
            onChanged();
          },
        ),
      ],
    );
    // One line high: what's beside Note is pills or a two-way chip of short
    // words (their layouts can't be asked their height ahead).
    return SizedBox(height: kSheetButtonHeight, child: row);
  }
}

/// A description, as a chip that opens into its field, three lines tall,
/// its placeholder at the start, a red ✕ in its top corner and its eraser in
/// its bottom one. The ✕ or a tap anywhere else turns it back into the chip;
/// what's typed stays (the chip is tinted while there is some), and is
/// saved as the description.
///
/// The box opens first and the keyboard comes after, once it has: both at
/// once made the opening stutter (developer, 2026-11-08).
class _DescriptionBox extends StatefulWidget {
  const _DescriptionBox({
    required this.controller,
    required this.open,
    required this.chipKey,
    required this.fieldKey,
    required this.onOpen,
    required this.onClose,
  });

  final TextEditingController controller;
  final bool open;
  final String chipKey;
  final String fieldKey;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  @override
  State<_DescriptionBox> createState() => _DescriptionBoxState();
}

class _DescriptionBoxState extends State<_DescriptionBox> {
  final _focus = FocusNode();

  /// It just opened: the field takes the focus when the box has grown.
  bool _focusWhenGrown = false;

  @override
  void didUpdateWidget(_DescriptionBox old) {
    super.didUpdateWidget(old);
    if (!old.open && widget.open) _focusWhenGrown = true;
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _grown() {
    if (!_focusWhenGrown || !mounted || !widget.open) return;
    _focusWhenGrown = false;
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final Widget child;
    if (!widget.open) {
      child = _SwitchChip(
        key: ValueKey(widget.chipKey),
        label: l.description,
        on: widget.controller.text.trim().isNotEmpty,
        height: kSheetButtonHeight,
        onTap: widget.onOpen,
      );
    } else {
      // The chip becomes the field itself: no box around it.
      child = TapRegion(
        onTapUpOutside: (_) => foldUnlessWritten(_focus, () {
          if (mounted) widget.onClose();
        }),
        child: MultiLineField(
          fieldKey: ValueKey(widget.fieldKey),
          controller: widget.controller,
          focusNode: _focus,
          hint: l.description,
          hintAtStart: true,
          minLines: 3,
          maxLines: 6,
          fill: context.raised,
          onClose: widget.onClose,
          closeKey: ValueKey('close_${widget.chipKey}'),
        ),
      );
    }
    // Its own layer: the growth repaints only the box.
    return RepaintBoundary(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        onEnd: _grown,
        child: child,
      ),
    );
  }
}

/// One option of a Choice in its own box: its text on the first row, its
/// weight and the red square that removes it on the second (grey, and not
/// tappable, while the Choice has only two).
class _OptionBox extends StatelessWidget {
  const _OptionBox({
    required this.draft,
    required this.option,
    required this.number,
    required this.canRemove,
    required this.onChanged,
  });

  final _ModuleDraft draft;
  final _OptionDraft option;

  /// Its place in the list, from 1.
  final int number;
  final bool canRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    // A box a step up, so its fields are a step above it.
    return SurfaceBox(
      padding: const EdgeInsets.all(6),
      radius: 12,
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Its number and its text: one cut chip in two tones, then the
            // trash on its own (developer, 2026-11-14).
            SizedBox(
              height: kSheetButtonHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SplitChip(
                      radius: 12,
                      parts: [
                        Container(
                          width: kSheetButtonHeight,
                          alignment: Alignment.center,
                          color: context.raised,
                          child: InkText(
                            context.digits('$number'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Expanded(
                          child: _field(context, option.label, l.optionHint, 'optionLabel_${draft.id}',
                              onChanged: onChanged, clear: false, focusNode: option.focus, radius: 0, fill: context.raisedBy(2), maxChars: kOptionMaxChars),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Its score is set on the Targets tab (developer, 2026-11-14).
                  Semantics(
                    button: true,
                    enabled: canRemove,
                    label: l.delete,
                    child: GestureDetector(
                      key: ValueKey('removeOption_${draft.id}'),
                      behavior: HitTestBehavior.opaque,
                      // Grey: it says why, rather than doing nothing.
                      onTap: !canRemove
                          ? () => AppNotice.of(context).show(l.optionsMinimum, kind: NoticeKind.failure)
                          : () {
                              draft.options.remove(option);
                              option.dispose();
                              onChanged();
                            },
                      child: Container(
                        width: kSheetButtonHeight,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: canRemove ? kStrongRed : context.raised,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ImageIcon(
                          AppIcons.trash,
                          size: 18,
                          color: canRemove ? Colors.white : scheme.onSurfaceVariant.withValues(alpha: .4),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // What it holds, asked once it's picked (developer, 2026-11-13).
            if (option.canHold) ...[
              // Sorted within their option only (developer, 2026-11-13).
              if (option.modules.isNotEmpty) ...[
                const SizedBox(height: 6),
                HoldSortList(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  holdWhole: false,
                  gap: 6,
                  itemCount: option.modules.length,
                  keyOf: (i) => ValueKey(option.modules[i].id),
                  onReorder: (from, to) {
                    option.modules.insert(to, option.modules.removeAt(from));
                    onChanged();
                  },
                  itemBuilder: (context, i) {
                    final c = option.modules[i];
                    return _ModuleTile(
                      draft: c,
                      onChanged: onChanged,
                      onRemove: () {
                        option.modules.remove(c);
                        c.dispose();
                        onChanged();
                      },
                    );
                  },
                ),
              ],
              const SizedBox(height: 6),
              _AddModule(
                adding: option.adding,
                fadeIn: false,
                addKey: ValueKey('addHeldChip_${draft.id}_$number'),
                keyPrefix: 'addHeld_${draft.id}_$number',
                label: l.addHeldModule,
                flagged: true,
                attention: kAlwaysDismissedAnimation,
                onOpen: () {
                  Haptics.tap(context);
                  option.adding = true;
                  onChanged();
                },
                onClose: () {
                  option.adding = false;
                  onChanged();
                },
                onAdd: (type) {
                  Haptics.tap(context);
                  option.adding = false;
                  option.modules.add(_ModuleDraft(ModuleDef(id: const Uuid().v4(), name: '', type: type),
                      fresh: true, depth: option.depth + 1));
                  onChanged();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A span's length on a wheel, 1 to 99 (a longer one already saved is kept
/// among its values), at the start of the unit row.
class _LengthWheel extends StatelessWidget {
  const _LengthWheel({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final values = [for (var i = 1; i <= 99; i++) i, if (value > 99) value];
    return SizedBox(
      width: 64,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: context.raised,
          child: DayWheel(
            key: const ValueKey('spanLength'),
            value: values.indexOf(value),
            count: values.length,
            labelOf: (i) => context.digits('${values[i]}'),
            onChanged: (i) => onChanged(values[i]),
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: scheme.onSurface),
          ),
        ),
      ),
    );
  }
}

/// A field on a module's tile.
/// A module's title at most this long (developer, 2026-11-10: a long one
/// looked bad in an entry tile's title part; "Basal metabolism" is 16). One
/// saved longer before stays as it is and wraps.
const int kModuleTitleMaxChars = 16;

/// A tracker's name stops at the longest that fits beside the widest date and
/// time of an entry's tile on this screen ([trackerNameFits]): typing or
/// pasting past it keeps what fits. Deleting is always allowed.
class _NameFits extends TextInputFormatter {
  _NameFits(this.context);
  final BuildContext context;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue next) {
    if (next.text.length <= old.text.length || trackerNameFits(context, next.text)) return next;
    var keep = next.text.length;
    while (keep > 0 && !trackerNameFits(context, next.text.substring(0, keep))) {
      keep--;
    }
    // Never cut a surrogate pair or a letter from its mark.
    if (keep > 0 && keep < next.text.length && _joins(next.text.codeUnitAt(keep - 1), next.text.codeUnitAt(keep))) keep--;
    final text = next.text.substring(0, keep);
    // Nothing more fits: what was there stays.
    if (text.length <= old.text.length) return old;
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }

  static bool _joins(int before, int after) => (before >= 0xD800 && before <= 0xDBFF) || after == 0x200C || after == 0x200D;
}

Widget _field(
  BuildContext context,
  TextEditingController c,
  String hint,
  String key, {
  required VoidCallback onChanged,
  bool number = false,
  TextInputType? keyboard,
  ValueChanged<String>? onSubmitted,
  FocusNode? focusNode,
  bool clear = true,
  Widget? suffix,
  TextStyle? style,
  Color? fill,
  bool error = false,
  double radius = 12,
  int? maxChars,
}) =>
    InkField(
      controller: c,
      hint: hint,
      builder: (shown) => TextField(
        contextMenuBuilder: deviceTextMenu,
        key: ValueKey(key),
        controller: c,
        focusNode: focusNode,
        // A cap that stops typing, with no counter under the field.
        inputFormatters: maxChars == null ? null : [LengthLimitingTextInputFormatter(maxChars)],
        style: style,
        textAlign: number ? TextAlign.center : TextAlign.start,
        keyboardType: keyboard ?? (number ? const TextInputType.numberWithOptions(decimal: true, signed: true) : null),
        textCapitalization: number ? TextCapitalization.none : TextCapitalization.sentences,
        onChanged: (_) => onChanged(),
        onSubmitted: onSubmitted,
        decoration: entryFieldDecoration(
          context,
          shown: shown,
          textStyle: style,
          error: error,
          radius: radius,
          fill: fill ?? context.raised,
          suffixIcon: suffix ??
              (clear
                  ? ClearWhenFilled(
                      controller: c,
                      onClear: () {
                        c.clear();
                        onChanged();
                      },
                    )
                  : null),
        ),
      ),
    );

/// One module as a folding section titled by its type: its title field with
/// a red square that removes it, what its kind needs (a target, a unit and
/// decimals, options with weights), its switches beside or under those,
/// and its description chip with the field it opens.
/// A module's header, its section's band: its title at the start (its type's
/// name until it has one), a tap on it opening it as a field; then, for the
/// tracker's own modules, a small Primary chip; then a red square that
/// removes the module. A tap elsewhere on the band folds the section; a
/// long press on it moves the module (developer, 2026-11-14).
class _ModuleHeader extends StatefulWidget {
  const _ModuleHeader({
    required this.draft,
    required this.onChanged,
    required this.onRemove,
    required this.onPrimary,
    required this.onToggle,
  });

  final _ModuleDraft draft;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final VoidCallback? onPrimary;
  final VoidCallback onToggle;

  @override
  State<_ModuleHeader> createState() => _ModuleHeaderState();
}

class _ModuleHeaderState extends State<_ModuleHeader> {
  final _focus = FocusNode();

  /// Its title is a field: only once the person taps it (a module's type is
  /// its title already, and most need no other: developer, 2026-11-14).
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    // Back to its words once another field is written in (a page or picker
    // opened over it gives it back).
    _focus.addListener(() {
      if (!_focus.hasFocus && _editing && mounted && writtenField() != null) setState(() => _editing = false);
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _edit() {
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final d = widget.draft;
    const style = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);
    final named = d.name.text.trim().isNotEmpty;
    final Widget title = _editing
        ? Expanded(
            child: TextField(
              contextMenuBuilder: deviceTextMenu,
              key: ValueKey('moduleName_${d.id}'),
              controller: d.name,
              focusNode: _focus,
              autofocus: true,
              style: style.copyWith(color: scheme.onSurface),
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [LengthLimitingTextInputFormatter(kModuleTitleMaxChars)],
              // Its type's name until named: what's being named shows.
              decoration: InputDecoration.collapsed(
                hintText: moduleTypeLabel(l, d.type),
                hintStyle: style.copyWith(color: scheme.onSurfaceVariant.withValues(alpha: .6)),
              ),
              onChanged: (_) => widget.onChanged(),
              onSubmitted: (_) {
                _focus.unfocus();
                setState(() => _editing = false);
              },
            ),
          )
        // The words only open it: the rest of the band folds the section.
        : Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _edit,
                child: InkText(
                  named ? d.name.text.trim() : moduleTypeLabel(l, d.type),
                  key: ValueKey('moduleTitle_${d.id}'),
                  style: style,
                ),
              ),
            ),
          );
    // Edit, Primary (the tracker's own modules) and Delete: one cut chip of
    // parts, each its own color (developer, 2026-11-14).
    Widget part({required Key key, required String label, required Color color, required Widget child, required VoidCallback onTap, bool? toggled}) =>
        Semantics(
          button: true,
          toggled: toggled,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            key: key,
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minWidth: 36),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              color: color,
              child: child,
            ),
          ),
        );
    final actions = SplitChip(
      height: 34,
      radius: 10,
      parts: [
        part(
          key: ValueKey('editTitle_${d.id}'),
          label: l.moduleTitle,
          color: context.raisedBy(2),
          onTap: _edit,
          child: TrackerIcon('pencil', size: 15, color: scheme.onSurfaceVariant),
        ),
        if (widget.onPrimary != null)
          part(
            key: ValueKey('primary_${d.id}'),
            label: l.primaryModule,
            toggled: d.primary,
            color: d.primary ? SegmentedPills.selectedColor(scheme, context.raisedBy(2)) : context.raisedBy(2),
            onTap: widget.onPrimary!,
            child: InkText(
              l.primaryModule,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: d.primary ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
        part(
          key: ValueKey('removeModule_${d.id}'),
          label: l.removeModule,
          color: kStrongRed,
          onTap: widget.onRemove,
          child: const ImageIcon(AppIcons.trash, size: 16, color: Colors.white),
        ),
      ],
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onToggle,
      child: Container(
        color: context.raised,
        constraints: const BoxConstraints(minHeight: kSectionTitleHeight),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
        child: Row(
          children: [
            title,
            const SizedBox(width: 10),
            actions,
          ],
        ),
      ),
    );
  }
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({
    required this.draft,
    required this.onChanged,
    required this.onRemove,
    this.onPrimary,
  });

  final _ModuleDraft draft;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  /// Null for a module an option holds: only the tracker's own can be
  /// primary.
  final VoidCallback? onPrimary;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return FoldSection(
      id: 'editor.module.${draft.id}',
      title: moduleName(l, draft.toDef()),
      // Held by an option: folded until opened, one open at a time
      // (developer, 2026-11-13: "a lot of boxes").
      initiallyOpen: draft.depth == 0 || draft.isNew,
      // Open, a tap outside it folds it, held ones too (developer,
      // 2026-11-14).
      foldOnTapOutside: true,
      // Its header: its title at the start, tapped to edit (no title field
      // of its own), then Primary and delete (developer, 2026-11-14).
      header: (toggle) => _ModuleHeader(
        draft: draft,
        onChanged: onChanged,
        onRemove: onRemove,
        onPrimary: onPrimary,
        onToggle: toggle,
      ),
      // Held by its band to move it among its own list's modules.
      band: (band) => HoldArea(key: ValueKey('moduleBand_${draft.id}'), child: band),
      // Built inside the box, so "a step up" is a step above the box.
      child: Builder(builder: (context) => _body(context, l)),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l) {
    const gap = SizedBox(height: kSectionRowGap);
    Widget switchChip(String key, String label, bool on, VoidCallback flip) => _SwitchChip(
          key: ValueKey('${key}_${draft.id}'),
          label: label,
          on: on,
          check: true,
          onTap: () {
            flip();
            onChanged();
          },
        );
    final rows = <Widget>[
        ...switch (draft.type) {
          // Its target is on the Targets tab, with its goal.
          ModuleType.yesNo => [
              gap,
              switchChip('note', l.noteLabel, draft.noteEnabled, () => draft.noteEnabled = !draft.noteEnabled),
            ],
          ModuleType.number => [
              gap,
              _field(context, draft.unit, l.unit, 'moduleUnit_${draft.id}', onChanged: onChanged, maxChars: kUnitMaxChars),
              gap,
              _WithNote(
                draft: draft,
                onChanged: onChanged,
                // Three values: pills, not a wheel (developer, 2026-11-10).
                main: PillsCutChip<int>(
                  key: ValueKey('decimals_${draft.id}'),
                  label: l.decimalsLabel,
                  options: {
                    for (var d = 0; d <= 2; d++) d: context.digits('$d'),
                    // A module saved with 3 keeps it until changed.
                    if (draft.decimals > 2) draft.decimals: context.digits('${draft.decimals}'),
                  },
                  selected: draft.decimals,
                  onChanged: (d) {
                    draft.decimals = d;
                    onChanged();
                  },
                ),
              ),
            ],
          ModuleType.duration => [
              gap,
              // How it's recorded and shown: hh, mm or hh:mm (hh:mm until
              // chosen; developer, 2026-11-18: no "Default").
              SegmentedPills<GoalUnit?>(
                key: ValueKey('format_${draft.id}'),
                radius: 12,
                verticalPadding: 15,
                options: {...kDurationFormats},
                // Each as wide as its label, then an equal share of the rest:
                // hh:mm kept on one line beside the shorter hh and mm
                // (developer, 2026-11-13).
                flex: {
                  for (final e in kDurationFormats.entries)
                    e.key: (inkTextWidth(context, e.value, const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)) + 24)
                        .round(),
                },
                selected: draft.goalUnit ?? GoalUnit.hoursMinutes,
                onChanged: (u) {
                  draft.goalUnit = u;
                  onChanged();
                },
              ),
              gap,
              // Held by an option: a length typed, no span to file it by.
              if (draft.depth > 0)
                switchChip('note', l.noteLabel, draft.noteEnabled, () => draft.noteEnabled = !draft.noteEnabled)
              else
              _WithNote(
                draft: draft,
                onChanged: onChanged,
                main: _FlipChip(
                  key: ValueKey('endDay_${draft.id}'),
                  labels: (l.dayOfStart, l.dayOfEnd),
                  value: draft.wholeOnEndDay,
                  onChanged: (v) {
                    draft.wholeOnEndDay = v;
                    onChanged();
                  },
                ),
              ),
            ],
          ModuleType.choice => [
              gap,
              for (final (i, o) in draft.options.indexed) ...[
                _OptionBox(
                  draft: draft,
                  option: o,
                  number: i + 1,
                  // A Choice keeps at least two options.
                  canRemove: draft.options.length > 2,
                  onChanged: onChanged,
                ),
                gap,
              ],
              _AddOption(draft: draft, onChanged: onChanged),
              gap,
              _WithNote(
                draft: draft,
                onChanged: onChanged,
                main: _FlipChip(
                  key: ValueKey('multi_${draft.id}'),
                  labels: (l.singleChoice, l.severalPicks),
                  value: draft.multiSelect,
                  onChanged: (v) {
                    draft.multiSelect = v;
                    onChanged();
                  },
                ),
              ),
            ],
          // Only that it happened: nothing to set but its title and
          // description (the entry's own note is always there).
          ModuleType.flag => const [],
        },
        gap,
        _DescriptionBox(
          controller: draft.description,
          open: draft.descriptionOpen,
          chipKey: 'description_${draft.id}',
          fieldKey: 'moduleDescription_${draft.id}',
          onOpen: () {
            draft.descriptionOpen = true;
            onChanged();
          },
          onClose: () {
            draft.descriptionOpen = false;
            onChanged();
          },
        ),
    ];
    // No gap above the first row (the title is in the header now).
    while (rows.isNotEmpty && rows.first is SizedBox) {
      rows.removeAt(0);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

/// A Choice's Add option chip: a tap adds an empty option and puts the
/// cursor in its text (developer, 2026-11-13: one step, not a field and a
/// check). An option left empty isn't saved.
class _AddOption extends StatelessWidget {
  const _AddOption({required this.draft, required this.onChanged});

  final _ModuleDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return _SwitchChip(
      key: ValueKey('addChoice_${draft.id}'),
      label: l.addChoice,
      on: false,
      height: kSheetButtonHeight,
      onTap: () {
        final o = _OptionDraft(const ChoiceOption(''), draft.depth);
        draft.options.add(o);
        onChanged();
        WidgetsBinding.instance.addPostFrameCallback((_) => o.focus.requestFocus());
      },
    );
  }
}

/// One module's goal, in the Schedule tab: off, per entry or per span (per
/// span only with the schedule on), and while it's on, its bounds as cut
/// chips, "At least | 3": a wheel for a count or a length (a Yes/No, a
/// Duration in its goal unit), a typed number for a Number or a Choice's
/// weights. A Duration picks its goal unit; a per-span Number or Choice
/// how its span's entries combine.
class _GoalSection extends StatelessWidget {
  const _GoalSection({super.key, required this.draft, required this.schedule, required this.onChanged});

  final _ModuleDraft draft;
  final TrackerSchedule? schedule;
  final VoidCallback onChanged;

  /// The days a span can hold (a month at its longest).
  int get _spanDays {
    final s = schedule;
    if (draft.mode != _GoalMode.perSpan || s == null) return 1;
    return switch (s.unit) {
      PeriodUnit.day || PeriodUnit.custom => s.length,
      PeriodUnit.week => 7 * s.length,
      PeriodUnit.month => 31 * s.length,
    };
  }

  /// The Duration's format: its own, else Settings' default.
  GoalUnit get _format => draft.goalUnit ?? GoalUnit.hoursMinutes;

  /// A wheel's values (null: off), with [current] among them.
  List<double?> _steps(double? current) {
    final steps = <double?>[null];
    if (draft.countGoal) {
      for (var i = 1; i <= 31 * (_spanDays > 31 ? _spanDays ~/ 31 : 1); i++) {
        steps.add(i.toDouble());
      }
    } else {
      // Whole minutes over 60: a step is exactly what an entry of that
      // length measures, so "at least 25 minutes" meets 25 minutes.
      final maxMinutes = 24 * 60 * _spanDays;
      final step = switch (_format) {
        GoalUnit.hours => 60,
        GoalUnit.minutes => 5,
        GoalUnit.hoursMinutes => 15,
      };
      for (var m = step; m <= maxMinutes; m += step) {
        steps.add(m / 60);
      }
    }
    if (current != null && !steps.any((v) => v != null && (v - current).abs() < 1e-9)) {
      steps.add(current);
      final values = steps.whereType<double>().toList()..sort();
      return [null, ...values];
    }
    return steps;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final name = draft.name.text.trim().isEmpty ? moduleTypeLabel(l, draft.type) : draft.name.text.trim();
    return FoldSection(
      id: 'editor.goal.${draft.id}',
      title: name,
      initiallyOpen: true,
      child: Builder(builder: (context) => _body(context, l)),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l) {
    const gap = SizedBox(height: kSectionRowGap);
    final on = draft.mode != _GoalMode.off;
    final perSpan = draft.mode == _GoalMode.perSpan;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A Choice's scores: what each option counts toward its goal and in
        // Statistics (developer, 2026-11-14: weights are a scoring system,
        // so they belong with the goal, not with the options).
        if (draft.type == ModuleType.choice) ...[
          for (final o in draft.options)
            if (o.label.text.trim().isNotEmpty) ...[
              _scoreRow(context, l, o),
              gap,
            ],
        ],
        // A Yes/No's target: the answer aimed for, what it counts (one of
        // three: pills, not a wheel, in a cut chip that names it).
        if (draft.type == ModuleType.yesNo) ...[
          PillsCutChip<int>(
            key: ValueKey('target_${draft.id}'),
            label: l.targetLabel,
            options: {0: l.noTarget, 1: l.yes, 2: l.no},
            selected: switch (draft.target) { null => 0, true => 1, false => 2 },
            onChanged: (v) {
              draft.target = switch (v) { 1 => true, 2 => false, _ => null };
              onChanged();
            },
          ),
          gap,
        ],
        SegmentedPills<_GoalMode>(
          key: ValueKey('goalMode_${draft.id}'),
          radius: 12,
          options: {_GoalMode.off: l.goalOff, _GoalMode.perEntry: l.goalPerEntry, _GoalMode.perSpan: l.goalPerSpan},
          // A count of one or none (a Yes/No, a Flag, a Choice with no scores)
          // has no goal per entry: only per span.
          disabled: {
            if (schedule == null) _GoalMode.perSpan,
            if (!draft.perEntryAllowed) _GoalMode.perEntry,
          },
          selected: draft.mode,
          onChanged: (m) {
            draft.goalMode = m;
            onChanged();
          },
        ),
        if (on) ...[
          if (perSpan && (draft.type == ModuleType.number || (draft.type == ModuleType.choice && draft.scored))) ...[
            gap,
            TintedDropdown<NumericAggregation>(
              key: ValueKey('aggregation_${draft.id}'),
              value: draft.aggregation,
              items: {
                NumericAggregation.sum: l.aggSum,
                NumericAggregation.average: l.aggAverage,
                NumericAggregation.min: l.aggMin,
                NumericAggregation.max: l.aggMax,
                NumericAggregation.latest: l.aggLatest,
              },
              onChanged: (a) {
                draft.aggregation = a;
                onChanged();
              },
            ),
          ],
          gap,
          _bound(context, l, min: true),
          gap,
          _bound(context, l, min: false),
        ],
      ],
    );
  }

  /// An option and its score: its words, then the score typed, a cut chip.
  Widget _scoreRow(BuildContext context, AppLocalizations l, _OptionDraft o) => SizedBox(
        height: kSheetButtonHeight,
        child: SplitChip(
          radius: 12,
          parts: [
            Expanded(
              child: Container(
                color: context.raised,
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                // The person's own words: they wrap.
                child: InkText(o.label.text.trim(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ),
            SizedBox(
              width: 110,
              child: _field(context, o.weight, l.weightHint, 'optionWeight_${draft.id}',
                  onChanged: onChanged, number: true, clear: false, radius: 0, fill: context.raisedBy(2)),
            ),
          ],
        ),
      );

  /// "At least | value" or "At most | value": two tones, square where they
  /// meet.
  Widget _bound(BuildContext context, AppLocalizations l, {required bool min}) {
    final scheme = Theme.of(context).colorScheme;
    final key = '${min ? 'goalMin' : 'goalMax'}_${draft.id}';
    final label = Container(
      color: context.raised,
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: InkText(
        min ? l.goalAtLeastHint : l.goalAtMostHint,
        maxLines: 2,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
    final Widget value;
    if (draft.wheelGoal) {
      final current = min ? draft.minValue : draft.maxValue;
      final steps = _steps(current);
      final at = steps.indexWhere((v) => v == current || (v != null && current != null && (v - current).abs() < 1e-9));
      value = ColoredBox(
        color: context.raisedBy(2),
        child: DayWheel(
          key: ValueKey(key),
          value: at < 0 ? 0 : at,
          count: steps.length,
          labelOf: (i) => steps[i] == null
              ? l.off
              : draft.countGoal
                  ? context.number(steps[i]!)
                  : context.goalAmount(
                      ModuleDef(id: '', name: '', type: ModuleType.duration, goalUnit: _format), steps[i]!),
          onChanged: (i) {
            min ? draft.minValue = steps[i] : draft.maxValue = steps[i];
            onChanged();
          },
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: scheme.onSurface),
        ),
      );
    } else {
      value = _field(
        context,
        min ? draft.goalMin : draft.goalMax,
        l.off,
        key,
        onChanged: () {
          draft.goalError = false;
          onChanged();
        },
        number: true,
        clear: false,
        error: draft.goalError && draft.goalUnreadable,
        fill: context.raisedBy(2),
        // A part of the cut chip: square where it meets the name (the
        // chip's own corners round it).
        radius: 0,
      );
    }
    return SplitChip(
      height: kSheetButtonHeight,
      parts: [Expanded(child: label), Expanded(child: value)],
    );
  }
}

/// Adding a module, in steps: a full-width Add chip; tapped, a chip per
/// module type, up to three a row (a tracker has at most one Duration and
/// one Flag); a type tapped becomes
/// that module's section, and a new Add chip fades in under it. A tap
/// anywhere else goes back to the Add chip. Red while Save is waiting for a
/// first module.
class _AddModule extends StatelessWidget {
  const _AddModule({
    required this.adding,
    required this.fadeIn,
    required this.addKey,
    required this.flagged,
    required this.attention,
    required this.onOpen,
    required this.onClose,
    required this.onAdd,
    this.keyPrefix = 'addModule',
    this.label,
  });

  /// Its key, and its type chips' (`prefix_type`).
  final String keyPrefix;

  /// Its words (else "Add").
  final String? label;

  final bool adding;
  final bool fadeIn;
  final Key addKey;
  /// It already has a Flag (one at most).
  final bool flagged;

  /// 0..1: how red the Add chip is (pulsed: Save with no module).
  final Animation<double> attention;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final ValueChanged<ModuleType> onAdd;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    Widget chip(String label, VoidCallback onTap, {Key? key, Color? color, Color? ink, bool lone = false}) => GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: kSheetButtonHeight),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(color: color ?? context.raised, borderRadius: BorderRadius.circular(12)),
            child: InkText(
              label,
              textAlign: TextAlign.center,
              ownInk: lone,
              // The option's Add chip lighter: it's a lesser step (developer, 2026-11-14: "so bold").
              style: TextStyle(fontWeight: this.label != null ? FontWeight.w500 : FontWeight.w600, fontSize: 14, color: ink ?? scheme.onSurface),
            ),
          ),
        );

    if (adding) {
      final types = [
        for (final t in ModuleType.values)
          if (t != ModuleType.flag || !flagged) t,
      ];
      // Up to three a row, the rows as even as they go (five: three and
      // two), so no label is squeezed into breaking.
      final rowCount = (types.length / 3).ceil();
      final perRow = (types.length / rowCount).ceil();
      final rows = [
        for (var i = 0; i < types.length; i += perRow) types.sublist(i, (i + perRow).clamp(0, types.length)),
      ];
      return TapRegion(
        onTapUpOutside: (_) => onClose(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (r, row) in rows.indexed) ...[
              if (r > 0) const SizedBox(height: ToggleChips.gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < row.length; i++) ...[
                      if (i > 0) const SizedBox(width: ToggleChips.gap),
                      Expanded(
                        child: chip(
                          moduleTypeLabel(l, row[i]),
                          () => onAdd(row[i]),
                          key: ValueKey<String>('${keyPrefix}_${row[i].name}'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    final add = AnimatedBuilder(
      animation: attention,
      builder: (context, _) => chip(
        label ?? l.addModuleChip,
        onOpen,
        key: ValueKey(keyPrefix),
        lone: true,
        color: Color.lerp(context.raised, kStrongRed, attention.value),
        ink: Color.lerp(scheme.onSurface, Colors.white, attention.value),
      ),
    );
    if (!fadeIn) return add;
    return TweenAnimationBuilder<double>(
      key: addKey,
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(opacity: t, child: child),
      child: add,
    );
  }
}
