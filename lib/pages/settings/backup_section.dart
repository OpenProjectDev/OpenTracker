// lib/pages/settings/backup_section.dart
// Settings > Data's work, as OpenFinances does it: a backup is everything
// (every tracker, every entry, every setting), written as JSON or Excel and
// read back from either. A backup is the only way data leaves the phone.
// JSON is readable text; Excel is a sheet per tracker to read, then the
// tables a restore reads. Restore asks, when the app has data, what becomes
// of it, in OpenFinances's restore choice sheet. The Data section's box is
// in backup_box.dart, what it remembers and the native saving in
// backup_prefs.dart.

import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../aggregation/tracker_ref.dart';
import '../../app/theme.dart';
import '../../data/app_database.dart';
import '../../data/backup.dart';
import '../../data/backup_excel.dart';
import '../../data/journal_files.dart';
import '../../data/temp_files.dart';
import '../../export/exporter.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/period.dart';
import '../../providers/settings_provider.dart';
import '../../providers/journal_provider.dart';
import '../../providers/trackers_provider.dart';
import '../../shared/ui/app_notice.dart';
import '../../shared/ui/ink_text.dart';
import 'backup_prefs.dart';

/// The format of the last backup, kept (asked once, as OpenFinances keeps
/// its choices); null until a first backup.
const String kBackupExcelPrefsKey = 'settings.backupExcel';

/// A backup's file name without its extension, by today's date in the
/// user's calendar: `OpenTracker-14050814`.
String backupStem(DateTime now, AppCalendar calendar) {
  String two(int n) => n.toString().padLeft(2, '0');
  if (calendar == AppCalendar.jalali) {
    final j = Jalali.fromDateTime(now);
    return 'OpenTracker-${j.year}${two(j.month)}${two(j.day)}';
  }
  return 'OpenTracker-${now.year}${two(now.month)}${two(now.day)}';
}

/// `OpenTracker-14050814.json` (or `.xlsx`).
String backupFileName(DateTime now, AppCalendar calendar, {bool excel = false}) =>
    '${backupStem(now, calendar)}.${excel ? 'xlsx' : 'json'}';

/// Writes a backup's settings back, each as the type it was saved as (a
/// file read from JSON gives ints, doubles, bools, strings and lists).
Future<void> restorePrefs(SharedPreferences prefs, Map<String, Object?> saved) async {
  // No date order in an app's settings means none was picked (it follows the
  // calendar): a pick made on this phone goes.
  if (saved.containsKey('settings.calendar')) {
    if (!saved.containsKey('settings.dateOrder')) await prefs.remove('settings.dateOrder');
    // The same for a tool's color: none saved is the theme's.
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith('settings.toolColor.') && !saved.containsKey(key)) await prefs.remove(key);
    }
  }
  for (final MapEntry(:key, :value) in saved.entries) {
    // Whether Android may back this phone's data up stays this phone's
    // choice: a backup made with it on doesn't turn it on here (audit
    // 2026-11-13).
    if (key == kAndroidBackupPrefsKey) continue;
    // A timer with no tracker yet is this phone's, now.
    if (key == kLooseTimerPrefsKey) continue;
    switch (value) {
      case String v:
        await prefs.setString(key, v);
      case bool v:
        await prefs.setBool(key, v);
      case int v:
        await prefs.setInt(key, v);
      case double v:
        await prefs.setDouble(key, v);
      case List v when v.every((e) => e is String):
        await prefs.setStringList(key, v.cast<String>());
      default:
        break;
    }
  }
}

/// Every tracker with its entries, in the trackers page's order.
List<TrackerRef> _refs(TrackersProvider p) {
  final refs = [for (final t in p.trackers) TrackerRef(tracker: t, entries: p.entriesFor(t.id))];
  refs.sort((a, b) {
    final byOrder = a.sortOrder.compareTo(b.sortOrder);
    return byOrder != 0 ? byOrder : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return refs;
}

/// The whole backup's bytes: JSON or Excel.
Future<Uint8List> backupBytes({
  required BackupData data,
  required bool excel,
  List<TrackerRef> refs = const [],
}) async {
  if (excel) return backupToXlsx(data, readable: buildSheets(refs));
  return Uint8List.fromList(utf8.encode(data.encode()));
}

/// A backup of everything as JSON or [excel], named [name] (without its extension; null: today's), saved in
/// Download or the folder picked (Android 9 and below: where the person
/// picks on the system's save screen), with a Share action on its notice. Resolves to
/// whether it was saved; any part that can't be read fails it.
Future<bool> runBackup(
  BuildContext context, {
  required bool excel,
  String? name,
}) async {
  final l = AppLocalizations.of(context)!;
  final notice = AppNotice.of(context);
  final calendar = context.read<SettingsProvider>().calendar;
  final refs = _refs(context.read<TrackersProvider>());
  try {
    final prefs = await SharedPreferences.getInstance();
    final data = await collectBackup(
      await AppDatabase.instance.database,
      files: JournalFiles.instance,
      prefs: {for (final k in prefs.getKeys()) k: prefs.get(k)},
    );
    final bytes = await backupBytes(data: data, excel: excel, refs: refs);
    final fileName = '${name ?? backupStem(DateTime.now(), calendar)}.${excel ? 'xlsx' : 'json'}';
    final mime = excel ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' : 'application/json';
    final String message;
    if (await canSaveDirect()) {
      // Straight into Download or the picked folder, as OpenFinances. A
      // folder that came from a restored backup: its name is known, the
      // access to it isn't (Android ties that to the install). The picker
      // opens on it, one tap gives it back; declined, Download this time.
      final place = BackupPrefs.instance;
      var folder = place.folder;
      if (folder != null && !await hasFolderAccess(folder)) {
        folder = await pickBackupFolder();
        if (folder != null && !await hasFolderAccess(folder)) folder = null;
      }
      final uri = await saveDirect(fileName: fileName, mimeType: mime, bytes: bytes, folder: folder);
      if (uri == null) {
        notice.show(l.backupError('save failed'), kind: NoticeKind.failure);
        return false;
      }
      // The folder's own name, not its path.
      message = l.backupSavedIn(
        folder == null
            ? 'Download'
            : backupFolderPath(folder, place.folderName).split('\\').where((part) => part.isNotEmpty).last,
      );
    } else {
      // Android 9 and below: the system's save screen (Download would need
      // a storage permission there); the person picks the folder.
      final saved = await FilePicker.saveFile(
        dialogTitle: l.backup,
        fileName: fileName,
        bytes: bytes,
        mimeType: mime,
      );
      if (saved == null) return false;
      message = l.backupSaved;
    }
    notice.show(
      message,
      kind: NoticeKind.success,
      actionLabel: l.share,
      onAction: () => SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, name: fileName, mimeType: mime)],
          fileNameOverrides: [fileName],
          subject: '${l.backupSubject} (${excel ? 'Excel' : 'JSON'})',
        ),
      ),
    );
    return true;
  } catch (e) {
    notice.show(l.backupError('$e'), kind: NoticeKind.failure);
    return false;
  }
}

