import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_threads.dart';

import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';

// A review's threads as its notes and GitHub's threads make them (A197;
// A362): your comment on lines once posted is GitHub's thread it made, and
// a suggestion's lines in an outdated thread of GitHub's are those GitHub
// gave.

final _at = DateTime.utc(2026, 12, 19);

/// Your note [id] on the picker's [line], begun in [github], a thread of
/// GitHub's, when given.
PageEntry _noteAt(int line, {required String id, int? github}) => PageEntry(
  kind: PageEntryKind.note,
  at: _at,
  id: id,
  note: id,
  words: 'Is this right?',
  path: '${ReviewPage.picker}:$line',
  address: ReviewPage.second,
  github: github,
);

/// Your note [id] on [path]'s lines from [first] to [last], [first] alone when
/// not given, written at the commit [at].
PageEntry _noteOn(
  String path,
  int first, {
  int? last,
  required String id,
  String at = ReviewPage.second,
}) => PageEntry(
  kind: PageEntryKind.note,
  at: _at,
  id: id,
  note: id,
  words: 'Is this right?',
  path: '$path:${[first, ?last].join('-')}',
  address: at,
);

/// Your comment for GitHub drafted in [note]'s thread.
PageEntry _draftIn(String note, {required String id}) => PageEntry(
  kind: PageEntryKind.draft,
  at: _at,
  id: id,
  note: note,
  words: 'Keep it once.',
  byYou: true,
);

/// [sent], drafted in [note]'s thread, posted, as GitHub's comment [github].
PageEntry _postedIn(
  String note, {
  required String sent,
  required int? github,
}) => PageEntry(
  kind: PageEntryKind.posted,
  at: _at,
  note: note,
  sent: sent,
  github: github,
  url: 'https://github.com/atlas/review/pull/1',
);

/// GitHub's thread [id] on the picker's [line], your comment its first.
ReviewGitHubThread _threadAt(int line, {required int id}) => ReviewGitHubThread(
  id: id,
  path: ReviewPage.picker,
  line: line,
  commit: ReviewPage.second,
  side: CodeSide.head,
  comments: [
    ReviewGitHubComment(id: id, at: _at, who: 'you', body: 'Keep it once.'),
  ],
);

