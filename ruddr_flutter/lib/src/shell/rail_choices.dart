import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/project.dart';
import 'window_place.dart';

// How you left the rail's list on this device (shell.md, *Chats can still
// group*; design page 1, *Filter and group*): the projects its filter
// hides, and whether it groups by project, kept between starts as the
// Flags' folds are.

/// How the list of chats shows in Chats: every project's but those you
/// unticked in its filter, [hidden], and split by project while [grouped].
/// A project the filter never saw shows, as a new one does.
@immutable
class RailChoices {
  const RailChoices({this.hidden = const {}, this.grouped = false});

  final Set<ProjectId> hidden;
  final bool grouped;

  /// Whether the list shows [chat]: one in no project yet always does.
  bool shows(Chat chat) => switch (chat.projectId) {
    final project? => !hidden.contains(project),
    null => true,
  };

  RailChoices copyWith({Set<ProjectId>? hidden, bool? grouped}) => RailChoices(
    hidden: Set.unmodifiable(hidden ?? this.hidden),
    grouped: grouped ?? this.grouped,
  );

  @override
  bool operator ==(Object other) =>
      other is RailChoices &&
      other.grouped == grouped &&
      setEquals(other.hidden, hidden);

  @override
  int get hashCode => Object.hash(grouped, Object.hashAllUnordered(hidden));

  @override
  String toString() => 'RailChoices(hidden: $hidden, grouped: $grouped)';
}

/// The chats the rail's list holds, and the phone's Home's, of [chats]: in
/// Chats ([projects] false), those [choices] shows; in Projects, the open
/// [project]'s alone, which stays its focused view.
List<Chat> listedIn(
  List<Chat> chats, {
  required bool projects,
  required Project? project,
  required RailChoices choices,
}) => [
  for (final chat in chats)
    if (projects
        ? project != null && chat.projectId == project.id
        : choices.shows(chat))
      chat,
];

/// The file this device keeps the rail's choices in, beside the window's
/// other files ([keptFileHere]).
class RailChoicesFile {
  RailChoicesFile(this.file);

  final File file;

  /// `rail.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static RailChoicesFile? here() => switch (keptFileHere('rail.json')) {
    final file? => RailChoicesFile(file),
    null => null,
  };

  /// The choices kept; the list as it first shows while none are, or what's
  /// kept can't be read as them.
  Future<RailChoices> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return const RailChoices();
    }
  }

  /// Keeps [choices], whole or not at all ([writeWhole]).
  Future<void> write(RailChoices choices) => writeWhole(file, encode(choices));

  /// [kept] as the choices it holds; the list as it first shows for what
  /// holds none.
  static RailChoices decode(String kept) {
    try {
      if (jsonDecode(kept) case final Map<String, Object?> choices) {
        return RailChoices(
          hidden: {
            if (choices['hidden'] case final List<Object?> ids)
              for (final id in ids)
                if (id case final int id) ProjectId(id),
          },
          grouped: choices['grouped'] == true,
        );
      }
    } on FormatException {
      // Not the rail's choices.
    }
    return const RailChoices();
  }

  static String encode(RailChoices choices) => jsonEncode({
    'hidden': [for (final id in choices.hidden) id.value]..sort(),
    'grouped': choices.grouped,
  });
}

/// Where this device keeps the rail's choices, which `main` sets; none in
/// tests, unless one gives it.
final railChoicesFileProvider = Provider<RailChoicesFile?>((ref) => null);

/// The rail's choices as the window starts, as kept ([RailChoicesFile]),
/// which `main` sets.
final railChoicesAtStartProvider = Provider<RailChoices>(
  (ref) => const RailChoices(),
);

/// How the list of chats shows in Chats, kept for the next window.
final railChoicesProvider = NotifierProvider<RailChoicesNotifier, RailChoices>(
  RailChoicesNotifier.new,
);

class RailChoicesNotifier extends Notifier<RailChoices> {
  /// The keeping of each change so far, in turn.
  Future<void> _kept = Future.value();

  @override
  RailChoices build() => ref.read(railChoicesAtStartProvider);

  /// Ticks [project] in the filter, or unticks it, which hides its chats.
  void tick(ProjectId project) {
    final hidden = {...state.hidden};
    if (!hidden.remove(project)) hidden.add(project);
    _keep(state.copyWith(hidden: hidden));
  }

  /// Groups the list by project, or stops.
  void group(bool grouped) => _keep(state.copyWith(grouped: grouped));

  void _keep(RailChoices choices) {
    state = choices;
    final file = ref.read(railChoicesFileProvider);
    if (file == null) return;
    _kept = _kept.then((_) => file.write(choices)).catchError((Object _) {});
  }

  /// Once every change so far is kept.
  @visibleForTesting
  Future<void> kept() => _kept;
}
