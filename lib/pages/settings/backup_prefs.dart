// lib/pages/settings/backup_prefs.dart
// What Settings > Data remembers, as OpenFinances keeps it: the folder
// backups go to (none: Download) and its name, and the Android backup
// switch, which the app's backup agent reads natively
// (android/.../AppBackupAgent.kt: `flutter.` + [kAndroidBackupPrefsKey] in
// FlutterSharedPreferences, so keep the key). Also the channel that saves
// a backup straight into Download or the picked folder (MainActivity.kt).

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where backups are saved (a folder the person picked; none: Download)
/// and its name. In backups like any setting; Android's access to the
/// folder doesn't come with them: the next backup asks for it.
const String kBackupFolderPrefsKey = 'settings.backupFolder';
const String kBackupFolderNamePrefsKey = 'settings.backupFolderName';

/// "Allow Android to back up my data" (off by default). Read natively by
/// AppBackupAgent as `flutter.settings.androidBackup`: keep the name.
const String kAndroidBackupPrefsKey = 'settings.androidBackup';

/// The Data section's own settings, live (the section and the backup read
/// and write them; a restore reloads them).
class BackupPrefs extends ChangeNotifier {
  BackupPrefs._();

  static final instance = BackupPrefs._();

  String? _folder, _folderName;
  bool _androidBackup = false;

  /// The picked folder's tree URI; null: Download.
  String? get folder => _folder;
  String? get folderName => _folderName;
  bool get androidBackup => _androidBackup;

  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    _folder = sp.getString(kBackupFolderPrefsKey);
    _folderName = sp.getString(kBackupFolderNamePrefsKey);
    _androidBackup = sp.get(kAndroidBackupPrefsKey) == true; // default: off
    notifyListeners();
  }

  Future<void> setFolder(String? uri, String? name) async {
    _folder = uri;
    _folderName = uri == null ? null : name;
    notifyListeners();
    final sp = await SharedPreferences.getInstance();
    if (uri == null) {
      await sp.remove(kBackupFolderPrefsKey);
      await sp.remove(kBackupFolderNamePrefsKey);
    } else {
      await sp.setString(kBackupFolderPrefsKey, uri);
      if (name == null) {
        await sp.remove(kBackupFolderNamePrefsKey);
      } else {
        await sp.setString(kBackupFolderNamePrefsKey, name);
      }
    }
  }

  Future<void> setAndroidBackup(bool v) async {
    _androidBackup = v;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(kAndroidBackupPrefsKey, v);
  }
}

/// MainActivity's backup saving (OpenFinances's `downloads` channel).
const MethodChannel downloadsChannel = MethodChannel('opentracker/downloads');

/// Whether backups go straight into Download or the picked folder (Android
/// 10+: no permission); false: the system's save screen (Android 9 and
/// below, or no channel, as under tests).
Future<bool> canSaveDirect() async {
  try {
    return await downloadsChannel.invokeMethod<bool>('canSaveDirect') ?? false;
  } catch (_) {
    return false;
  }
}

/// Whether the app can still write in the folder [uri].
Future<bool> hasFolderAccess(String uri) async {
  try {
    return await downloadsChannel.invokeMethod<bool>('hasFolderAccess', {'uri': uri}) ?? false;
  } catch (_) {
    return false;
  }
}

/// The system's folder picker, on the current folder; the one picked is kept
/// and returned (null: none picked).
Future<String?> pickBackupFolder({bool orThrow = false}) async {
  final prefs = BackupPrefs.instance;
  try {
    final picked = await downloadsChannel.invokeMapMethod<String, Object?>(
      'pickFolder',
      {'current': ?prefs.folder},
    );
    final uri = picked?['uri'];
    if (uri is! String) return null;
    await prefs.setFolder(uri, picked?['name'] as String?);
    return uri;
  } catch (_) {
    if (orThrow) rethrow;
    return null;
  }
}

/// The folder is no longer used: its access goes.
Future<void> releaseBackupFolder(String uri) async {
  try {
    await downloadsChannel.invokeMethod('releaseFolder', {'uri': uri});
  } catch (_) {}
}

/// Saves [bytes] into [folder] (a picked folder's URI) or Download; the
/// saved file's URI, or null if it couldn't be saved.
Future<String?> saveDirect({
  required String fileName,
  required String mimeType,
  required Uint8List bytes,
  String? folder,
}) async {
  try {
    return await downloadsChannel.invokeMethod<String>('save', {
      'fileName': fileName,
      'mimeType': mimeType,
      'bytes': bytes,
      'folder': ?folder,
    });
  } catch (_) {
    return null;
  }
}

/// Where backups go, as the phone's file manager shows it (storage, then
/// the folders; no /storage/emulated/0): \Internal storage\Download. In
/// English whatever the app's language (OpenFinances: only a folder's own
/// name may be Persian). A folder of another app's storage (not a path)
/// shows its name.
String backupFolderPath(String? uri, String? folderName) {
  if (uri == null) return r'\Internal storage\Download';
  // A storage folder: …/tree/primary%3ADocuments%2FBackups
  final i = uri.indexOf('/tree/');
  if (uri.startsWith('content://com.android.externalstorage.documents/') && i >= 0) {
    final id = Uri.decodeComponent(uri.substring(i + 6).split('/').first);
    final colon = id.indexOf(':');
    final volume = colon < 0 ? id : id.substring(0, colon);
    final rel = colon < 0 ? '' : id.substring(colon + 1);
    final root = volume == 'primary' ? 'Internal storage' : 'SD card';
    return ['', root, ...rel.split('/').where((s) => s.isNotEmpty)].join('\\');
  }
  final name = folderName?.trim() ?? '';
  // No name given (an unusual storage app): just that it's a folder.
  return '\\${name.isEmpty ? 'Folder' : name}';
}
