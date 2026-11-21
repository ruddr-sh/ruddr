import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/project.dart';
import 'window_place.dart';

// Whether each project's Flags stand open under its notes (flags.md): as
// you left them, which this device keeps between starts, as it keeps your
// search engine. Folded until you first open them.

/// The file this device keeps the projects whose Flags are open in, beside
/// the window's other files ([keptFileHere]).
class FlagsFoldFile {
  FlagsFoldFile(this.file);

  final File file;

  /// `flags_fold.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static FlagsFoldFile? here() => switch (keptFileHere('flags_fold.json')) {
    final file? => FlagsFoldFile(file),
    null => null,
  };

  /// The projects kept with their Flags open; none while none is kept, or
  /// what's kept names none.
  Future<Set<ProjectId>> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return const {};
    }
  }

  /// Keeps [open], whole or not at all ([writeWhole]).
  Future<void> write(Set<ProjectId> open) => writeWhole(file, encode(open));

  /// [kept] as the projects it names; none for what names none.
  static Set<ProjectId> decode(String kept) {
    try {
      if (jsonDecode(kept) case {'open': final List<Object?> ids}) {
        return {
          for (final id in ids)
            if (id case final int id) ProjectId(id),
        };
      }
    } on FormatException {
      // Not a list of projects.
    }
    return const {};
  }

  static String encode(Set<ProjectId> open) => jsonEncode({
    'open': [for (final id in open) id.value]..sort(),
  });
}

/// Where this device keeps the projects whose Flags are open, which `main`
/// sets; none in tests, unless one gives it.
final flagsFoldFileProvider = Provider<FlagsFoldFile?>((ref) => null);

/// The projects whose Flags were open as the window starts, as kept
/// ([FlagsFoldFile]), which `main` sets.
final flagsOpenAtStartProvider = Provider<Set<ProjectId>>((ref) => const {});

/// The projects whose Flags stand open under their notes, kept for the next
/// window.
final flagsFoldProvider = NotifierProvider<FlagsFold, Set<ProjectId>>(
  FlagsFold.new,
);

class FlagsFold extends Notifier<Set<ProjectId>> {
  /// The keeping of each change so far, in turn.
  Future<void> _kept = Future.value();

  @override
  Set<ProjectId> build() => ref.read(flagsOpenAtStartProvider);

  /// Opens [project]'s Flags, or folds them, kept for the next window.
  void toggle(ProjectId project) {
    final open = {...state};
    if (!open.remove(project)) open.add(project);
    state = Set.unmodifiable(open);
    final file = ref.read(flagsFoldFileProvider);
    if (file == null) return;
    _kept = _kept.then((_) => file.write(open)).catchError((Object _) {});
  }

  /// Once every change so far is kept.
  @visibleForTesting
  Future<void> kept() => _kept;
}
