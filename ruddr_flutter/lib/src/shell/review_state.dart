import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/page.dart';
import '../model/review.dart';

// What the window keeps of a review (S115; review.md, *Round 2: Ruddr's
// own*): the review as the server streams it, where you stand in it, and
// what its code shows from there.

/// Review [page] as its page draws it, while something shows it. A review
/// the server refuses fails it, and it stays failed.
final reviewProvider = StreamProvider.autoDispose.family<Review, PageId>(
  (ref, page) => ref.watch(backendProvider).watchReview(page),
  retry: (_, _) => null,
);

/// The list's keys (review.md, *Its list*): its files, or its commits.
/// Chains wait (the owner, 2026-11-15).
enum ReviewKey {
  files('Files'),
  commits('Commits');

  const ReviewKey(this.label);

  final String label;
}

/// What a review's code shows: a file's changes, a commit's changes alone,
/// or the changes since your review, each a lens but the file.
@immutable
sealed class ReviewShows {
  const ReviewShows();
}

/// A file's changes, at its [path].
final class ReviewFileShows extends ReviewShows {
  const ReviewFileShows(this.path);

  final String path;

  @override
  bool operator ==(Object other) =>
      other is ReviewFileShows && other.path == path;

  @override
  int get hashCode => Object.hash(ReviewFileShows, path);
}

/// Commit [sha]'s changes alone, from the Commits key or its line in the
/// chat: a lens, its lines alone bright.
final class ReviewCommitShows extends ReviewShows {
  const ReviewCommitShows(this.sha);

  final String sha;

  @override
  bool operator ==(Object other) =>
      other is ReviewCommitShows && other.sha == sha;

  @override
  int get hashCode => Object.hash(ReviewCommitShows, sha);
}

/// Since your review, on the bar: the changes of the commits since you
/// last looked, their lines alone bright.
final class ReviewSinceShows extends ReviewShows {
  const ReviewSinceShows();

  @override
  bool operator ==(Object other) => other is ReviewSinceShows;

  @override
  int get hashCode => (ReviewSinceShows).hashCode;
}

/// Where you stand in a review: the list's key, what the code shows, null
/// for nothing picked yet (docked, the list alone), what Since your review
/// took the place of, the change in front of you, and how many times you
/// went to one, each going there again.
@immutable
class ReviewPlace {
  const ReviewPlace({
    this.key = ReviewKey.files,
    this.shows,
    this.before,
    this.at,
    this.goes = 0,
  });

  final ReviewKey key;
  final ReviewShows? shows;
  final ReviewShows? before;
  final String? at;
  final int goes;

  ReviewPlace _with({
    ReviewKey? key,
    required ReviewShows? shows,
    ReviewShows? before,
    String? at,
    bool goes = false,
  }) => ReviewPlace(
    key: key ?? this.key,
    shows: shows,
    before: before,
    at: at,
    goes: goes ? this.goes + 1 : this.goes,
  );

  @override
  bool operator ==(Object other) =>
      other is ReviewPlace &&
      other.key == key &&
      other.shows == shows &&
      other.before == before &&
      other.at == at &&
      other.goes == goes;

  @override
  int get hashCode => Object.hash(key, shows, before, at, goes);
}

/// Where you stand in review [page], kept while the window runs.
final reviewPlaceProvider =
    NotifierProvider.family<ReviewPlaceNotifier, ReviewPlace, PageId>(
      ReviewPlaceNotifier.new,
    );

class ReviewPlaceNotifier extends Notifier<ReviewPlace> {
  ReviewPlaceNotifier(this.page);

  final PageId page;

  @override
  ReviewPlace build() => const ReviewPlace();

  /// Turns the list to [key], what the code shows staying.
  void pick(ReviewKey key) => state = ReviewPlace(
    key: key,
    shows: state.shows,
    before: state.before,
    at: state.at,
    goes: state.goes,
  );

  /// Shows the file at [path], from its start.
  void showFile(String path) =>
      state = state._with(shows: ReviewFileShows(path), goes: true);

  /// Shows commit [sha]'s changes alone, the list on its commits.
  void showCommit(String sha) => state = state._with(
    key: ReviewKey.commits,
    shows: ReviewCommitShows(sha),
    goes: true,
  );

  /// Since your review: makes the changes since your review the lens, or,
  /// on it, turns it off, back to what it took the place of.
  void since() => state = state.shows is ReviewSinceShows
      ? state._with(shows: state.before, goes: true)
      : state._with(
          shows: const ReviewSinceShows(),
          before: state.shows,
          goes: true,
        );

  /// Goes up a level: from Since your review back to what it took the place
  /// of, else to the list alone.
  void back() => state = state.shows is ReviewSinceShows
      ? state._with(shows: state.before, goes: true)
      : state._with(shows: null);

  /// Puts change [change] in front of you, the code going to it.
  void go(String change) => state = state._with(
    shows: state.shows,
    before: state.before,
    at: change,
    goes: true,
  );

