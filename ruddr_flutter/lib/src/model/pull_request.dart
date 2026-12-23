import 'package:flutter/foundation.dart';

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
/// still open, its comments, its labels and when it was opened.
@immutable
class PullRequestIssue {
  const PullRequestIssue({
    required this.number,
    required this.title,
    this.open = true,
    this.comments = 0,
    this.labels = const [],
    required this.openedAt,
  });

  final int number;
  final String title;
  final bool open;
  final int comments;
  final List<String> labels;
  final DateTime openedAt;

  @override
  bool operator ==(Object other) =>
      other is PullRequestIssue &&
      other.number == number &&
      other.title == title &&
      other.open == open &&
      other.comments == comments &&
      listEquals(other.labels, labels) &&
      other.openedAt == openedAt;

  @override
  int get hashCode => Object.hash(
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
/// pin, and whether your review of it is pending.
@immutable
class PullRequest {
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
    this.failingCheck,
    required this.openedAt,
    this.pin,
    this.reviewPending = false,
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
  /// them still run, how many failed, and the first that failed, by its
  /// name.
  final int checks;
  final int runningChecks;
  final int failedChecks;
  final String? failingCheck;

  /// When it was opened, which its age counts from.
  final DateTime openedAt;

  /// Its place among its project's pinned PRs, the lowest first; null
  /// while it's not pinned.
  final int? pin;

  /// Whether your review of it is pending, not yet submitted.
  final bool reviewPending;

  /// Whether it's your move: as the server tells it, but never a draft's
  /// until it's marked ready (github.md, *Whose move*), as its fold says.
  bool get yourMove => onYou && !draft;

  /// It pinned at [pin], or unpinned with null.
  PullRequest pinned(int? pin) => _with(lane: lane, pin: pin);

  /// It in [lane], as a change of the Collaborators list moves its
  /// author's (the GitHub page's Collaborators, rule 2).
  PullRequest inLane(PullRequestLane lane) => _with(lane: lane, pin: pin);

  PullRequest _with({required PullRequestLane lane, required int? pin}) =>
      PullRequest(
        number: number,
        title: title,
        author: author,
        avatarUrl: avatarUrl,
        byYou: byYou,
        closes: closes,
        lane: lane,
        draft: draft,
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
        failingCheck: failingCheck,
        openedAt: openedAt,
        pin: pin,
        reviewPending: reviewPending,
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
      other.failingCheck == failingCheck &&
      other.openedAt == openedAt &&
      other.pin == pin &&
      other.reviewPending == reviewPending;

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
    failingCheck,
    openedAt,
    pin,
    reviewPending,
  ]);
}

/// A project's open pull requests as the server tells them, in no order,
/// and whether its reading of them ended since the stream opened, so that
/// an empty lane is known to be one, as a project's work is ([read]).
@immutable
class PullRequests {
  const PullRequests(this.rows, {this.read = true});

  final List<PullRequest> rows;
  final bool read;

  @override
  bool operator ==(Object other) =>
      other is PullRequests &&
      listEquals(other.rows, rows) &&
      other.read == read;

  @override
  int get hashCode => Object.hash(Object.hashAll(rows), read);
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
