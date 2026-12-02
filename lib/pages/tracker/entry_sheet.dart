// The add/edit sheet for one entry, after OpenFinances's add/edit expense
// sheet: the tracker's icon and name on top (developer, 2026-11-10), no
// field labels (faint placeholders), rows 8 apart, the date (and the time,
// when the tracker records it) at the end with the note chip (every entry
// takes a note), then [Cancel | Save], and Delete under them when editing.
// One input per module, in the tracker's order, each with its own note when
// the module asks for one (developer, 2026-11-08). A module with no title
// of its own shows no name: Yes and No say what they are (2026-11-10). A
// Flag has no input: the entry is the record.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/module.dart';
import '../../models/period.dart';
import '../../models/tracker.dart';
import '../../models/tracker_entry.dart';
import '../../providers/settings_provider.dart';
import '../../providers/trackers_provider.dart';
import '../../shared/calendar_text.dart';
import '../../shared/date_picker.dart';
import '../../shared/haptics.dart';
import '../../shared/ui/app_icons.dart';
import '../../shared/ui/app_notice.dart';
import '../../shared/ui/check_cut_chip.dart';
import '../../shared/ui/chevron_mark.dart';
import '../../shared/ui/fold_section.dart' show kSectionAnim;
import '../../shared/ui/keep_in_view.dart' show inViewDelta;
import '../../shared/ui/day_wheel.dart';
import '../../shared/ui/entry_fields.dart';
import '../../shared/ui/icon_picker_page.dart' show TrackerIcon;
import '../../shared/ui/justified_chips.dart' show inkTextWidth;
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/segmented_pills.dart';
import '../../shared/ui/arrow_cut_chip.dart';
import '../../shared/ui/split_chip.dart';
import '../../shared/ui/surfaces.dart';
import '../../shared/ui/swipe_row.dart';
import 'sheet_parts.dart';
import 'tracker_text.dart';
import '../../shared/ui/device_text_menu.dart';
import '../../shared/keyboard_keeper.dart';

/// Opens the sheet: [existing] to edit an entry, else a new one, prefilled
/// with [initialValues]. A tracker whose schedule takes one entry per span
/// opens this span's entry, if there is one, instead of adding a second.
/// Resolves to true if something was saved or deleted.
Future<bool> showEntrySheet(
  BuildContext context, {
  required String trackerId,
  TrackerEntry? existing,
  Map<String, Object?> initialValues = const {},
  DateTime? day,
}) async {
  final provider = context.read<TrackersProvider>();
  final tracker = provider.trackerById(trackerId);
  // On another day (Home's calendar): that day, at this time of day.
  final now = DateTime.now();
  final at = day == null ? null : DateTime(day.year, day.month, day.day, now.hour, now.minute);
  if (existing == null && tracker != null) existing = entryInCurrentSpan(tracker, provider.entriesFor(trackerId), now: at);
  var changed = false;
  await showTrackerSheet<void>(
    context,
    _EntrySheet(
      trackerId: trackerId,
      existing: existing,
      initialValues: initialValues,
      start: at,
      onChanged: () => changed = true,
    ),
    pinned: true,
  );
  return changed;
}

/// On a tracker whose schedule takes one entry per span: the entry already
/// in the span that holds [now], if any.
TrackerEntry? entryInCurrentSpan(Tracker tracker, List<TrackerEntry> entries, {DateTime? now}) {
  final schedule = tracker.schedule;
  if (schedule == null || !schedule.onePerSpan) return null;
  final at = now ?? DateTime.now();
  final DateTime start, end;
  if (schedule.basis == PeriodBasis.rolling) {
    end = DateTime(at.year, at.month, at.day + 1);
    start = addDays(end, -periodLengthInDays(schedule.unit, schedule.length));
  } else {
    (start, end) = calendarPeriodBounds(
      date: at,
      unit: schedule.unit,
      length: schedule.length,
      customAnchor: DateTime.fromMillisecondsSinceEpoch(tracker.createdAt),
    );
  }
  return entries.where((e) {
    final m = e.moment(onEnd: tracker.wholeOnEndDay);
    return !m.isBefore(start) && m.isBefore(end);
  }).lastOrNull;
}

class _EntrySheet extends StatefulWidget {
  const _EntrySheet({
    required this.trackerId,
    required this.existing,
    required this.initialValues,
    required this.onChanged,
    this.start,
  });

  final String trackerId;
  final TrackerEntry? existing;
  final Map<String, Object?> initialValues;

  /// A new entry's moment, when not now.
  final DateTime? start;
  final VoidCallback onChanged;

  @override
  State<_EntrySheet> createState() => _EntrySheetState();
}

/// One of the tracker's own Durations as the sheet holds it: its typed
/// length and its start and end, full moments, shown as times of day on two
/// pairs of wheels (developer, 2026-11-11: "add the start and end and the app
/// calculates the duration itself"), each null until chosen (developer,
/// 2026-11-30: both optional). What the person changed, so a save changes only
/// that (audit 2026-11-13: every save of an ended entry rebuilt its start and
/// end from the wheels, a day off, its pause and seconds lost).
class _Span {
  _Span(this.module);

  final ModuleDef module;
  final hours = TextEditingController();
  final minutes = TextEditingController();

  DateTime? from, to;
  bool startTurned = false, endTurned = false, lengthEdited = false;

  /// The person's own choice of each end; one the length only placed follows
  /// the other.
  bool fromChosen = false, toChosen = false;

  /// The end the entry isn't filed by is on a day its time of day doesn't say
  /// (picked on its date chip, or stored so): it stays there as times turn.
  /// Else its day follows from the two times.
  bool dated = false;

  /// The end it isn't filed by: the start for one filed by its end.
  DateTime? get other => module.wholeOnEndDay ? from : to;

  /// The day the times alone put that end on, as the moment: the day of the end
  /// filed by, or the next to it when its time of day is on the wrong side.
  /// The same time of day is no time between them. Null without both.
  DateTime? get implied {
    final onEnd = module.wholeOnEndDay;
    final anchor = onEnd ? to : from;
    final time = other;
    if (anchor == null || time == null) return null;
    final a = anchor.hour * 60 + anchor.minute, b = time.hour * 60 + time.minute;
    if (a == b) return anchor;
    final days = onEnd ? (b > a ? -1 : 0) : (b < a ? 1 : 0);
    return DateTime(anchor.year, anchor.month, anchor.day + days, time.hour, time.minute);
  }

  /// That end stands on another day than the times say.
  void markDated() {
    final says = implied;
    dated = says != null && !DateUtils.isSameDay(says, other);
  }

  /// The end comes before the start (only dates picked by hand can say so).
  bool get reversed => (startTurned || endTurned) && from != null && to != null && to!.isBefore(from!);

  /// Its timer is running.
  bool running = false;

  bool get touched => startTurned || endTurned || lengthEdited;

  /// It is the entry's own start and end.
  bool get own => !module.separate;

  /// The typed length, or null when neither field holds a number.
  Duration? get typed {
    final h = parseNumber(hours.text);
    final m = parseNumber(minutes.text);
    if (h == null && m == null) return null;
    return Duration(minutes: ((h ?? 0) * 60 + (m ?? 0)).round());
  }

  /// [d] in the length field(s), as the module's format has them: minutes
  /// alone (all of them), hours alone (up to two decimals), or both.
  void write(Duration d) {
    switch (module.format) {
      case GoalUnit.minutes:
        hours.text = '';
        minutes.text = '${d.inMinutes}';
      case GoalUnit.hours:
        hours.text = exactNumber((d.inMinutes / 60 * 100).round() / 100);
        minutes.text = '';
      case GoalUnit.hoursMinutes:
        hours.text = '${d.inHours}';
        minutes.text = '${d.inMinutes % 60}';
    }
  }

  String get state => '${_minute(from)}-${_minute(to)} ${hours.text}:${minutes.text}';

  /// [d] to the minute, as the sheet shows it.
  static String _minute(DateTime? d) => d == null ? '' : '${d.year}.${d.month}.${d.day} ${d.hour}:${d.minute}';
}

