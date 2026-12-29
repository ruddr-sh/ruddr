import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart'
    show reviewStateMoved, reviewStateOf;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewState;

// The commits of a review that no branch on GitHub holds, as the server
// tells them (S793): whole in its state, and by a move that says them
// alone, or nothing of them.

/// A review's state at c2c2c2c, [notOnGitHub] on no branch there.
wire.ReviewState _stateLacking(List<String>? notOnGitHub) => wire.ReviewState(
  pageId: 7,
  head: 'c2c2c2c',
  marked: [],
  since: [],
  notOnGitHub: notOnGitHub,
  files: [],
  commits: [],
  changed: [],
);

/// A move of it that marks [marked], and tells [notOnGitHub] when it moved.
wire.ReviewStateMove _moveOf({
  List<String> marked = const [],
  List<String>? notOnGitHub,
}) => wire.ReviewStateMove(
  pageId: 7,
  head: 'c2c2c2c',
  marked: marked,
  unmarked: [],
  parts: [],
  partsGone: [],
  files: [],
  commits: [],
  notOnGitHub: notOnGitHub,
);

void main() {
  group("Given a review's state that says b1 and c2 aren't on GitHub,", () {
    late ReviewState held;

    setUp(() => held = reviewStateOf(_stateLacking(['b1', 'c2'])));

    test('when a push of both moves it, '
        'then none is missing there.', () {
      final moved = reviewStateMoved(held, _moveOf(notOnGitHub: []));

      expect(moved.notOnGitHub, isEmpty);
    });

    test('when a mark alone moves it, '
        "then the two still aren't.", () {
      final moved = reviewStateMoved(held, _moveOf(marked: ['c1']));

      expect(moved.notOnGitHub, {'b1', 'c2'});
    });
  });

  test('Given a server from before it told what GitHub lacks, '
      "when a review's state is read, "
      'then no commit is said missing there.', () {
    final state = reviewStateOf(_stateLacking(null));

    expect(state.notOnGitHub, isEmpty);
  });
}
