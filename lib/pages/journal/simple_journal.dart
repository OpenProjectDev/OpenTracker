// lib/pages/journal/simple_journal.dart
// The Journal's page (developer, 2026-11-29): the app's day written large in
// one row at the start of the page, its day (the weekday's name and the
// number) and its month each a wheel (a tap shows that it turns; no year),
// and under it a big page to write on, saved as it is typed: no tile, the
// page's own background, ruled as three paragraphs while nothing is written on
// it, none of the day's entries holds a note and no caret is on it (developer,
// 2026-11-29; 2026-12-01). A line may
// start with a mark (note_format.dart), in its tool's color when it was
// written. A day holds one note; one
// that holds more (written before, or copied from entries) shows them one
// under another, each still its own note. Emptying a note and leaving it
// deletes it. At the page's foot, the notes the day's entries hold, each under
// its tracker (developer, 2026-11-30), always in view (developer, 2026-12-01);
// a tap opens the entry. The writing
// tools ([NoteToolbar]) work on the page of the app's day.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../app/app_bottom_bar.dart' show mainTab;
import '../../app/app_day.dart';
import '../../models/journal_note.dart';
import '../../models/module.dart' show noteKey;
import '../../models/period.dart';
import '../../models/tracker.dart';
import '../../models/tracker_entry.dart';
import '../../providers/journal_provider.dart';
import '../../providers/settings_provider.dart';
import '../../shared/calendar_text.dart';
import '../../shared/digits.dart';
import '../../shared/haptics.dart';
import '../../shared/ui/day_wheel.dart';
import '../../shared/ui/device_text_menu.dart';
import '../../shared/ui/entry_fields.dart';
import '../../shared/ui/fold_section.dart' show kSectionRowGap;
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/justified_chips.dart' show inkTextWidth;
import '../../shared/ui/surfaces.dart';
import '../tracker/entry_row.dart' show TrackerTitle;
import '../tracker/entry_sheet.dart' show showEntrySheet;
import '../tracker/note_text.dart';
import '../tracker/tracker_text.dart';
import 'note_attachments.dart';
import 'note_format.dart';
import 'note_marks.dart';
import 'note_toolbar.dart';

/// Asked to write (the bar's "+" on the simple view): the day's page takes the
/// keyboard, at once or when it is built.
final ValueNotifier<int> journalWriteAsked = ValueNotifier(0);

/// An ask no page has answered yet.
bool _writeOwed = false;

/// The bar's "+" on the Journal.
void askToWrite() {
  _writeOwed = true;
  journalWriteAsked.value++;
}

/// The Journal's tab in the bar.
const int _kTab = 2;

/// The pages built, for the tools to find the app's day's.
final Set<_SimpleDayPageState> _open = {};

/// A tool of the toolbar's, used on the app's day's page; whether it did
/// something.
bool useNoteTool(NoteTool tool) {
  for (final page in _open) {
    if (page.mounted && page._current) return page._use(tool);
  }
  return false;
}

/// An entry's own note and its modules', each line its own paragraph.
List<String> entryNoteLines(Tracker t, TrackerEntry e) => noteParagraphs([
      e.note ?? '',
      for (final m in t.valueModules)
        if (m.noteEnabled) '${e.values[noteKey(m.id)] ?? ''}',
    ]);

/// The date's size, the room a line of it takes, and a wheel's step from one
/// value to the next (past the fade's reach, so at rest only one shows).
const double _kDateSize = 24, _kDateHeight = 48, _kDateStep = 40;

/// Between the date's two words, and the room above the date.
const double _kDateGap = 4, _kDateTop = 32;

/// The day (its weekday and number) and the month of the app's day, each on a
/// wheel, in one row at the start of the page (developer, 2026-11-29: never one
/// above the other nor at the page's two ends; the feel of a paper calendar's
/// date). The month wheel runs on through the years; the day wheel goes round
/// within its month.
///
/// It keeps its size whatever the system's text size (it is large already).
/// Where the weekday in full doesn't fit the row, it is written short.
class SimpleJournalDate extends StatelessWidget {
  const SimpleJournalDate({super.key, required this.today});