void main() {
  test(
    "Given your note n1 on the picker's line 44, begun with no words, holding your comment, which Add single comment posted as GitHub's thread 601, "
    "when the review's threads are read with GitHub's, thread 601 among them, "
    "then the line holds one thread, GitHub's, your note in it, known by that note as before it was posted (S516; A724).",
    () {
      final at = DateTime.utc(2026, 12, 19);
      final notes = pageNotesOf([
        PageEntry(
          kind: PageEntryKind.note,
          at: at,
          id: 'n1',
          text: '',
          path: '${ReviewPage.picker}:44',
          address: ReviewPage.second,
        ),
        PageEntry(
          kind: PageEntryKind.draft,
          at: at,
          id: 'n2',
          note: 'n1',
          words: 'Keep it once.',
          byYou: true,
        ),
        PageEntry(
          kind: PageEntryKind.posted,
          at: at,
          note: 'n1',
          github: 601,
          sent: 'n2',
          url: 'https://github.com/atlas/review/pull/1#discussion_r601',
        ),
      ]);
      final review = PullReview.reviewOf(
        github: PullReview.githubOf(
          threads: [
            ReviewGitHubThread(
              id: 601,
              path: ReviewPage.picker,
              line: 44,
              commit: ReviewPage.second,
              side: CodeSide.head,
              comments: [
                ReviewGitHubComment(
                  id: 601,
                  at: at,
                  who: 'you',
                  body: 'Keep it once.',
                ),
              ],
            ),
          ],
        ),
      );

      final threads = reviewThreadsOf(review, notes);

      expect(
        [for (final thread in threads) (thread.key, thread.note?.id)],
        [('n1', 'n1')],
      );
    },
  );

  test(
    "Given your notes n1 on the picker's line 42 and n3 on its line 44, whose comments went in one review as GitHub's 601 and 602, "
    "when the review's threads are read with GitHub's, 601 and 602 among them, "
    "then each of GitHub's holds its own note, and no two share a key (A724).",
    () {
      final notes = pageNotesOf([
        _noteAt(42, id: 'n1'),
        _draftIn('n1', id: 'n2'),
        _noteAt(44, id: 'n3'),
        _draftIn('n3', id: 'n4'),
        _postedIn('n1', sent: 'n2', github: 601),
        _postedIn('n3', sent: 'n4', github: 602),
      ]);
      final review = PullReview.reviewOf(
        github: PullReview.githubOf(
          threads: [_threadAt(42, id: 601), _threadAt(44, id: 602)],
        ),
      );

      final threads = reviewThreadsOf(review, notes);

      expect(
        [
          for (final thread in threads)
            (thread.key, thread.note?.id, thread.github?.id),
        ],
        [('n1', 'n1', 601), ('n3', 'n3', 602)],
      );
    },
  );

  test(
    "Given your note n1 on the picker's line 44, whose comment went in a review that names it by no comment of GitHub's yet, "
    "when the review's threads are read with GitHub's 601 among them, "
    'then your note stands by itself, a comment, and 601 without it (A724).',
    () {
      final notes = pageNotesOf([
        _noteAt(44, id: 'n1'),
        _draftIn('n1', id: 'n2'),
        _postedIn('n1', sent: 'n2', github: null),
      ]);
      final review = PullReview.reviewOf(
        github: PullReview.githubOf(threads: [_threadAt(44, id: 601)]),
      );

      final threads = reviewThreadsOf(review, notes);

      expect(
        [
          for (final thread in threads)
            (thread.key, thread.note?.id, thread.kind),
        ],
        [('n1', 'n1', ReviewBox.comment), ('gh601', null, ReviewBox.comment)],
      );
    },
  );

  test(
    "Given your note n1, whose comment made GitHub's thread 601, and your note n3, which you began in 601 since, "
    "when the review's threads are read with GitHub's 601 among them, "
    'then 601 holds n1, n3 stands beside it, and no two share a key (A724).',
    () {
      final notes = pageNotesOf([
        _noteAt(44, id: 'n1'),
        _draftIn('n1', id: 'n2'),
        _postedIn('n1', sent: 'n2', github: 601),
        _noteAt(44, id: 'n3', github: 601),
      ]);
      final review = PullReview.reviewOf(
        github: PullReview.githubOf(threads: [_threadAt(44, id: 601)]),
      );

      final threads = reviewThreadsOf(review, notes);

      expect(
        [
          for (final thread in threads)
            (thread.key, thread.note?.id, thread.github?.id),
        ],
        [('n3', 'n3', null), ('n1', 'n1', 601)],
      );
    },
  );

  test(
    "Given a review of the picker and its test, with your notes written in this order: on the test, on the review itself, on lines of the picker changed since, on its lines 42 to 43, on its new line 12, and on the old line 12 that one replaced, "
    "when they're put in the code's order, "
    "then the picker's stand first, the old line 12 over the new, then 42 to 43, then the one whose lines changed, then the test's, and the review's own last.",
    () {
      final notes = pageNotesOf([
        _noteOn(ReviewPage.pickerTest, 5, id: 'n1'),
        ReviewPage.itselfNote,
        _noteOn(ReviewPage.picker, 13, id: 'n2'),
        _noteOn(ReviewPage.picker, 42, last: 43, id: 'n3'),
        _noteOn(ReviewPage.picker, 12, id: 'n4'),
        _noteOn(ReviewPage.picker, 12, id: 'n5', at: ReviewPage.base),
      ]);
      final review = ReviewPage.reviewOf(
        state: ReviewPage.stateOf(
          places: const {'n2': (path: null, side: CodeSide.head)},
        ),
      );

      final threads = threadsInCode(ThreadsPlaced.of(review, notes), review);

      expect(
        [for (final thread in threads) thread.key],
        ['n5', 'n4', 'n3', 'n2', 'n1', ReviewPage.itselfNote.id],
      );
    },
  );

  test(
    "Given your note on a generated file and then one on the picker, in a review that lists the generated file first, "
    "when they're put in the code's order, "
    "then the picker's stands first, as the code shows generated files last.",
    () {
      const generated = 'ruddr_flutter/lib/src/shell/picker.g.dart';
      final notes = pageNotesOf([
        _noteOn(generated, 3, id: 'n1'),
        _noteOn(ReviewPage.picker, 42, id: 'n2'),
      ]);
      final review = ReviewPage.reviewOf(
        files: const [
          ReviewFile(
            path: generated,
            generated: true,
            changes: [
              ReviewChange(id: 'g1', newStart: 1, newCount: 5, lines: []),
            ],
          ),
          ReviewFile(
            path: ReviewPage.picker,
            changes: [ReviewPage.pickChange, ReviewPage.keepChange],
          ),
        ],
      );

      final threads = threadsInCode(ThreadsPlaced.of(review, notes), review);

      expect([for (final thread in threads) thread.key], ['n2', 'n1']);
    },
  );

  test(
    "Given your note on the picker's old line 12, which a change replaced, then one on its line 10, over it, the lines of its changes not read yet, "
    "when they're put in the code's order, and again once its lines came, "
    "then line 10's stands first both times.",
    () {
      final notes = pageNotesOf([
        _noteOn(ReviewPage.picker, 12, id: 'n1', at: ReviewPage.base),
        _noteOn(ReviewPage.picker, 10, id: 'n2'),
      ]);
      final unread = ReviewPage.reviewOf(
        files: const [
          ReviewFile(
            path: ReviewPage.picker,
            linesIn: false,
            changes: [
              ReviewChange(
                id: 'c1',
                oldStart: 10,
                oldCount: 4,
                newStart: 10,
                newCount: 5,
                lines: [],
              ),
            ],
          ),
        ],
      );
      final read = unread.withChangesOf((
        path: ReviewPage.picker,
        base: ReviewPage.base,
        head: ReviewPage.second,
        changes: const [ReviewPage.pickChange],
      ));

      final before = threadsInCode(ThreadsPlaced.of(unread, notes), unread);
      final after = threadsInCode(ThreadsPlaced.of(read, notes), read);

      expect(
        {
          'unread': [for (final thread in before) thread.key],
          'lines came': read.files.single.linesIn,
          'read': [for (final thread in after) thread.key],
        },
        {
          'unread': ['n2', 'n1'],
          'lines came': true,
          'read': ['n2', 'n1'],
        },
      );
    },
  );

  test("Given your note n1, whose comment made GitHub's thread 601, "
      "when it's asked for as 601, as Conversation does, "
      'then its thread is found (A724).', () {
    final notes = pageNotesOf([
      _noteAt(44, id: 'n1'),
      _draftIn('n1', id: 'n2'),
      _postedIn('n1', sent: 'n2', github: 601),
    ]);
    final review = PullReview.reviewOf(
      github: PullReview.githubOf(threads: [_threadAt(44, id: 601)]),
    );

    final found = ThreadsPlaced.of(review, notes).named(gitHubThreadKey(601));

    expect((found?.key, found?.github?.id), ('n1', 601));
  });

  test(
    "Given GitHub's thread 601 on the picker, outdated, its original line as GitHub gave it, \"  _keep(model);\", "
    'when the lines a suggestion in it changes are read, '
    'then they are that original line.',
    () {
      const thread = ReviewGitHubThread(
        id: 601,
        path: ReviewPage.picker,
        side: CodeSide.head,
        commit: ReviewPage.first,
        originalLine: 44,
        text: '  _keep(model);',
        outdated: true,
      );

      final lines = suggestedLinesOf(
        const ReviewThread.ofGitHub(thread),
        PullReview.reviewOf(),
      );

      expect(lines?.text, '  _keep(model);');
    },
  );
}
