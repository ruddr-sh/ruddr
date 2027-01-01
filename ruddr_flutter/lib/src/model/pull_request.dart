import 'package:flutter/foundation.dart';
import 'package:ruddr_client/message_words.dart' show ChatId;

import 'github_copy.dart';
import 'review_checks.dart' show CheckCounts;
import 'chat.dart' show ChatDraft;
import 'pull_standing.dart';
import 'work.dart' show issueNamed;

// A project's open pull requests, as its PRs view lists them in their lanes
// (github.md, *PR lanes and a project's PRs*; the GitHub page's
// Collaborators): what each row draws, as the server reads it from GitHub
// and works out whose move it is (github.md, *Whose move*).

/// The lane of a project's PRs view a pull request stands in (github.md,
/// *Bots follow their association, except dependabot*).
enum PullRequestLane {
  /// Its author is a MEMBER, OWNER or COLLABORATOR, or a login on your
  /// Collaborators list, dependabot among them.
  collaborators('Collaborators'),

  /// Everyone else's, Copilot's among them.
  community('Community');

  const PullRequestLane(this.label);

  /// Its tab's name.
  final String label;
}

/// An issue a pull request closes (Closes #N in its body), as its badge's
/// card shows it (github-prs/p2 B): its number, its title, whether it's
/// still open, its comments, its labels and when it was opened; and its
/// [repository], as `owner/name`, where that's another than its pull
/// request's, null for its own (S1027; A807).
@immutable
class PullRequestIssue {
  const PullRequestIssue({
    this.repository,
    required this.number,
    required this.title,
    this.open = true,
    this.comments = 0,
    this.labels = const [],
    required this.openedAt,
  });

  final String? repository;
  final int number;
  final String title;
  final bool open;
  final int comments;
  final List<String> labels;
  final DateTime openedAt;

  /// What names it: `#4007`, or `harbor_docs#5` where it's another repository's.
  String get named => issueNamed(number, repository: repository);

  @override
  bool operator ==(Object other) =>
      other is PullRequestIssue &&
      other.repository == repository &&
      other.number == number &&
      other.title == title &&
      other.open == open &&
      other.comments == comments &&
      listEquals(other.labels, labels) &&
      other.openedAt == openedAt;

  @override
  int get hashCode => Object.hash(
    repository,
    number,
    title,
    open,
    comments,
    Object.hashAll(labels),
    openedAt,
  );
}

/// An open pull request as its row draws it: its number, title and author,
/// you for yours, the issues it closes, its lane, whether it's a draft or
/// dependabot's, its tag, its review load, its CI, when it was opened, its
/// pin, whether you ignored it, and whether your review of it is pending.
@immutable
class PullRequest implements CheckCounts {
  const PullRequest({
    required this.number,
    required this.title,
    required this.author,
    this.avatarUrl = '',
    this.byYou = false,
    this.closes = const [],
    required this.lane,
    this.draft = false,
    this.dependabot = false,
    required this.move,
    this.onYou = false,
    this.requestedAgain = false,
    required this.lines,
    required this.files,
    this.generatedLines = 0,
    this.uncounted = false,
    this.checks = 0,
    this.runningChecks = 0,
    this.failedChecks = 0,
    this.cancelledChecks = 0,
    this.failingCheck,
    required this.openedAt,
    this.pin,
    this.ignored,
    this.reviewPending = false,
    this.standing,
  });

  final int number;
  final String title;

  /// Its author's login, and the address of their avatar on GitHub.
  final String author;
  final String avatarUrl;

  /// Whether you opened it, which its row says as "you".
  final bool byYou;

  /// The issues its body closes, in the order it names them.
  final List<PullRequestIssue> closes;

  final PullRequestLane lane;
  final bool draft;
  final bool dependabot;

  /// Its tag's words, as *Whose move* says them.
  final String move;

  /// Whether it's your move, as the server tells it.
  final bool onYou;

  /// Whether its tag is Review requested again, which leads your move.
  final bool requestedAgain;

  /// Its review load: the lines and files written by hand, the lines of
  /// generated code apart, and whether GitHub left some uncounted.
  final int lines;
  final int files;
  final int generatedLines;
  final bool uncounted;

  /// How many checks ran or run on its head, none for none, how many of
  /// them still run, how many failed, how many were cancelled, and the first
  /// that failed, else the first cancelled, by its name.
  @override
  final int checks;
  @override
  final int runningChecks;
  @override
  final int failedChecks;
  @override
  final int cancelledChecks;
  @override
  final String? failingCheck;

