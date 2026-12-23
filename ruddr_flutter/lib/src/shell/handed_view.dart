import 'dart:convert';
import 'dart:io';

import 'window_place.dart' show keptFileHere, writeWhole;

/// The view a Reopen hands the next start through a file (platform.md, *How
/// people get it*), where the platform ends the app, puts the new version in
/// its place and opens that itself, so the app can't start it with
/// `reopenArgs`: it takes no argument, or only a few. The next start opens
/// to the view, and reads it once.
class HandedView {
  const HandedView(this.file);

  final File file;

  /// `handed_view.json` where the app keeps its files on this device
  /// ([keptFileHere]). None without a folder for it.
  static HandedView? here() => switch (keptFileHere('handed_view.json')) {
    final file? => HandedView(file),
    null => null,
  };

  /// Keeps the view that [args] name, as `reopenArgs` gives them, for the
  /// next start, in place of any kept before.
  Future<void> keep(List<String> args) => writeWhole(file, jsonEncode(args));

  /// The arguments kept, which no later start gets; none while none are, or
  /// when what's there can't be read as them.
  Future<List<String>> take() async {
    try {
      final kept = jsonDecode(await file.readAsString());
      return kept is List ? [...kept.whereType<String>()] : const [];
    } on FileSystemException {
      return const [];
    } on FormatException {
      return const [];
    } finally {
      await drop();
    }
  }

  /// Forgets the view kept, as when no new version came to open to it.
  Future<void> drop() async {
    try {
      await file.delete();
    } on FileSystemException {
      // None is kept.
    }
  }
}
