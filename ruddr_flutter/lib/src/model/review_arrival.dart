import 'package:flutter/foundation.dart';

import 'pull_request.dart' show PullRequestIssue;
import 'pull_standing.dart';
import 'review_checks.dart';
import 'review_github.dart';

// How a review comes, part by part (S875; github.md, *It shows each part as
// it comes*): what its server says of it before its files are in, and of the
// packages it prepares behind them.

/// What of a review's code its server brings in now.
enum ReviewComingStep {
  /// Git fetches a PR's head and its base branch.
  fetch,

  /// Git reads its files, its commits and its changes.
  files,

  /// The folder its languages read its head in is made, and the packages of
  /// its files prepared there: what its code's cards and definitions read.
  packages,

  /// All of it is there.
  ready,
}

/// How far a review's code came, as its server last told it.
@immutable
class ReviewComing {
  const ReviewComing(
    this.step, {
    this.received,
    this.objects,
    this.prepared,
    this.packages,
    this.failed = const [],
    this.whyFailed = const {},
    this.whyNoFolder,
    this.waitsFor,
  });

  final ReviewComingStep step;

  /// A fetch's: how many objects git received, of how many; null before git
  /// counts them.
  final int? received;
  final int? objects;

  /// How many of its packages were prepared, those that couldn't be too, of
  /// how many; null before they're known.
  final int? prepared;
  final int? packages;

  /// The packages that couldn't be prepared, by their folders' paths from the
  /// repository's top, empty for one at the top itself.
  final List<String> failed;

  /// Why each of [failed] couldn't be, by the path it has there, in one line;
  /// empty from a server before it told why, which can't try them again
  /// either (L725).
  final Map<String, String> whyFailed;

  /// Why the folder its languages read couldn't be made, in one line; null for
  /// one that was, and from a server before it told (S933).
  final String? whyNoFolder;

  /// Whose code it is, by their name on GitHub, while nothing of it runs until
  /// you say so (S961): its packages aren't prepared, and its names have no
  /// card and no definition. Null for one that waits for nothing, and from a
  /// server before it.
  final String? waitsFor;

  @override
  bool operator ==(Object other) =>
      other is ReviewComing &&
      other.step == step &&
      other.received == received &&
      other.objects == objects &&
      other.prepared == prepared &&
      other.packages == packages &&
      listEquals(other.failed, failed) &&
      mapEquals(other.whyFailed, whyFailed) &&
      other.whyNoFolder == whyNoFolder &&
      other.waitsFor == waitsFor;

  @override
  int get hashCode => Object.hash(
    step,
    received,
    objects,
    prepared,
    packages,
    Object.hashAll(failed),
    Object.hashAllUnordered(whyFailed.values),
    whyNoFolder,
    waitsFor,
  );
}

/// What came of a review so far, its files or not: how far its code is,
/// [coming], null before its server says, or for a review it brings nothing
/// in for; and, before its files, what GitHub says of a PR, as it comes, and
/// how it stands there, [pullStanding].
@immutable
class ReviewArrival {
  const ReviewArrival({
    this.coming,
    this.github,
    this.checks,
    this.pullStanding,
    this.closes,
  });

  final ReviewComing? coming;
  final ReviewGitHub? github;
  final ReviewChecks? checks;
  final PullStanding? pullStanding;
  final List<PullRequestIssue>? closes;

  @override
  bool operator ==(Object other) =>
      other is ReviewArrival &&
      other.coming == coming &&
      other.github == github &&
      other.checks == checks &&
      other.pullStanding == pullStanding &&
      listEquals(other.closes, closes);

  @override
  int get hashCode => Object.hash(
    coming,
    github,
    checks,
    pullStanding,
    closes == null ? null : Object.hashAll(closes!),
  );
}