  /// When it was opened, which its age counts from.
  final DateTime openedAt;

  /// Its place among its project's pinned PRs, the lowest first; null
  /// while it's not pinned.
  final int? pin;

  /// Whether you ignored it (github.md, *Ignore puts aside a PR you don't
  /// follow*): it waits in the fold at its lane's foot, out of its tab's
  /// count, until you bring it back or your review is asked for again. Null
  /// from a server older than Ignore, whose rows offer none (S876).
  final bool? ignored;

  /// Whether your review of it is pending, not yet submitted.
  final bool reviewPending;

  /// How it stands on GitHub, who's in its review and what GitHub lets you do
  /// to it (S1006), which its menu offers; none before the server read it, and
  /// from one older than that, whose rows offer none of it.
  final PullStanding? standing;

  /// Whether it's your move: as the server tells it, but never a draft's
  /// until it's marked ready (github.md, *Whose move*), as its fold says.
  bool get yourMove => onYou && !draft;

  /// It pinned at [pin], or unpinned with null. A pin brings an ignored one
  /// back, as the server does.
  PullRequest pinned(int? pin) => _with(
    lane: lane,
    pin: pin,
    ignored: pin != null && ignored != null ? false : ignored,
  );

  /// It [ignored], which takes its pin away, or brought back.
  PullRequest ignoring(bool ignored) =>
      _with(lane: lane, pin: ignored ? null : pin, ignored: ignored);

  /// It in [lane], as a change of the Collaborators list moves its
  /// author's (the GitHub page's Collaborators, rule 2).
  PullRequest inLane(PullRequestLane lane) =>
      _with(lane: lane, pin: pin, ignored: ignored);

  /// It standing on GitHub as [standing] says, a draft or not with it.
  PullRequest standingAs(PullStanding standing) => _with(
    lane: lane,
    pin: pin,
    ignored: ignored,
    draft: standing.state == PullState.draft,
    standing: standing,
  );

  PullRequest _with({
    required PullRequestLane lane,
    required int? pin,
    required bool? ignored,
    bool? draft,
    PullStanding? standing,
  }) => PullRequest(
    number: number,
    title: title,
    author: author,
    avatarUrl: avatarUrl,
    byYou: byYou,
    closes: closes,
    lane: lane,
    draft: draft ?? this.draft,
    dependabot: dependabot,
    move: move,
    onYou: onYou,
    requestedAgain: requestedAgain,
    lines: lines,
    files: files,
    generatedLines: generatedLines,
    uncounted: uncounted,
    checks: checks,
    runningChecks: runningChecks,
    failedChecks: failedChecks,
    cancelledChecks: cancelledChecks,
    failingCheck: failingCheck,
    openedAt: openedAt,
    pin: pin,
    ignored: ignored,
    reviewPending: reviewPending,
    standing: standing ?? this.standing,
  );

  @override
  bool operator ==(Object other) =>
      other is PullRequest &&
      other.number == number &&
      other.title == title &&
      other.author == author &&
      other.avatarUrl == avatarUrl &&
      other.byYou == byYou &&
      listEquals(other.closes, closes) &&
      other.lane == lane &&
      other.draft == draft &&
      other.dependabot == dependabot &&
      other.move == move &&
      other.onYou == onYou &&
      other.requestedAgain == requestedAgain &&
      other.lines == lines &&
      other.files == files &&
      other.generatedLines == generatedLines &&
      other.uncounted == uncounted &&
      other.checks == checks &&
      other.runningChecks == runningChecks &&
      other.failedChecks == failedChecks &&
      other.cancelledChecks == cancelledChecks &&
      other.failingCheck == failingCheck &&
      other.openedAt == openedAt &&
      other.pin == pin &&
      other.ignored == ignored &&
      other.reviewPending == reviewPending &&
      other.standing == standing;

  @override
  int get hashCode => Object.hashAll([
    number,
    title,
    author,
    avatarUrl,
    byYou,
    Object.hashAll(closes),
    lane,
    draft,
    dependabot,
    move,
    onYou,
    requestedAgain,
    lines,
    files,
    generatedLines,
    uncounted,
    checks,
    runningChecks,
    failedChecks,
    cancelledChecks,
    failingCheck,
    openedAt,
    pin,
    ignored,
    reviewPending,
    standing,
  ]);
}