  /// Puts change [change] in front of you where the code is, as a click on
  /// it does.
  void stand(String change) {
    if (state.at == change) return;
    state = state._with(shows: state.shows, before: state.before, at: change);
  }
}

/// What review [review]'s code shows from [place]: what you picked, else,
/// [whole] as given the window, the first file of the list, as its groups
/// order them; null for nothing, docked with nothing picked.
ReviewShows? shownOf(Review review, ReviewPlace place, {required bool whole}) {
  if (place.shows case final shows?) return shows;
  if (!whole) return null;
  return switch (filesInListOrder(review).firstOrNull) {
    final file? => ReviewFileShows(file.path),
    null => null,
  };
}

/// [review]'s files in its list's order: Waiting on you, To review, then
/// Reviewed, each in the review's order.
List<ReviewFile> filesInListOrder(Review review) {
  final groups = {for (final row in review.state.files) row.key: row.group};
  return [
    for (final group in ReviewGroup.values)
      for (final file in review.files)
        if ((groups[file.path] ?? ReviewGroup.toReview) == group) file,
  ];
}

/// A file's part of what the code shows: its changes there, each whole.
@immutable
class ReviewSection {
  const ReviewSection(this.file, this.changes);

  final ReviewFile file;
  final List<ReviewChange> changes;
}

/// What [review]'s code shows for [shows], by file in the review's order:
/// a file's every change; a commit's, the changes it wrote lines in; Since
/// your review's, those of the commits since.
List<ReviewSection> sectionsOf(Review review, ReviewShows shows) {
  bool Function(ReviewChange) takes;
  switch (shows) {
    case ReviewFileShows(:final path):
      return switch (review.fileAt(path)) {
        final file? => [ReviewSection(file, file.changes)],
        null => const [],
      };
    case ReviewCommitShows(:final sha):
      final changes = {...?review.commitOf(sha)?.changes};
      takes = (change) => changes.contains(change.id);
    case ReviewSinceShows():
      final since = {...review.state.since};
      takes = (change) => change.commits.any(since.contains);
  }
  return [
    for (final file in review.files)
      if ([
            for (final change in file.changes)
              if (takes(change)) change,
          ]
          case final changes when changes.isNotEmpty)
        ReviewSection(file, changes),
  ];
}

/// The commits whose lines a lens keeps bright, the others' faded: a
/// commit's own, or those since your review; null for a file's, all bright.
Set<String>? brightOf(Review review, ReviewShows shows) => switch (shows) {
  ReviewFileShows() => null,
  ReviewCommitShows(:final sha) => {sha},
  ReviewSinceShows() => {...review.state.since},
};

/// Where you are among the changes left of [sections] (page 4, rule 6):
/// the change in front of you, [at] while it is one of them, else the
/// first left after it, else the first left; its place among them, from 1,
/// and how many are left. None in front once none is left.
({ReviewChange? at, int place, int left}) standingIn(
  List<ReviewSection> sections,
  Set<String> marked,
  String? at,
) {
  final all = [for (final section in sections) ...section.changes];
  final left = [
    for (final change in all)
      if (!marked.contains(change.id)) change,
  ];
  if (left.isEmpty) return (at: null, place: 0, left: 0);
  final from = all.indexWhere((change) => change.id == at);
  final ReviewChange front = from < 0
      ? left.first
      : all
                .skip(from)
                .where((change) => !marked.contains(change.id))
                .firstOrNull ??
            left.first;
  return (at: front, place: left.indexOf(front) + 1, left: left.length);
}

/// The change left [by] places from [at] among the changes left of
/// [sections], round from the last to the first; null for none left.
ReviewChange? stepIn(
  List<ReviewSection> sections,
  Set<String> marked,
  String? at,
  int by,
) {
  final standing = standingIn(sections, marked, at);
  final front = standing.at;
  if (front == null) return null;
  final left = [
    for (final section in sections)
      for (final change in section.changes)
        if (!marked.contains(change.id)) change,
  ];
  return left[(left.indexOf(front) + by) % left.length];
}

/// The file after [path] in [review]'s order with a change left once
/// [marked] are, round from the last to the first; null for none.
ReviewFile? nextFileLeft(Review review, String path, Set<String> marked) {
  final files = review.files;
  final from = files.indexWhere((file) => file.path == path);
  for (var step = 1; step <= files.length; step++) {
    final file = files[(from + step) % files.length];
    if (file.path == path) continue;
    if (file.changes.any((change) => !marked.contains(change.id))) {
      return file;
    }
  }
  return null;
}

/// What [review] is called on its bar, its card and its row: a PR's title,
/// else its branch.
String reviewTitleOf(Review review) => review.title ?? review.branch;

/// What follows its title given the window: its head and how many commits,
/// as `74271bd · 15 commits`.
String reviewHeadOf(Review review) {
  final count = review.commits.length;
  return '${shortSha(review.head)} · $count ${count == 1 ? 'commit' : 'commits'}';
}
