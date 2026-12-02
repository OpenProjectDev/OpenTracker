// lib/data/temp_files.dart
// The copies the system's pickers and share sheet leave in the app's cache: a
// photo as it was picked and its resized copy, a file picked to attach or to
// restore, a file handed to another app. Deleted once used, so that what a
// person deletes is gone from the phone.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:path_provider/path_provider.dart';

/// Everything in the app's cache deleted. The system may do the same at any
/// time, so nothing the app needs is there. Never fails the caller: what
/// can't be deleted now is tried again at the next start.
Future<void> clearTemporaryFiles({Future<Directory> Function() directory = getTemporaryDirectory}) async {
  try {
    await for (final f in (await directory()).list()) {
      try {
        await f.delete(recursive: true);
      } on FileSystemException catch (error, stack) {
        _report(error, stack);
      }
    }
  } on MissingPluginException {
    // No phone under it (a test).
  } catch (error, stack) {
    _report(error, stack);
  }
}

void _report(Object error, StackTrace stack) =>
    FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'temp files'));
