import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/l10n/generated/app_localizations.dart';
import 'package:opentracker/pages/settings/backup_box.dart';
import 'package:opentracker/pages/settings/backup_prefs.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/pages/settings/backup_section.dart';
import 'package:opentracker/providers/settings_provider.dart';
import 'package:opentracker/providers/trackers_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_app.dart';
import 'package:opentracker/shared/ui/tile_pill.dart';

TrackersProvider _trackers(WidgetTester tester) => tester.element(find.byType(MainPage)).read<TrackersProvider>();
SettingsProvider _settings(WidgetTester tester) => tester.element(find.byType(MainPage)).read<SettingsProvider>();

Future<String> _addTracker(WidgetTester tester, String name, {int entries = 0}) async {
  final t = await _trackers(tester).createTracker(
    name: name,
    colorValue: 0xFF2196F3,
    modules: const [ModuleDef(id: 'v', name: 'Value', type: ModuleType.number)],
  );
  for (var i = 0; i < entries; i++) {
    await _trackers(tester).addEntry(t.id, values: {'v': i + 1});
  }
  await tester.pumpAndSettle();
  return t.id;
}

void main() {
  group('Database', () {
    testWidgets('no trackers: no sentence (developer, 2026-11-13), and no Material list parts', (tester) async {
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await openTrackersPage(tester);
      expect(find.textContaining('No trackers yet'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('rows: a cut chip of the icon and the name; no pin, no number, no handle', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final id = await _addTracker(tester, 'Water');
      await openTrackersPage(tester);

      expect(find.text('Water'), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
      expect(find.byType(Card), findsNothing);

      expect(find.byType(ReorderableDragStartListener), findsNothing);
      expect(find.byType(TilePill), findsNothing);
      // No pin: Home's chip row filters by tracker now (developer, 2026-11-17).
      expect(find.byKey(ValueKey('pin_$id')), findsNothing);
      // Export lives in Settings > Data, as in OpenFinances.
      expect(find.text('Export'), findsNothing);
    });
  });

  group('Settings', () {
    testWidgets('sections start closed and open one at a time; settings take effect', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await goToTab(tester, kSettingsTab);

      // Closed: just the titles.
      expect(find.text('Personalization'), findsOneWidget);
      expect(find.text('Data'), findsOneWidget);
      expect(find.text('About'), findsOneWidget);
      expect(find.text('Dark'), findsNothing);

      await tester.tap(find.text('Personalization'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(_settings(tester).themeMode, ThemeMode.dark);
      await tester.tap(find.text('Gregorian'));
      await tester.pumpAndSettle();
      expect(_settings(tester).calendar, AppCalendar.gregorian);
      expect(activeCalendar, AppCalendar.gregorian);
      await tester.tap(find.text('Vibration'));
      await tester.pumpAndSettle();
      expect(_settings(tester).hapticsOn, isFalse);

      // Opening Data closes Personalization.
      await tester.tap(find.text('Data'));
      await tester.pumpAndSettle();
      expect(find.text('Dark'), findsNothing);
      expect(find.byKey(const ValueKey('settings.backup')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings.restore')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings.export')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the backup box opens upward: JSON or Excel, nothing chosen at first; no dates, no trackers, no export', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await _addTracker(tester, 'Water', entries: 3);
      await goToTab(tester, kSettingsTab);
      // Data may be open already: a section stays as an earlier test left it.
      if (find.byKey(const ValueKey('settings.backup')).evaluate().isEmpty) {
        await tester.tap(find.text('Data'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Export'), findsNothing);
      expect(find.text('JSON').hitTestable(), findsNothing);

      await tester.tap(find.byKey(const ValueKey('settings.backup')));
      await tester.pumpAndSettle();
      expect(find.text('JSON').hitTestable(), findsOneWidget);
      expect(find.text('Excel'), findsOneWidget);
      expect(find.text('Encrypt with a password'), findsNothing); // backups are plain text
      // Everything, always: nothing to narrow it to.
      expect(find.text('From the start'), findsNothing);
      expect(find.text('Water'), findsNothing);
      expect(find.text('Expenses only'), findsNothing);
      // No native saving here (as on Android 9 and below): the system's save
      // screen picks the folder, so there is no folder row.
      expect(find.byKey(const ValueKey('backup.folder')), findsNothing);
      // The file's name: today's, until renamed.
      expect(find.textContaining('OpenTracker-'), findsOneWidget);

      // No format yet: Backup does nothing but point at it.
      await tester.tap(find.byKey(const ValueKey('settings.backup')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('backup.save')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('backup.json')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('JSON').hitTestable(), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a backup runs with the format and the name chosen; the choice is kept for the next one', (tester) async {
      useTallViewport(tester);
      SharedPreferences.setMockInitialValues({});
      final calls = <(bool, String?)>[];
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => SettingsProvider()..load(),
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ListView(
                children: [
                  BackupOptions(
                    onBackup: (excel, name) async {
                      calls.add((excel, name));
                      return true;
                    },
                    onRestore: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('settings.backup')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('backup.excel')));
      // Renamed for this backup; what can't be in a file's name goes.
      await tester.tap(find.textContaining('OpenTracker-'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('backup.nameField')), 'my/data');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('mydata'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('settings.backup')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(calls, [(true, 'mydata')]);
      // Green for a moment, then back; the box closed.
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('Excel').hitTestable(), findsNothing);

      // Opened again: Excel still picked, the name back to today's.
      await tester.tap(find.byKey(const ValueKey('settings.backup')));
      await tester.pumpAndSettle();
      expect(find.text('mydata'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('settings.backup')));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(calls.last, (true, null));

      // JSON, then.
      await tester.tap(find.byKey(const ValueKey('settings.backup')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('backup.json')));
      await tester.tap(find.byKey(const ValueKey('settings.backup')));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(calls.last, (false, null));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(kBackupExcelPrefsKey), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Android 10+: the folder row picks where backups go; the Android backup checkbox, off at first, with its tip', (tester) async {
      useTallViewport(tester);
      SharedPreferences.setMockInitialValues({});
      const tree = 'content://com.android.externalstorage.documents/tree/primary%3ADocuments%2FBackups';
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(downloadsChannel, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'canSaveDirect' => true,
          'pickFolder' => {'uri': tree, 'name': 'Backups'},
          _ => null,
        };
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(downloadsChannel, null));
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => SettingsProvider()..load(),
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: ListView(children: [BackupOptions(onBackup: (_, _) async => true, onRestore: () {})])),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The checkbox: off by default; on writes the key the backup agent reads.
      final prefs = await SharedPreferences.getInstance();
      expect(find.text('Allow Android to back up my data'), findsOneWidget);
      expect(BackupPrefs.instance.androidBackup, isFalse);
      await tester.tap(find.byKey(const ValueKey('settings.androidBackup')));
      await tester.pumpAndSettle();
      expect(prefs.getBool(kAndroidBackupPrefsKey), isTrue);
      expect(kAndroidBackupPrefsKey, 'settings.androidBackup'); // flutter.settings.androidBackup natively
      await tester.tap(find.byKey(const ValueKey('settings.androidBackupInfo')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Google can'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.textContaining('Google can'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('settings.androidBackup')));
      await tester.pumpAndSettle();
      expect(prefs.getBool(kAndroidBackupPrefsKey), isFalse);

      // The folder row: Download until another is picked; its reset goes back.
      await tester.tap(find.byKey(const ValueKey('settings.backup')));
      await tester.pumpAndSettle();
      String shown() => tester
          .widget<InkText>(find.descendant(of: find.byKey(const ValueKey('backup.folder')), matching: find.byType(InkText)))
          .data
          .replaceAll('​', '');
      expect(shown(), r'\Internal storage\Download');
      await tester.tap(find.byKey(const ValueKey('backup.folder')));
      await tester.pumpAndSettle();
      expect(shown(), r'\Internal storage\Documents\Backups');
      expect(prefs.getString(kBackupFolderPrefsKey), tree);
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('backup.folder')), matching: find.byType(IconButton)));
      await tester.pumpAndSettle();
      expect(shown(), r'\Internal storage\Download');
      expect(prefs.getString(kBackupFolderPrefsKey), isNull);
      expect(calls, containsAllInOrder(['canSaveDirect', 'pickFolder', 'releaseFolder']));
      expect(tester.takeException(), isNull);
    });

    test('a backup folder shows as the file manager names it', () {
      expect(backupFolderPath(null, null), r'\Internal storage\Download');
      expect(
        backupFolderPath('content://com.android.externalstorage.documents/tree/1234-ABCD%3AOpenTracker', null),
        r'\SD card\OpenTracker',
      );
      expect(backupFolderPath('content://com.other.app/tree/x', 'Drive'), r'\Drive');
      expect(backupFolderPath('content://com.other.app/tree/x', null), r'\Folder');
    });

    testWidgets('the app lock stays off when the device can\'t check a fingerprint', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await goToTab(tester, kSettingsTab);
      await tester.tap(find.text('Personalization'));
      await tester.pumpAndSettle();

      // No local_auth plugin under test: the lock can't be turned on.
      await tester.tap(find.byKey(const ValueKey('settings.lock')));
      // The plugin's (missing) answer comes outside the test's fake time.
      final notice = find.text('Authentication is unavailable', skipOffstage: false);
      for (var i = 0; i < 30 && notice.evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      expect(_settings(tester).biometricEnabled, isFalse);
      expect(find.text('Authentication is unavailable', skipOffstage: false), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
    });

    testWidgets('About: the credits, and the licenses page with its close square', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await goToTab(tester, kSettingsTab);
      await tester.tap(find.text('About'));
      await tester.pumpAndSettle();
      expect(find.text('This app'), findsOneWidget);
      expect(find.text('Icons'), findsOneWidget);
      expect(find.text('Fonts'), findsOneWidget);

      await tester.tap(find.text('Fonts'));
      await tester.pumpAndSettle();
      expect(find.text('Shabnam'), findsOneWidget);
      expect(find.text('Vazirmatn'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('about.licenses')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Licenses'), findsWidgets);
      // The bar stays on a page pushed over Settings.
      expect(find.byKey(const ValueKey('mainAdd')), findsWidgets);
      await tester.tap(find.bySemanticsLabel('Close').last);
      await tester.pumpAndSettle();
      expect(find.text('This app'), findsOneWidget);
    });
  });

  test('a restore writes each setting back as the type it was saved as', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await restorePrefs(prefs, {
      'settings.locale': 'fa',
      'settings.hapticsOn': false,
      'settings.seedColor': 0xFF2196F3,
      'settings.scroll.tab0': 120.5,
      'settings.scrollLearnedV1': ['menu'],
      // This phone's own choice, never taken from a backup (audit 2026-11-13).
      'settings.androidBackup': true,
    });
    expect(prefs.get('settings.androidBackup'), isNull);
    expect(prefs.getString('settings.locale'), 'fa');
    expect(prefs.getBool('settings.hapticsOn'), isFalse);
    expect(prefs.getInt('settings.seedColor'), 0xFF2196F3);
    expect(prefs.getDouble('settings.scroll.tab0'), 120.5);
    expect(prefs.getStringList('settings.scrollLearnedV1'), ['menu']);
  });
}
