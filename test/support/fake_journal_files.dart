import 'dart:typed_data';

import 'package:opentracker/data/journal_files.dart';

/// In-memory stand-in for [JournalFiles]: no path_provider, no disk.
class FakeJournalFiles implements JournalFiles {
  final Map<String, Uint8List> stored = {};

  @override
  Future<String> pathOf(String name) async => '/nowhere/$name';

  @override
  Future<Uint8List?> read(String file) async => stored[file];

  @override
  Future<void> write(String file, List<int> bytes) async => stored[file] = Uint8List.fromList(bytes);

  @override
  Future<void> delete(String file) async => stored.remove(file);

  @override
  Future<void> keepOnly(Set<String> used) async => stored.removeWhere((k, _) => !used.contains(k));
}
