import 'package:flutter/foundation.dart';

import 'chat.dart';
import 'page.dart';
import 'review.dart';

// A project's work as its Code lists it (A115; S130; review.md, *Round 3:
// where Review lives*): a row for each chat's work, each team's and each
// PR's review a chat holds, in the three groups every list has.

/// What a row of a project's work is.
enum WorkKind {
  /// A chat's own work.
  chat,

  /// A coordinator's team's, its units.
  team,

  /// A PR's review a chat holds.
  pr,
}

/// Why a row of a project's work waits on you (S131): its agent asked you
/// to check it (`ruddr review open`), or a note of yours has an answer you
/// haven't read.
enum WorkWaits { ask, answer }

/// A folder a row's work is in, as its chip names it: its own name, as
/// `herdr-optimizer`, its branch, and whether it holds changes not
/// committed yet.
@immutable
class WorkFolder {
  const WorkFolder({
    required this.name,
    required this.branch,
    this.uncommitted = false,
  });

  final String name;
  final String branch;
  final bool uncommitted;

  @override
  bool operator ==(Object other) =>
      other is WorkFolder &&
      other.name == name &&
      other.branch == branch &&
      other.uncommitted == uncommitted;

  @override
  int get hashCode => Object.hash(name, branch, uncommitted);
}

/// A row of a project's work: whose it is, its review's page once one is
/// open, the faces it shows, its folders or units, what it changes, when
/// its agent last wrote what it holds or asked you to look, its group, and
/// why it waits on you.
@immutable
class WorkRow {
  const WorkRow({
    required this.key,
    required this.kind,
    required this.chat,
    this.page,
    required this.faces,
    this.folders = const [],
    this.units = const [],
    this.title,
    this.files = 0,
    this.added = 0,
    this.removed = 0,
    this.at,
    required this.group,
    this.waits,
    this.landed = false,
  });

  /// What keys it in the stream: `chat:<id>`, `team:<coordinator>` or
  /// `pr:<page>`.
  final String key;
  final WorkKind kind;

  /// The chat whose work it is: the chat's, the team's coordinator's, or
  /// the one holding the PR's review.
  final ChatId chat;

  /// Its review's page, once one is open.
  final PageId? page;

  /// The chats whose faces it shows: its chat's, then a team's members'.
  final List<ChatId> faces;

  /// The folders it wrote in, the one it started in first; a PR's, its
  /// repository and head branch.
  final List<WorkFolder> folders;

  /// A team's units, by code.
  final List<String> units;

  /// A PR's title.
  final String? title;

  /// How many files it changes, and their lines added and removed.
  final int files;
  final int added;
  final int removed;
  final DateTime? at;
  final ReviewGroup group;

  /// Why it waits on you, while it does; null otherwise, or while the
  /// server doesn't say (S131).
  final WorkWaits? waits;

  /// Whether every one of a team's units has landed (S131).
  final bool landed;

  @override
  bool operator ==(Object other) =>
      other is WorkRow &&
      other.key == key &&
      other.kind == kind &&
      other.chat == chat &&
      other.page == page &&
      listEquals(other.faces, faces) &&
      listEquals(other.folders, folders) &&
      listEquals(other.units, units) &&
      other.title == title &&
      other.files == files &&
      other.added == added &&
      other.removed == removed &&
      other.at == at &&
      other.group == group &&
      other.waits == waits &&
      other.landed == landed;

  @override
  int get hashCode => Object.hash(
    key,
    kind,
    chat,
    page,
    Object.hashAll(faces),
    Object.hashAll(folders),
    Object.hashAll(units),
    title,
    files,
    added,
    removed,
    at,
    group,
    waits,
    landed,
  );
}