  /// Today, so the date is written again when the day changes under it.
  final DateTime today;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.withNoTextScaling(child: AppDayBuilder(tab: _kTab, builder: _row));

  Widget _row(BuildContext context, DateTime? chosen) {
    final calendar = context.select<SettingsProvider, AppCalendar>((s) => s.calendar);
    // The words' order follows the date order.
    final order = context.select<SettingsProvider, DateOrder>((s) => s.dateOrder);
    final fa = isFaUi(context);
    final shown = chosen ?? today;
    final jalali = calendar == AppCalendar.jalali;
    final j = Jalali.fromDateTime(shown);
    final (year, month, day) = jalali ? (j.year, j.month, j.day) : (shown.year, shown.month, shown.day);
    int daysIn(int y, int m) => jalali ? Jalali(y, m).monthLength : DateUtils.getDaysInMonth(y, m);

    DateTime dateOf(int y, int m, int d) {
      final g = jalali ? Jalali(y, m, d).toDateTime() : DateTime(y, m, d);
      return DateTime(g.year, g.month, g.day);
    }

    // To [d] of month [m] of [y]: the day kept within the month.
    void go(int y, int m, int d) => setAppDay(dateOf(y, m, math.min(d, daysIn(y, m))));

    final style = Theme.of(context).textTheme.bodyLarge!.copyWith(
          fontSize: _kDateSize,
          fontWeight: FontWeight.w800,
          height: 1.2,
          color: Theme.of(context).colorScheme.onSurface,
        );
    final months = monthNames(calendar, fa);
    String number(int i) => uiDigits('${i + 1}'.padLeft(2, '0'), fa);
    double widest(Iterable<String> labels) =>
        labels.map((t) => inkTextWidth(context, t, style)).reduce(math.max) + 2;
    final length = daysIn(year, month);
    final at = year * 12 + month - 1;

    // Every weekday beside the widest number, so the width is every month's.
    final widestNumber = [for (var i = 0; i < 31; i++) number(i)]
        .reduce((a, b) => inkTextWidth(context, a, style) >= inkTextWidth(context, b, style) ? a : b);
    double dayWidthOf(String Function(DateTime, bool) weekday) =>
        widest([for (var i = 0; i < 7; i++) '${weekday(DateTime(2026, 1, 5 + i), fa)} $widestNumber']);
    final fullWidth = dayWidthOf(weekdayName);
    final monthWidth = widest(months);
    final dayFirst = order != DateOrder.mdy;

    final row = LayoutBuilder(
      key: const ValueKey('journalBigDate'),
      builder: (context, box) {
        // The widest weekday and month decide, so a weekday isn't written long
        // on one date and short on another.
        final short = fullWidth + _kDateGap + monthWidth > box.maxWidth;
        final weekday = short ? weekdayShortName : weekdayName;
        // The first wheel hugs its word, so the second is always a space after
        // it; the second has nothing after it and keeps room for any word.
        final dayWheel = SizedBox(
          width: dayFirst ? null : (short ? dayWidthOf(weekdayShortName) : fullWidth),
          height: _kDateHeight,
          // A new wheel for a month of another length: it stands on its day at once.
          child: KeyedSubtree(
            key: ValueKey('journalDays_$length'),
            child: DayWheel(
              key: const ValueKey('journalDayWheel'),
              value: day - 1,
              count: length,
              loop: true,
              step: _kDateStep,
              onBaseline: true,
              // The day of the week with its number: "Sunday 08".
              labelOf: (i) => '${weekday(dateOf(year, month, i + 1), fa)} ${number(i)}',
              hug: dayFirst,
              alignment: AlignmentDirectional.centerStart,
              style: style,
              onChanged: (i) => go(year, month, i + 1),
            ),
          ),
        );
        final monthWheel = SizedBox(
          width: dayFirst ? monthWidth : null,
          height: _kDateHeight,
          child: DayWheel(
            key: const ValueKey('journalMonthWheel'),
            value: at,
            count: at + 1200,
            min: at - 1200,
            step: _kDateStep,
            onBaseline: true,
            labelOf: (i) => months[i % 12],
            hug: !dayFirst,
            alignment: AlignmentDirectional.centerStart,
            style: style,
            onChanged: (i) => go(i ~/ 12, i % 12 + 1, day),
          ),
        );
        final (first, second) = dayFirst ? (dayWheel, monthWheel) : (monthWheel, dayWheel);
        return Row(children: [first, const SizedBox(width: _kDateGap), second]);
      },
    );
    // From the same edge as the page's rules and words, with room above it, as
    // the head of a diary's page.
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: _Sheet._side, top: _kDateTop),
      child: row,
    );
  }
}

