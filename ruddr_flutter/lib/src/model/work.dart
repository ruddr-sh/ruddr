import 'package:flutter/foundation.dart';
import 'package:ruddr_client/standing.dart' show workWaitsOnYou;

import 'chat.dart';
import 'chat_on.dart';
import 'page.dart';
import 'pull_standing.dart' show ReviewPull;
import 'review.dart';
import 'state.dart' show UnitStatus;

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

  /// An issue a chat is on, in its own Code alone, which the app makes of what
  /// the chat is on (A800): no server sends one.
  issue,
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

/// An issue that a pull request closes, as it hangs from the pull request's row
/// (review.md, *The issue a pull request closes hangs from its row*): its
/// [number], its [title] and whether it's [open], each null while nobody has read
/// it; and its [repository], as `owner/name`, where that's another than its pull
/// request's, null for its own.
@immutable
class WorkIssue {
  const WorkIssue({
    this.repository,
    required this.number,
    this.title,
    this.open,
  });

  final String? repository;
  final int number;
  final String? title;
  final bool? open;

  /// What names it: `#472`, or `harbor_docs#5` where it's another repository's.
  String get named => issueNamed(number, repository: repository);

  @override
  bool operator ==(Object other) =>
      other is WorkIssue &&
      other.repository == repository &&
      other.number == number &&
      other.title == title &&
      other.open == open;

  @override
  int get hashCode => Object.hash(repository, number, title, open);
}

/// A unit of a team that hangs from the team's row (S1027; review.md, *A team's
/// units hang from its row*): one with something to read.
@immutable
class WorkUnit {
  const WorkUnit({
    required this.name,
    required this.title,
    this.member,
    required this.status,
    this.checks,
    this.waits,
  });

  /// Its name, as `S131`, and its title.
  final String name;
  final String title;

  /// The member who builds it; null for one whose chat is gone.
  final ChatId? member;

  final UnitStatus status;

  /// How many checks GitHub runs on it, and how many still run, while they do;
  /// null once they ended, and for a check on your computer, which has no count.
  final PullChecks? checks;

  /// Why it waits on you; null for one that doesn't.
  final WorkWaits? waits;

  @override
  bool operator ==(Object other) =>
      other is WorkUnit &&
      other.name == name &&
      other.title == title &&
      other.member == member &&
      other.status == status &&
      other.checks == checks &&
      other.waits == waits;

  @override
  int get hashCode => Object.hash(name, title, member, status, checks, waits);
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
    this.closes,
    this.member,
    this.unitRows = const [],
    this.moreUnits = 0,
    this.pullOn,
    this.issueOn,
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
  /// repository, as `owner/name`, and head branch.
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

  /// The issues its pull request closes (S1027), in the order it names them, one
  /// nobody has read yet left out; none for a row of no PR; and null from a
  /// server before S1027 alone, whose rows lead as they did then ([ledByMark]).
  final List<WorkIssue>? closes;

  /// The member of the team whose pull request it is, in its coordinator's chat;
  /// null for the chat's own.
  final ChatId? member;

  /// A team's units with something to read, three at the most, those that wait on
  /// you first; and how many more there are.
  final List<WorkUnit> unitRows;
  final int moreUnits;

  /// The pull request, or the issue, it is of those its chat is on, in that chat's
  /// own Code, where no row the server sends is it ([workOf]); null for both on
  /// every other.
  final ChatPull? pullOn;
  final ChatIssue? issueOn;

  /// What names one of those, as `harbor#484`; null for a row the server sends.
  String? get onGitHub => switch ((pullOn, issueOn)) {
    (ChatPull(:final repository, :final number), _) ||
    (
      null,
      ChatIssue(:final repository, :final number),
    ) => '${_nameOf(repository)}#$number',
    _ => null,
  };

  /// Its pull request's repository, as `owner/name`: its project's, or another
  /// that a chat of the project reviews one of; null for a row of none.
  String? get repository => switch (this) {
    WorkRow(pullOn: ChatPull(:final repository)) => repository,
    WorkRow(kind: WorkKind.pr, folders: [final folder, ...]) => folder.name,
    _ => null,
  };

  /// Whether you linked it, and nothing else has its chat on it: × takes it off.
  bool get linked => pullOn?.linked ?? issueOn?.linked ?? false;

  /// Whether one mark leads it, saying who, how far and what (A800), as its server
  /// tells all that the mark says of it.
  bool get ledByMark => closes != null;

  /// The agent whose it is: the member whose pull request it is, else the first
  /// of its faces.
  ChatId? get by => member ?? faces.firstOrNull;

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
      other.pull == pull &&
      listEquals(other.closes, closes) &&
      other.member == member &&
      listEquals(other.unitRows, unitRows) &&
      other.moreUnits == moreUnits &&
      other.pullOn == pullOn &&
      other.issueOn == issueOn;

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
    Object.hash(
      pull,
      closes == null ? null : Object.hashAll(closes!),
      member,
      Object.hashAll(unitRows),
      moreUnits,
      pullOn,
      issueOn,
    ),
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

/// The rows of chat [chat]'s own Code (review.md, *What a chat is on*): its [rows]
/// of its project's work, then each pull request it's [on] that none of them holds
/// the review of, with no size, and each issue it's [on] that none of its pull
/// requests closes.
List<WorkRow> workOf(ChatId chat, List<WorkRow> rows, ChatOn on) {
  final held = {for (final row in rows) ?row.page};
  return [
    ...rows,
    for (final pull in on.pulls)
      if (!held.contains(pull.page))
        WorkRow(
          key: 'on:${pull.repository}#${pull.number}',
          kind: WorkKind.pr,
          chat: chat,
          page: pull.page,
          faces: [pull.member ?? chat],
          title: pull.title,
          at: pull.endedAt ?? pull.at,
          // Read or not: it stands with those that are open, until it's over.
          group: pull.waitsOnYou
              ? ReviewGroup.waitingOnYou
              : ReviewGroup.reviewed,
          pull: pull.pull,
          closes: [
            for (final issue in pull.issues)
              WorkIssue(
                repository:
                    issue.repository.toLowerCase() ==
                        pull.repository.toLowerCase()
                    ? null
                    : issue.repository,
                number: issue.number,
                title: issue.title,
                open: issue.open,
              ),
          ],
          member: pull.member,
          pullOn: pull,
        ),
    for (final issue in on.issues)
      WorkRow(
        key: 'on:${issue.repository}#${issue.number}',
        kind: WorkKind.issue,
        chat: chat,
        faces: [?issue.onIt],
        title: issue.title,
        at: issue.endedAt ?? issue.at,
        group: ReviewGroup.reviewed,
        closes: const [],
        issueOn: issue,
      ),
  ];
}

/// What names issue [number] beside a pull request that closes it: `#472`, and
/// `harbor_docs#5` where it's of another [repository], given as `owner/name`.
String issueNamed(int number, {required String? repository}) =>
    '${repository == null ? '' : _nameOf(repository)}#$number';

/// The own name of [repository], `owner/name`.
String _nameOf(String repository) => repository.split('/').last;
