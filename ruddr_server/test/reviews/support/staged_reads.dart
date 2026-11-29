import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

import '../../hc/support/waits.dart';

/// [view], review [pageId]'s list, read whole as a device reads it as its
/// files and its commits' rows show (S224; review.md, Code first): each
/// file's changes with their lines and their commits (`reviews.changes`),
/// and each commit's lens (`reviews.commitChanges`), put in place of the
/// list's. A file or a commit that read gives none of keeps the list's.
Future<ReviewView> readWhole(
  ReviewService reviews,
  int pageId,
  ReviewView view,
) async {
  final lenses = {
    for (final lens in await reviews.commitChanges(pageId, [
      for (final commit in view.commits) commit.key ?? commit.sha,
    ]))
      lens.commit: lens.changes,
  };
  return view.copyWith(
    files: [
      for (final file in view.files)
        file.copyWith(
          changes:
              (await reviews.changes(pageId, file.path))?.changes ??
              file.changes,
        ),
    ],
    commits: [
      for (final commit in view.commits)
        commit.copyWith(
          changes: lenses[commit.key ?? commit.sha] ?? commit.changes,
        ),
    ],
  );
}

/// The first state the app is told in [events], from its [since]-th on,
/// that [read] holds, once one is: a review tells its list first, and what
/// its notes need of git, the commits a waiting note is on and whether a
/// note's lines changed since its commit, in a state told after it (S224;
/// review-open/p1 A, the list first, the rest after).
Future<ReviewState> toldOnceRead(
  List<ReviewEvent> events,
  bool Function(ReviewState state) read, {
  int since = 0,
}) async {
  bool holds(ReviewEvent event) => event.state != null && read(event.state!);
  await until(
    () => events.skip(since).any(holds),
    what: 'the state told once its notes are read',
  );
  return events.skip(since).firstWhere(holds).state!;
}
