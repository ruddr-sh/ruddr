import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/model/review_github.dart';

// Which of GitHub's comments on a pull request's lines are new to you (A763;
// threads.md, *What's new to you in a thread*): those that came after the
// newest you saw, and after your own last comment in their thread.

DateTime _at(int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, 29, hour, minute);

ReviewGitHubComment _comment(int id, String who, DateTime at) =>
    ReviewGitHubComment(id: id, who: who, at: at, body: 'Why $id?');

ReviewGitHubThread _thread(List<ReviewGitHubComment> comments) =>
    ReviewGitHubThread(
      id: comments.first.id,
      path: 'lib/sled.dart',
      line: 2,
      side: CodeSide.head,
      commit: 'c2c2c2c',
      comments: comments,
    );

void main() {
  test(
    "Given rider's comment written at 10:01 into a review they submitted at 11:00, "
    "when you've seen the comments up to one of 10:20, "
    'then it is new to you.',
    () {
      final github = ReviewGitHub(
        login: 'mkepler',
        talk: [
          ReviewTalk(
            kind: ReviewTalkKind.review,
            who: 'rider',
            at: _at(11),
            state: ReviewTalkState.commented,
            threads: const [101],
            comments: const [101],
          ),
        ],
        threads: [
          _thread([_comment(101, 'rider', _at(10, 1))]),
        ],
      );

      final fresh = github.newSince(_at(10, 20));

      expect(fresh, {101});
    },
  );

  test(
    "Given two threads, rider's comment in one, of 10:00, and octo's in the other, of 12:00, "
    "when you've seen the comments up to one of 11:00, "
    "then octo's alone is new to you.",
    () {
      final github = ReviewGitHub(
        login: 'mkepler',
        threads: [
          _thread([_comment(101, 'rider', _at(10))]),
          _thread([_comment(201, 'octo', _at(12))]),
        ],
      );

      final fresh = github.newSince(_at(11));

      expect(fresh, {201});
    },
  );

  test(
    "Given rider's comment of 10:00, then yours of 11:00, then rider's of 12:00, "
    "when you've seen the comments up to one of 9:00, "
    "then rider's of 12:00 alone is new to you.",
    () {
      final github = ReviewGitHub(
        login: 'mkepler',
        threads: [
          _thread([
            _comment(101, 'rider', _at(10)),
            _comment(102, 'MKepler', _at(11)),
            _comment(103, 'rider', _at(12)),
          ]),
        ],
      );

      final fresh = github.newSince(_at(9));

      expect(fresh, {103});
    },
  );

  test("Given rider's comment of 10:00, "
      'when the server tells no time you saw them up to, '
      'then none is new to you.', () {
    final github = ReviewGitHub(
      login: 'mkepler',
      threads: [
        _thread([_comment(101, 'rider', _at(10))]),
      ],
    );

    final fresh = github.newSince(null);

    expect(fresh, isEmpty);
  });
}