/// What the entry's own start and end come out as.
typedef _Own = ({DateTime start, DateTime? end, bool running, String? range, bool kept});

class _EntrySheetState extends State<_EntrySheet> {
  static const double _fieldHeight = 50;

  /// The date chip's padding a side, the time's two wheels and its colon.
  static const double _kDatePad = 10, _kColonWidth = 12, _kTimeWidth = 56 + 12 + 56;

  /// The room of a wheel chip's eraser.
  static const double _kEraserWidth = 36;

  /// A wheel with nothing chosen.
  static const String _kBlank = '--';

  // Every module's row is [_fieldHeight] tall, as the Duration and the date
  // rows are, its parts all as tall as each other (developer, 2026-11-10:
  // rows of different heights, thin dropdowns). Options take one line each
  // or don't come as pills: a word never breaks (P15).

  /// Pills' and chips' label style ([SegmentedPills], [ToggleChips]).
  TextStyle get _pillStyle =>
      Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600);

  /// [s] on one line in [style] (the pills' by default).
  double _textWidth(String s, [TextStyle? style]) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style ?? _pillStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final w = tp.width;
    tp.dispose();
    return w;
  }

  /// The sheet's rows' width: a bottom sheet is at most 640 wide (Material
  /// 3), and pads 16 a side.
  double get _rowWidth => math.min(MediaQuery.sizeOf(context).width, 640) - 32;

  /// A titled module's name tile and the gap after it ([NameTile]: 14 a
  /// side, 14 w600); 0 untitled.
  double _nameWidth(ModuleDef m) => isUntitled(m)
      ? 0
      : _textWidth(m.name.trim(), Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, fontWeight: FontWeight.w600)) +
          28 +
          kSheetRowGap;

  /// Whether [labels] fit on one line each, [count] to a row [width] wide,
  /// [between] apart, inside a track padding [inset] a side; each option
  /// pads its label 12 a side.
  bool _fitsOneLine(List<String> labels, int count, double width, {required double between, double inset = 0}) {
    final share = (width - 2 * inset - between * (count - 1)) / count - 24;
    return labels.every((s) => _textWidth(s) <= share - 1);
  }

  /// [child] at least a row's height, its parts stretched to the tallest.
  Widget _rowOf(Widget child) => IntrinsicHeight(
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: _fieldHeight), child: child),
      );

  late Map<String, Object?> _values;

  /// The entry's own time.
  late DateTime _start;

  /// The person chose that time, apart from what a Duration says (developer,
  /// 2026-11-30: two separate things). Until then it follows the Duration
  /// that is the entry's own.
  late bool _timeChosen;

  /// The whole days the entry's date has been moved by: what is untouched of
  /// its timing moves with it.
  int _shifted = 0;

  /// The tracker's own Durations, by module id.
  final Map<String, _Span> _spans = {};

  /// The Durations whose start and end were opened or folded on this sheet;
  /// the rest stand as they were last left. Each opened one's place, to scroll
  /// to it.
  final Map<String, bool> _rangeOpen = {};
  final Map<String, GlobalKey> _rangeKeys = {};

  final Map<String, TextEditingController> _numbers = {};
  final Map<String, TextEditingController> _notes = {};

  /// A Duration an option holds: its hours and minutes, typed (the
  /// tracker's own Durations are [_spans]).
  final Map<String, (TextEditingController, TextEditingController)> _held = {};

  /// The focus of the fields an option's modules open with (a Number's, a
  /// held Duration's hours), by key; and each opened box's place, by its
  /// Choice and option, to scroll it into view.
  final Map<String, FocusNode> _nodes = {};
  final Map<String, GlobalKey> _heldKeys = {};
  FocusNode _node(String key) => _nodes.putIfAbsent(key, FocusNode.new);
  GlobalKey _heldKey(String key) => _heldKeys.putIfAbsent(key, GlobalKey.new);
  late final TextEditingController _note;
  late final NoteFold _noteFold;

  /// How the form started: an edit can't save until something changed.
  late final String _startState;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final tracker = context.read<TrackersProvider>().trackerById(widget.trackerId);
    _values = {...?existing?.values, if (existing == null) ...widget.initialValues};
    // Always the full moment, as epoch ms: a tracker that records only the
    // day shows only the day, but keeps the time (developer, 2026-11-10).
    _start = existing == null
        ? widget.start ?? DateTime.now()
        : (tracker != null && tracker.withTime)
            ? existing.moment(onEnd: tracker.wholeOnEndDay)
            : _filedAt(tracker, existing);
    _timeChosen = existing?.values[kTimeKey] != null;
    for (final m in tracker?.durations ?? const <ModuleDef>[]) {
      final span = _spans[m.id] = _Span(m);
      if (existing != null) _readSpan(span, existing);
      span.fromChosen = span.from != null;
      span.toChosen = span.to != null;
      span.markDated();
    }
    _note = TextEditingController(text: existing?.note ?? '');
    _noteFold = NoteFold(_note);
    for (final n in tracker?.tree ?? const <NestedModule>[]) {
      final m = n.module;
      if (m.isNumber) {
        final v = _values[m.id];
        _numbers[m.id] = TextEditingController(text: v is num ? v.toStringAsFixed(m.decimals) : '');
      }
      if (m.isDuration && n.depth > 0) {
        final v = _values[m.id];
        _held[m.id] = (
          TextEditingController(text: v is num ? '${v.round() ~/ 60}' : ''),
          TextEditingController(text: v is num ? '${v.round() % 60}' : ''),
        );
      }
      if (m.noteEnabled) _notes[m.id] = TextEditingController(text: '${_values[noteKey(m.id)] ?? ''}');
    }
    _startState = _state();
    for (final c in _controllers) {
      c.addListener(_rebuild);
    }
  }

  /// Where only the day is kept: the moment [entry] is filed on (audit
  /// 2026-11-30: its end's day showed for one filed by its start, and a
  /// timer's own day was missed). A typed length ends at the moment it's
  /// recorded ([_own]), so that day's end where it ends on it.
  static DateTime _filedAt(Tracker? tracker, TrackerEntry entry) {
    final filed = entry.moment(onEnd: tracker?.wholeOnEndDay ?? false);
    final end = entry.endedAtDateTime;
    return !entry.running && end != null && DateUtils.isSameDay(end, filed) ? end : filed;
  }

  /// [span] as [existing] has it: its length, and what was chosen of its
  /// start and end.
  void _readSpan(_Span span, TrackerEntry existing) {
    final view = existing.spanOf(span.module);
    span.running = view.running;
    if (view.running) {
      span.from = view.startDateTime;
      return;
    }
    if (span.own) {
      final range = view.values[kRangeKey];
      if (range == kRangeStart) {
        span.from = view.startDateTime;
      } else if (range == kRangeEnd) {
        span.to = view.startDateTime;
      } else if (view.endedAt != null && range != kRangeNone) {
        span.from = view.startDateTime;
        span.to = view.endedAtDateTime!;
      }
    } else {
      final chosen = existing.values[spanKey(span.module.id)];
      DateTime? at(String key) {
        final ms = chosen is Map ? chosen[key] : null;
        return ms is num ? DateTime.fromMillisecondsSinceEpoch(ms.toInt()) : null;
      }

      span.from = at('from');
      span.to = at('to');
    }
    final length = view.length();
    if (length != null) span.write(length);
  }

  void _rebuild() => setState(() {});

  List<TextEditingController> get _controllers => [
        ..._numbers.values,
        ..._notes.values,
        for (final (h, m) in _held.values) ...[h, m],
        for (final s in _spans.values) ...[s.hours, s.minutes],
        _note,
      ];

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _nodes.values) {
      n.dispose();
    }
    _noteFold.dispose();
    super.dispose();
  }

  /// Everything the form holds, to tell whether an edit changed anything.
  String _state() => [
        _values.entries.map((e) => '${e.key}=${e.value}').join('|'),
        _start.millisecondsSinceEpoch,
        for (final s in _spans.values) s.state,
        _note.text,
        for (final c in _numbers.values) c.text,
        for (final c in _notes.values) c.text,
        for (final (h, m) in _held.values) '${h.text}:${m.text}',
      ].join('§');

  void _set(String key, Object? value) => setState(() => value == null ? _values.remove(key) : _values[key] = value);

  Future<void> _pickDate() async {
    final picked = await pickSheetDate(context, _start);
    if (!mounted || picked == null) return;
    _moveTo(picked);
  }

  /// The entry on [day], its time of day kept; the starts and ends move with
  /// it.
  void _moveTo(DateTime day) {
    final shift = _dayShift(DateUtils.dateOnly(_start), DateUtils.dateOnly(day));
    setState(() {
      _shifted += shift;
      _start = DateTime(day.year, day.month, day.day, _start.hour, _start.minute);
      for (final s in _spans.values) {
        if (s.from case final from?) s.from = _shiftDays(from, shift);
        if (s.to case final to?) s.to = _shiftDays(to, shift);
      }
    });
  }

  /// Whole days from [a] to [b] (dates).
  static int _dayShift(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
      .difference(DateTime.utc(a.year, a.month, a.day))
      .inDays;

  /// [d] [days] later, its time of day kept.
  static DateTime _shiftDays(DateTime d, int days) =>
      days == 0 ? d : DateTime(d.year, d.month, d.day + days, d.hour, d.minute, d.second, d.millisecond);

  /// What the entry holds: numbers as the module keeps them, notes only when
  /// they hold something, what an option no longer picked held dropped.
  Map<String, Object?> _valuesToSave(Tracker t) {
    var values = {..._values};
    for (final m in t.allModules) {
      final held = _held[m.id];
      if (held != null) {
        final h = parseNumber(held.$1.text);
        final min = parseNumber(held.$2.text)?.round();
        h == null && min == null ? values.remove(m.id) : values[m.id] = ((h ?? 0) * 60).round() + (min ?? 0);
      }
      if (m.isNumber) {
        final n = parseNumber(_numbers[m.id]!.text);
        n == null ? values.remove(m.id) : values[m.id] = double.parse(n.toStringAsFixed(m.decimals));
      }
      if (m.noteEnabled) {
        final note = _notes[m.id]!.text.trim();
        note.isEmpty ? values.remove(noteKey(m.id)) : values[noteKey(m.id)] = note;
      }
    }
    // What an option held, the option no longer picked: dropped.
    return t.activeValues(values);
  }

  /// The play button on [m]'s length: the entry starts as a running timer
  /// timing it, now, holding what is filled in (developer, 2026-11-14).
  Future<void> _startTimer(Tracker t, ModuleDef m) async {
    if (_spans.values.any((s) => s.reversed)) return _sayReversed();
    final provider = context.read<TrackersProvider>();
    final note = _note.text.trim();
    // A timer starts now: no time or range chosen before it.
    final values = _valuesToSave(t)
      ..remove(kRangeKey)
      ..remove(kTimeKey);
    final shift = _shifted;
    for (final s in _spans.values) {
      if (!s.own && s.module.id != m.id) _writeSeparate(values, s, shift);
    }
    if (m.separate) {
      // The entry's own Duration, filled in already, waits aside.
      final own = _spans[t.durationModule?.id];
      if (own != null && (own.from != null || own.to != null || own.typed != null)) {
        final o = _own(t, own, null, shift);
        values[kStashKey] = {
          'start': o.start.millisecondsSinceEpoch,
          'end': o.end?.millisecondsSinceEpoch,
          'range': o.range,
        };
      }
      values
        ..remove(m.id)
        ..remove(spanKey(m.id))
        ..[kTimerKey] = m.id;
    }
    await provider.stopTimer(t.id);
    await provider.addEntry(t.id, values: values, running: true, note: note);
    widget.onChanged();
    if (mounted) Navigator.of(context).pop();
  }

  /// The entry's own start and end as [span] holds them. [base]: what the
  /// entry has now (null: nothing), kept when its timing is untouched, moved
  /// by [shift] days if the day was changed.
  _Own _own(Tracker t, _Span? span, TrackerEntry? base, int shift) {
    // A tracker without that Duration has no length: its time is the time
    // picked, by the date's own wheels.
    if (span == null) return (start: _start, end: null, running: false, range: null, kept: false);
    final from = span.from, to = span.to;
    final length = span.typed;
    if (base != null && !base.running && !span.touched) {
      // Untouched (only a value, a note, or the day changed): its own start,
      // end and pause.
      final end = base.endedAtDateTime;
      return (
        start: _shiftDays(base.startDateTime, shift),
        end: end == null ? null : _shiftDays(end, shift),
        running: false,
        range: base.values[kRangeKey] as String?,
        kept: true,
      );
    }
    if (base != null && base.running && !span.endTurned && !span.lengthEdited) {
      // A running timer whose start alone was moved keeps running (audit
      // 2026-11-13: it was saved ended).
      return (start: from ?? base.startDateTime, end: null, running: true, range: null, kept: false);
    }
    if (from != null && to != null) return (start: from, end: to, running: false, range: null, kept: false);
    if (length != null) {
      // A length alone belongs to the entry's time: it ends there when it is
      // filed by its end, or when only the day is kept (something just done);
      // else it starts there.
      if (span.module.wholeOnEndDay || !t.withTime) {
        var start = _start.subtract(length);
        var end = _start;
        // One filed by its start stays on the day picked: a length longer
        // than the day so far starts at the day's beginning instead of the
        // day before (audit 2026-11-10: 8 h at 07:00 landed on yesterday).
        if (!span.module.wholeOnEndDay && !DateUtils.isSameDay(start, _start)) {
          start = DateTime(_start.year, _start.month, _start.day);
          end = start.add(length);
        }
        return (start: start, end: end, running: false, range: kRangeNone, kept: false);
      }
      return (start: _start, end: _start.add(length), running: false, range: kRangeNone, kept: false);
    }
    if (from != null) return (start: from, end: null, running: false, range: kRangeStart, kept: false);
    if (to != null) return (start: to, end: null, running: false, range: kRangeEnd, kept: false);
    return (start: _start, end: null, running: false, range: null, kept: false);
  }

  /// A separate Duration's length and span into [values].
  void _writeSeparate(Map<String, Object?> values, _Span s, int shift) {
    final id = s.module.id;
    if (!s.touched) {
      final chosen = values[spanKey(id)];
      if (shift != 0 && chosen is Map) {
        values[spanKey(id)] = {
          for (final e in chosen.entries)
            '${e.key}': _shiftDays(DateTime.fromMillisecondsSinceEpoch((e.value as num).toInt()), shift)
                .millisecondsSinceEpoch,
        };
      }
      return;
    }
    final from = s.from, to = s.to;
    final length = from != null && to != null ? to.difference(from) : s.typed;
    length == null ? values.remove(id) : values[id] = length.inMilliseconds / 60000;
    final chosen = {
      if (from != null) 'from': from.millisecondsSinceEpoch,
      if (to != null) 'to': to.millisecondsSinceEpoch,
    };
    chosen.isEmpty ? values.remove(spanKey(id)) : values[spanKey(id)] = chosen;
  }

  Future<void> _save(Tracker t) async {
    final values = _valuesToSave(t);
    final existing = widget.existing;
    final shift = _shifted;
    final own = _spans[t.durationModule?.id];
    // The separate Duration a running entry is timing, and whether it goes on.
    final timed = existing != null && existing.running ? existing.values[kTimerKey] as String? : null;
    final timer = _spans[timed];
    final goesOn = timer != null && !timer.endTurned && !timer.lengthEdited;
    for (final s in _spans.values) {
      if (!s.own && !(goesOn && s == timer)) _writeSeparate(values, s, shift);
    }
    // What the entry's own start and end are now: put aside while a separate
    // Duration is timed.
    final base = existing == null
        ? null
        : timer == null
            ? existing
            : existing.spanOf(t.durationModule ?? const ModuleDef(id: '', name: '', type: ModuleType.duration));
    // Nothing was put aside: there's nothing of its own to keep.
    final kept = timer == null || existing!.values[kStashKey] != null ? base : null;
    final o = _own(t, own, kept, shift);
    var start = o.start;
    var end = o.end;
    var running = o.running;
    if (goesOn) {
      // Still timing: the entry's start and end are the timer's, its own
      // Duration aside.
      if (own != null && (o.range != null || o.end != null)) {
        values[kStashKey] = {
          'start': o.start.millisecondsSinceEpoch,
          'end': o.end?.millisecondsSinceEpoch,
          'range': o.range,
        };
      } else {
        values.remove(kStashKey);
      }
      values.remove(kRangeKey);
      start = timer.from ?? existing!.startDateTime;
      end = null;
      running = true;
    } else {
      values
        ..remove(kTimerKey)
        ..remove(kStashKey)
        ..remove(kRangeKey);
      if (o.range != null) values[kRangeKey] = o.range;
    }
    // The entry's time, where it isn't what the start or end says. A second
    // Duration's timer ended here leaves the entry where it started, as Stop
    // does (audit 2026-11-30: the entry moved to the first Duration's day).
    final ended = timer != null && !goesOn;
    final derived = t.wholeOnEndDay ? (end ?? start) : start;
    values.remove(kTimeKey);
    if (t.withTime) {
      if ((_timeChosen || ended) && _start != derived) values[kTimeKey] = _start.millisecondsSinceEpoch;
    } else if ((ended || _timeChosen && !(own?.touched ?? false)) && !DateUtils.isSameDay(_start, derived)) {
      // Only the day: kept while the Duration it differs from is untouched.
      values[kTimeKey] = _start.millisecondsSinceEpoch;
    }
    final note = _note.text.trim();
    final provider = context.read<TrackersProvider>();
    if (existing == null) {
      await provider.addEntry(t.id, values: values, start: start, endedAt: end, running: running, note: note);
    } else if (o.kept && !goesOn) {
      await provider.updateEntry(existing.copyWith(
        values: values,
        start: start.millisecondsSinceEpoch,
        endedAt: end?.millisecondsSinceEpoch,
        clearEndedAt: end == null,
        running: false,
        clearPausedAt: existing.running,
        pausedMs: timer == null ? null : 0,
        note: note.isEmpty ? null : note,
        clearNote: note.isEmpty,
      ));
    } else {
      final keepsPause = running && existing.running;
      // A paused timer moved to another day takes its pause along (audit
      // 2026-11-30: a day was added to its length).
      final pause = existing.pausedAt;
      final movedPause = keepsPause && shift != 0 && pause != null
          ? _shiftDays(DateTime.fromMillisecondsSinceEpoch(pause), shift).millisecondsSinceEpoch
          : null;
      await provider.updateEntry(existing.copyWith(
        values: values,
        start: start.millisecondsSinceEpoch,
        endedAt: end?.millisecondsSinceEpoch,
        clearEndedAt: end == null,
        running: running,
        pausedAt: movedPause,
        // A length typed or set by the wheels is the whole length: no pause
        // left to take off it. A timer still running keeps its pauses.
        pausedMs: keepsPause ? null : (end != null || timer != null ? 0 : null),
        clearPausedAt: !keepsPause && (end != null || !running),
        note: note.isEmpty ? null : note,
        clearNote: note.isEmpty,
      ));
    }
    widget.onChanged();
    if (mounted) Navigator.of(context).pop();
  }

  /// A start or end turned on its wheels (a new time of day on that moment's
  /// own day) or picked on its date chip ([picked]). The end the entry is filed
  /// by keeps its day, a Duration filed by its start its start's, one filed by
  /// its end (sleep) its end's; the other's day follows from the two times (an
  /// end earlier in the day than the start is the next day's, the same time no
  /// time between them), unless it was picked. The length is worked out. With
  /// one end alone chosen, a length already there places the other, which then
  /// follows it until it is chosen too.
  void _setRange(Tracker t, _Span s, {DateTime? from, DateTime? to, bool picked = false}) {
    setState(() {
      if (from != null) {
        s.from = from;
        s.startTurned = s.fromChosen = true;
      }
      if (to != null) {
        s.to = to;
        s.endTurned = s.toChosen = true;
      }
      final length = s.running ? null : s.typed;
      if (length != null && from != null && !s.toChosen) {
        s.to = from.add(length);
        s.markDated();
      } else if (length != null && to != null && !s.fromChosen) {
        s.from = to.subtract(length);
        s.markDated();
      } else {
        final onEnd = s.module.wholeOnEndDay;
        final other = onEnd ? from : to;
        if (picked && other != null) {
          // A day the times don't say is the person's: it stays.
          final says = s.implied;
          s.dated = says == null || !DateUtils.isSameDay(says, other);
        }
        if (!s.dated) {
          final says = s.implied;
          if (says != null) onEnd ? s.from = says : s.to = says;
        }
        final a = s.from, b = s.to;
        if (a != null && b != null) {
          // Seconds a wheel doesn't show don't put the end before the start.
          if (_Span._minute(a) == _Span._minute(b)) s.to = a;
          if (s.reversed) {
            s.hours.text = s.minutes.text = '';
          } else {
            s.write(s.to!.difference(a));
          }
        }
      }
      _followTime(t, s);
    });
  }

  /// A start's or end's date chip tapped: the app's date picker, the time of
  /// day kept (an empty one takes [at]'s).
  Future<void> _pickRangeDate(Tracker t, _Span s, DateTime at, {required bool isFrom}) async {
    final day = await pickSheetDate(context, at);
    if (!mounted || day == null) return;
    // The same day again changes nothing (audit 2026-11-30: it counted as a
    // change, and a timer's pause was lost).
    final had = isFrom ? s.from : s.to;
    if (had != null && DateUtils.isSameDay(had, day)) return;
    final moment = DateTime(day.year, day.month, day.day, at.hour, at.minute);
    _setRange(t, s, from: isFrom ? moment : null, to: isFrom ? null : moment, picked: true);
  }

  /// Back to the day the times say.
  void _resetRangeDate(Tracker t, _Span s) {
    final says = s.implied;
    if (says == null) return;
    s.dated = false;
    s.module.wholeOnEndDay ? _setRange(t, s, from: says) : _setRange(t, s, to: says);
  }

  void _sayReversed() =>
      AppNotice.of(context).show(AppLocalizations.of(context)!.endBeforeStart, kind: NoticeKind.failure);

  /// The dates of a Duration's start and end, a plain chip each over its time
  /// of day, the start on the left as there (developer, 2026-11-30: "a date
  /// chip to each start and finish regardless"); each "--" until its end is
  /// chosen. The one the entry isn't filed by shows the way back where it was
  /// picked onto another day than the times say. Both red while the end is
  /// before the start. One under the other where two don't fit whole.
  Widget _rangeDates(Tracker t, _Span s, String Function(String) key, DateTime from, DateTime to) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final fa = isFaUi(context);
    final calendar = context.read<SettingsProvider>().calendar;
    final ink = s.reversed ? Colors.white : scheme.onSurface;
    final style = TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: ink);
    String text(DateTime? d) =>
        d == null ? _kBlank : [for (final (part, _) in dayWithYearParts(d, calendar, fa)) part].join('/');

    Widget chip({required bool isFrom}) {
      final value = isFrom ? s.from : s.to;
      final reset = s.dated && isFrom == s.module.wholeOnEndDay && s.implied != null;
      return Semantics(
        label: isFrom ? l.startDate : l.endDate,
        container: true,
        child: GestureDetector(
          key: ValueKey(key(isFrom ? 'rangeFromDate' : 'rangeToDate')),
          behavior: HitTestBehavior.opaque,
          onTap: () => _pickRangeDate(t, s, isFrom ? from : to, isFrom: isFrom),
          child: Directionality(
            textDirection: uiTextDirection(fa),
            child: Container(
              height: _fieldHeight,
              decoration: BoxDecoration(
                color: s.reversed ? kStrongRed : scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (!reset)
                    ImageIcon(AppIcons.calendar, size: 18, color: ink)
                  else
                    Semantics(
                      button: true,
                      label: l.clear,
                      excludeSemantics: true,
                      child: GestureDetector(
                        key: ValueKey(key(isFrom ? 'rangeFromDateReset' : 'rangeToDateReset')),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _resetRangeDate(t, s),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: ImageIcon(AppIcons.undo, size: 17, color: s.reversed ? Colors.white : kStrongRed),
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  InkText(text(value), style: style),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // The widest a chip gets: the way back, the gap and the longer date.
    final widest = math.max(inkTextWidth(context, text(from), style), inkTextWidth(context, text(to), style));
    final beside = 29 + 8 + widest + 2 * 6 + 2 <= (_rowWidth - kSheetRowGap) / 2;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: beside
          ? Row(
              children: [
                Expanded(child: chip(isFrom: true)),
                const SizedBox(width: kSheetRowGap),
                Expanded(child: chip(isFrom: false)),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [chip(isFrom: true), const SizedBox(height: kSheetRowGap), chip(isFrom: false)],
            ),
    );
  }

  /// Until the person chooses the entry's time, it is what the entry's own
  /// Duration says: its end where it's filed by its end, else its start. Where
  /// only the day is kept, the entry's date is that one's day.
  void _followTime(Tracker t, _Span s) {
    if (!s.own) return;
    final moment = s.module.wholeOnEndDay ? (s.to ?? s.from) : (s.from ?? s.to);
    if (moment == null) return;
    if (!t.withTime) {
      _start = DateTime(moment.year, moment.month, moment.day, _start.hour, _start.minute);
    } else if (!_timeChosen) {
      _start = moment;
    }
  }

  /// A length typed: the start keeps its place and the end follows (the end
  /// keeps its own when it alone was chosen); with neither, neither is filled
  /// in.
  void _lengthTyped(Tracker t, _Span s) {
    final length = s.typed;
    s.lengthEdited = true;
    if (length == null) return;
    setState(() {
      // The typed length wins over the wheels from here.
      s.startTurned = s.endTurned = false;
      final from = s.from, to = s.to;
      if (from != null && (s.fromChosen || !s.toChosen)) {
        s.to = from.add(length);
        s.toChosen = false;
      } else if (to != null) {
        s.from = to.subtract(length);
        s.fromChosen = false;
      }
      s.markDated();
      _followTime(t, s);
    });
  }

  /// The length erased; with both ends chosen, the one the entry isn't filed
  /// by goes too (the two would say the length again).
  void _clearLength(Tracker t, _Span s) {
    setState(() {
      s.hours.text = '';
      s.minutes.text = '';
      s.lengthEdited = true;
      if (s.from != null && s.to != null) {
        if (s.module.wholeOnEndDay) {
          s.from = null;
          s.fromChosen = false;
        } else {
          s.to = null;
          s.toChosen = false;
        }
      }
      s.dated = false;
      _followTime(t, s);
    });
  }

  /// The start and end erased; the length and the entry's time stay.
  void _clearRange(_Span s) {
    setState(() {
      s.from = s.to = null;
      s.fromChosen = s.toChosen = false;
      s.startTurned = s.endTurned = true;
      s.dated = false;
    });
  }

  /// [child] with an eraser at its end while [filled], and as much room at its
  /// start, so what it holds stays centered as the eraser comes and goes.
  /// [lead], [trail]: which of the two rooms it has here.
  Widget _erasable({
    required Widget child,
    bool filled = false,
    String? key,
    VoidCallback? onClear,
    bool lead = true,
    bool trail = true,
  }) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (lead) const SizedBox(width: _kEraserWidth),
          Expanded(child: child),
          if (trail)
            SizedBox(
              width: _kEraserWidth,
              child: !filled
                  ? null
                  : Semantics(
                      button: true,
                      label: AppLocalizations.of(context)!.clear,
                      excludeSemantics: true,
                      child: GestureDetector(
                        key: ValueKey<String>(key!),
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          Haptics.tap(context);
                          onClear!();
                        },
                        child: const Center(child: ImageIcon(AppIcons.eraser, size: 18, color: kStrongRed)),
                      ),
                    ),
            ),
        ],
      );

  Future<void> _delete(Tracker t) async {
    final l = AppLocalizations.of(context)!;
    final ok = await confirmDeleteSheet(context, title: l.deleteEntry, message: l.deleteEntryMessage);
    if (!ok || !mounted) return;
    final provider = context.read<TrackersProvider>();
    final entry = widget.existing!;
    final notice = AppNotice.of(context);
    await provider.deleteEntry(t.id, entry.id);
    widget.onChanged();
    notice.show(l.entryDeleted, actionLabel: l.undo, onAction: () => provider.updateEntry(entry));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.watch<TrackersProvider>().trackerById(widget.trackerId);
    if (t == null) {
      return Padding(padding: const EdgeInsets.all(24), child: InkText(l.trackerGone, textAlign: TextAlign.center));
    }
    final changed = !_editing || _state() != _startState;
    final reversed = _spans.values.any((s) => s.reversed);
    return PinnedActionsSheet(
      actions: SheetActions(
        saveKey: const ValueKey('saveEntry'),
        saveLabel: _editing ? l.saveChanges : l.save,
        ready: changed && !reversed,
        onSave: !changed ? null : (reversed ? _sayReversed : () => _save(t)),
      ),
      // Delete belongs with Cancel and Save: one section of buttons.
      above: !_editing
          ? null
          : OutlinedButton.icon(
              key: const ValueKey('deleteEntry'),
              icon: const ImageIcon(AppIcons.trash, size: 18),
              style: OutlinedButton.styleFrom(
                overlayColor: Colors.transparent,
                minimumSize: const Size.fromHeight(kSheetButtonHeight),
                foregroundColor: Colors.white,
                backgroundColor: kStrongRed,
                side: BorderSide.none,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => _delete(t),
              label: InkText(l.delete),
            ),
      children: [
        TrackerHeading(tracker: t),
        const SizedBox(height: kSheetTitleGap),
        for (final m in t.modules) ..._moduleBlock(t, m, 0),
        _whenRow(t),
        const SizedBox(height: kSheetRowGap),
        NoteSection(fold: _noteFold),
      ],
    );
  }

  Widget _noteField(TextEditingController c, String hint, String key) =>
      MultiLineField(controller: c, hint: hint, fieldKey: ValueKey(key), followLanguage: true);

  void _setTime(int hour, int minute) => setState(() {
        _start = DateTime(_start.year, _start.month, _start.day, hour, minute);
        _timeChosen = true;
      });

  /// The entry's date, and its time on two wheels when the tracker records
  /// the time; a tracker that records only the day shows no time, timed or
  /// not (developer, 2026-11-10).
  Widget _whenRow(Tracker t) {
    final scheme = Theme.of(context).colorScheme;
    final today = DateUtils.isSameDay(_start, DateTime.now());
    // The entry's time, whatever its Durations say (developer, 2026-11-30).
    final withTime = t.withTime;
    final wheelStyle = TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: scheme.onSurface);
    final l = AppLocalizations.of(context)!;
    final fa = isFaUi(context);
    // Each a part of the time's cut chip, its value centered with room
    // around it (developer, 2026-11-10: the two sat cramped with a colon).
    Widget wheel(int value, int count, ValueChanged<int> onChanged) => Container(
          width: 56,
          color: scheme.surfaceContainerHigh,
          child: DayWheel(
            value: value,
            count: count,
            loop: true,
            labelOf: (i) => context.digits(i.toString().padLeft(2, '0')),
            onChanged: onChanged,
            style: wheelStyle,
          ),
        );
    final dateText = [
      for (final (part, _) in dayWithYearParts(_start, context.read<SettingsProvider>().calendar, fa)) part
    ].join('/');
    // The date in one plain chip: the calendar (or, on another day, the way
    // back to today) and the date (developer, 2026-11-14: cut chips only on
    // the Now box's date). A tap anywhere on it picks the date.
    final dateChip = GestureDetector(
      key: const ValueKey('entryDate'),
      behavior: HitTestBehavior.opaque,
      onTap: _pickDate,
      child: Directionality(
        textDirection: uiTextDirection(fa),
        child: Container(
          height: _fieldHeight,
          decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: _kDatePad),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (today)
                ImageIcon(AppIcons.calendar, size: 18, color: scheme.onSurface)
              else
                Semantics(
                  button: true,
                  label: l.today,
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: const ValueKey('entryDateReset'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _moveTo(DateTime.now()),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: ImageIcon(AppIcons.undo, size: 17, color: kStrongRed),
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              InkText(dateText, style: wheelStyle),
            ],
          ),
        ),
      ),
    );
    if (!withTime) return NoteRow(fold: _noteFold, field: SizedBox(height: _fieldHeight, child: dateChip));

    // The time: hour and minute on two wheels with a colon, one part, as
    // wide as they are and no wider (a colon in a Center took the row's
    // room and squeezed the date: audit 2026-11-17). Hours and minutes read
    // left to right in both languages.
    final timeChip = SizedBox(
      width: _kTimeWidth,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SplitChip(
          key: const ValueKey('entryTime'),
          height: _fieldHeight,
          parts: [
            Container(
              color: scheme.surfaceContainerHigh,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  wheel(_start.hour, 24, (h) => _setTime(h, _start.minute)),
                  SizedBox(width: _kColonWidth, child: Center(child: InkText(':', style: wheelStyle))),
                  wheel(_start.minute, 60, (m) => _setTime(_start.hour, m)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    // The date and the time share a row when the date fits whole beside the
    // time, else the time goes under it, never a number cut (P15); the Note
    // chip has the whole row under them (developer, 2026-11-18: the time on
    // a row of its own left a gap and looked orphaned).
    // (The reset's icon is its widest case: 17 and 6 round it.)
    final need = 2 * _kDatePad + 29 + 8 + inkTextWidth(context, dateText, wheelStyle) + 2;
    final together = need + kSheetRowGap + _kTimeWidth <= _rowWidth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (together)
          SizedBox(
            height: _fieldHeight,
            child: Row(children: [Expanded(child: dateChip), const SizedBox(width: kSheetRowGap), timeChip]),
          )
        else ...[
          SizedBox(height: _fieldHeight, child: dateChip),
          const SizedBox(height: kSheetRowGap),
          Align(alignment: AlignmentDirectional.centerStart, child: timeChip),
        ],
        const SizedBox(height: kSheetRowGap),
        NoteRow.alone(fold: _noteFold, height: _fieldHeight),
      ],
    );
  }

  /// A module's rows: its input, its description's chip, its note; then,
  /// for a Choice, each picked option's modules in a box a step up, titled
  /// by the option (developer, 2026-11-13: nested tracking).
  List<Widget> _moduleBlock(Tracker t, ModuleDef m, int depth) {
    final l = AppLocalizations.of(context)!;
    final desc = m.description.trim();
    // The description is joined under the input, unless the last option's
    // own modules are open between them.
    final lastOpen = m.type == ModuleType.choice &&
        m.choices.isNotEmpty &&
        _opensBelow(m, m.choices.last, _picks(m).toSet());
    final joined = desc.isNotEmpty && !lastOpen;
    return [
      // The person's own words on what the module records: a chip of the
      // module's, under it, square where they meet (developer, 2026-11-10);
      // a Flag's stands alone (a Flag has no input).
      if (!m.isFlag) ...[
        KeyedSubtree(
          key: ValueKey('module_${m.id}'),
          child: _moduleInput(m, joined: joined, depth: depth),
        ),
        if (desc.isNotEmpty) ...[
          SizedBox(height: joined ? kPartGap : kSheetRowGap),
          DescriptionChip(key: ValueKey('description_${m.id}'), text: desc, joined: joined),
        ],
        const SizedBox(height: kSheetRowGap),
      ] else if (desc.isNotEmpty) ...[
        DescriptionChip(key: ValueKey('description_${m.id}'), text: desc),
        const SizedBox(height: kSheetRowGap),
      ],
      if (m.noteEnabled && !m.isFlag) ...[
        _noteField(_notes[m.id]!, isUntitled(m) ? l.noteLabel : l.noteOn(m.name.trim()), 'note_${m.id}'),
        const SizedBox(height: kSheetRowGap),
      ],
    ];
  }

  /// What [o] holds, full width under the option's name (developer,
  /// 2026-11-13: nested tracking; set in from the start, it was too narrow
  /// on a small screen).
  /// [key]: by its Choice and the option's place (two options may share a
  /// label; audit 2026-11-13).
  Widget _heldBox(Tracker t, ChoiceOption o, int depth, {required Key key}) {
    final rows = [for (final c in o.modules) ..._moduleBlock(t, c, depth)];
    // The block's own gap follows it.
    if (rows.isNotEmpty && rows.last is SizedBox) rows.removeLast();
    return KeyedSubtree(
      key: key,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      ),
    );
  }

  /// A Duration an option holds: its length on wheels, as the module's
  /// format has them (hours and minutes, minutes alone, or hours in quarters),
  /// as the Duration of a whole entry is (developer, 2026-11-17: no typed cut
  /// chip; 2026-11-18: a format of minutes asks for minutes only), beside its
  /// name.
  Widget _heldLength(ModuleDef m, bool joined) {
    final scheme = Theme.of(context).colorScheme;
    final (hours, minutes) = _held[m.id]!;
    // The length, in minutes, from the two fields (the hours may be a
    // quarter: 1.25).
    final total = (((parseNumber(hours.text) ?? 0) * 60).round() + (parseNumber(minutes.text) ?? 0).round()).clamp(0, 99999);
    final style = TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: scheme.onSurface);
    // Nothing until chosen (developer, 2026-11-30).
    final empty = hours.text.isEmpty && minutes.text.isEmpty;
    Widget wheel(String key, int value, int count, ValueChanged<int> onChanged,
            {bool loop = true, String Function(int)? label}) =>
        Expanded(
          child: DayWheel(
            key: ValueKey(key),
            value: value,
            count: count,
            loop: loop,
            blank: empty ? _kBlank : null,
            labelOf: label ?? (i) => context.digits(i.toString().padLeft(2, '0')),
            onChanged: onChanged,
            style: style,
          ),
        );
    final h = (total ~/ 60).clamp(0, 99), min = total % 60;
    final wheels = switch (m.format) {
      GoalUnit.hoursMinutes => [
          wheel('heldHours_${m.id}', h, 100, (v) {
            hours.text = '$v';
            minutes.text = '$min';
          }, loop: false),
          Center(child: InkText(':', style: style)),
          wheel('heldMinutes_${m.id}', min, 60, (v) {
            hours.text = '$h';
            minutes.text = '$v';
          }),
        ],
      GoalUnit.minutes => [
          wheel('heldMinutes_${m.id}', total.clamp(0, 999), 1000, (v) {
            hours.text = '';
            minutes.text = '$v';
          }, loop: false),
        ],
      GoalUnit.hours => [
          wheel('heldHours_${m.id}', (total / 15).round().clamp(0, 400), 401, (q) {
            hours.text = exactNumber(q / 4);
            minutes.text = '';
          }, loop: false, label: (i) => context.digits(exactNumber(i / 4))),
        ],
    };
    return _named(
      m,
      joined,
      SplitChip(
        height: _fieldHeight,
        squareBottom: joined,
        parts: [
          Expanded(
            child: ColoredBox(
              color: scheme.surfaceContainerHigh,
              child: _erasable(
                filled: !empty,
                key: 'heldClear_${m.id}',
                onClear: () {
                  hours.text = '';
                  minutes.text = '';
                },
                // A time reads left to right in both languages.
                child: Directionality(textDirection: TextDirection.ltr, child: Row(children: wheels)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The module's input; [joined]: its description's chip sits under it, so
  /// its bottom corners are square.
  Widget _moduleInput(ModuleDef m, {bool joined = false, int depth = 0}) {
    final l = AppLocalizations.of(context)!;
    switch (m.type) {
      case ModuleType.yesNo:
        return _named(
          m,
          joined,
          SegmentedPills<bool>(
            key: ValueKey('yesNo_${m.id}'),
            radius: 12,
            squareBottom: joined,
            fillHeight: true,
            options: {true: l.yes, false: l.no},
            selected: _values[m.id] as bool?,
            onChanged: (v) => _set(m.id, v),
          ),
          labels: [l.yes, l.no],
        );
      case ModuleType.number:
        return _numberInput(m, joined);
      case ModuleType.duration:
        final t = context.read<TrackersProvider>().trackerById(widget.trackerId)!;
        return t.isNested(m.id) ? _heldLength(m, joined) : _lengthRow(t, _spans[m.id]!, joined);
      case ModuleType.choice:
        return _choiceRows(m, joined, depth);
      case ModuleType.flag:
        return const SizedBox.shrink();
    }
  }

  /// A pick with its module's title on a tile at the start; untitled, the
  /// pick alone (its options say what it is).
  /// [labels]: the pick's options as pills; when they don't fit whole
  /// beside the name, the name takes its own row above them (audit
  /// 2026-11-10: a long title squeezed Yes and No to a letter a line).
  Widget _named(ModuleDef m, bool joined, Widget pick, {List<String>? labels}) {
    if (isUntitled(m)) return _rowOf(pick);
    final fits = labels == null ||
        _fitsOneLine(labels, labels.length, _rowWidth - _nameWidth(m), between: 3, inset: 3);
    if (fits) return _rowOf(NamedChoice(name: m.name.trim(), squareBottom: joined, child: pick));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _rowOf(NameTile(text: m.name.trim())),
        const SizedBox(height: kSheetRowGap),
        _rowOf(pick),
      ],
    );
  }

  Widget _numberInput(ModuleDef m, bool joined) {
    final c = _numbers[m.id]!;
    final field = InkField(
      controller: c,
      hint: moduleName(AppLocalizations.of(context)!, m),
      builder: (text) => TextField(
        contextMenuBuilder: deviceTextMenu,
        key: ValueKey('number_${m.id}'),
        controller: c,
        focusNode: _node('number_${m.id}'),
        inputFormatters: [LengthLimitingTextInputFormatter(kNumberMaxChars)],
        keyboardType: TextInputType.numberWithOptions(decimal: m.decimals > 0, signed: true),
        textInputAction: TextInputAction.next,
        // The next field, never a button: the keyboard stays.
        onEditingComplete: () => focusNextField(_node('number_${m.id}')),
        decoration: entryFieldDecoration(
          context,
          shown: text,
          squareBottom: joined,
          // A part of the unit's cut chip: square where they meet.
          radius: m.unit.isEmpty ? 12 : 0,
          suffixIcon: ClearWhenFilled(controller: c, onClear: c.clear),
        ),
      ),
    );
    if (m.unit.isEmpty) return SizedBox(height: _fieldHeight, child: field);
    // The number and its unit, one cut chip (developer, 2026-11-14: a chip of
    // its own looked like another thing).
    return SplitChip(
      height: _fieldHeight,
      squareBottom: joined,
      parts: [
        Expanded(child: field),
        Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          color: context.raisedBy(2),
          child: InkText(m.unit, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  /// A Duration of the tracker's own: its length, hours and minutes, two parts of one
  /// field; under it its start and end, times of day on wheels, the length
  /// worked out from them (developer, 2026-11-11). A timer that is running
  /// stays running until a length or an end is set.
  Widget _lengthRow(Tracker t, _Span s, bool joined) {
    // The keys of the entry's own Duration's parts are the plain ones.
    String key(String name) => s.own ? name : '${name}_${s.module.id}';
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final wheelStyle = TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: scheme.onSurface);
    // On the chip's own tone (its painter draws the parts and the cut).
    Widget wheel(String key, int value, int count, ValueChanged<int> onChanged,
            {bool loop = true, String Function(int)? label, bool blank = false}) =>
        Expanded(
          child: DayWheel(
            key: ValueKey(key),
            value: value,
            count: count,
            loop: loop,
            blank: blank ? _kBlank : null,
            labelOf: label ?? (i) => context.digits(i.toString().padLeft(2, '0')),
            onChanged: onChanged,
            style: wheelStyle,
          ),
        );
    DateTime at(DateTime d, {int? h, int? m}) => DateTime(d.year, d.month, d.day, h ?? d.hour, m ?? d.minute);
    // A time reads left to right in both languages, its hour and minute one
    // part with a colon, no cut between them (developer, 2026-11-14).
    Widget time(List<Widget> wheels) => Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              wheels[0],
              Center(child: InkText(':', style: wheelStyle)),
              wheels[1],
            ],
          ),
        );
    // What the length wheels stand on: the typed length, else (a timer
    // still running, nothing typed) how long it has run, else nothing.
    final shown = s.typed ?? (s.running ? widget.existing?.length(now: DateTime.now()) : null);
    final mins = shown?.inMinutes ?? 0;
    // A Duration that isn't the tracker's main module starts out empty
    // (developer, 2026-11-30).
    final noLength = shown == null && t.primary?.id != s.module.id;
    // Where an empty start or end begins when tapped or turned: the entry's
    // time, and for the end the time now, on the entry's day.
    final now = DateTime.now();
    final from = s.from ?? _start;
    final to = s.to ?? DateTime(_start.year, _start.month, _start.day, now.hour, now.minute);
    void writeLength(String hours, String minutes) {
      s.hours.text = hours;
      s.minutes.text = minutes;
      _lengthTyped(t, s);
    }

    final Widget lengthWheels = switch (s.module.format) {
      GoalUnit.hoursMinutes => time([
          wheel(key('lengthHours'), (mins ~/ 60).clamp(0, 99), 100, (h) => writeLength('$h', '${mins % 60}'),
              loop: false, blank: noLength),
          wheel(key('lengthMinutes'), mins % 60, 60, (m) => writeLength('${mins ~/ 60}', '$m'), blank: noLength),
        ]),
      GoalUnit.minutes => Row(children: [
          wheel(key('lengthMinutes'), mins.clamp(0, 999), 1000, (m) => writeLength('', '$m'), loop: false, blank: noLength),
        ]),
      // Hours in quarters: a wheel can't take a typed 1.37.
      GoalUnit.hours => Row(children: [
          wheel(key('lengthHours'), (mins / 15).round().clamp(0, 400), 401, (q) => writeLength(exactNumber(q / 4), ''),
              loop: false, label: (i) => context.digits(exactNumber(i / 4)), blank: noLength),
        ]),
    };
    // The start and end are folded away until asked for, and stay as left
    // (developer, 2026-11-30: "not as useful as the timer or the duration
    // input"); an end before the start holds them open.
    final open = s.reversed ||
        (_rangeOpen[s.module.id] ?? context.read<SettingsProvider>().sectionOpen(_rangeSection(s)) ?? false);
    final holds = s.from != null || s.to != null;
    // Several of the tracker's own: each says which it is, on a tile over
    // its rows. One alone needs no name.
    final named = t.durations.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (named) ...[
          _rowOf(NameTile(text: moduleName(l, s.module), squareBottom: true)),
          const SizedBox(height: kPartGap),
        ],
        // The length as the module's format has it (hours and minutes, minutes
        // or hours), on wheels as a time of day is, not as typed numbers
        // (developer, 2026-11-17), and, on a new entry, a play button that
        // starts the timer instead.
        SplitChip(
          height: _fieldHeight,
          squareTop: named,
          squareBottom: joined && !open,
          parts: [
            Expanded(
              child: ColoredBox(
                color: scheme.surfaceContainerHigh,
                // A running timer's length is the clock's, not to be erased.
                child: _erasable(
                  filled: !s.running && s.typed != null,
                  key: key('clearLength'),
                  onClear: () => _clearLength(t, s),
                  child: lengthWheels,
                ),
              ),
            ),
            // Opens the start and end under it; tinted while they're folded
            // away with a time in them.
            Semantics(
              button: true,
              expanded: open,
              label: l.startToEnd,
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey(key('rangeToggle')),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Haptics.tap(context);
                  _toggleRange(s, !open);
                },
                child: Container(
                  width: 48,
                  alignment: Alignment.center,
                  color: !open && holds
                      ? Color.alphaBlend(scheme.primary.withValues(alpha: .35), scheme.surfaceContainerHigh)
                      : scheme.surfaceContainerHigh,
                  child: ChevronMark(
                    pointing: open ? AxisDirection.up : AxisDirection.down,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
            if (!_editing)
              Semantics(
                button: true,
                label: l.startTimer,
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey(key('startTimer')),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _startTimer(t, s.module),
                  child: Container(
                    width: 56,
                    alignment: Alignment.center,
                    color: scheme.primary,
                    child: TrackerIcon('play', size: 18, color: context.textOnStrong),
                  ),
                ),
              ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: !open
              ? const SizedBox(width: double.infinity)
              : Column(
                  key: _rangeKeys.putIfAbsent(s.module.id, GlobalKey.new),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: kSheetRowGap),
                    _rangeDates(t, s, key, from, to),
                    const SizedBox(height: kSheetRowGap),
                Semantics(
                  label: l.startToEnd,
                  container: true,
                  child: Directionality(
                    // The start always on the left, whatever the language (developer,
                    // 2026-11-18).
                    textDirection: TextDirection.ltr,
                    // Start, then end, an arrowhead-shaped cut between them, not an
                    // arrow (developer, 2026-11-14).
                    child: ArrowCutChip(
                      key: ValueKey(key('lengthRange')),
                      height: _fieldHeight,
                      squareBottom: joined,
                      color: scheme.surfaceContainerHigh,
                      from: _erasable(
                        trail: false,
                        child: time([
                          wheel(key('rangeFromH'), from.hour, 24, (h) => _setRange(t, s, from: at(from, h: h)), blank: s.from == null),
                          wheel(key('rangeFromM'), from.minute, 60, (m) => _setRange(t, s, from: at(from, m: m)), blank: s.from == null),
                        ]),
                      ),
                      to: _erasable(
                        filled: !s.running && (s.from != null || s.to != null),
                        key: key('clearRange'),
                        onClear: () => _clearRange(s),
                        lead: false,
                        child: time([
                          wheel(key('rangeToH'), to.hour, 24, (h) => _setRange(t, s, to: at(to, h: h)), blank: s.to == null),
                          wheel(key('rangeToM'), to.minute, 60, (m) => _setRange(t, s, to: at(to, m: m)), blank: s.to == null),
                        ]),
                      ),
                    ),
                  ),
                ),
                  ],
                ),
        ),
      ],
    );
  }

  /// A Choice: each option its own row, tinted while it's on (developer,
  /// 2026-11-14). One that holds modules is a section's head: on, it opens to
  /// show them under it. A single choice lets a tap on the picked one clear
  /// it; a multiple choice turns each on and off.
  Widget _choiceRows(ModuleDef m, bool joined, int depth) {
    final t = context.read<TrackersProvider>().trackerById(widget.trackerId)!;
    final on = _picks(m).toSet();
    final labels = [for (final c in m.choices) c.label];
    void tap(String label, int at) {
      // What this tap folds away may hold the field being written in.
      _leaveFolding([
        for (final (i, o) in m.choices.indexed)
          if (on.contains(o.label) && (m.multiSelect ? i == at : true)) _heldKey('${m.id}_$i'),
      ]);
      if (!m.multiSelect) {
        _set(m.id, on.contains(label) ? null : [label]);
      } else {
        final next = {...on};
        next.contains(label) ? next.remove(label) : next.add(label);
        _set(m.id, next.isEmpty ? null : [for (final c in labels) if (next.contains(c)) c]);
      }
      // Turned on with modules of its own: they open under it, and the sheet
      // goes there (developer, 2026-11-17).
      if (!on.contains(label) && m.choices[at].modules.isNotEmpty) _revealHeld(m, at);
    }

    final untitled = isUntitled(m);
    final last = m.choices.length - 1;
    // The title and the options are one cut column: a part gap apart and
    // square where they meet, until an option's own modules open between
    // two of them (developer, 2026-11-17).
    bool joinedAbove(int i) => i > 0 ? !_opensBelow(m, m.choices[i - 1], on) : !untitled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!untitled) _rowOf(NameTile(text: m.name.trim(), squareBottom: true)),
        for (final (i, o) in m.choices.indexed) ...[
          if (i > 0 || !untitled) SizedBox(height: joinedAbove(i) ? kPartGap : kSheetRowGap),
          // A cut chip with a theme-colored check while it's on (developer,
          // 2026-11-17). The last row meets the description under it, unless
          // its own modules are between.
          _rowOf(CheckCutChip(
            key: ValueKey('choice_${m.id}_$i'),
            label: o.label,
            on: on.contains(o.label),
            // Each option numbered.
            number: i + 1,
            squareTop: joinedAbove(i),
            squareBottom: !_opensBelow(m, o, on) && (i < last || joined),
            onTap: () => tap(o.label, i),
          )),
          if (o.modules.isNotEmpty)
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _opensBelow(m, o, on)
                  ? Padding(
                      key: _heldKey('${m.id}_$i'),
                      padding: const EdgeInsets.only(top: kSheetRowGap),
                      child: _heldBox(t, o, depth + 1, key: ValueKey('held_${m.id}_$i')),
                    )
                  : const SizedBox(width: double.infinity),
            ),
        ],
      ],
    );
  }

  /// The field being written in is inside one of [boxes], about to fold: the
  /// keyboard goes to another of the sheet's fields, if there is one.
  void _leaveFolding(List<GlobalKey> boxes) {
    final from = writtenField();
    if (from == null) return;
    bool inside(FocusNode node) {
      var found = false;
      node.context?.visitAncestorElements((e) {
        found = boxes.any((k) => k.currentContext == e);
        return !found;
      });
      return found;
    }

    if (!inside(from)) return;
    from.enclosingScope?.traversalDescendants.where((n) => isTextField(n) && !inside(n)).firstOrNull?.requestFocus();
  }

  /// Option [at] of [m] was just turned on and holds modules: once they have
  /// opened (a field that opens from a tap takes the focus only when it has
  /// finished opening), the sheet scrolls to them and the first field among
  /// them takes the focus (developer, 2026-11-17).
  Future<void> _revealHeld(ModuleDef m, int at) async {
    await _reveal(() => _heldKeys['${m.id}_$at']);
    if (!mounted) return;
    // The first module with something to type: a Number, a Duration's hours.
    for (final c in m.choices[at].modules) {
      final node = c.isNumber ? _nodes['number_${c.id}'] : null;
      if (node != null) {
        node.requestFocus();
        return;
      }
    }
  }

  /// What a tap just opened ([of]) scrolled into view, once it has opened.
  Future<void> _reveal(GlobalKey? Function() of) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    final box = of()?.currentContext;
    if (box == null || !box.mounted) return;
    final pos = Scrollable.maybeOf(box)?.position;
    final delta = inViewDelta(box, gapBelow: 12);
    if (pos != null && delta != null) {
      await pos.animateTo(
        (pos.pixels + delta).clamp(pos.minScrollExtent, pos.maxScrollExtent),
        duration: kSectionAnim,
        curve: Curves.easeInOutCubic,
      );
    }
  }

  /// [s]'s start and end opened, or folded away, and left so.
  void _toggleRange(_Span s, bool open) {
    setState(() => _rangeOpen[s.module.id] = open);
    context.read<SettingsProvider>().saveSectionOpen(_rangeSection(s), open);
    if (open) _reveal(() => _rangeKeys[s.module.id]);
  }

  static String _rangeSection(_Span s) => 'entryRange.${s.module.id}';

  /// [o] is picked and holds modules: they show under it.
  bool _opensBelow(ModuleDef m, ChoiceOption o, Set<String> on) => o.modules.isNotEmpty && on.contains(o.label);

  List<String> _picks(ModuleDef m) {
    final raw = _values[m.id];
    if (raw is String) return [raw];
    if (raw is List) return [for (final v in raw) '$v'];
    return const [];
  }
}