/// One note being written on the page (or the blank page, before it is one).
class _Paper {
  _Paper({required this.serial, this.id, String text = ''})
      : known = text,
        clean = text,
        text = NoteTextController(text: text);

  /// Its number on the page, its own while it lasts: its field is known by it,
  /// not by its place, which changes as papers above it go (the field was
  /// built anew and lost the keyboard).
  final int serial;

  /// The note it writes; null until there is something to keep.
  String? id;

  /// The note's text as last read or written here: another one in the store
  /// was changed elsewhere.
  String known;

  /// The field's text as it last matched the store. Only a field that says
  /// something else is written: a page not showing isn't read afresh, and
  /// saved its old words over a restored note (audit 2026-12-01).
  String clean;

  final NoteTextController text;
  final FocusNode focus = FocusNode();
  final Key key = UniqueKey();
  String _seen = '';
  Timer? wait;

  /// Told its field's focus changed.
  VoidCallback left = () {};

  /// Its writes, one after another, and how many are still to finish.
  Future<void> writes = Future.value();
  int busy = 0;

  void dispose() {
    wait?.cancel();
    text.dispose();
    focus.dispose();
  }
}

/// The tool that writes marks of [kind].
NoteTool _toolOf(LineKind kind) => switch (kind) {
      LineKind.box => NoteTool.checkbox,
      LineKind.bullet => NoteTool.bullet,
      LineKind.number => NoteTool.number,
      LineKind.time => NoteTool.time,
      LineKind.header => NoteTool.header,
    };

/// A day's page in the simple view.
class SimpleDayPage extends StatefulWidget {
  const SimpleDayPage({super.key, required this.day, required this.notes, this.entries = const []});

  final DateTime day;

  /// The day's notes, from the morning on.
  final List<JournalNote> notes;

  /// The day's entries that hold a note, from the morning on.
  final List<(Tracker, TrackerEntry)> entries;

  @override
  State<SimpleDayPage> createState() => _SimpleDayPageState();
}

class _SimpleDayPageState extends State<SimpleDayPage> with WidgetsBindingObserver {
  final List<_Paper> _papers = [];
  late JournalProvider _journal;
  double _keyboard = 0;

  /// Running for a moment after the app comes back to the front.
  Timer? _returning;
  int _serial = 0;

  /// This is the page of the app's day.
  bool get _current => DateUtils.isSameDay(widget.day, appDay.value ?? DateTime.now());

