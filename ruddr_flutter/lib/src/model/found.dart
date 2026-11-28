import 'package:flutter/foundation.dart';

import 'chat.dart';
import 'project.dart';

// Bring in's list (S100; agents.md, *A first start shows your running
// agents*): the sessions of yours no chat holds, by repository, each with
// where it runs, how it stands, its title and its face.

/// How a found session's folder stands to the repository it's listed under
/// (agents.md, *By repository, never by folder*).
enum FoundVia {
  /// The repository's main worktree.
  main,

  /// Another worktree of it, found by git's common folder.
  worktree,

  /// A clone of it, found by its remote.
  clone,

  /// A folder in no repository, under the project that holds it.
  folder,
}

/// Where a found session runs, read from its process.
enum FoundPlace {
  /// A terminal of herdr's, which hc runs.
  herdr('herdr'),

  /// A worktree Orca keeps.
  orca('Orca'),

  /// The agent's own desktop app, whose daemon holds the session (S180):
  /// Codex Desktop.
  desktop('Desktop'),

  /// A terminal of your own.
  terminal('a terminal');

  const FoundPlace(this.label);

  /// Its name in a row's line: `herdr`, `Orca`, `a terminal`.
  final String label;

  /// Its name in the line of a session of [agent], the agent's name: an
  /// agent's own desktop app after it, `Codex Desktop` (A147).
  String labelFor(String agent) => this == desktop ? '$agent $label' : label;
}

/// How a found session stands: running idle or busy, as Claude's record
/// tells it, open in another program, as Codex's thread is, or not running.
enum FoundState { idle, busy, open, notRunning }

/// A session of yours that can come in, as Bring in lists it.
@immutable
class FoundAgent {
  const FoundAgent({
    required this.kind,
    required this.session,
    required this.folder,
    this.via = FoundVia.main,
    this.title,
    required this.lastActivityAt,
    required this.state,
    this.place,
    this.placeName,
    required this.seed,
  });

  final AgentKind kind;

  /// Claude's session id, or Codex's thread id.
  final String session;

  /// The folder it ran in, where it resumes.
  final String folder;

  final FoundVia via;

  /// Its title, Claude's AI title or its first message; null for none.
  final String? title;

  /// When its transcript was last written.
  final DateTime lastActivityAt;

  final FoundState state;

  /// Where it runs; null while it doesn't, or the server can't tell.
  final FoundPlace? place;

  /// The place's own name: herdr's terminal's, Orca's worktree's.
  final String? placeName;

  /// The seed of the face its chat keeps.
  final String seed;

  /// Whether it runs somewhere now.
  bool get running => state != FoundState.notRunning;

  /// The name it comes in with until you give it one: its title, else its
  /// folder's name.
  String get shownName =>
      title ??
      folder
          .split('/')
          .lastWhere((part) => part.isNotEmpty, orElse: () => folder);
}

/// A repository and the sessions found in it, its worktrees' and its
/// clones', the running first.
@immutable
class FoundRepository {
  const FoundRepository({
    required this.name,
    required this.folder,
    this.projectId,
    required this.agents,
  });

  /// Its project's name, else its folder's.
  final String name;

  /// Its project's folder, else its main worktree's top.
  final String folder;

  /// Its project; null while it has none.
  final ProjectId? projectId;

  final List<FoundAgent> agents;
}

/// Bring in's list as the server tells it (S174): its repositories, and
/// whether the read its watch started ended since, so that a list with no
/// running session at launch is known to be one.
@immutable
class FoundList {
  const FoundList(this.repositories, {this.read = false});

  final List<FoundRepository> repositories;
  final bool read;
}

/// What bringing a session in started: its chat, at once, and how its
/// session is coming, null once it's in.
@immutable
class BringInStart {
  const BringInStart({required this.chat, this.coming});

  final ChatId chat;
  final ComingIn? coming;
}
