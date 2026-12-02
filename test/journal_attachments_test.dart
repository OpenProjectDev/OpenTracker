// Photos and files on a Journal note (developer, 2026-11-30; nothing adds them
// since 2026-12-01): kept in the app's folder, deleted for good, and carried by the
// backups.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/data/app_database.dart';
import 'package:opentracker/data/backup.dart';
import 'package:opentracker/data/backup_excel.dart';
import 'package:opentracker/data/journal_files.dart';
import 'package:opentracker/data/temp_files.dart';
import 'package:opentracker/models/journal_note.dart';
import 'package:opentracker/providers/journal_provider.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_journal_files.dart';
import 'support/fake_journal_repository.dart';
import 'support/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

JournalProvider _journal(WidgetTester tester) =>
    tester.element(find.byType(MainPage, skipOffstage: false)).read<JournalProvider>();

void main() {
  testWidgets("a note's photos and files are shown and removed for good; removing the last deletes it", (tester) async {
    useTallViewport(tester, height: 1800);
    final files = FakeJournalFiles()
      ..stored['a.jpg'] = Uint8List.fromList([1])
      ..stored['b.pdf'] = Uint8List.fromList([2]);
    final repo = FakeJournalRepository()
      ..stored = [
        JournalNote(
            id: 'n',
            at: DateTime.now().millisecondsSinceEpoch,
            text: '',
            attachments: const [
              JournalAttachment(file: 'a.jpg', name: 'sea.jpg', image: true, size: 1),
              JournalAttachment(file: 'b.pdf', name: 'plan.pdf', image: false, size: 2048),
            ],
            createdAt: 1,
            lastModified: 1),
      ];
    var cleared = 0;
    await tester.pumpWidget(testApp(journal: repo, journalFiles: files, clearCopies: () async => cleared++));
    await tester.pumpAndSettle();
    await goToTab(tester, kJournalTab);
    expect(find.text('plan.pdf'), findsOneWidget);

    // Words beside them, in the same note; emptied of words it stays.
    await tester.tap(_key('journalPaperTap_0'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('journalPaper_0'), 'Today');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(_journal(tester).notes.single.text, 'Today');
    await tester.enterText(_key('journalPaper_0'), '');
    tester.widget<TextField>(_key('journalPaper_0')).focusNode!.unfocus();
    await tester.pumpAndSettle();
    expect(_journal(tester).notes.single.attachments, hasLength(2));

    for (final file in ['a.jpg', 'b.pdf']) {
      final trash = _key('removeAttachment_$file');
      await tester.ensureVisible(trash);
      await tester.pumpAndSettle();
      await tester.tap(trash);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
    }
    expect(_journal(tester).notes, isEmpty);
    expect(files.stored, isEmpty);
    expect(cleared, greaterThan(0), reason: 'a shared copy goes with what is deleted');
    expect(tester.takeException(), isNull);
  });

  group('on disk and in backups', () {
    sqfliteFfiInit();
    late Directory dir;
    late JournalFiles files;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('opentracker_files');
      files = JournalFiles(directory: () async => Directory('${dir.path}/app'));
    });
    tearDown(() => dir.delete(recursive: true));

    Future<Database> database() async {
      final db = await databaseFactoryFfi.openDatabase('${dir.path}/${DateTime.now().microsecondsSinceEpoch}.db');
      await runMigrations(db);
      addTearDown(db.close);
      return db;
    }

    test("the cache is emptied of the pickers' copies; a missing one is no failure", () async {
      final cache = Directory('${dir.path}/cache');
      File('${cache.path}/file_picker/x/backup.json').createSync(recursive: true);
      File('${cache.path}/scaled_1.jpg').createSync();
      await clearTemporaryFiles(directory: () async => cache);
      expect(cache.listSync(), isEmpty);
      await cache.delete();
      final errors = <FlutterErrorDetails>[];
      final before = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = before);
      await expectLater(clearTemporaryFiles(directory: () async => cache), completes);
    });

    for (final excel in [false, true]) {
      test('a backup (${excel ? 'Excel' : 'JSON'}) carries them, and a replace restore brings them and drops the rest',
          () async {
        final db = await database();
        // Longer than an Excel cell, so it is cut into several.
        final bytes = List<int>.generate(60000, (i) => i % 251);
        await files.write('one.bin', bytes);
        await db.insert(
            'journal',
            JournalNote(
              id: 'n',
              at: 5,
              text: '',
              attachments: const [JournalAttachment(file: 'one.bin', name: 'one.bin', image: false, size: 60000)],
              createdAt: 5,
              lastModified: 5,
            ).toMap());
        final data = await collectBackup(db, files: files);
        expect(data.files.keys, ['one.bin']);
        final back = excel ? backupFromXlsx(backupToXlsx(data)) : BackupData.parse(data.encode());

        await files.delete('one.bin');
        await files.write('stray.bin', [1]);
        final fresh = await database();
        await restoreBackup(fresh, back, merge: false, files: files);
        expect(await files.read('one.bin'), bytes);
        expect(await files.read('stray.bin'), isNull);
        final note = JournalNote.fromMap((await fresh.query('journal')).single)!;
        expect(note.attachments.single.name, 'one.bin');
      });
    }

    test('a merge brings back no deleted file, an older row drops no attachment, a bad file leaves none', () async {
      final db = await database();
      await files.write('gone.bin', [1]);
      JournalNote note(String id, int modified, {String? file}) => JournalNote(
          id: id,
          at: 5,
          text: 'words',
          attachments: [if (file != null) JournalAttachment(file: file, name: file, image: false, size: 1)],
          createdAt: 5,
          lastModified: modified);
      await db.insert('journal', note('n', 1, file: 'gone.bin').toMap());
      final old = await collectBackup(db, files: files);
      // Its attachment deleted since, the note newer than the backup's.
      await db.update('journal', note('n', 2).toMap(), where: 'id = ?', whereArgs: ['n']);
      await files.delete('gone.bin');
      await restoreBackup(db, old, merge: true, files: files);
      expect(await files.read('gone.bin'), isNull);

      // A newer row from a format without attachments keeps the phone's.
      await files.write('kept.bin', [2]);
      await db.insert('journal', note('m', 1, file: 'kept.bin').toMap());
      final row = note('m', 9).toMap()..remove('attachments');
      await restoreBackup(db, BackupData(tables: {'journal': [row]}), merge: true, files: files);
      final m = JournalNote.fromMap((await db.query('journal', where: "id = 'm'")).single)!;
      expect(m.attachments.single.file, 'kept.bin');
      expect(await files.read('kept.bin'), [2]);

      // A row the table refuses: nothing changes, and its file is gone again.
      final bad = BackupData(tables: {
        'journal': [
          {'id': 'x'}
        ]
      }, files: const {
        'new.bin': 'AA=='
      });
      await expectLater(restoreBackup(db, bad, merge: false, files: files), throwsA(anything));
      expect(await files.read('new.bin'), isNull);
      expect(await files.read('kept.bin'), [2]);
    });

    test('a merge keeps the files there; a name that could leave the folder is refused', () async {
      final db = await database();
      await files.write('stray.bin', [1]);
      await restoreBackup(db, const BackupData(tables: {'journal': []}), merge: true, files: files);
      expect(await files.read('stray.bin'), [1]);
      for (final name in ['../x.bin', 'a/b.bin', r'a\b.bin', '..']) {
        expect(
            () => BackupData.parse(jsonEncode({
                  'app': 'OpenTracker',
                  'format': kBackupFormat,
                  'tables': {},
                  'files': {name: 'AA=='},
                })),
            throwsA(isA<BackupFormatException>()),
            reason: name);
      }
      expect(JournalAttachment.decode('[{"file":"../x","name":"x"}]'), isEmpty);
    });
  });
}