  @override
  void initState() {
    super.initState();
    _open.add(this);
    WidgetsBinding.instance.addObserver(this);
    journalWriteAsked.addListener(_write);
    appDay.addListener(_away);
    mainTab.addListener(_away);
    _sync();
    // Built because the "+" was tapped with another day's page showing.
    if (_writeOwed && _current) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _write());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _journal = context.read<JournalProvider>();
  }

  @override
  void didUpdateWidget(SimpleDayPage old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _open.remove(this);
    WidgetsBinding.instance.removeObserver(this);
    journalWriteAsked.removeListener(_write);
    appDay.removeListener(_away);
    mainTab.removeListener(_away);
    _returning?.cancel();
    for (final p in _papers) {
      p.focus.removeListener(p.left);
      _save(p, leaving: true);
      p.dispose();
    }
    super.dispose();
  }

  /// The app going to the background: what is typed is kept.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _returning?.cancel();
    if (state == AppLifecycleState.resumed) {
      // On the way back the system drops the keyboard once more, in front
      // already, before it is restored.
      _returning = Timer(const Duration(milliseconds: 1500), () {});
      return;
    }
    // Gone to the background it counts as left, so an emptied note doesn't
    // come back if the app is then closed (audit 2026-11-30).
    for (final p in _papers) {
      _save(p, leaving: state == AppLifecycleState.paused);
    }
  }

  /// The keyboard put away by the person (Back): the field lets go, so a swipe
  /// turns the day again. Not when the system puts it away as the app is left
  /// or comes back: the field stays focused and the keyboard returns to it.
  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final now = View.of(context).viewInsets.bottom;
    final front = (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) == AppLifecycleState.resumed;
    final theirs = front && !(_returning?.isActive ?? false);
    if (now == 0 && _keyboard > 0 && theirs) _unfocus();
    _keyboard = now;
  }

  /// Another day or another tab: no field keeps the keyboard.
  void _away() {
    if (!_current || mainTab.value != _kTab) _unfocus();
  }

  void _unfocus() {
    for (final p in _papers) {
      if (p.focus.hasFocus) p.focus.unfocus();
    }
  }

  /// The bar's "+": on to writing, at the end of the page.
  void _write() {
    if (!_writeOwed || !mounted || !_current) return;
    _writeOwed = false;
    _take(_papers.last);
  }

  void _take(_Paper p) {
    p.text.selection = TextSelection.collapsed(offset: p.text.text.length);
    p.focus.requestFocus();
  }

  /// [tool] used on the paper being written, else on the day's last one, which
  /// takes the keyboard. Whether it changed something.
  bool _use(NoteTool tool) {
    var paper = _papers.where((p) => p.focus.hasFocus).firstOrNull ?? _papers.last;
    // The eraser goes on to a note that still has words.
    if (tool == NoteTool.erase && paper.text.text.isEmpty) {
      final other = _papers.where((p) => p.text.text.isNotEmpty).lastOrNull;
      if (other == null) return false;
      paper = other;
    }
    if (!paper.focus.hasFocus) {
      if (!paper.text.selection.isValid) {
        paper.text.selection = TextSelection.collapsed(offset: paper.text.text.length);
      }
      paper.focus.requestFocus();
    }
    final before = paper.text.value;
    // A new mark takes its tool's color as it is now.
    final color = context.read<SettingsProvider>().toolColor(tool.name) ?? 0;
    TextEditingValue marked(LineKind kind, [DateTime? now]) => toggleKind(before, kind, now: now, color: color);
    final next = switch (tool) {
      NoteTool.checkbox => marked(LineKind.box),
      NoteTool.bullet => marked(LineKind.bullet),
      NoteTool.number => marked(LineKind.number),
      NoteTool.header => marked(LineKind.header),
      NoteTool.time => marked(LineKind.time, DateTime.now()),
      NoteTool.erase => eraseLine(before),
    };
    // Never past what a note holds.
    if (next.text == before.text || next.text.characters.length > math.max(kMaxNoteLength, before.text.characters.length)) {
      return false;
    }
    paper.text.value = next;
    return true;
  }

  _Paper _paper({String? id, String text = ''}) {
    final p = _Paper(serial: _serial++, id: id, text: text).._seen = text;
    p.left = () {
      if (!p.focus.hasFocus) _save(p, leaving: true);
    };
    p.focus.addListener(p.left);
    p.text.addListener(() {
      // The caret moving is not typing.
      if (p.text.text == p._seen) return;
      p._seen = p.text.text;
      p.wait?.cancel();
      p.wait = Timer(const Duration(milliseconds: 500), () => _save(p, leaving: false));
    });
    return p;
  }

  /// The pages against the day's notes: what changed elsewhere is read in, and
  /// with nothing there is one blank page.
  void _sync() {
    final byId = {for (final n in widget.notes) n.id: n};
    final gone = [
      for (final p in _papers)
        if (p.id != null && p.busy == 0 && !byId.containsKey(p.id)) p,
    ];
    for (final p in _papers) {
      final n = byId[p.id];
      // One with a write still to finish is ahead of the store, not behind it.
      if (n == null || p.busy > 0 || n.text == p.known) continue;
      p.known = n.text;
      if (!p.focus.hasFocus) {
        p._seen = n.text;
        p.clean = n.text;
        p.text.text = n.text;
      }
    }
    // While a blank page is being made a note, it is that note.
    if (!_papers.any((p) => p.id == null && p.busy > 0)) {
      final have = {for (final p in _papers) p.id};
      for (final n in widget.notes) {
        if (have.contains(n.id)) continue;
        // An unused blank page takes the note (as when the notes are read after
        // the page is first drawn), rather than a new field beside it.
        final blank = _papers
            .where((p) => p.id == null && p.busy == 0 && p.text.text.isEmpty && !p.focus.hasFocus)
            .firstOrNull;
        if (blank == null) {
          _papers.add(_paper(id: n.id, text: n.text));
        } else {
          blank
            ..id = n.id
            ..known = n.text
            ..clean = n.text
            .._seen = n.text;
          blank.text.text = n.text;
        }
      }
    }
    // A blank page nobody is on is not needed beside notes.
    if (_papers.any((p) => p.id != null && !gone.contains(p))) {
      gone.addAll([
        for (final p in _papers)
          if (p.id == null && p.busy == 0 && p.text.text.isEmpty && !p.focus.hasFocus) p,
      ]);
    }
    for (final p in gone) {
      _papers.remove(p);
      p.wait?.cancel();
      p.focus.removeListener(p.left);
      WidgetsBinding.instance.addPostFrameCallback((_) => p.dispose());
    }
    if (_papers.isEmpty) _papers.add(_paper());
    // In the notes' order, from the morning on; a blank one last.
    final place = {for (final (i, n) in widget.notes.indexed) n.id: i};
    _papers.sort((a, b) {
      final byPlace = (place[a.id] ?? place.length).compareTo(place[b.id] ?? place.length);
      return byPlace != 0 ? byPlace : a.serial.compareTo(b.serial);
    });
  }

  /// Keeps what [p] holds now. [leaving]: the person is done with it, so an
  /// emptied note is deleted (while typing it is only left as it was).
  void _save(_Paper p, {required bool leaving}) {
    p.wait?.cancel();
    final typed = p.text.text;
    final body = noteBody(typed);
    final journal = _journal;
    final now = DateTime.now();
    final at = DateTime(widget.day.year, widget.day.month, widget.day.day, now.hour, now.minute);
    p.busy++;
    p.writes = p.writes.then((_) async {
      // Asked after the writes before it: nothing new on this page.
      if (typed == p.clean) return;
      final id = p.id;
      if (id == null) {
        if (body.isEmpty) return;
        final note = await journal.add(text: body, at: at);
        p.id = note?.id;
        p.known = note?.text ?? '';
        if (note != null) p.clean = typed;
        return;
      }
      final note = journal.byId(id);
      if (note == null) return;
      if (note.text == body) {
        p.clean = typed;
        return;
      }
      // Emptied of words, a note with photos or files stays.
      if (body.isEmpty && note.attachments.isEmpty) {
        if (!leaving) return;
        await journal.delete(id);
        p.id = null;
        p.known = '';
        p.clean = typed;
        return;
      }
      await journal.save(note.copyWith(text: body));
      p.known = clipNote(body);
      p.clean = typed;
    }).catchError((Object error, StackTrace stack) {
      // One write that failed must not stop the ones after it: the next save
      // writes the text as it is then.
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'journal'));
    }).whenComplete(() => p.busy--);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, page) {
        final held = {
          for (final n in widget.notes)
            if (n.attachments.isNotEmpty) n.id: n,
        };
        // Ruled only with nothing at all on the page: no note, and none of the
        // day's entries' (developer, 2026-12-01).
        final ruled = widget.notes.isEmpty && widget.entries.isEmpty;
        // One page alone fills the room for writing; with photos or files, and
        // several, they are as tall as they read.
        final alone = _papers.length == 1 && held.isEmpty;
        final writing = LayoutBuilder(
          builder: (context, room) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, p) in _papers.indexed) ...[
                  // Space alone keeps one note from the next.
                  if (i > 0) const SizedBox(height: 24),
                  _Sheet(
                    key: p.key,
                    paper: p,
                    ruled: ruled,
                    minHeight: alone ? math.max(0, room.maxHeight - 12) : 96,
                    onTake: () => _take(p),
                  ),
                  if (held[p.id] case final note?) NoteAttachments(note: note),
                ],
              ],
            ),
          ),
        );
        return Column(
          children: [
            Expanded(child: writing),
            // The day's entries' notes stand at the foot of the page, in view
            // whatever the writing's length (developer, 2026-12-01), taking at
            // most half the page and scrolling within it.
            if (widget.entries.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: page.maxHeight / 2),
                child: SingleChildScrollView(
                  key: const ValueKey('journalEntryNotes'),
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, (t, e)) in widget.entries.indexed) ...[
                        if (i > 0) const SizedBox(height: kSectionRowGap),
                        _EntryNote(tracker: t, entry: e),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A note an entry holds: its tracker and time over the words; a tap opens the
/// entry.
class _EntryNote extends StatelessWidget {
  const _EntryNote({required this.tracker, required this.entry});

  final Tracker tracker;
  final TrackerEntry entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final words = Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 15, color: scheme.onSurface);
    return Semantics(
      button: true,
      container: true,
      child: GestureDetector(
        key: ValueKey('entryNote_${entry.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => showEntrySheet(context, trackerId: tracker.id, existing: entry),
        child: Container(
          // Its words from the same edge as the page's.
          padding: const EdgeInsets.symmetric(horizontal: _Sheet._side, vertical: 14),
          decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: TrackerTitle(tracker: tracker))),
                  if (tracker.withTime) ...[
                    const SizedBox(width: 8),
                    InkText(
                      context.time(entry.moment(onEnd: tracker.wholeOnEndDay)),
                      style: words.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              NoteText(entryNoteLines(tracker, entry), style: words, fallback: Directionality.of(context)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A page to write on: its field, on the page's own background, ruled while
/// the day holds nothing ([ruled]) and it isn't written on. Not being written, a tap anywhere on it starts,
/// and a sideways swipe goes to the days (a field would keep it for itself);
/// its marks answer a tap either way.
class _Sheet extends StatefulWidget {
  const _Sheet({
    super.key,
    required this.paper,
    required this.ruled,
    required this.minHeight,
    required this.onTake,
  });

  final _Paper paper;
  final bool ruled;
  final double minHeight;
  final VoidCallback onTake;

  /// The words and the rules under them stand in from the page's top and
  /// sides alike, so the caret starts on the first rule.
  static const double _size = 16, _leading = 2, _top = 24, _side = 24, _foot = 56;

  /// A line of writing, at the system's text size: the rules are that far
  /// apart.
  static double lineHeight(BuildContext context) => MediaQuery.textScalerOf(context).scale(_size) * _leading;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  /// Each marked line's place in the field, which its mark follows.
  final Map<int, LayerLink> _links = {};

  _Paper get paper => widget.paper;

  @override
  void initState() {
    super.initState();
    paper.text.marker = _room;
  }

  @override
  void didUpdateWidget(_Sheet old) {
    super.didUpdateWidget(old);
    paper.text.marker = _room;
  }

  @override
  void dispose() {
    // The paper may already be gone with its note.
    paper.text.marker = null;
    super.dispose();
  }

  /// A mark's change written.
  void _change(TextEditingValue next) {
    paper.text.value = next;
    setState(() {});
  }

  LayerLink _link(int line) => _links.putIfAbsent(line, LayerLink.new);

  /// The room the field keeps for a line's mark. The mark itself stands over
  /// the field ([_markOn]), so a touch on it never reaches the field.
  Widget _room(LineMark mark, int line) =>
      CompositedTransformTarget(link: _link(line), child: SizedBox.fromSize(size: NoteMark.sizeOf(context, mark)));

  Widget _markOn(LineMark mark, int line, int start, TextDirection direction) => Positioned(
        left: 0,
        top: 0,
        child: CompositedTransformFollower(
          link: _link(line),
          showWhenUnlinked: false,
          // A tap on a mark is part of writing: the field keeps the keyboard.
          child: TextFieldTapRegion(
            child: SizedBox.fromSize(
              size: NoteMark.sizeOf(context, mark),
              // Scaled by the field with the words already.
              child: MediaQuery.withNoTextScaling(
                child: Directionality(
                  textDirection: direction,
                  child: NoteMark(
                    key: ValueKey('mark_${paper.serial}_$line'),
                    mark: mark,
                    onTick: () {
                      Haptics.tap(context);
                      _change(toggleBox(paper.text.value, start));
                    },
                    onTime: (h, m) => _change(setStampTime(paper.text.value, start, h, m)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  /// Every marked line: its mark, its number and where it starts.
  Iterable<(LineMark, int, int)> _marked() sync* {
    var start = 0;
    for (final (i, line) in paper.text.text.split('\n').indexed) {
      final mark = lineMark(line);
      if (mark != null && mark.kind != LineKind.header) yield (mark, i, start);
      start += line.length + 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context)
        .textTheme
        .bodyLarge!
        .copyWith(fontSize: _Sheet._size, height: _Sheet._leading, color: scheme.onSurface);
    // The rules a line of writing apart, at the system's text size.
    final line = _Sheet.lineHeight(context);
    // The field, and the marks over it, read the way of the caret's line.
    return LanguageOfLine(
      controller: paper.text,
      builder: (direction) => ListenableBuilder(
      listenable: Listenable.merge([paper.focus, paper.text]),
      builder: (context, _) {
        return Stack(
          clipBehavior: Clip.none,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: widget.minHeight, minWidth: double.infinity),
              child: CustomPaint(
                key: ValueKey('journalRules_${paper.serial}'),
                painter: widget.ruled && paper.text.text.isEmpty && !paper.focus.hasFocus
                    ? _Rules(
                        color: scheme.onSurfaceVariant.withValues(alpha: .22),
                        top: _Sheet._top,
                        side: _Sheet._side,
                        gap: line,
                        direction: Directionality.of(context),
                      )
                    : null,
                child: Padding(
                  // Room under the words, to tap at their end.
                  padding: const EdgeInsets.fromLTRB(_Sheet._side, _Sheet._top, _Sheet._side, _Sheet._foot),
                  child: TextField(
                      key: ValueKey('journalPaper_${paper.serial}'),
                      contextMenuBuilder: deviceTextMenu,
                      controller: paper.text,
                      focusNode: paper.focus,
                      maxLines: null,
                      textCapitalization: TextCapitalization.sentences,
                      textDirection: direction,
                      textAlign: TextAlign.start,
                      style: style,
                      inputFormatters: [
                        MarkerEditing(colorOf: (kind) => context.read<SettingsProvider>().toolColor(_toolOf(kind).name) ?? 0),
                        LengthLimitingTextInputFormatter(kMaxNoteLength),
                      ],
                      decoration: const InputDecoration(
                        isCollapsed: true,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                ),
              ),
            ),
            if (!paper.focus.hasFocus)
              Positioned.fill(
                child: GestureDetector(
                  key: ValueKey('journalPaperTap_${paper.serial}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onTake,
                ),
              )
            else
              const SizedBox.shrink(),
            for (final (m, line, start) in _marked()) _markOn(m, line, start, direction),
          ],
        );
      },
      ),
    );
  }
}

/// An empty page's ruled lines, as three paragraphs with a line left out
/// between them (developer, 2026-12-01: three, of different numbers of lines,
/// their last lines cut at different points): each [gap] under the one before,
/// from [top] down, [side] in from the page's sides, from the side a line
/// starts on. Those that don't fit the page aren't drawn.
class _Rules extends CustomPainter {
  const _Rules({
    required this.color,
    required this.top,
    required this.side,
    required this.gap,
    required this.direction,
  });

  final Color color;
  final double top, side, gap;
  final TextDirection direction;

  /// Each paragraph's lines, and how long its last is against the others.
  static const List<(int, double)> paragraphs = [(4, .66), (3, .38), (5, .84)];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    final full = size.width - 2 * side;
    var row = 0;
    for (final (lines, last) in paragraphs) {
      for (var i = 0; i < lines; i++) {
        final y = top + gap * (++row);
        if (y > size.height) return;
        final length = i == lines - 1 ? full * last : full;
        final x = direction == TextDirection.rtl ? size.width - side - length : side;
        canvas.drawLine(Offset(x, y), Offset(x + length, y), paint);
      }
      row++;
    }
  }

  @override
  bool shouldRepaint(_Rules old) =>
      old.color != color || old.top != top || old.side != side || old.gap != gap || old.direction != direction;
}
