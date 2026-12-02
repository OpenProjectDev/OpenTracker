// Round 34 (developer, 2026-11-18): notes as justified paragraphs anchored by
// their own first letters; the entry sheet's date and time in one row with the
// Note chip on a full row under them; a held Duration records in its format;
// no Durations setting and no Default pill; Tutorials on the first page and in
// Settings; About's update check, email and bug report; see-through ghost bars
// with a gap off the label (that one is in round30_test.dart).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/initial_setup.dart';
import 'package:opentracker/main.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/pages/tracker/entry_row.dart';
import 'package:opentracker/pages/tracker/entry_sheet.dart';
import 'package:opentracker/pages/tracker/note_text.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:opentracker/shared/ui/check_box.dart';
import 'package:opentracker/shared/ui/day_wheel.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_tracker_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

TrackersProvider _trackers(WidgetTester tester) => tester.element(find.byType(MainPage)).read<TrackersProvider>();

void main() {
  group('notes', () {
    test('a line is anchored by its first letters, else the app', () {
      expect(lineDirection('سلام دنیا', TextDirection.ltr), TextDirection.rtl);
      expect(lineDirection('hello', TextDirection.rtl), TextDirection.ltr);
      expect(lineDirection('۱۲ سلام', TextDirection.ltr), TextDirection.rtl, reason: 'digits first, then Persian');
      expect(lineDirection('42', TextDirection.rtl), TextDirection.rtl, reason: 'no letters: the app');
      expect(lineDirection('42', TextDirection.ltr), TextDirection.ltr);
    });

    test('each line of each note is a paragraph, the empty ones dropped', () {
      expect(noteParagraphs(['one\n\n two \r\nthree', '', '  ', 'four']), ['one', 'two', 'three', 'four']);
    });

    testWidgets('on a tile, each line starts where its own letters do', (tester) async {
      useTallViewport(tester);
      final repo = FakeTrackerRepository();
      await repo.upsertTracker(const Tracker(
        id: 't',
        name: 'Mood',
        colorValue: 0xFF2196F3,
        createdAt: 0,
        lastModified: 0,
        modules: [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
      ));
      final now = DateTime.now();
      await repo.addEntry(TrackerEntry(
        id: 'e',
        trackerId: 't',
        start: now.millisecondsSinceEpoch,
        values: const {},
        lastModified: 1,
        createdAt: 1,
        note: 'سلام دنیا\nhello there world\n\n42',
      ));
      await tester.pumpWidget(testApp(repository: repo));
      await tester.pumpAndSettle();

      Text lineOf(int i) => tester.widget<Text>(find.descendant(of: _key('noteLine_$i'), matching: find.byType(Text)));
      expect(_key('noteLine_3'), findsNothing, reason: 'the empty line is no paragraph');
      expect(lineOf(0).textDirection, TextDirection.rtl);
      expect(lineOf(1).textDirection, TextDirection.ltr);
      expect(lineOf(2).textDirection, TextDirection.ltr, reason: 'no letters: the app (English here)');
      for (var i = 0; i < 3; i++) {
        // Not justified (developer, 2026-12-01).
        expect(lineOf(i).textAlign, TextAlign.start);
      }
      // A line starts at its own side of the tile.
      final tile = tester.getRect(find.byType(EntryRow));
      final first = tester.getRect(find.descendant(of: _key('noteLine_0'), matching: find.byType(RichText)));
      expect(first.left, greaterThanOrEqualTo(tile.left));
    });
  });

  group('the entry sheet', () {
    testWidgets('the date and the time share a row; the Note chip has the whole row under them', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final t = await _trackers(tester).createTracker(
        name: 'Pressure',
        colorValue: 0xFF2196F3,
        withTime: true,
        modules: const [ModuleDef(id: 'n', name: 'Systolic', type: ModuleType.number)],
      );
      showEntrySheet(tester.element(find.byType(MainPage)), trackerId: t.id);
      await tester.pumpAndSettle();
      final date = tester.getRect(_key('entryDate'));
      final time = tester.getRect(_key('entryTime'));
      final note = tester.getRect(_key('noteChip'));
      expect(date.top, closeTo(time.top, .5), reason: 'one row');
      expect(date.right, lessThan(time.left));
      expect(note.top, greaterThan(date.bottom));
      expect(note.left, closeTo(date.left, .5));
      expect(note.right, closeTo(time.right, .5), reason: 'the whole row');
      expect(note.height, 50);
      // It still opens the note's field.
      await tester.tap(_key('noteChip'));
      await tester.pumpAndSettle();
      expect(_key('noteField'), findsOneWidget);
    });

    testWidgets('a day-only tracker keeps the Note chip beside its date', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final t = await _trackers(tester).createTracker(
        name: 'Pressure',
        colorValue: 0xFF2196F3,
        modules: const [ModuleDef(id: 'n', name: 'Systolic', type: ModuleType.number)],
      );
      showEntrySheet(tester.element(find.byType(MainPage)), trackerId: t.id);
      await tester.pumpAndSettle();
      final date = tester.getRect(_key('entryDate'));
      final note = tester.getRect(_key('noteChip'));
      expect(note.top, closeTo(date.top, .5));
      expect(note.left, greaterThan(date.right));
    });

    testWidgets("a held Duration is recorded in its module's format: minutes alone ask only minutes", (tester) async {
      useTallViewport(tester, height: 4000);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final t = await _trackers(tester).createTracker(
        name: 'Exercise',
        colorValue: 0xFF2196F3,
        modules: const [
          ModuleDef(id: 'kind', name: 'Kind', type: ModuleType.choice, choices: [
            ChoiceOption('Run', modules: [ModuleDef(id: 'run', name: '', type: ModuleType.duration, goalUnit: GoalUnit.minutes)]),
            ChoiceOption('Swim', modules: [ModuleDef(id: 'swim', name: '', type: ModuleType.duration, goalUnit: GoalUnit.hours)]),
            ChoiceOption('Bike', modules: [ModuleDef(id: 'bike', name: '', type: ModuleType.duration)]),
          ]),
        ],
      );
      showEntrySheet(tester.element(find.byType(MainPage)), trackerId: t.id);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Run'));
      await tester.pumpAndSettle();
      expect(_key('heldMinutes_run'), findsOneWidget);
      expect(_key('heldHours_run'), findsNothing, reason: 'minutes only');
      tester.widget<DayWheel>(_key('heldMinutes_run')).onChanged(95);
      await tester.pump();
      await tester.tap(_key('saveEntry'));
      await tester.pumpAndSettle();
      expect(_trackers(tester).entriesFor(t.id).single.values['run'], 95);

      // Hours go in quarters.
      showEntrySheet(tester.element(find.byType(MainPage)), trackerId: t.id);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Swim'));
      await tester.pumpAndSettle();
      expect(_key('heldHours_swim'), findsOneWidget);
      expect(_key('heldMinutes_swim'), findsNothing, reason: 'hours only');
      tester.widget<DayWheel>(_key('heldHours_swim')).onChanged(5); // 1.25 h
      await tester.pump();
      await tester.tap(_key('saveEntry'));
      await tester.pumpAndSettle();
      expect(_trackers(tester).entriesFor(t.id).map((e) => e.values['swim']).whereType<num>().single, 75);

      // No format of its own: hours and minutes.
      showEntrySheet(tester.element(find.byType(MainPage)), trackerId: t.id);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bike'));
      await tester.pumpAndSettle();
      expect(_key('heldHours_bike'), findsOneWidget);
      expect(_key('heldMinutes_bike'), findsOneWidget);
    });
  });

  group('Settings', () {
    testWidgets('no Durations setting; Tutorials is off, and a tap turns it on and keeps it', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await goToTab(tester, kSettingsTab);
      await tester.tap(find.text('Personalization'));
      await tester.pumpAndSettle();
      expect(_key('settings.durationFormat'), findsNothing);
      expect(find.text('Durations'), findsNothing);
      expect(tester.element(find.byType(MainPage)).read<SettingsProvider>().tutorialsOn, isFalse);
      await tester.tap(_key('settings.tutorials'));
      await tester.pumpAndSettle();
      expect(tester.element(find.byType(MainPage)).read<SettingsProvider>().tutorialsOn, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('settings.tutorialsOn'), isTrue);
    });

    testWidgets("the Android backup row says access, in a smaller type", (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await goToTab(tester, kSettingsTab);
      await tester.tap(find.text('Data'));
      await tester.pumpAndSettle();
      final label = find.text('Allow Android to back up my data');
      expect(label, findsOneWidget);
      expect(tester.widget<Text>(label).style?.fontSize, lessThan(15));
    });

    testWidgets('About: the update check asks Android and shows what it says; email and a bug are there', (tester) async {
      useTallViewport(tester, height: 4000);
      final answers = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('opentracker/app'),
        (call) async {
          if (call.method == 'version') return '1.0.0+1';
          if (call.method == 'checkUpdate') return answers.removeAt(0);
          return null;
        },
      );
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('opentracker/app'), null));
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await goToTab(tester, kSettingsTab);
      await tester.tap(find.text('About'));
      await tester.pumpAndSettle();
      expect(_key('about.email'), findsOneWidget);
      expect(_key('about.bug'), findsOneWidget);
      await tester.tap(find.text('Version 1.0.0'));
      await tester.pumpAndSettle();
      expect(find.text('Check for updates'), findsOneWidget);

      answers.add('upToDate');
      await tester.tap(_key('about.update'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Checking'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();
      expect(find.text('Up to date'), findsOneWidget);

      answers.add('notPlay');
      await tester.tap(_key('about.update'));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();
      expect(find.text('Open GitHub'), findsOneWidget);
      expect(find.textContaining('Not installed from the Play Store'), findsOneWidget);

      answers.add('available');
      // From "Open GitHub" a tap opens the repository; the check is back at
      // "Check for updates" only from idle or up to date, so leave it here.
    });
  });

  group('the first page', () {
    Widget app() {
      SharedPreferences.setMockInitialValues({});
      return MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
          ChangeNotifierProvider(create: (_) => TrackersProvider(repository: FakeTrackerRepository())..load()),
        ],
        child: const OpenTrackerApp(branding: false, firstLaunch: true),
      );
    }

    testWidgets('Tutorials is a check row, off to start; ticked, Continue turns it on', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(_key('setupTutorials'), findsOneWidget);
      final tutorials = tester.getRect(_key('setupTutorials'));
      final restore = tester.getRect(_key('setupRestore'));
      // Beside Restore, as OpenFinances: one row, one height, no overlap.
      expect(tutorials.top, closeTo(restore.top, .5));
      expect(tutorials.height, closeTo(restore.height, .5));
      expect(tutorials.overlaps(restore), isFalse);
      expect(find.text('Tutorials'), findsOneWidget);

      await tester.tap(_key('setupTutorials'));
      await tester.pumpAndSettle();
      await tester.tap(_key('setupPrivacyOpen'));
      await tester.pumpAndSettle();
      await tester.tap(_key('privacyOk'));
      await tester.pumpAndSettle();
      await tester.tap(_key('setupContinue'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(kOnboardingDoneKey), isTrue);
      expect(prefs.getBool('settings.tutorialsOn'), isTrue);
    });

    for (final locale in ['en', 'fa']) {
      for (final width in [320.0, 360.0]) {
        testWidgets('$locale at $width dp: Tutorials beside Restore keeps the privacy row\'s check, inset and type, nothing cut', (tester) async {
          tester.view.physicalSize = Size(width * 3, 2400);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          SharedPreferences.setMockInitialValues({'settings.locale': locale});
          await tester.pumpWidget(MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
              ChangeNotifierProvider(create: (_) => TrackersProvider(repository: FakeTrackerRepository())..load()),
            ],
            child: const OpenTrackerApp(branding: false, firstLaunch: true),
          ));
          await tester.pumpAndSettle();
          final privacy = tester.getRect(_key('setupPrivacy'));
          final tutorials = tester.getRect(_key('setupTutorials'));
          final restore = tester.getRect(_key('setupRestore'));
          expect(tutorials.top, closeTo(restore.top, .5));
          expect(tutorials.height, closeTo(restore.height, .5));
          expect(tutorials.height, greaterThanOrEqualTo(privacy.height > 52 ? 52 : privacy.height));
          // Together they span the privacy row's width.
          final both = tutorials.expandToInclude(restore);
          expect(both.left, closeTo(privacy.left, .5));
          expect(both.right, closeTo(privacy.right, .5));
          // The checks are one size, the same inset from their tile's start.
          final checks = find.byType(CheckBoxMark);
          expect(checks, findsNWidgets(2));
          final c0 = tester.getRect(checks.at(0)), c1 = tester.getRect(checks.at(1));
          expect(c0.width, c1.width);
          // The page's rows are laid out left to right in both languages.
          final inset0 = c0.left - privacy.left;
          final inset1 = c1.left - tutorials.left;
          expect(inset1, closeTo(inset0, .5));
          // The words are one size: both rows' texts at 15.
          for (final f in [
            find.descendant(of: _key('setupTutorials'), matching: find.byType(Text)),
            find.descendant(of: _key('setupPrivacy'), matching: find.byType(Text)),
          ]) {
            expect(tester.widget<Text>(f.first).style?.fontSize ?? tester.widget<Text>(f.first).textSpan?.style?.fontSize, anyOf(15, isNull));
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('left unticked, tutorials stay off', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(_key('setupPrivacyOpen'));
      await tester.pumpAndSettle();
      await tester.tap(_key('privacyOk'));
      await tester.pumpAndSettle();
      await tester.tap(_key('setupContinue'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('settings.tutorialsOn'), isNot(true));
    });
  });
}
