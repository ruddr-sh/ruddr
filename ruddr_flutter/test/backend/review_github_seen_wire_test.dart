import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart'
    show reviewStateMoved, reviewStateOf;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewState;

// When the newest of GitHub's comments you've seen in a review came, as the
// server tells it (A763): whole in its state, and by a move.

/// A review's state at c2c2c2c, the comments seen up to [gitHubSeenAt].
wire.ReviewState _stateSeen(DateTime? gitHubSeenAt) => wire.ReviewState(
  pageId: 7,
  head: 'c2c2c2c',
  gitHubSeenAt: gitHubSeenAt,
  marked: [],
  since: [],
  files: [],
  commits: [],
  changed: [],
);

void main() {
  group(
    "Given a review's state that says you saw its comments up to 11:00,",
    () {
      late ReviewState held;

      setUp(
        () => held = reviewStateOf(_stateSeen(DateTime.utc(2026, 12, 29, 11))),
      );

      test('when a move says you saw them up to 12:00, on another device, '
          'then you saw them up to 12:00.', () {
        final moved = reviewStateMoved(
          held,
          wire.ReviewStateMove(
            pageId: 7,
            head: 'c2c2c2c',
            gitHubSeenAt: DateTime.utc(2026, 12, 29, 12),
            marked: [],
            unmarked: [],
            parts: [],
            partsGone: [],
            files: [],
            commits: [],
          ),
        );

        expect(moved.gitHubSeenAt, DateTime.utc(2026, 12, 29, 12));
      });
    },
  );

  test('Given a server from before it told what you saw of them, '
      "when a review's state is read, "
      'then it says no time.', () {
    final state = reviewStateOf(_stateSeen(null));

    expect(state.gitHubSeenAt, isNull);
  });
}