/// A project's open pull requests as the server tells them, in no order,
/// and whether its reading of them ended since the stream opened, so that
/// an empty lane is known to be one, as a project's work is ([read]); and
/// the [repository] they were read from, `owner/name`, since a project's
/// moves apart from them, as your pick of its other one does (S673); and
/// when the server's copy of them last matched GitHub ([readAt]), which
/// stands while GitHub can't be reached ([reached] false; S672); and whether
/// the server told them all again ([relisted]).
@immutable
class PullRequests with GitHubCopy {
  const PullRequests(
    this.rows, {
    this.read = true,
    this.repository,
    this.readAt,
    this.reached = true,
    this.relisted = false,
  });

  @override
  final List<PullRequest> rows;
  @override
  final bool read;
  @override
  final DateTime? readAt;
  @override
  final bool reached;

  /// Null from a server that doesn't say, or a project on none: they are
  /// the project's then, whichever it reads.
  final String? repository;

  /// Whether the server told them all as they are, as it does when its watch
  /// opens and once it's reached again after a dropped connection, rather
  /// than telling one change: what it tells then has the last word on what
  /// you pressed and it answered meanwhile (A663). It says how they came,
  /// not what they are, so [==] leaves it out.
  final bool relisted;

  /// Whether they are those of a project that reads [gitHub].
  bool areOf(String? gitHub) => repository == null || repository == gitHub;

  /// Them with their rows as [rows] has them, as what you press on one makes
  /// them until the server tells it.
  PullRequests withRows(List<PullRequest> rows) => PullRequests(
    rows,
    read: read,
    repository: repository,
    readAt: readAt,
    reached: reached,
    relisted: relisted,
  );

  @override
  bool operator ==(Object other) =>
      other is PullRequests &&
      listEquals(other.rows, rows) &&
      other.read == read &&
      other.repository == repository &&
      other.readAt == readAt &&
      other.reached == reached;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(rows), read, repository, readAt, reached);
}

/// Where a login stands on a project's Collaborators list (the GitHub
/// page's Collaborators, rules 1 and 2; design page 98's sheet).
enum CollaboratorPlace {
  /// GitHub's author association lists it, MEMBER, OWNER or COLLABORATOR,
  /// with open pull requests: under From GitHub, its pull requests in
  /// Collaborators until its ✕ takes it off the list and them to
  /// Community, which is everyone the list doesn't hold (page 98's n10).
  fromGitHub,

  /// A login you added, under Added by you, dependabot from the start and a
  /// member you removed once you add it back: its pull requests in
  /// Collaborators until its ✕ sends them back.
  added,
}

/// A login on a project's Collaborators list, whose pull requests go to its
/// Collaborators lane: its login, its avatar's address, whether it's yours,
/// and where it stands on the list. How many pull requests it has open is
/// the PRs view's to count.
@immutable
class Collaborator {
  const Collaborator({
    required this.login,
    this.avatarUrl = '',
    this.you = false,
    required this.place,
  });

  final String login;
  final String avatarUrl;

  /// Whether it's yours, which its row says after its login as "you".
  final bool you;

  final CollaboratorPlace place;

  @override
  bool operator ==(Object other) =>
      other is Collaborator &&
      other.login == login &&
      other.avatarUrl == avatarUrl &&
      other.you == you &&
      other.place == place;

  @override
  int get hashCode => Object.hash(login, avatarUrl, you, place);
}

/// Whether [yours], your login on GitHub, none while it isn't known, is
/// [who], as GitHub matches logins, whatever their case.
bool sameLogin(String? yours, String who) =>
    yours?.toLowerCase() == who.toLowerCase();

/// An issue's opening post or one of its comments, as its glance draws it
/// in a thread of the app's (github-prs/p4 A; design page 98's `.gl-msg`):
/// GitHub's id for it, who wrote it, their face, how they stand in the
/// repository, when, and its words.
@immutable
class IssueComment {
  const IssueComment({
    required this.id,
    required this.login,
    this.avatarUrl = '',
    this.association = 'NONE',
    required this.at,
    required this.body,
  });

  final int id;
  final String login;
  final String avatarUrl;

  /// Their `author_association`, as GitHub gives it, as `MEMBER`.
  final String association;

  final DateTime at;

  /// Its words, GitHub's Markdown.
  final String body;

