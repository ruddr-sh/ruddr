import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/project.dart';
import 'window_place.dart';

// How you left the rail's lists on this device (shell.md, *Chats can still
// group* and *The project list folds*; design page 1, *Filter and group*):
// the projects its filter hides, whether it groups by project, which lens
// Chats shows, and whether the projects at its foot are folded; and whether
// With your agents is, in every project's Issues (github.md, *Issues*): kept
// between starts as the Flags' folds are.

/// The lenses of Chats, under its head (shell.md, *What waits rides on its
/// chat's row, and Focus gathers it*; needs-you/p2 E): every chat, or Focus,
/// what needs you, what's not blocking, then what works and what's new.
enum ChatsLens { all, focus }

/// How the rail's lists show: in Chats, every project's chats but those
/// you unticked in its filter, [hidden], split by project while [grouped];
/// through its [lens]; at its foot, the projects folded to the open one
/// while [folded]. A project the filter never saw shows, as a new one does.
/// In every project's Issues, With your agents folded to a line while
/// [agentsFolded].
@immutable
class RailChoices {
  const RailChoices({
    this.hidden = const {},
    this.grouped = false,
    this.folded = true,
    this.lens = ChatsLens.all,
    this.agentsFolded = false,
  });

  final Set<ProjectId> hidden;
  final bool grouped;

  /// The lens Chats shows its list through: All, as it first shows, or
  /// Focus.
  final ChatsLens lens;

  /// Whether the projects at the rail's foot are folded to the open one, as
  /// they first are.
  final bool folded;

  /// Whether With your agents is folded in a project's Issues, open as it
  /// first is.
  final bool agentsFolded;

  /// Whether the list shows [chat]: one in no project yet always does.
  bool shows(Chat chat) => switch (chat.projectId) {
    final project? => !hidden.contains(project),
    null => true,
  };

  RailChoices copyWith({
    Set<ProjectId>? hidden,
    bool? grouped,
    bool? folded,
    ChatsLens? lens,
    bool? agentsFolded,
  }) => RailChoices(
    hidden: Set.unmodifiable(hidden ?? this.hidden),
    grouped: grouped ?? this.grouped,
    folded: folded ?? this.folded,
    lens: lens ?? this.lens,
    agentsFolded: agentsFolded ?? this.agentsFolded,
  );

  @override
  bool operator ==(Object other) =>
      other is RailChoices &&
      other.grouped == grouped &&
      other.folded == folded &&
      other.lens == lens &&
      other.agentsFolded == agentsFolded &&
      setEquals(other.hidden, hidden);

  @override
  int get hashCode => Object.hash(
    grouped,
    folded,
    lens,
    agentsFolded,
    Object.hashAllUnordered(hidden),
  );

  @override
  String toString() =>
      'RailChoices(hidden: $hidden, grouped: $grouped, folded: $folded, '
      'lens: ${lens.name}, agentsFolded: $agentsFolded)';
}

/// The chats the rail's list holds, and the phone's Home's, of [chats]: in
/// Chats ([projects] false), those [choices] shows, and each of [needing],
/// the rows that show though their projects are hidden
/// ([neededThoughHiddenProvider]), with its team, but those in a project you
/// archived, one of [away], which leave Chats with it (agents.md, *A project
/// you're done with*); in Projects, the open
/// [project]'s alone, which stays its focused view.
List<Chat> listedIn(
  List<Chat> chats, {
  required bool projects,
  required Project? project,
  required RailChoices choices,
  required Set<ChatId> needing,
  required Set<ProjectId> away,
}) => [
  for (final chat in chats)
    if (projects
        ? project != null && chat.projectId == project.id
        : !away.contains(chat.projectId) &&
              (choices.shows(chat) ||
                  needing.contains(chat.id) ||
                  needing.contains(chat.coordinator)))
      chat,
];

/// The file this device keeps the rail's choices in, beside the window's
/// other files ([keptFileHere]).
class RailChoicesFile with KeptWhole<RailChoices> {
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
  @override
  Future<RailChoices> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return const RailChoices();
    }
  }

  /// Keeps [choices], whole or not at all ([writeWhole]).
  @override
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
          folded: choices['folded'] != false,
          lens: choices['lens'] == ChatsLens.focus.name
              ? ChatsLens.focus
              : ChatsLens.all,
          agentsFolded: choices['agentsFolded'] == true,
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
    'folded': choices.folded,
    'lens': choices.lens.name,
    'agentsFolded': choices.agentsFolded,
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

/// How the rail's lists show, kept for the next window.
final railChoicesProvider = NotifierProvider<RailChoicesNotifier, RailChoices>(
  RailChoicesNotifier.new,
);

class RailChoicesNotifier extends Notifier<RailChoices> {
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

  /// Unfolds the projects at the rail's foot, or folds them again.
  void fold() => _keep(state.copyWith(folded: !state.folded));

  /// Folds the projects at the rail's foot to the open one, as you pick
  /// another among them (L713); folded already, they stay so.
  void foldProjects() {
    if (!state.folded) fold();
  }

  /// Folds With your agents in every project's Issues, or opens it.
  void foldAgents() => _keep(state.copyWith(agentsFolded: !state.agentsFolded));

  /// Shows Chats through [lens].
  void look(ChatsLens lens) => _keep(state.copyWith(lens: lens));

  void _keep(RailChoices choices) {
    state = choices;
    ref.read(railChoicesFileProvider)?.keep(choices);
  }

  /// Once every change so far is kept.
  @visibleForTesting
  Future<void> kept() =>
      ref.read(railChoicesFileProvider)?.written ?? Future.value();
}
