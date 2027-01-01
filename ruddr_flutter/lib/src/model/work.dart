import 'package:flutter/foundation.dart';
import 'package:ruddr_client/standing.dart' show workWaitsOnYou;

import 'chat.dart';
import 'page.dart';
import 'pull_standing.dart' show ReviewPull;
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

  /// A local branch's review a chat holds (S283).
  branch,
}

/// Why a row of a project's work waits on you (S131): its agent asked you
/// to check it (`ruddr review open`), or a note of yours has an answer you
/// haven't read.
enum WorkWaits { ask, answer }

/// A folder a row's work is in, as its chip names it: its own name, as
/// `kestrel-optimizer`, its branch, and whether it holds changes not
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
    this.inFlight,
    this.landedToday,
    this.title,
    this.files = 0,
    this.added = 0,
    this.removed = 0,
    this.at,
    required this.group,
    this.waits,
    this.landed = false,
    this.closed,
    this.pull,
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

  /// A team's units in flight, started and neither landed nor dropped,
  /// and those landed today (S374); none for another row's, or from a
  /// server before S374.
  final int? inFlight;
  final int? landedToday;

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

  /// How its review closed (S291; review.md, *A PR's review closes with
  /// its PR*): it stands under Reviewed for your notes on it, marked so;
  /// null for one open.
  final ReviewClose? closed;

  /// Its pull request, as its review's card says it (S1022): null for a row of
  /// none, before GitHub is read, and from a server before S1022.
  final ReviewPull? pull;

  /// Whether it waits on you (review.md, *A Code door on each chat*: "its
  /// reviews that wait on you"): under Waiting on you, or, its review
  /// closed, under Reviewed with a thread for you (S291), as its dot and
  /// every count of Code's say.
  bool get waitsOnYou => workWaitsOnYou(
    waitingOnYou: group == ReviewGroup.waitingOnYou,
    asksYou: waits != null,
  );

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
      other.inFlight == inFlight &&
      other.landedToday == landedToday &&
      other.title == title &&
      other.files == files &&
      other.added == added &&
      other.removed == removed &&
      other.at == at &&
      other.group == group &&
      other.waits == waits &&
      other.landed == landed &&
      other.closed == closed &&
      other.pull == pull;

  @override
  int get hashCode => Object.hash(
    key,
    kind,
    chat,
    page,
    Object.hashAll(faces),
    Object.hashAll(folders),
    Object.hashAll(units),
    inFlight,
    landedToday,
    title,
    files,
    added,
    removed,
    at,
    group,
    waits,
    landed,
    closed,
    pull,
  );
}

/// A project's work as the server tells it (S130; S159): its rows, and
/// whether its reading of them ended since the stream opened, so that an
/// empty list is known to be one. Rows held from before come first, stale
/// or not, and each comes again as it's read.
@immutable
class WorkRows {
  const WorkRows(this.rows, {this.read = true});

  final List<WorkRow> rows;
  final bool read;

  @override
  bool operator ==(Object other) =>
      other is WorkRows && listEquals(other.rows, rows) && other.read == read;

  @override
  int get hashCode => Object.hash(Object.hashAll(rows), read);
}