  /// Its author's standing as the glance tags it after the login, GitHub's
  /// word in lower case: member, owner or collaborator; none for anyone
  /// else (A397's answer).
  String? get tag => switch (association) {
    'MEMBER' || 'OWNER' || 'COLLABORATOR' => association.toLowerCase(),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is IssueComment &&
      other.id == id &&
      other.login == login &&
      other.avatarUrl == avatarUrl &&
      other.association == association &&
      other.at == at &&
      other.body == body;

  @override
  int get hashCode => Object.hash(id, login, avatarUrl, association, at, body);
}

/// Your reply to an issue, written in its box and kept as its one draft
/// until Post sends it (github-prs/p4 A): its words, when they were last
/// written, and the chat whose agent wrote them last, [byChat], which its
/// card says drafted it (S591; github.md, *An issue, opened*: "drafted by
/// its agent, with its face"); none for yours, written or changed last by
/// you.
@immutable
class IssueReply {
  const IssueReply({required this.words, required this.at, this.byChat});

  final String words;
  final DateTime at;
  final ChatId? byChat;

  @override
  bool operator ==(Object other) =>
      other is IssueReply &&
      other.words == words &&
      other.at == at &&
      other.byChat == byChat;

  @override
  int get hashCode => Object.hash(words, at, byChat);
}

/// The path of your note on the whole of an issue opened in Ruddr, the
/// box's Note (S591), its element too: it's on none of its words.
const issueNotePath = 'issue';

/// The path of a note on the words of an issue's opening post (S591), its
/// element too.
const issuePostPath = 'post';

/// The path of a note on the words of an issue's comment, by its GitHub
/// [id] (S591), its element too, as `comment-701`.
String issueCommentPath(int id) => 'comment-$id';

/// The comment of an issue that a note's [path] is on, by its GitHub id;
/// null for its post's, the whole issue's, or any other.
int? issueCommentOf(String path) => path.startsWith('comment-')
    ? int.tryParse(path.substring('comment-'.length))
    : null;

/// An issue of a project's repository, as its glance and the issue opened
/// show it (github-prs/p4 A; design page 98's `.glance`; S591): its number,
/// its title, whether it's open, its labels, its address on GitHub, its
/// opening post and its comments, oldest first, your reply waiting for
/// Post, and your login on GitHub, whose face that reply draws; the chat
/// whose agent answers your notes on it, [chat], none while none does; and
/// your place in it, on all your devices: the post or comment you saw
/// last, [seenUpTo], by its GitHub id, and when it was written, [seenAt],
/// both none before you first opened it; and since when it stands while
/// GitHub is out of reach, [outOfReachSince].
@immutable
class IssueGlance {
  const IssueGlance({
    required this.number,
    required this.title,
    this.open = true,
    this.labels = const [],
    required this.url,
    required this.post,
    this.comments = const [],
    this.reply,
    required this.login,
    this.chat,
    this.seenUpTo,
    this.draft,
    this.draftNote,
    this.seenAt,
    this.outOfReachSince,
  });

  final int number;
  final String title;
  final bool open;
  final List<String> labels;
  final String url;
  final IssueComment post;
  final List<IssueComment> comments;
  final IssueReply? reply;
  final String login;

  /// Whether [who], a login on GitHub, is you ([login]).
  bool isYou(String who) => sameLogin(login, who);

  final ChatId? chat;
  final int? seenUpTo;
  final DateTime? seenAt;

  /// What you wrote in its box and didn't post or send, as the server
  /// keeps it for every device (S591; github.md, *An issue, opened*): one
  /// text for Note and Comment, numbered as a chat's draft is; none for
  /// none yet.
  final ChatDraft? draft;

  /// Whether [draft] was written on the box's Note (S591): the box opens on
  /// Note whenever it's true, so that words meant for your agent never come
  /// up on another device ready to post on GitHub; null before S591, or
  /// with no draft.
  final bool? draftNote;

  /// Since when it stands while GitHub is out of reach, as its list says it
  /// ([GitHubCopy.outOfReachSince]; L756); null while it's reached, and from
  /// a server before S986.
  final DateTime? outOfReachSince;

  /// Its post, then its comments, oldest first, as it reads.
  List<IssueComment> get said => [post, ...comments];

  /// The path, and the element, of a note on [said]'s words (S591): the
  /// post's, else its comment's.
  String notePathOf(IssueComment said) =>
      said.id == post.id ? issuePostPath : issueCommentPath(said.id);

  /// What a note's [path] is on: its post, or the comment it names; null
  /// for the whole issue's, or a comment gone from it.
  IssueComment? saidAt(String path) => path == issuePostPath
      ? post
      : comments.where((each) => each.id == issueCommentOf(path)).firstOrNull;

