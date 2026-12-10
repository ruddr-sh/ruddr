import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'reviews_wire_test.dart'
    show first, pickChange, picker, reviewPage, stateAt, viewAt;
import 'server_backend_test.dart' show backendOver;

// History on the wire (A154; S199's commits' parents, messages and lands,
// S200's force pushes, your last review on each folder's line, and
// `reviews.commitDiff`): what the review's snapshot brings for its line,
// and what a commit alone changed.

/// The head a force push replaced on the review's branch.
const _was = 'e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5e5';

/// The head the push put in its place, after [first].
const _head = 'c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2';

void main() {
  test(
    'Given the server watching the review, '
    'when its snapshot comes with its head landed by A152, the head before a force push after its first commit, and your last review after that one, '
    'then the app has the head with its parent, message and land, the push with what it replaced, and your review where it stood.',
    () async {
      final api = FakeApi();
      final reviews = Heard(
        backendOver(api).watchReview(const PageId(reviewPage)),
      );
      await pumpEventQueue();
      final replaced = wire.ReviewCommit(
        sha: _was,
        subject: 'test: Pick the model twice',
        author: 'Dana Reyes',
        at: DateTime.utc(2026, 11, 6, 16, 16),
        files: [picker],
        changes: [],
      );

      api.reviewStreams[reviewPage]!.last.add(
        wire.ReviewEvent(
          kind: wire.ReviewEventKind.snapshot,
          view: viewAt(_head).copyWith(
            commits: [
              wire.ReviewCommit(
                sha: _head,
                subject: 'fix: Keep the picked model once',
                author: 'app-implementer',
                at: DateTime.utc(2026, 11, 6, 16, 30),
                files: [picker],
                changes: [pickChange().id],
                parents: [first],
                message:
                    'fix: Keep the picked model once\n\n'
                    'Picking the model you have keeps nothing.',
                landed: [
                  wire.ReviewLanded(
                    unit: 'A152',
                    member: 'app-implementer',
                    round: 2,
                  ),
                ],
              ),
            ],
            pushes: [
              wire.ReviewPushView(
                at: DateTime.utc(2026, 11, 6, 16, 28),
                was: _was,
                head: _head,
                onto: first,
                replaced: [replaced],
              ),
            ],
          ),
          state: stateAt(_head).copyWith(
            seenAt: DateTime.utc(2026, 11, 6, 16, 20),
            seen: [wire.ReviewSeen(head: _was, after: _was)],
          ),
        ),
      );
      final review = await reviews.next;

      expect(
        (
          head: review.commits.single,
          push: review.pushes.single,
          seenAt: review.state.seenAt,
          seen: review.state.seen.single,
        ),
        (
          head: ReviewCommit(
            sha: _head,
            subject: 'fix: Keep the picked model once',
            author: 'app-implementer',
            at: DateTime.utc(2026, 11, 6, 16, 30),
            files: const [picker],
            changes: [pickChange().id],
            parents: const [first],
            message:
                'fix: Keep the picked model once\n\n'
                'Picking the model you have keeps nothing.',
            landed: const [
              CodeLanded(unit: 'A152', member: 'app-implementer', round: 2),
            ],
          ),
          push: ReviewPush(
            at: DateTime.utc(2026, 11, 6, 16, 28),
            was: _was,
            head: _head,
            onto: first,
            replaced: [
              ReviewCommit(
                sha: _was,
                subject: 'test: Pick the model twice',
                author: 'Dana Reyes',
                at: DateTime.utc(2026, 11, 6, 16, 16),
                files: const [picker],
                changes: const [],
              ),
            ],
          ),
          seenAt: DateTime.utc(2026, 11, 6, 16, 20),
          seen: const ReviewSeen(head: _was, after: _was),
        ),
      );
    },
  );

  group(
    'Given the server reading what the head alone changed in the picker, from its first commit,',
    () {
      late FakeApi api;
      late ReviewCommitDiff diff;

      setUpAll(() async {
        api = FakeApi();
        api.reviewCommitDiffs[(reviewPage, _head)] = wire.ReviewCommitDiff(
          key: _head,
          sha: _head,
          parent: first,
          files: [
            wire.ReviewFile(
              path: picker,
              status: wire.ReviewFileStatus.changed,
              generated: false,
              binary: false,
              changes: [pickChange()],
            ),
          ],
        );

        diff = await backendOver(
          api,
        ).reviewCommitDiff(const PageId(reviewPage), _head, path: picker);
      });

      test("when the app asks for the picker's diff of it, "
          'then the server is asked for that commit and that file.', () {
        expect(api.calls.where((call) => call.first == 'reviewCommitDiff'), [
          ['reviewCommitDiff', reviewPage, _head, picker],
        ]);
      });

      test(
        "when the app asks for the picker's diff of it, "
        'then it has the commit from its parent, the picker with its change.',
        () {
          expect(
            (
              sha: diff.sha,
              parent: diff.parent,
              files: [
                for (final file in diff.files)
                  '${file.path} ${file.changes.map((change) => change.id).join(' ')}',
              ].join(' / '),
            ),
            (sha: _head, parent: first, files: '$picker ${pickChange().id}'),
          );
        },
      );
    },
  );
}
