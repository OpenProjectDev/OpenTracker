// The Journal (developer, 2026-11-19): notes of their own with a moment, one
// page per date (developer, 2026-11-29). One view (developer, 2026-11-30): the
// page, the notes the day's entries hold after it, and writing tools over the
// keyboard or the bar. Notes stay plain text: what starts a line is marks in it.

import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/l10n/generated/app_localizations.dart';
import 'package:opentracker/models/journal_note.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/pages/journal/note_format.dart';
import 'package:opentracker/pages/journal/note_marks.dart';
import 'package:opentracker/pages/journal/note_toolbar.dart';
import 'package:opentracker/pages/tracker/note_text.dart';
import 'package:opentracker/providers/journal_provider.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/color_picker_page.dart';
import 'package:provider/provider.dart';

import 'support/fake_journal_repository.dart';
import 'support/test_app.dart';

JournalProvider _journal(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<JournalProvider>();
TrackersProvider _trackers(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<TrackersProvider>();

Finder _key(String k) => find.byKey(ValueKey(k));

TextEditingController _page(WidgetTester tester) => tester.widget<TextField>(_key('journalPaper_0')).controller!;

Future<void> _open(WidgetTester tester, {FakeJournalRepository? journal}) async {
  useTallViewport(tester, height: 1600);
  await tester.pumpWidget(testApp(journal: journal));
  await tester.pumpAndSettle();
  await goToTab(tester, kJournalTab);
}

Future<void> _saved(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
}

Future<void> _tool(WidgetTester tester, NoteTool tool) async {
  final button = _key('noteTool_${tool.name}');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

TextEditingValue _value(String text, [int? from, int? to]) => TextEditingValue(
    text: text, selection: TextSelection(baseOffset: from ?? text.length, extentOffset: to ?? from ?? text.length));

void main() {
  group('the model and the provider', () {
    test('a note reads from a row; a damaged tag list is no tags, the text stays; a bad moment is no note', () {
      final ok = JournalNote.fromMap({
        'id': 'a',
        'at': 1700000000000,
        'text': 'hi',
        'tracker_ids': '["t1","t2",3]',
        'created_at': 1,
        'last_modified': 2,
      })!;
      expect(ok.trackerIds, ['t1', 't2']);
      expect(JournalNote.fromMap({'id': 'a', 'at': 1, 'text': 'x', 'tracker_ids': '{not json'})!.trackerIds, isEmpty);
      expect(JournalNote.fromMap({'id': 'a', 'at': 9e15, 'text': 'x'}), isNull);
      expect(JournalNote.fromMap({'id': 'a', 'at': double.nan, 'text': 'x'}), isNull);
      expect(JournalNote.fromMap({'id': '', 'at': 1, 'text': 'x'}), isNull);
      expect(JournalNote.fromMap({'id': 'a', 'at': 1}), isNull);
    });

    test("a mark's color leaves its line's direction to the words", () {
      for (final kind in LineKind.values) {
        final line = '${toggleKind(_value(''), kind, color: 0xFFD50000).text}آب';
        expect(lineDirection(line, TextDirection.ltr), TextDirection.rtl, reason: line);
      }
    });

    test('an empty marked line at the end keeps the space that makes it one, colored or not', () {
      for (final mark in ['☐', '•{#13959168}', '3.{#00753731}', '[07:05]{#16011550}', '#{#09315498}', '#', '☑{2}']) {
        final body = noteBody('a\n$mark ');
        expect(body, 'a\n$mark ', reason: mark);
        expect(lineMark(body.split('\n').last), isNotNull, reason: mark);
      }
    });

    test('add, edit, delete; newest moment first; blank text is nothing; tags that are gone are dropped', () async {
      final repo = FakeJournalRepository();
      final p = JournalProvider(repository: repo);
      await p.load();
      expect(await p.add(text: '   '), isNull);
      final older = (await p.add(text: ' older ', at: DateTime(2026, 11, 1, 9), trackerIds: ['a', 'a', 'b']))!;
      final newer = (await p.add(text: 'newer', at: DateTime(2026, 11, 5, 9)))!;
      expect(p.notes.map((n) => n.text), ['newer', 'older']);
      expect(older.text, 'older');
      expect(older.trackerIds, ['a', 'b']);
      expect(repo.stored, hasLength(2));
      expect(p.tagsOf(older, {'b'}), ['b']);

      await p.save(older.copyWith(text: 'edited', at: DateTime(2026, 11, 9).millisecondsSinceEpoch));
      expect(p.notes.map((n) => n.text), ['edited', 'newer']);
      // Emptied of text, it is deleted.
      await p.save(newer.copyWith(text: '  '));
      expect(p.notes.map((n) => n.text), ['edited']);
      expect(repo.stored.map((n) => n.text), ['edited']);
      await p.delete(older.id);
      expect(p.notes, isEmpty);
      expect(repo.stored, isEmpty);
    });
  });

  group('the marks in the text', () {
    test('what starts a line, with its color', () {
      final box = lineMark('☑{#16170790} milk')!;
      expect((box.kind, box.checked, box.color, box.length), (LineKind.box, true, 0xFFF6BF26, 13));
      // A place among the old six is still read.
      expect((lineMark('☑{3} milk')!.color, lineMark('☑{3} milk')!.length), (0xFFF6BF26, 5));
      expect(lineMark('#{#00753731} Day')!.color, 0xFF0B8043);
      expect(lineMark('☐milk')!.length, 1, reason: 'its space gone, still a box');
      expect(lineMark('• a')!.kind, LineKind.bullet);
      expect(lineMark('12.{2} a')!.number, 12);
      final time = lineMark('[07:05] up')!;
      expect((time.kind, time.hour, time.minute, time.length), (LineKind.time, 7, 5, 8));
      expect(lineMark('# Day')!.kind, LineKind.header);
      for (final plain in ['milk', '#tag', '1.5 km', '[25:00] x', '1990. A year', ' • spaced']) {
        expect(lineMark(plain), isNull, reason: plain);
      }
      for (final mark in ['☐ ', '☑{#09315498} ', '•{#13959168} ', '7. ', '[23:59]{#00753731} ', '# ', '#{#00000000} ']) {
        expect(lineMark(mark)!.text, mark);
      }
    });

    test('a tool makes the lines its kind, in place of another, and plain again', () {
      final boxes = toggleKind(_value('milk\neggs', 0, 9), LineKind.box);
      expect(boxes.text, '☐ milk\n☐ eggs');
      expect(toggleKind(boxes, LineKind.box).text, 'milk\neggs');
      expect(toggleKind(boxes, LineKind.bullet).text, '• milk\n• eggs');
      expect(toggleKind(boxes, LineKind.number).text, '1. milk\n2. eggs');
      expect(toggleKind(boxes, LineKind.header).text, '# milk\n# eggs');
      // A time stamp starts the line, the caret kept on its words.
      final stamped = toggleKind(_value('up', 2), LineKind.time, now: DateTime(2026, 12, 1, 7, 5));
      expect(stamped.text, '[07:05] up');
      expect(stamped.selection.baseOffset, stamped.text.length);
      // On an empty line the caret stands after the mark.
      expect(toggleKind(_value(''), LineKind.box).selection.baseOffset, 2);
      // Numbers go on from the line above.
      expect(toggleKind(_value('1. a\nb', 6), LineKind.number).text, '1. a\n2. b');
    });

    test('a box ticked, a color, a time', () {
      final ticked = toggleBox(_value('a\n☐ milk'), 2);
      expect(ticked.text, 'a\n☑ milk');
      expect(ticked.selection.baseOffset, ticked.text.length);
      expect(toggleBox(ticked, 2).text, 'a\n☐ milk');
      expect(setStampTime(_value('[07:05]{#16011550} a'), 0, 23, 0).text, '[23:00]{#16011550} a');
      // A new mark takes the color given; those there keep their own.
      expect(toggleKind(_value('a'), LineKind.box, color: 0xFF0B8043).text, '☐{#00753731} a');
      expect(toggleKind(_value('a'), LineKind.header, color: 0xFF0B8043).text, '#{#00753731} a');
      final mixed = toggleKind(_value('•{#13959168} a\nb', 0, 16), LineKind.bullet, color: 0xFF0B8043);
      expect(mixed.text, '•{#13959168} a\n•{#00753731} b');
    });

    test('the eraser takes the caret line whole, going up, and a list keeps counting', () {
      var v = _value('1. a\n2. b\n3. c', 7);
      v = eraseLine(v);
      expect(v.text, '1. a\n2. c');
      expect(v.selection.baseOffset, 4, reason: 'the end of the line above');
      v = eraseLine(v);
      expect(v.text, '1. c');
      v = eraseLine(v);
      expect(v.text, '');
      expect(eraseLine(v).text, '');
      expect(eraseLine(_value('a\nb', 3)).text, 'a');
    });

    group('typing', () {
      final f = MarkerEditing();
      TextEditingValue type(String from, String to, int caret, [int? was]) =>
          f.formatEditUpdate(_value(from, was), _value(to, caret));

      test("a box's space erased takes the whole box", () {
        // The developer's report: a lone box was drawn as an emoji.
        final v = type('☐ milk', '☐milk', 1, 2);
        expect(v.text, 'milk');
        expect(v.selection.baseOffset, 0);
        expect(type('a\n☑{2} x', 'a\n☑{2}x', 6, 7).text, 'a\nx');
        expect(type('[07:05] x', '[07:05]x', 7, 8).text, 'x');
        expect(type('# x', '#x', 1, 2).text, 'x');
        expect(type('☐ ', '☐', 1, 2).text, '');
        // A list's first number goes on to the next.
        expect(type('1. a\n2. b', '1.a\n2. b', 2, 3).text, 'a\n1. b');
      });

      test('a line joined to the one above loses its mark; one moved up to an empty line keeps it', () {
        expect(type('a\n☐ b', 'a☐ b', 1, 2).text, 'ab');
        expect(type('\n☐ b', '☐ b', 0, 1).text, '☐ b');
        // A selection over two lines takes the second's mark with what it cut.
        expect(f.formatEditUpdate(_value('ab\n• cd', 1, 4), _value('a cd', 1)).text, 'acd');
        // Words erased leave the mark alone.
        expect(type('☐ ab', '☐ a', 3, 4).text, '☐ a');
      });

      test('a new line carries a list on, and an empty item ends it', () {
        final on = type('☑{2} milk', '☑{2} milk\n', 10);
        expect(on.text, '☑{2} milk\n☐{#16011550} ', reason: "an old place's color, written as itself");
        expect(on.selection.baseOffset, on.text.length);
        final off = f.formatEditUpdate(on, _value('${on.text}\n'));
        expect(off.text, '☑{2} milk\n');
        expect(type('• a', '• a\n', 4).text, '• a\n• ');
        expect(type('1. a\n2. c', '1. a\n\n2. c', 5).text, '1. a\n2. \n3. c');
        expect(type('[07:05] a', '[07:05] a\n', 10).text, '[07:05] a\n');
        expect(type('# a', '# a\n', 4).text, '# a\n');
        expect(type('plain', 'plain\n', 6).text, 'plain\n');
      });
    });

    group('numbers typed by hand stay as typed (developer, 2026-12-01)', () {
      final f = MarkerEditing();
      TextEditingValue type(String from, String to, int caret, [int? was]) =>
          f.formatEditUpdate(_value(from, was), _value(to, caret));

      test('typing changes no number', () {
        expect(type('12. March\n25. April', '12. March\n25. April!', 20, 19).text, '12. March\n25. April!');
        expect(type('12. a\n25. b', '12. ax\n25. b', 6, 5).text, '12. ax\n25. b');
      });

      test('a new item, or one erased, moves only those that were counting', () {
        // Enter after a: b and c counted on, 9 was typed.
        expect(type('1. a\n2. b\n3. c\n9. d', '1. a\n\n2. b\n3. c\n9. d', 5).text, '1. a\n2. \n3. b\n4. c\n9. d');
        expect(type('12. a\n25. b', '12. a\n\n25. b', 6).text, '12. a\n13. \n25. b');
        expect(eraseLine(_value('5. a\n6. b\n9. c', 1)).text, '5. b\n9. c');
        expect(eraseLine(_value('1. a\ntext\n7. b', 7)).text, '1. a\n7. b');
        expect(toggleKind(_value('x\n7. b', 0), LineKind.number).text, '1. x\n7. b');
      });

      test('an item taken out closes the gap it leaves', () {
        // A whole line selected and deleted.
        expect(f.formatEditUpdate(_value('1. a\n2. b\n3. c', 5, 10), _value('1. a\n3. c', 5)).text, '1. a\n2. c');
        // Joined to the line above.
        expect(type('1. a\n2. b\n3. c', '1. a\n2.b\n3. c', 7, 8).text, '1. a\nb\n3. c');
        expect(type('1. a\n2. b\n3. c', '1. a2. b\n3. c', 4, 5).text, '1. ab\n2. c');
        // An empty item's mark erased.
        expect(type('1. a\n2. \n3. c', '1. a\n2.\n3. c', 7, 8).text, '1. a\n\n2. c');
      });

      test("a new line takes its tool's color as it is now", () {
        final g = MarkerEditing(colorOf: (kind) => kind == LineKind.number ? 0xFF0B8043 : 0);
        TextEditingValue enter(String line) => g.formatEditUpdate(_value(line), _value('$line\n'));
        expect(enter('1.{#13959168} a').text, '1.{#13959168} a\n2.{#00753731} ');
        // Back to the theme's color too.
        expect(enter('•{#13959168} a').text, '•{#13959168} a\n• ');
      });
    });

    test('the caret never stops inside a mark', () {
      final c = NoteTextController(text: 'a\n☐ milk');
      c.selection = const TextSelection.collapsed(offset: 2);
      expect(c.selection.baseOffset, 4);
      // A step back from the words goes to the line above.
      c.selection = const TextSelection.collapsed(offset: 3);
      expect(c.selection.baseOffset, 1);
    });

    testWidgets('marks are drawn as themselves, never as characters; a ticked line is greyed, not struck',
        (tester) async {
      await _open(tester);
      await tester.tap(_key('journalPaperTap_0'));
      await tester.pumpAndSettle();
      await tester.enterText(_key('journalPaper_0'), '☑ done\n• dot\n1. one\n[07:05] up\n# Head');
      await tester.pumpAndSettle();
      expect(find.byType(NoteMark), findsNWidgets(4));
      final controller = _page(tester) as NoteTextController;
      final span = controller.buildTextSpan(
          context: tester.element(_key('journalPaper_0')), style: const TextStyle(), withComposing: false);
      final words = span.children!.whereType<TextSpan>().toList();
      TextSpan of(String text) => words.firstWhere((s) => s.text == text);
      expect(of('done').style!.decoration, isNull);
      expect(of('done').style!.color!.a, lessThan(1));
      expect(of('Head').style!.fontSize, greaterThan(16));
      expect(of('Head').style!.fontWeight, FontWeight.w800);
      expect(words.where((s) => s.style?.color != Colors.transparent).map((s) => s.text).join(), isNot(contains('☑')));
      // Every character is still there: one stands under each widget.
      expect(span.toPlainText(includePlaceholders: true).length, controller.text.length);
      await _saved(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('the page', () {
    testWidgets('the six tools are over the bar, write on the page, and what they write is saved', (tester) async {
      await _open(tester);
      expect(NoteTool.values, hasLength(6));
      final tools = tester.getRect(_key('noteToolbar'));
      expect(tools.bottom, closeTo(tester.getRect(_key('mainAdd')).center.dy - 36 - 6, 1), reason: 'on the bar');
      // With no keyboard yet, a tool starts writing.
      await _tool(tester, NoteTool.checkbox);
      expect(tester.widget<TextField>(_key('journalPaper_0')).focusNode!.hasFocus, isTrue);
      expect(_page(tester).text, '☐ ');
      await tester.enterText(_key('journalPaper_0'), '☐ milk');
      await _tool(tester, NoteTool.time);
      expect(_page(tester).text, matches(RegExp(r'^\[\d\d:\d\d\] milk$')));
      expect(_key('stampHour'), findsOneWidget);
      await _saved(tester);
      expect(_journal(tester).notes.single.text, contains('milk'));
      expect(tester.takeException(), isNull);
    });

    for (final width in [320.0, 384.0, 412.0, 800.0]) {
      testWidgets('the icons stand as far apart as from the row\'s edges, at $width wide', (tester) async {
        // The row alone: the test font's wide letters don't fit the page's date
        // at these widths.
        useTallViewport(tester);
        tester.view.physicalSize = Size(width, 600);
        await tester.pumpWidget(ChangeNotifierProvider(
          create: (_) => SettingsProvider(),
          child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(children: [
              NoteToolbar(
                onTool: (_) => false,
                keyboardUp: true,
                onDone: () {},
                onToday: () {},
                onPickDate: () {},
              ),
            ]),
          ),
        )));
        await tester.pumpAndSettle();
        final row = tester.getRect(_key('noteToolbar'));
        // The checkmark, the calendar, then the tools, each the same square.
        final icons = [
          for (final key in ['noteDone', 'noteToday', for (final t in NoteTool.values) 'noteTool_${t.name}'])
            tester.getRect(find
                .descendant(of: _key(key), matching: find.byWidgetPredicate((w) => w is SizedBox && w.width == w.height))
                .first),
        ];
        for (final icon in icons) {
          expect(icon.width, closeTo(icons.first.width, .01));
          expect(icon.height, closeTo(icon.width, .01));
          expect(icon.width, inInclusiveRange(24, NoteToolbar.iconSize + .01));
        }
        final gap = icons.first.left - row.left;
        expect(gap, greaterThan(4));
        expect(row.right - icons.last.right, closeTo(gap, .01));
        for (var i = 0; i < icons.length; i++) {
          expect(icons[i].top - row.top, closeTo(gap, .01));
          expect(row.bottom - icons[i].bottom, closeTo(gap, .01));
          if (i > 0) expect(icons[i].left - icons[i - 1].right, closeTo(gap, .01));
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the checkmark puts the keyboard away, and does nothing while it is down', (tester) async {
      await _open(tester);
      FocusNode focus() => tester.widget<TextField>(_key('journalPaper_0')).focusNode!;
      bool enabled() => tester
          .widget<Semantics>(find.ancestor(of: _key('noteDone'), matching: find.byType(Semantics)).first)
          .properties
          .enabled!;
      expect(enabled(), isFalse);
      await tester.tap(_key('noteDone'));
      await tester.pumpAndSettle();
      expect(focus().hasFocus, isFalse);

      await tester.tap(_key('journalPaperTap_0'));
      await tester.pumpAndSettle();
      expect(enabled(), isFalse, reason: 'no keyboard yet');
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(enabled(), isTrue);
      await tester.enterText(_key('journalPaper_0'), 'milk');
      await tester.tap(_key('noteDone'));
      await tester.pumpAndSettle();
      expect(focus().hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(enabled(), isFalse);
      await _saved(tester);
      expect(_journal(tester).notes.single.text, 'milk');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the tools stand on the keyboard only while the page is written on', (tester) async {
      await _open(tester);
      final resting = tester.getRect(_key('noteToolbar')).bottom;
      // A keyboard reported up with nothing written on is not the Journal's.
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.getRect(_key('noteToolbar')).bottom, resting);
      await tester.tap(_key('journalPaperTap_0'));
      await tester.pumpAndSettle();
      expect(tester.getRect(_key('noteToolbar')).bottom, closeTo(1600 - 600 - 6, 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the eraser: a tap clears a line, held it goes on, a vibration for each', (tester) async {
      final vibrations = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') vibrations.add(call.arguments);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await _open(tester);
      await tester.tap(_key('journalPaperTap_0'));
      await tester.pumpAndSettle();
      await tester.enterText(_key('journalPaper_0'), 'one\ntwo\nthree\nfour\nfive');
      await tester.pumpAndSettle();
      vibrations.clear();
      await _tool(tester, NoteTool.erase);
      expect(_page(tester).text, 'one\ntwo\nthree\nfour');
      expect(vibrations, hasLength(1));
      final hold = await tester.startGesture(tester.getCenter(_key('noteTool_erase')));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      expect(_page(tester).text, 'one\ntwo\nthree');
      await tester.pump(NoteToolbar.eraseEvery);
      expect(_page(tester).text, 'one\ntwo');
      await tester.pump(NoteToolbar.eraseEvery);
      await tester.pump(NoteToolbar.eraseEvery);
      await tester.pump(NoteToolbar.eraseEvery);
      await tester.pump(NoteToolbar.eraseEvery);
      expect(_page(tester).text, '');
      expect(vibrations, hasLength(5), reason: 'none for an empty page');
      await hold.up();
      await _saved(tester);
      tester.widget<TextField>(_key('journalPaper_0')).focusNode!.unfocus();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    for (final writing in [false, true]) {
      testWidgets('a tap on a checkbox ticks it and nothing else (${writing ? 'written on' : 'at rest'})',
          (tester) async {
        final repo = FakeJournalRepository()
          ..stored = [
            JournalNote(
                id: 'n', at: DateTime.now().millisecondsSinceEpoch, text: '☐ milk', createdAt: 1, lastModified: 1),
          ];
        await _open(tester, journal: repo);
        FocusNode focus() => tester.widget<TextField>(_key('journalPaper_0')).focusNode!;
        if (writing) {
          focus().requestFocus();
          await tester.pumpAndSettle();
        }
        await tester.tap(_key('mark_0_0'));
        await _saved(tester);
        expect(_page(tester).text, '☑ milk');
        expect(focus().hasFocus, writing, reason: 'a mark tapped leaves the keyboard as it is');
        expect(_journal(tester).notes.single.text, '☑ milk');
        expect(_key('markColors'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets("a dot or a number tapped is the page's tap", (tester) async {
      final repo = FakeJournalRepository()
        ..stored = [
          JournalNote(
              id: 'n', at: DateTime.now().millisecondsSinceEpoch, text: '• a\n1. b', createdAt: 1, lastModified: 1),
        ];
      await _open(tester, journal: repo);
      await tester.tapAt(tester.getCenter(_key('mark_0_0')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_key('journalPaper_0')).focusNode!.hasFocus, isTrue);
      expect(_page(tester).text, '• a\n1. b');
      expect(tester.takeException(), isNull);
    });

    testWidgets("a time stamp's wheels change its time; a tap on it shows that both turn", (tester) async {
      final repo = FakeJournalRepository()
        ..stored = [
          JournalNote(
              id: 'n', at: DateTime.now().millisecondsSinceEpoch, text: '[07:05] up', createdAt: 1, lastModified: 1),
        ];
      await _open(tester, journal: repo);
      await tester.drag(_key('stampHour'), const Offset(0, -60));
      await tester.pumpAndSettle();
      await _saved(tester);
      expect(_page(tester).text, isNot('[07:05] up'));
      expect(_page(tester).text, matches(RegExp(r'^\[\d\d:05\] up$')));
      expect(_journal(tester).notes.single.text, _page(tester).text);
      final text = _page(tester).text;
      // Where the minute stands now, and a moment after a tap on the hour.
      Offset minute() => tester.getTopLeft(find.descendant(of: _key('stampMinute'), matching: find.text('05')));
      final rest = minute();
      await tester.tap(_key('stampHour'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(minute().dy, isNot(rest.dy), reason: 'the other wheel turns with it');
      await tester.pumpAndSettle();
      expect(minute(), rest);
      expect(_page(tester).text, text);
      expect(tester.widget<TextField>(_key('journalPaper_0')).focusNode!.hasFocus, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets("a tool held picks its color: the icon's, and the new marks' from then on", (tester) async {
      await _open(tester);
      final settings = tester.element(find.byType(MainPage)).read<SettingsProvider>();
      await tester.tap(_key('journalPaperTap_0'));
      await tester.pumpAndSettle();
      await tester.enterText(_key('journalPaper_0'), '☐ old\nnew');
      await tester.longPress(_key('noteTool_checkbox'));
      await tester.pumpAndSettle();
      expect(find.byType(ColorPickerPage), findsOneWidget);
      // Tomato.
      await tester.tap(find.byWidgetPredicate((w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration! as BoxDecoration).color == const Color(0xFFD50000)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(settings.toolColor('checkbox'), 0xFFD50000);
      expect(settings.toolColor('bullet'), isNull);
      // The line typed after the old one made a box: red; the old one as it was.
      _page(tester).selection = TextSelection.collapsed(offset: _page(tester).text.length);
      await _tool(tester, NoteTool.checkbox);
      expect(_page(tester).text, '☐ old\n☐{#13959168} new');
      // Back to the theme's: kept as no color at all.
      await tester.longPress(_key('noteTool_checkbox'));
      await tester.pumpAndSettle();
      await tester.tap(_key('colorStandard'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(settings.toolColor('checkbox'), isNull);
      // The eraser held erases, no picker.
      final hold = await tester.startGesture(tester.getCenter(_key('noteTool_erase')));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await hold.up();
      await tester.pumpAndSettle();
      expect(find.byType(ColorPickerPage), findsNothing);
      await _saved(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the calendar goes to today, greyed on it; held it picks a day', (tester) async {
      await _open(tester);
      bool away() => tester
          .widget<Semantics>(find.ancestor(of: _key('noteToday'), matching: find.byType(Semantics)).first)
          .properties
          .enabled!;
      expect(away(), isFalse);
      await tester.tap(_key('noteToday'));
      await tester.pumpAndSettle();
      expect(appDay.value, isNull);
      await tester.longPress(_key('noteToday'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      Navigator.of(tester.element(find.byType(Dialog))).pop(DateTime(2026, 3, 9));
      await tester.pumpAndSettle();
      expect(appDay.value, DateTime(2026, 3, 9));
      expect(away(), isTrue);
      await tester.tap(_key('noteToday'));
      await tester.pumpAndSettle();
      expect(appDay.value, isNull);
      expect(away(), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a day picked while writing leaves no keyboard on the page left', (tester) async {
      await _open(tester);
      await tester.tap(_key('journalPaperTap_0'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.enterText(_key('journalPaper_0'), 'kept');
      await tester.longPress(_key('noteToday'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      final now = DateTime.now();
      Navigator.of(tester.element(find.byType(Dialog))).pop(DateTime(now.year, now.month, now.day - 1));
      await tester.pumpAndSettle();
      await _saved(tester);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(_journal(tester).notes.single.text, 'kept');
      expect(tester.takeException(), isNull);
    });

    testWidgets("the notes the day's entries hold are on its page; a tap opens the entry", (tester) async {
      await _open(tester);
      final t = await _trackers(tester).createTracker(
          name: 'Walk',
          colorValue: 0xFF2196F3,
          modules: const [ModuleDef(id: 'n', name: 'Km', type: ModuleType.number, noteEnabled: true)]);
      final now = DateTime.now();
      await _trackers(tester).addEntry(t.id, values: {'n': 1.0, 'note.n': 'by the river'}, note: 'Rained');
      await _trackers(tester).addEntry(t.id, values: {'n': 2.0});
      await _trackers(tester)
          .addEntry(t.id, values: {'n': 3.0}, note: 'Earlier', start: DateTime(now.year, now.month, now.day - 1, 9));
      await tester.pumpAndSettle();
      final today = _trackers(tester).entriesFor(t.id).where((e) => e.note == 'Rained').single;
      expect(_key('entryNote_${today.id}'), findsOneWidget);
      expect(find.text('Rained'), findsOneWidget);
      expect(find.text('by the river'), findsOneWidget);
      expect(find.text('Earlier'), findsNothing);
      // The writing page is still there above them.
      expect(tester.getTopLeft(_key('journalPaper_0')).dy, lessThan(tester.getTopLeft(_key('entryNote_${today.id}')).dy));
      await tester.tap(_key('entryNote_${today.id}'));
      await tester.pumpAndSettle();
      expect(_key('saveEntry'), findsOneWidget);
      Navigator.of(tester.element(_key('saveEntry'))).pop();
      await tester.pumpAndSettle();
      appDay.value = DateTime(now.year, now.month, now.day - 1);
      await tester.pumpAndSettle();
      expect(find.text('Earlier'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets("an entry's note has no Journal chip; the \"+\" chooser's Note row writes on the page", (tester) async {
      useTallViewport(tester, height: 3000);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await _trackers(tester).createTracker(
          name: 'Walk', colorValue: 0xFF2196F3, modules: const [ModuleDef(id: 'n', name: 'Km', type: ModuleType.number)]);
      await tapAdd(tester);
      await tester.tap(_key('noteChip'));
      await tester.pumpAndSettle();
      expect(_key('noteField'), findsOneWidget);
      expect(_key('noteToJournal'), findsNothing);
      Navigator.of(tester.element(_key('saveEntry'))).pop();
      await tester.pumpAndSettle();
      // The Journal seen already: its page is built, and hidden when asked.
      await goToTab(tester, kJournalTab);
      await goToTab(tester, kHomeTab);
      await tapAdd(tester, pickSingle: false);
      await tester.tap(_key('chooserNote'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_key('journalPaper_0')).focusNode!.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
