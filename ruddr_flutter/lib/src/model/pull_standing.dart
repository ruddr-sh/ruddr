import 'package:flutter/foundation.dart';

import 'page.dart' show PageId;
import 'project.dart' show ProjectId;
import 'pull_request.dart' show sameLogin;
import 'review_checks.dart' show PullChecks;
import 'review_github.dart' show ReviewTalkState;

// How a pull request stands on GitHub, who's in its review, and what you can
// do to it there (A787; review.md, *A pull request's own actions stand where
// each shows*; design page 156): the same in its review and on its row in its
// project's list.

/// How a pull request stands on GitHub, as the chip after its title says it.
enum PullState {
  open('Open'),
  draft('Draft'),
  merged('Merged'),

  /// Closed, not merged.
  closed('Closed');

  const PullState(this.label);

  final String label;

  /// Whether it's done with, merged or closed.
  bool get over => this == merged || this == closed;
}

/// What you do to a pull request on GitHub, by your click.
enum PullAct {
  /// Its draft marked ready for review.
  ready,

  /// Turned back into a draft.
  draft,

  /// Closed, with a word as your comment first, where you wrote one.
  close,

  /// Opened again, once closed.
  reopen,

  /// A review asked of someone, or an ask taken back.
  ask,
}

/// How a pull request stands on GitHub: its [state]; what GitHub lets you do
/// to it as it stands, [may], and nothing else is offered; its [reviewers], in
/// the order each came into it; and your [login] there, which all of it goes
/// as, null where GitHub hasn't told it.
@immutable
class PullStanding {
  const PullStanding({
    required this.state,
    this.may = const {},
    this.reviewers = const [],
    this.login,
  });

  final PullState state;
  final Set<PullAct> may;
  final List<PullReviewer> reviewers;
  final String? login;

  /// Whether its state can be changed from its chip: by anything but an ask,
  /// which its reviewers have.
  bool get moves => may.any((act) => act != PullAct.ask);

  /// It as [act] makes it, before GitHub says what it lets you do to it then:
  /// what turns it back, which GitHub lets whoever did it do.
  PullStanding after(PullAct act) => switch (act) {
    PullAct.ready => _as(PullState.open, {PullAct.draft, PullAct.close}),
    PullAct.draft => _as(PullState.draft, {PullAct.ready, PullAct.close}),
    PullAct.reopen => _as(PullState.open, {PullAct.draft, PullAct.close}),
    PullAct.close => _as(PullState.closed, {PullAct.reopen}, asks: false),
    PullAct.ask => this,
  };

  /// Whether it stands as [act] leaves it on GitHub: one you open again is the
  /// draft it was, where it was one, which it doesn't say while it's closed.
  bool standsBy(PullAct act) => switch (act) {
    PullAct.reopen => !state.over,
    PullAct.ready ||
    PullAct.draft ||
    PullAct.close => state == after(act).state,
    PullAct.ask => true,
  };

  PullStanding _as(PullState state, Set<PullAct> turns, {bool asks = true}) =>
      PullStanding(
        state: state,
        may: {...turns, if (asks && may.contains(PullAct.ask)) PullAct.ask},
        reviewers: reviewers,
        login: login,
      );

  /// It with nobody asked by [name] any more, a team's or a person's: one who
  /// never said a word in it leaves it.
  PullStanding withoutAsk(String name, {required bool team}) => PullStanding(
    state: state,
    may: may,
    reviewers: List.unmodifiable([
      for (final each in reviewers)
        if (!each.isCalled(name, team: team))
          each
        else if (each.said != null)
          each._unasked(),
    ]),
    login: login,
  );

  @override
  bool operator ==(Object other) =>
      other is PullStanding &&
      other.state == state &&
      setEquals(other.may, may) &&
      listEquals(other.reviewers, reviewers) &&
      other.login == login;

  @override
  int get hashCode => Object.hash(
    state,
    Object.hashAllUnordered(may),
    Object.hashAll(reviewers),
    login,
  );
}

