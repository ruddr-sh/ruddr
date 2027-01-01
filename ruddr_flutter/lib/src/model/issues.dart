import 'package:flutter/foundation.dart';

import 'chat.dart' show ChatId;
import 'github_copy.dart';
import 'pull_request.dart' show PullRequestLane;

// A project's open issues, as its Issues view lists them (github.md,
// *Issues*, *The list*; design page 106, The list): what each row draws, as
// the server reads it from its copy of the repository's issues (S579), and
// your last look at each tab, which tells what's new to you.

/// A tab of a project's Issues view (github-issues/p1 A): Yours, then
/// Collaborators and Community, which hold every open issue between them,
/// split by the PRs' own list.
enum IssueTab {
  /// The issues you opened or are assigned to: never one you only
  /// answered, nor one that mentions you.
  yours('Yours'),
  collaborators('Collaborators'),
  community('Community');

  const IssueTab(this.label);

  /// Its tab's name.
  final String label;
}

/// Who spoke last in an issue, as its row's Last word draws it: their
/// login, their face, when, and whether it's you.
@immutable
class IssueWord {
  const IssueWord({
    required this.login,
    this.avatarUrl = '',
    required this.at,
    this.byYou = false,
  });

  final String login;
  final String avatarUrl;
  final DateTime at;
  final bool byYou;

  @override
  bool operator ==(Object other) =>
      other is IssueWord &&
      other.login == login &&
      other.avatarUrl == avatarUrl &&
      other.at == at &&
      other.byYou == byYou;

  @override
  int get hashCode => Object.hash(login, avatarUrl, at, byYou);
}

/// An open issue of a project's repository, as its row in the Issues view
/// draws it: its title, with its code spans, its number and its author,
/// you for yours, the chat it was started in, the chats at work on it and the
/// PRs that close it, who spoke last, and when somebody other than you last
/// wrote in it.
@immutable
class ProjectIssue {
  const ProjectIssue({
    required this.number,
    required this.title,
    required this.author,
    this.avatarUrl = '',
    this.byYou = false,
    this.yours = false,
    required this.group,
    this.labels = const [],
    required this.openedAt,
    this.lastWord,
    this.othersAt,
    this.chat,
    this.agents,
    this.pulls = const [],
  });

  final int number;

  /// GitHub's title, its Markdown code spans kept.
  final String title;

  /// Its author's login, and the address of their avatar on GitHub.
  final String author;
  final String avatarUrl;

  /// Whether you opened it.
  final bool byYou;

  /// Whether it stands in Yours: opened by you, or assigned to you.
  final bool yours;

  /// Collaborators or Community, by its author, as the PRs' own list
  /// splits their lanes.
  final PullRequestLane group;

  /// Its labels' names, in GitHub's order.
  final List<String> labels;

  final DateTime openedAt;

  /// Its last comment's author and time; null while nobody answered.
  final IssueWord? lastWord;

  /// The latest that somebody other than you wrote in it, its opening by
  /// them or their last comment; null while every word is yours. A label
  /// or an edit never moves it.
  final DateTime? othersAt;

  /// The chat it was started in; null for none.
  final ChatId? chat;

  /// The chats on it, the newest first (S1020; issue-agents/p1 A): the one it
  /// was started in, and each that wrote or reviews an open PR that closes it;
  /// null from a server that knows of the first alone.
  final List<ChatId>? agents;

  /// The open PRs that close it, lowest first.
  final List<int> pulls;

  /// The chats on it as its row draws them, the newest first: [agents], or the
  /// one it was started in where the server knows no other.
  List<ChatId> get onIt => agents ?? [?chat];

  /// Whether one of your chats is on it, as the server says of each.
  bool get withAgents => agents?.isNotEmpty ?? false;

  /// Its place among the list, the latest first, and its row's time: the
  /// latest word by somebody other than you, else its opening, so that your
  /// own words never bring it up (S579's wire).
  DateTime get at => othersAt ?? openedAt;

  /// Whether it stands in [tab].
  bool inTab(IssueTab tab) => switch (tab) {
    IssueTab.yours => yours,
    IssueTab.collaborators => group == PullRequestLane.collaborators,
    IssueTab.community => group == PullRequestLane.community,
  };

  /// Whether it's new to you in a tab your last look at was [look]:
  /// somebody other than you wrote in it since. Before any look, nothing
  /// is.
  bool newSince(DateTime? look) =>
      look != null && othersAt != null && othersAt!.isAfter(look);

  ProjectIssue copyWith({
    String? title,
    bool? yours,
    PullRequestLane? group,
    IssueWord? lastWord,
    DateTime? othersAt,
    Object? chat = _same,
    List<ChatId>? agents,
    List<int>? pulls,
  }) => ProjectIssue(
    number: number,
    title: title ?? this.title,
    author: author,
    avatarUrl: avatarUrl,
    byYou: byYou,
    yours: yours ?? this.yours,
    group: group ?? this.group,
    labels: labels,
    openedAt: openedAt,
    lastWord: lastWord ?? this.lastWord,
    othersAt: othersAt ?? this.othersAt,
    chat: identical(chat, _same) ? this.chat : chat as ChatId?,
    agents: agents ?? this.agents,
    pulls: pulls ?? this.pulls,
  );

  static const _same = Object();

