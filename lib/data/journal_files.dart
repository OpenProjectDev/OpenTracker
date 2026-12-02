// lib/data/journal_files.dart
// The photos and files attached to Journal notes (developer, 2026-11-30):
// copies kept in the app's own private folder, on the phone only. A note's
// row names its files; deleting really deletes them. Nothing adds them since
// 2026-12-01 (the Journal's tools lost photos and files): what notes already
// hold, and what a backup brings, is shown, kept and backed up.

import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';


class JournalFiles {
  JournalFiles({Future<Directory> Function()? directory}) : _root = directory ?? _appFolder;

  static final JournalFiles instance = JournalFiles();

  static Future<Directory> _appFolder() async =>
      Directory(p.join((await getApplicationSupportDirectory()).path, 'journal_files'));

  final Future<Directory> Function() _root;
  Future<Directory>? _made;

  Future<Directory> _folder() => _made ??= _root().then((d) => d.create(recursive: true));

  /// Where [name] is kept.
  Future<String> pathOf(String name) async => p.join((await _folder()).path, name);

  Future<Uint8List?> read(String file) async {
    final f = File(await pathOf(file));
    return await f.exists() ? f.readAsBytes() : null;
  }

  /// [bytes] as [file], written beside it first: a write cut short (a full
  /// phone) leaves what was there.
  Future<void> write(String file, List<int> bytes) async {
    final to = await pathOf(file);
    final part = await File('$to.part').writeAsBytes(bytes, flush: true);
    await part.rename(to);
  }

  Future<void> delete(String file) async {
    final f = File(await pathOf(file));
    if (await f.exists()) await f.delete();
  }

  /// Every file but [used] deleted (after a restore replaced the notes).
  Future<void> keepOnly(Set<String> used) async {
    await for (final f in (await _folder()).list()) {
      if (f is File && !used.contains(p.basename(f.path))) await f.delete();
    }
  }
}