  /// The first of what it says that's new to you, by your place: none the
  /// first time, when it opens at its top, nor when you've seen it all.
  /// Once the one you saw last is gone from GitHub, the first written
  /// after it (S591's wire).
  IssueComment? get firstNew {
    final upTo = seenUpTo;
    if (upTo == null) return null;
    final said = this.said;
    final at = said.indexWhere((each) => each.id == upTo);
    if (at >= 0) return at + 1 < said.length ? said[at + 1] : null;
    final seenAt = this.seenAt;
    if (seenAt == null) return null;
    return said.where((each) => each.at.isAfter(seenAt)).firstOrNull;
  }

  /// It as it stands with [reply] as your reply waiting for Post, or none.
  IssueGlance replied(IssueReply? reply) => _with(reply: () => reply);

  /// It as it stands once [comment] came, after its comments, and your
  /// reply went, as Post leaves it.
  IssueGlance commented(IssueComment comment) =>
      _with(comments: [...comments, comment], reply: () => null);

  /// It as it stands with [chat] answering your notes on it.
  IssueGlance answeredBy(ChatId? chat) => _with(chat: () => chat);

  /// It as it stands with [draft] in its box, written on its Note's side
  /// when [note].
  IssueGlance drafted(ChatDraft draft, {bool note = false}) =>
      _with(draft: () => draft, draftNote: () => note);

  /// It as it stands with your place at [comment], one of what it says.
  IssueGlance seenTo(IssueComment comment) =>
      _with(seenUpTo: () => comment.id, seenAt: () => comment.at);

  /// It as it stands with GitHub out of reach [since] then, or reached for
  /// null.
  IssueGlance standing(DateTime? since) => _with(outOfReachSince: () => since);

  IssueGlance _with({
    List<IssueComment>? comments,
    IssueReply? Function()? reply,
    ChatId? Function()? chat,
    int? Function()? seenUpTo,
    DateTime? Function()? seenAt,
    ChatDraft? Function()? draft,
    bool? Function()? draftNote,
    DateTime? Function()? outOfReachSince,
  }) => IssueGlance(
    number: number,
    title: title,
    open: open,
    labels: labels,
    url: url,
    post: post,
    comments: comments ?? this.comments,
    reply: reply == null ? this.reply : reply(),
    login: login,
    chat: chat == null ? this.chat : chat(),
    seenUpTo: seenUpTo == null ? this.seenUpTo : seenUpTo(),
    seenAt: seenAt == null ? this.seenAt : seenAt(),
    draft: draft == null ? this.draft : draft(),
    draftNote: draftNote == null ? this.draftNote : draftNote(),
    outOfReachSince: outOfReachSince == null
        ? this.outOfReachSince
        : outOfReachSince(),
  );

  @override
  bool operator ==(Object other) =>
      other is IssueGlance &&
      other.number == number &&
      other.title == title &&
      other.open == open &&
      listEquals(other.labels, labels) &&
      other.url == url &&
      other.post == post &&
      listEquals(other.comments, comments) &&
      other.reply == reply &&
      other.login == login &&
      other.chat == chat &&
      other.seenUpTo == seenUpTo &&
      other.seenAt == seenAt &&
      other.draft?.text == draft?.text &&
      other.draft?.version == draft?.version &&
      other.draftNote == draftNote &&
      other.outOfReachSince == outOfReachSince;

  @override
  int get hashCode => Object.hash(
    number,
    title,
    open,
    Object.hashAll(labels),
    url,
    post,
    Object.hashAll(comments),
    reply,
    login,
    chat,
    seenUpTo,
    seenAt,
    draft?.text,
    draft?.version,
    draftNote,
    outOfReachSince,
  );
}

/// Post's sheet for your reply to an issue (github.md, *Post shows what
/// leaves*), as the server reads it again as the sheet opens: who it's
/// sent as, to which repository, whom GitHub notifies, and the words it
/// sends.
@immutable
class IssuePostSheet {
  const IssuePostSheet({
    required this.login,
    required this.repository,
    this.notifies = const [],
    required this.words,
  });

  final String login;
  final String repository;
  final List<String> notifies;
  final String words;

  @override
  bool operator ==(Object other) =>
      other is IssuePostSheet &&
      other.login == login &&
      other.repository == repository &&
      listEquals(other.notifies, notifies) &&
      other.words == words;

  @override
  int get hashCode =>
      Object.hash(login, repository, Object.hashAll(notifies), words);
}

/// PR [number]'s page on GitHub, of the repository [repository] names as
/// `owner/name`.
Uri pullOnGitHub(String repository, int number) =>
    Uri.https('github.com', '/$repository/pull/$number');