/// Reads a backup the person picks (JSON or Excel) and
/// restores it; when the app has data, asks first what becomes of it.
/// Resolves to whether it was restored.
Future<bool> runRestore(BuildContext context) async {
  final l = AppLocalizations.of(context)!;
  final notice = AppNotice.of(context);
  final trackers = context.read<TrackersProvider>();
  final settings = context.read<SettingsProvider>();
  final journal = context.read<JournalProvider>();
  try {
    final picked = await FilePicker.pickFile(
      dialogTitle: l.restore,
      type: FileType.custom,
      allowedExtensions: const ['json', 'xlsx'],
    );
    if (picked == null) return false;
    final bytes = await picked.xFile.readAsBytes();
    // Read: the picker's copy of the file goes.
    await clearTemporaryFiles();
    final BackupData data;
    if (picked.name.toLowerCase().endsWith('.xlsx')) {
      data = backupFromXlsx(bytes); // nothing is touched until this has passed
    } else {
      var text = utf8.decode(bytes);
      if (text.startsWith('﻿')) text = text.substring(1);
      data = BackupData.parse(text); // nothing is touched until this has passed
    }

    final db = await AppDatabase.instance.database;
    var merge = false;
    if (await databaseHasData(db)) {
      if (!context.mounted) return false;
      final choice = await _restoreChoiceSheet(context);
      if (choice == null || !context.mounted) return false;
      if (choice == _RestoreChoice.backUpAndReplace) {
        // As JSON (it restores whole).
        final saved = await runBackup(context, excel: false);
        if (!saved || !context.mounted) return false; // its notice says why
      }
      merge = choice == _RestoreChoice.merge;
    }

    await restoreBackup(db, data, merge: merge, files: JournalFiles.instance);
    if (!merge) await restorePrefs(await SharedPreferences.getInstance(), data.prefs);
    await settings.load();
    await BackupPrefs.instance.load();
    await trackers.load();
    await journal.load();
    notice.show(l.restoreDone, kind: NoticeKind.success);
    return true;
  } on BackupFormatException catch (e) {
    notice.show(l.restoreError(e.message), kind: NoticeKind.failure);
  } on FormatException {
    notice.show(l.notABackup, kind: NoticeKind.failure);
  } catch (e) {
    notice.show(l.restoreError('$e'), kind: NoticeKind.failure);
  }
  return false;
}

/// What becomes of the app's own data when a backup is restored over it.
enum _RestoreChoice { replace, backUpAndReplace, merge }

/// Asked before a restore when the app already has data: delete it, back
/// it up and then delete it, or merge the backup into it; or cancel.
/// OpenFinances's sheet.
Future<_RestoreChoice?> _restoreChoiceSheet(BuildContext context) {
  return showModalBottomSheet<_RestoreChoice>(
    context: context,
    builder: (context) {
      final l = AppLocalizations.of(context)!;
      final scheme = Theme.of(context).colorScheme;
      Widget chip(_RestoreChoice c, String label, Color bg, Color fg) => Expanded(
            child: GestureDetector(
              onTap: () => Navigator.pop(context, c),
              child: Container(
                height: 56,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
                child: InkText(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(color: fg, fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.3),
                ),
              ),
            ),
          );
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkText(
                l.restoreChoiceMessage,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  chip(_RestoreChoice.replace, l.restoreDeleteCurrent, kStrongRed, Colors.white),
                  const SizedBox(width: 8),
                  chip(_RestoreChoice.backUpAndReplace, l.restoreBackUpThenDelete, scheme.primary, context.textOnStrong),
                  const SizedBox(width: 8),
                  chip(_RestoreChoice.merge, l.restoreMerge, scheme.primary, context.textOnStrong),
                ],
              ),
              const SizedBox(height: 8),
              // Not red: deleting is one of the choices above.
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  overlayColor: Colors.transparent,
                  side: BorderSide.none,
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: scheme.surfaceContainerHigh,
                  foregroundColor: scheme.onSurface,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => Navigator.pop(context),
                child: InkText(l.cancel),
              ),
            ],
          ),
        ),
      );
    },
  );
}
