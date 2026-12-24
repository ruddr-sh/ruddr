import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'window_place.dart' show KeptWhole, keptFileHere, writeWhole;

/// The view a computer's window hands the next start, in a file: where you
/// are in it, in `reopenArgs`' own words, kept as it changes, so that Ruddr
/// opens where you left it however it ended, by you, a restart or a power
/// cut (A490; opens-on/p1 A). A Reopen's next version opens to it too where
/// the platform opens that one itself (platform.md, *How people get it*).
class HandedView with KeptWhole<List<String>> {
  HandedView(this.file);

  final File file;

  /// `handed_view.json` where the app keeps its files on this device
  /// ([keptFileHere]), as the versions before A490 named what their Reopen
  /// left there, which this one opens to. None without a folder for it.
  static HandedView? here() => switch (keptFileHere('handed_view.json')) {
    final file? => HandedView(file),
    null => null,
  };

  /// The arguments kept; null while none are, or when what's there can't be
  /// read as them.
  @override
  Future<List<String>?> read() async {
    try {
      final kept = jsonDecode(await file.readAsString());
      return kept is List ? [...kept.whereType<String>()] : null;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Keeps [args] in place of any kept before, whole or not at all
  /// ([writeWhole]).
  @override
  Future<void> write(List<String> args) => writeWhole(file, jsonEncode(args));

  /// What a start given [args] opens to: the view they name, as a Reopen
  /// passes it, or else the one [kept], as the last window left it.
  static Future<List<String>> startOf(
    List<String> args,
    HandedView? kept,
  ) async => args.any((arg) => arg.startsWith('--'))
      ? args
      : await kept?.read() ?? const [];
}

/// Where the window keeps its view for the next start, which `main` sets on
/// a computer: none on the phone, which opens on its list, none for the
/// demo, and none in tests, unless one gives it.
final handedViewProvider = Provider<HandedView?>((ref) => null);
