// The Journal's page (developer, 2026-11-29): the app's
// day written large, its day and month on wheels, and a page to write on,
// saved as it is typed.

import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/models/module.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/models/journal_note.dart';
import 'package:opentracker/providers/journal_provider.dart';
import 'package:opentracker/shared/ui/day_wheel.dart';
import 'package:opentracker/shared/ui/history_calendar.dart';
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';

import 'support/fake_journal_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

final DateTime _now = DateTime.now();
final DateTime _today = DateTime(_now.year, _now.month, _now.day);
DateTime _ago(int days) => DateTime(_today.year, _today.month, _today.day - days);

JournalNote _note(String id, DateTime at, {List<String> tags = const []}) => JournalNote(
    id: id, at: at.millisecondsSinceEpoch, text: 'note $id', trackerIds: tags, createdAt: 1, lastModified: 1);

JournalProvider _journal(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<JournalProvider>();

TextField _paper(WidgetTester tester, [int i = 0]) => tester.widget<TextField>(_key('journalPaper_$i'));

/// A phone, the Journal open.
Future<void> _open(WidgetTester tester, {FakeJournalRepository? journal}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(testApp(journal: journal));
  await tester.pumpAndSettle();
  await goToTab(tester, kJournalTab);
}

/// Past the pause after which what is typed is saved.
Future<void> _saved(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the default: the date large and a page; no calendar; what is typed is saved as one note', (tester) async {
    await _open(tester);
    expect(_key('journalBigDate'), findsOneWidget);
    expect(find.byType(HistoryCalendar), findsNothing);
    expect(_key('journalNew'), findsNothing);
    expect(_key('journalPaper_0'), findsOneWidget);

    await tester.tap(_key('journalPaperTap_0'));
    await tester.pumpAndSettle();
    expect(_paper(tester).focusNode!.hasFocus, isTrue);
    await tester.enterText(_key('journalPaper_0'), 'First words');
    await _saved(tester);
    expect(_journal(tester).notes.single.text, 'First words');
    expect(DateUtils.dateOnly(_journal(tester).notes.single.moment), _today);
    final id = _journal(tester).notes.single.id;
    // The same field, still writing the same note.
    expect(_paper(tester).focusNode!.hasFocus, isTrue);
    await tester.enterText(_key('journalPaper_0'), 'First words, and more');
    await _saved(tester);
    expect(_journal(tester).notes.single.id, id);
    expect(_journal(tester).notes.single.text, 'First words, and more');

    // Emptied while writing it stays; left empty it goes.
    await tester.enterText(_key('journalPaper_0'), '');
    await _saved(tester);
    expect(_journal(tester).notes, hasLength(1));
    _paper(tester).focusNode!.unfocus();
    await tester.pumpAndSettle();
    expect(_journal(tester).notes, isEmpty);
    expect(_key('journalPaper_0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty page is ruled, with no placeholder; the caret takes the lines away', (tester) async {
    await _open(tester);
    CustomPaint rules() => tester.widget<CustomPaint>(_key('journalRules_0'));
    expect(rules().painter, isNotNull);
    expect(_paper(tester).decoration!.hintText, isNull);
    expect(_paper(tester).decoration!.filled, isFalse);
    await tester.tap(_key('journalPaperTap_0'));
    await tester.pumpAndSettle();
    expect(rules().painter, isNull, reason: 'the caret is on it');
    await tester.enterText(_key('journalPaper_0'), 'A');
    await tester.pump();
    expect(rules().painter, isNull);
    expect(_paper(tester).focusNode!.hasFocus, isTrue);
    await tester.enterText(_key('journalPaper_0'), '');
    await tester.pump();
    expect(rules().painter, isNull, reason: 'empty again, still written on');
    _paper(tester).focusNode!.unfocus();
    await tester.pumpAndSettle();
    expect(rules().painter, isNotNull);
    // The day and the month stand on one line.
    Rect word(String wheel) => tester.getRect(find.descendant(of: _key(wheel), matching: find.byType(Text)).first);
    expect(word('journalDayWheel').top, word('journalMonthWheel').top);
    expect(word('journalDayWheel').height, word('journalMonthWheel').height);
    expect(tester.takeException(), isNull);
  });

  testWidgets("a day's entry note takes the rules away, and stands in view whatever the writing's length",
      (tester) async {
    await _open(tester);
    // A phone's page, not the tall one.
    tester.view.physicalSize = const Size(800, 760);
    await tester.pumpAndSettle();
    expect(tester.widget<CustomPaint>(_key('journalRules_0')).painter, isNotNull);
    final trackers = tester.element(find.byType(MainPage)).read<TrackersProvider>();
    final t = await trackers.createTracker(
        name: 'Walk', colorValue: 0xFF2196F3, modules: const [ModuleDef(id: 'n', name: 'Km', type: ModuleType.number)]);
    await trackers.addEntry(t.id, values: const {'n': 1.0}, note: 'by the river');
    await trackers.addEntry(t.id, values: const {'n': 2.0}, note: 'up the hill');
    await tester.pumpAndSettle();
    expect(tester.widget<CustomPaint>(_key('journalRules_0')).painter, isNull, reason: 'the page holds something');
    void inView() {
      final tools = tester.getRect(_key('noteToolbar')).top;
      for (final e in trackers.entriesFor(t.id)) {
        final tile = tester.getRect(_key('entryNote_${e.id}'));
        expect(tile.bottom, lessThanOrEqualTo(tools + .5));
        expect(tile.top, greaterThanOrEqualTo(tester.getRect(_key('journalEntryNotes')).top - .5));
      }
    }

    inView();
    await tester.tap(_key('journalPaperTap_0'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('journalPaper_0'), List.filled(60, 'a long line of writing').join('\n'));
    await tester.pumpAndSettle();
    inView();
    // What was typed is saved before the test ends.
    await tester.pump(const Duration(milliseconds: 600));
    tester.widget<TextField>(_key('journalPaper_0')).focusNode!.unfocus();
    await tester.pumpAndSettle();
    inView();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the rules are three paragraphs, of four, three and five lines, each ending elsewhere', (tester) async {
    await _open(tester);
    final width = tester.getSize(_key('journalRules_0')).width;
    // From 24 down and in from each side, a line of writing (32) apart, one
    // left out between two paragraphs.
    Offset at(double x, int line) => Offset(x, 24.0 + 32 * line);
    final end = width - 24;
    double cut(double part) => 24 + (width - 48) * part;
    final last = {4: cut(.66), 8: cut(.38), 14: cut(.84)};
    var lines = paints;
    for (final line in [1, 2, 3, 4, 6, 7, 8, 10, 11, 12, 13, 14]) {
      lines = lines..line(p1: at(24, line), p2: at(last[line] ?? end, line));
    }
    expect(_key('journalRules_0'), lines);
    expect(_key('journalRules_0'), paintsExactlyCountTimes(#drawLine, 12));
    // The words start where the rules do.
    expect(tester.getTopLeft(_key('journalPaper_0')) - tester.getTopLeft(_key('journalRules_0')), const Offset(24, 24));
    expect(tester.takeException(), isNull);
  });

  testWidgets("the date's day reads its weekday too; one row, from the page's edge for words", (tester) async {
    await _open(tester);
    // In line with the words and rules under it, the month a space after.
    expect(tester.getTopLeft(_key('journalDayWheel')).dx, tester.getTopLeft(_key('journalPaper_0')).dx);
    expect(tester.getTopLeft(_key('journalMonthWheel')).dx, tester.getTopRight(_key('journalDayWheel')).dx + 4);
    expect(tester.getTopLeft(_key('journalMonthWheel')).dy, tester.getTopLeft(_key('journalDayWheel')).dy);
    // Turning the day by hand, the month keeps its distance.
    final turn = await tester.startGesture(tester.getCenter(_key('journalDayWheel')));
    for (var i = 0; i < 6; i++) {
      await turn.moveBy(const Offset(0, -9));
      await tester.pump();
      expect(tester.getTopLeft(_key('journalMonthWheel')).dx, tester.getTopRight(_key('journalDayWheel')).dx + 4);
      expect(tester.takeException(), isNull);
    }
    await turn.up();
    await tester.pumpAndSettle();
    // 1 Farvardin 1405 was a Saturday.
    appDay.value = DateUtils.dateOnly(Jalali(1405, 1, 1).toDateTime());
    await tester.pumpAndSettle();
    final wheel = tester.widget<DayWheel>(_key('journalDayWheel'));
    expect(wheel.labelOf(wheel.value), 'Saturday 01');
    expect(wheel.labelOf(1), 'Sunday 02');
    expect(find.descendant(of: _key('journalDayWheel'), matching: find.text('Saturday 01')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('what is typed is kept when the day is left before the pause is over', (tester) async {
    await _open(tester);
    await tester.tap(_key('journalPaperTap_0'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('journalPaper_0'), 'Quick');
    await tester.pump();
    appDay.value = _ago(1);
    await tester.pumpAndSettle();
    expect(_journal(tester).notes.single.text, 'Quick');
    expect(DateUtils.dateOnly(_journal(tester).notes.single.moment), _today);
    // Yesterday's page is blank; today's has it again.
    expect(_paper(tester).controller!.text, '');
    appDay.value = null;
    await tester.pumpAndSettle();
    expect(_paper(tester).controller!.text, 'Quick');
    expect(_journal(tester).notes, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a day with several notes shows each, edited as itself, tags and time kept', (tester) async {
    final repo = FakeJournalRepository()
      ..stored = [
        _note('b', _today.add(const Duration(hours: 18))),
        _note('a', _today.add(const Duration(hours: 9)), tags: ['t']),
      ];
    await _open(tester, journal: repo);
    expect(_paper(tester).controller!.text, 'note a');
    expect(_paper(tester, 1).controller!.text, 'note b');
    await tester.tap(_key('journalPaperTap_0'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('journalPaper_0'), 'note a, edited');
    await _saved(tester);
    final a = _journal(tester).byId('a')!;
    expect(a.text, 'note a, edited');
    expect(a.trackerIds, ['t']);
    expect(a.at, _today.add(const Duration(hours: 9)).millisecondsSinceEpoch);
    expect(_journal(tester).byId('b')!.text, 'note b');
    // A change from elsewhere is read in.
    await _journal(tester).save(_journal(tester).byId('b')!.copyWith(text: 'changed elsewhere'));
    await tester.pumpAndSettle();
    expect(_paper(tester, 1).controller!.text, 'changed elsewhere');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a swipe on the page turns the day; the "+" writes on it', (tester) async {
    final repo = FakeJournalRepository()..stored = [_note('y', _ago(1).add(const Duration(hours: 9)))];
    await _open(tester, journal: repo);
    await tester.fling(_key('journalPages'), const Offset(500, 0), 1500);
    await tester.pumpAndSettle();
    expect(appDay.value, _ago(1));
    expect(_paper(tester).controller!.text, 'note y');
    await tester.tap(_key('mainAdd'));
    await tester.pumpAndSettle();
    expect(_paper(tester).focusNode!.hasFocus, isTrue);
    expect(_paper(tester).controller!.selection.baseOffset, 'note y'.length);
    expect(_journal(tester).notes, hasLength(1), reason: 'one note a day: the "+" adds no second');
    expect(tester.takeException(), isNull);
  });

  testWidgets("the date's wheels: the day within its month, the month on through the years", (tester) async {
    await _open(tester);
    // 1 Farvardin 1405.
    DateTime j(int y, int m, int d) {
      final g = Jalali(y, m, d).toDateTime();
      return DateTime(g.year, g.month, g.day);
    }

    appDay.value = j(1405, 1, 31);
    await tester.pumpAndSettle();
    DayWheel wheel(String k) => tester.widget<DayWheel>(_key(k));
    expect(wheel('journalDayWheel').value, 30);
    expect(wheel('journalDayWheel').count, 31);
    // A month back crosses into the year before, the day kept within it.
    wheel('journalMonthWheel').onChanged(wheel('journalMonthWheel').value - 1);
    await tester.pumpAndSettle();
    expect(appDay.value, j(1404, 12, Jalali(1404, 12).monthLength));
    wheel('journalDayWheel').onChanged(0);
    await tester.pumpAndSettle();
    expect(appDay.value, j(1404, 12, 1));
    // A tap shows that it turns, and changes nothing.
    await tester.tap(_key('journalDayWheel'));
    await tester.pumpAndSettle();
    expect(appDay.value, j(1404, 12, 1));
    expect(tester.takeException(), isNull);
  });
}