  @override
  bool operator ==(Object other) =>
      other is ProjectIssue &&
      other.number == number &&
      other.title == title &&
      other.author == author &&
      other.avatarUrl == avatarUrl &&
      other.byYou == byYou &&
      other.yours == yours &&
      other.group == group &&
      listEquals(other.labels, labels) &&
      other.openedAt == openedAt &&
      other.lastWord == lastWord &&
      other.othersAt == othersAt &&
      other.chat == chat &&
      listEquals(other.agents, agents) &&
      listEquals(other.pulls, pulls);

  @override
  int get hashCode => Object.hash(
    number,
    title,
    author,
    avatarUrl,
    byYou,
    yours,
    group,
    Object.hashAll(labels),
    openedAt,
    lastWord,
    othersAt,
    chat,
    agents == null ? null : Object.hashAll(agents!),
    Object.hashAll(pulls),
  );
}

/// Your last look at each tab of a project's Issues view, shared by all
/// your devices: the latest [ProjectIssue.othersAt] you were shown there,
/// null before the first.
@immutable
class IssueLooks {
  const IssueLooks({this.yours, this.collaborators, this.community});

  final DateTime? yours;
  final DateTime? collaborators;
  final DateTime? community;

  /// [tab]'s.
  DateTime? of(IssueTab tab) => switch (tab) {
    IssueTab.yours => yours,
    IssueTab.collaborators => collaborators,
    IssueTab.community => community,
  };

  /// It with [tab]'s moved to [at], never back.
  IssueLooks moved(IssueTab tab, DateTime at) {
    final was = of(tab);
    if (was != null && !at.isAfter(was)) return this;
    return IssueLooks(
      yours: tab == IssueTab.yours ? at : yours,
      collaborators: tab == IssueTab.collaborators ? at : collaborators,
      community: tab == IssueTab.community ? at : community,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is IssueLooks &&
      other.yours == yours &&
      other.collaborators == collaborators &&
      other.community == community;

  @override
  int get hashCode => Object.hash(yours, collaborators, community);
}

/// A project's open issues as the server tells them: every row, in no
/// order, your [looks], whether its first read of GitHub ended ([read]),
/// when its copy last matched GitHub ([readAt]), which stands while GitHub
/// can't be reached ([reached] false), and the [repository] they're of,
/// `owner/name`, since a project's moves apart from them, as your pick of
/// its other one does (S673; A493).
@immutable
class ProjectIssues with GitHubCopy {
  const ProjectIssues(
    this.rows, {
    this.looks = const IssueLooks(),
    this.read = true,
    this.readAt,
    this.reached = true,
    this.repository,
  });

  @override
  final List<ProjectIssue> rows;
  final IssueLooks looks;
  @override
  final bool read;
  @override
  final DateTime? readAt;
  @override
  final bool reached;

  /// Null from a server that doesn't say, or a project on none: they are
  /// the project's then, whichever it reads.
  final String? repository;

  /// Whether they are those of a project that reads [gitHub], as its pull
  /// requests' ([PullRequests.areOf]).
  bool areOf(String? gitHub) => repository == null || repository == gitHub;

  @override
  bool operator ==(Object other) =>
      other is ProjectIssues &&
      listEquals(other.rows, rows) &&
      other.looks == looks &&
      other.read == read &&
      other.readAt == readAt &&
      other.reached == reached &&
      other.repository == repository;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(rows),
    looks,
    read,
    readAt,
    reached,
    repository,
  );
}

/// Where Find matched an issue: the first word of yours that its row doesn't
/// show, or [shown] where it shows them all (S1020). A server that looks for
/// your words as one says [number], [title] and [author] for those it shows.
enum IssueFoundIn {
  shown,
  number,
  title,
  author,
  label,

  /// In who answered it, who it's assigned to, a PR that closes it or a chat
  /// on it, which its row doesn't name.
  answered,
  assignee,
  pull,
  chat,
  post,
  comment,
}

/// An issue Find matched in a tab, and where.
@immutable
class IssueFound {
  const IssueFound(
    this.number,
    this.where, {
    this.comment,
    this.login,
    this.pull,
    this.chat,
  });

  final int number;
  final IssueFoundIn where;

  /// The comment it matched in, by GitHub's id; null outside a comment.
  final int? comment;

  /// Who answered it, or it's assigned to, or wrote the comment it matched in;
  /// null for none, and from a server that doesn't say.
  final String? login;

  /// The PR, and the chat, it matched by; null for none. With [IssueFoundIn.shown],
  /// the chat whose name alone holds one of your words, which its row shows where
  /// it has room for that name.
  final int? pull;
  final ChatId? chat;

  @override
  bool operator ==(Object other) =>
      other is IssueFound &&
      other.number == number &&
      other.where == where &&
      other.comment == comment &&
      other.login == login &&
      other.pull == pull &&
      other.chat == chat;

  @override
  int get hashCode => Object.hash(number, where, comment, login, pull, chat);
}

/// What Find matched in a tab, the latest first, and [elsewhere], the numbers
/// of the issues it matched that aren't in that tab: none from a server that
/// looks through the tab alone.
@immutable
class IssuesFound {
  const IssuesFound(this.found, {this.elsewhere = const {}});

  static const none = IssuesFound([]);

  final List<IssueFound> found;
  final Set<int> elsewhere;

  @override
  bool operator ==(Object other) =>
      other is IssuesFound &&
      listEquals(other.found, found) &&
      setEquals(other.elsewhere, elsewhere);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(found), Object.hashAllUnordered(elsewhere));
}