/// A review's pull request as the review's card in its chat and its row in Work
/// say it (review-card/p1 A; S1022): its [state]; its last commit's [checks],
/// null while they aren't known, as after a push; and whose [move] it is, in the
/// words of *Pull requests*, null while that isn't. Once it's merged or closed,
/// its state alone.
@immutable
class ReviewPull {
  const ReviewPull({
    required this.state,
    this.checks,
    this.move,
    this.yourMove = false,
    this.approved = false,
  });

  final PullState state;
  final PullChecks? checks;
  final String? move;

  /// Whether the move is yours, and whether what [move] says is that it's
  /// approved.
  final bool yourMove;
  final bool approved;

  @override
  bool operator ==(Object other) =>
      other is ReviewPull &&
      other.state == state &&
      other.checks == checks &&
      other.move == move &&
      other.yourMove == yourMove &&
      other.approved == approved;

  @override
  int get hashCode => Object.hash(state, checks, move, yourMove, approved);
}

/// Someone in a pull request's review: a person, a bot or a team, by its
/// GitHub login or slug, [name], and its face; whether its review is [asked]
/// for now, and since when, which stands over whatever it [said] before; and
/// what it last said, and when.
@immutable
class PullReviewer {
  const PullReviewer({
    required this.name,
    this.team = false,
    this.avatarUrl,
    this.asked = false,
    this.askedAt,
    this.said,
    this.saidAt,
  });

  final String name;
  final bool team;
  final String? avatarUrl;
  final bool asked;
  final DateTime? askedAt;
  final ReviewTalkState? said;
  final DateTime? saidAt;

  /// Whether it's the [team], or the person, that [name] names.
  bool isCalled(String name, {required bool team}) =>
      this.team == team && sameLogin(this.name, name);

  PullReviewer _unasked() => PullReviewer(
    name: name,
    team: team,
    avatarUrl: avatarUrl,
    said: said,
    saidAt: saidAt,
  );

  @override
  bool operator ==(Object other) =>
      other is PullReviewer &&
      other.name == name &&
      other.team == team &&
      other.avatarUrl == avatarUrl &&
      other.asked == asked &&
      other.askedAt == askedAt &&
      other.said == said &&
      other.saidAt == saidAt;

  @override
  int get hashCode =>
      Object.hash(name, team, avatarUrl, asked, askedAt, said, saidAt);
}

/// Someone whose review of a pull request you can ask for: by its GitHub login
/// or its team's slug, [name], what it's [called], its face, and why GitHub
/// suggests it, if it does.
@immutable
class PullPerson {
  const PullPerson({
    required this.name,
    this.team = false,
    this.called,
    this.avatarUrl,
    this.changedFiles = false,
    this.commented = false,
  });

  final String name;
  final bool team;
  final String? called;
  final String? avatarUrl;

  /// Whether it changed these files before, or commented on them.
  final bool changedFiles;
  final bool commented;

  @override
  bool operator ==(Object other) =>
      other is PullPerson &&
      other.name == name &&
      other.team == team &&
      other.called == called &&
      other.avatarUrl == avatarUrl &&
      other.changedFiles == changedFiles &&
      other.commented == commented;

  @override
  int get hashCode =>
      Object.hash(name, team, called, avatarUrl, changedFiles, commented);
}

/// Which pull request a click is on: a review's, by its page; or one of a
/// project's list, by its project and its number.
@immutable
sealed class PullPlace {
  const PullPlace();
}

final class PullOfReview extends PullPlace {
  const PullOfReview(this.page);

  final PageId page;

  @override
  bool operator ==(Object other) => other is PullOfReview && other.page == page;

  @override
  int get hashCode => page.hashCode;
}

final class PullOfProject extends PullPlace {
  const PullOfProject(this.project, this.number);

  final ProjectId project;
  final int number;

  @override
  bool operator ==(Object other) =>
      other is PullOfProject &&
      other.project == project &&
      other.number == number;

  @override
  int get hashCode => Object.hash(project, number);
}
