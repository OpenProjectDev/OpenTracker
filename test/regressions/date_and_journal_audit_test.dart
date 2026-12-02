// The audit of 2026-11-29 (the app's one date, the simple Journal,
// Statistics): each fault it found, kept fixed.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/models/journal_note.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/settings/backup_section.dart' show restorePrefs;
import 'package:opentracker/pages/statistics/statistics_tab.dart' show goalOn;
import 'package:opentracker/providers/journal_provider.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/shared/ui/history_calendar.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_journal_repository.dart';
import '../support/fake_tracker_repository.dart';
import '../support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

final DateTime _now = DateTime.now();
final DateTime _today = DateTime(_now.year, _now.month, _now.day);
DateTime _ago(int days, [int hour = 0, int minute = 0]) =>
    DateTime(_today.year, _today.month, _today.day - days, hour, minute);

JournalNote _note(String id, DateTime at, [String? text]) => JournalNote(
    id: id, at: at.millisecondsSinceEpoch, text: text ?? 'note $id', createdAt: 1, lastModified: 1);

JournalProvider _journal(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<JournalProvider>();
TextField _paper(WidgetTester tester, int serial) => tester.widget<TextField>(_key('journalPaper_$serial'));

void _phone(WidgetTester tester, [Size size = const Size(800, 1600)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _openJournal(WidgetTester tester, [FakeJournalRepository? repo]) async {
  _phone(tester);
  await tester.pumpWidget(testApp(journal: repo));
  await tester.pumpAndSettle();
  await goToTab(tester, kJournalTab);
}

Future<void> _saved(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
}

class _FailsOnce extends FakeJournalRepository {
  bool fail = false;
  @override
  Future<void> upsert(JournalNote note) async {
    if (fail) {
      fail = false;
      throw StateError('disk');
    }
    await super.upsert(note);
  }
}

const _water = Tracker(
  id: 'water',
  name: 'Water',
  colorValue: 0xFF2196F3,
  createdAt: 0,
  lastModified: 0,
  withTime: true,
  modules: [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
);
const _walk = Tracker(
  id: 'walk',
  name: 'Walk',
  colorValue: 0xFF2196F3,
  createdAt: 0,
  lastModified: 0,
  modules: [ModuleDef(id: 'd', name: '', type: ModuleType.duration)],
);

TrackerEntry _entry(String id, String tracker, DateTime at, {bool running = false}) => TrackerEntry(
      id: id,
      trackerId: tracker,
      start: at.millisecondsSinceEpoch,
      running: running,
      values: const {},
      lastModified: 1,
      createdAt: at.millisecondsSinceEpoch,
    );

/// Twenty entries today and one a day before it.
Future<FakeTrackerRepository> _busy() async {
  final repo = FakeTrackerRepository();
  await repo.upsertTracker(_water);
  for (var i = 0; i < 20; i++) {
    await repo.addEntry(_entry('t$i', 'water', _ago(0, 0, i)));
  }
  for (var i = 1; i < 30; i++) {
    await repo.addEntry(_entry('e$i', 'water', _ago(i, 12)));
  }
  return repo;
}

void main() {
  test('a note is cut by characters, never through an emoji or a letter and its mark', () async {
    final p = JournalProvider(repository: FakeJournalRepository());
    final emoji = '${'a' * (kMaxNoteLength - 1)}\u{1F600}';
    expect((await p.add(text: emoji))!.text, emoji, reason: 'four thousand characters fit');
    final over = (await p.add(text: '$emoji and more'))!;
    expect(over.text, emoji);
    // Joined Persian: more code units than characters.
    final persian = 'می‌شود ' * 600;
    expect((await p.add(text: persian))!.text, persian.trim());
    await p.save(over.copyWith(text: '$emoji!'));
    expect(p.byId(over.id)!.text, emoji);
  });

  testWidgets('an emptied note gone from above leaves the next one its keyboard', (tester) async {
    final repo = FakeJournalRepository()..stored = [_note('b', _ago(0, 9)), _note('a', _ago(0, 8))];
    await _openJournal(tester, repo);
    await tester.tap(_key('journalPaperTap_0'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('journalPaper_0'), '');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(_key('journalPaperTap_1'));
    await tester.pumpAndSettle();
    expect(repo.stored.map((n) => n.id), ['b']);
    expect(_paper(tester, 1).focusNode!.hasFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('after the day moves on under an open Journal, the "+" turns to today and writes', (tester) async {
    await _openJournal(tester);
    // As after midnight: the page showing is yesterday's, the app is on today.
    final pages = tester.widget<PageView>(_key('journalPages')).controller!;
    pages.jumpToPage(pages.page!.round() - 1);
    await tester.pumpAndSettle();
    expect(appDay.value, isNull);
    await tester.tap(_key('mainAdd'));
    await tester.pumpAndSettle();
    expect(pages.page!.round(), greaterThan(0));
    await tester.enterText(find.byType(TextField), 'Today');
    await _saved(tester);
    expect(DateUtils.dateOnly(_journal(tester).notes.single.moment), _today);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('a failed write does not stop the ones after it', (tester) async {
    final repo = _FailsOnce()..stored = [_note('a', _ago(0, 8))];
    await _openJournal(tester, repo);
    await tester.tap(_key('journalPaperTap_0'));
    await tester.pumpAndSettle();
    repo.fail = true;
    final reported = <Object>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => reported.add(d.exception);
    await tester.enterText(_key('journalPaper_0'), 'one');
    await _saved(tester);
    FlutterError.onError = old;
    expect(reported, hasLength(1));
    expect(_paper(tester, 0).controller!.text, 'one', reason: 'what was typed stays on the page');
    await tester.enterText(_key('journalPaper_0'), 'two');
    await _saved(tester);
    expect(repo.stored.single.text, 'two');
  });

  testWidgets('an earlier note added while the page is open takes its place', (tester) async {
    final repo = FakeJournalRepository()..stored = [_note('late', _ago(0, 20))];
    await _openJournal(tester, repo);
    await _journal(tester).add(text: 'early', at: _ago(0, 6));
    await tester.pumpAndSettle();
    final texts = [
      for (final f in tester.widgetList<TextField>(find.descendant(of: _key('journalPages'), matching: find.byType(TextField))))
        f.controller!.text
    ];
    expect(texts, ['early', 'note late']);
  });

  testWidgets('scrolled within today the app stays on "today", not on its date', (tester) async {
    _phone(tester, const Size(800, 1200));
    await tester.pumpWidget(testApp(repository: await _busy()));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -250));
    await tester.pumpAndSettle();
    expect(appDay.value, isNull);
    // Today picked on the calendar too.
    tester.widget<HistoryCalendar>(find.byType(HistoryCalendar)).onPick(_today);
    await tester.pumpAndSettle();
    expect(appDay.value, isNull);
  });

  testWidgets("a timer at the head, started days ago, doesn't date the app", (tester) async {
    _phone(tester, const Size(800, 1200));
    final repo = await _busy();
    await repo.upsertTracker(_walk);
    await repo.addEntry(_entry('run', 'walk', _ago(3, 12), running: true));
    await tester.pumpWidget(testApp(repository: repo));
    await tester.pump(const Duration(seconds: 1));
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -45));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(appDay.value, isNull);
  });

  testWidgets('with "keep place" off, Home comes back to the chosen day, not the top', (tester) async {
    _phone(tester, const Size(800, 1200));
    await tester.pumpWidget(testApp(repository: await _busy()));
    await tester.pumpAndSettle();
    await tester.element(find.byType(MainPage)).read<SettingsProvider>().setRememberScroll(false);
    appDay.value = _ago(15);
    await tester.pumpAndSettle();
    await goToTab(tester, kSettingsTab);
    await goToTab(tester, kHomeTab);
    expect(appDay.value, _ago(15));
    final list = tester.getRect(find.byType(CustomScrollView).first);
    expect(tester.getRect(_key('entry_e15')).top - list.top, inInclusiveRange(0, 80));
  });

  test('a running timer read on another day counts where the chart counts it', () {
    for (final onEnd in [true, false]) {
      for (final perSpan in [true, false]) {
        final m = ModuleDef(
            id: 'd',
            name: '',
            type: ModuleType.duration,
            wholeOnEndDay: onEnd,
            goalMin: 8,
            goalBasis: perSpan ? GoalBasis.perSpan : GoalBasis.perEntry);
        final t = Tracker(
            id: 's',
            name: 'Sleep',
            colorValue: 0,
            createdAt: 0,
            lastModified: 0,
            modules: [m],
            schedule: perSpan ? const TrackerSchedule(unit: PeriodUnit.day) : null);
        final entries = [_entry('r', 's', _ago(2, 22), running: true)];
        final yesterday = goalOn(t, m, entries, _ago(1), clock: _ago(0, 12));
        final started = goalOn(t, m, entries, _ago(2), clock: _ago(0, 12));
        final reason = 'onEnd $onEnd perSpan $perSpan';
        if (perSpan) {
          expect(yesterday.span!.currentPeriod.amount, 0, reason: reason);
          // Counted where it starts: all of it, up to now, on that day.
          expect(started.span!.currentPeriod.amount, onEnd ? 0 : closeTo(38, .01), reason: reason);
        } else {
          // Counted where it ends, it is today's and no earlier day's.
          expect(started.latest, onEnd ? isNull : closeTo(38, .01), reason: reason);
          if (onEnd) expect(yesterday.latest, isNull, reason: reason);
        }
      }
    }
  });

  test('a replace restore brings the date order as the backup had it', () async {
    SharedPreferences.setMockInitialValues({'settings.dateOrder': 'mdy', 'settings.journalView': 'advanced'});
    final prefs = await SharedPreferences.getInstance();
    // A file with no app settings (nothing to go by) leaves the pick.
    await restorePrefs(prefs, const {});
    expect(prefs.getString('settings.dateOrder'), 'mdy');
    await restorePrefs(prefs, const {'settings.calendar': 'jalali'});
    expect(prefs.getString('settings.dateOrder'), isNull);
    await restorePrefs(prefs, const {'settings.calendar': 'jalali', 'settings.dateOrder': 'ymd'});
    expect(prefs.getString('settings.dateOrder'), 'ymd');
    expect(prefs.getString('settings.journalView'), 'advanced');
  });
}
