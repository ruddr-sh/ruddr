import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart'
    show pageEntryOf, reviewStateOf;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'reviews_wire_test.dart' show first, picker, reviewPage, stateAt, viewAt;
import 'server_backend_test.dart' show backendOver;

// A PR's review's own parts on the wire (S258; A190): its Conversation,
// GitHub's threads and your review begun on GitHub in the review's stream,
// a snapshot's and a `github` event's; a draft's entries in its page's
// thread; Post's sheet, Post review and Draft comment on your review, and
// the server's refusals in its words.

/// The PR's Conversation as the server reads it: its description by
/// [author], then a review of tvaldez's on one of its lines' threads.
wire.ReviewGitHub githubBy(String author) => wire.ReviewGitHub(
  talk: [
    wire.ReviewTalk(
      kind: wire.ReviewTalkKind.description,
      who: author,
      at: DateTime.utc(2026, 11, 22, 14),
      body: 'The picker keeps the model you pick.',
    ),
    wire.ReviewTalk(
      kind: wire.ReviewTalkKind.review,
      who: 'tvaldez',
      at: DateTime.utc(2026, 11, 22, 16),
      body: 'One question on the pick.',
      state: wire.ReviewTalkState.commented,
      threads: [501],
    ),
  ],
  threads: [
    wire.ReviewGitHubThread(
      id: 501,
      path: picker,
      line: 11,
      side: wire.ReviewSide.head,
      commit: first,
      outdated: false,
      resolved: true,
      comments: [
        wire.ReviewGitHubComment(
          id: 501,
          who: 'tvaldez',
          at: DateTime.utc(2026, 11, 22, 16),
          body: 'Why keep the pick?',
        ),
      ],
    ),
  ],
);

/// tvaldez's thread outdated, written on the picker's lines 10 to 11 at the
/// first commit, carrying [text] as their text then, or none, as from a
/// server before S323.
wire.ReviewGitHubThread outdatedWith({String? text}) => wire.ReviewGitHubThread(
  id: 501,
  path: picker,
  originalLine: 11,
  originalStartLine: 10,
  side: wire.ReviewSide.head,
  commit: first,
  text: text,
  outdated: true,
  resolved: false,
  comments: [],
);

/// [review]'s Conversation, each item as its kind and who.
List<String> talkOf(Review review) => [
  for (final item in review.github?.talk ?? const <ReviewTalk>[])
    '${item.kind.name} ${item.who}',
];

void main() {
  group("Given the server watching PR #212's review,", () {
    late FakeApi api;
    late Heard<Review> reviews;

    setUp(() async {
      api = FakeApi();
      reviews = Heard(backendOver(api).watchReview(const PageId(reviewPage)));
      await pumpEventQueue();
    });

    test(
      'when its snapshot comes with its Conversation as last read, '
      'then the app has its description and the review, in that order.',
      () async {
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(first),
            state: stateAt(first),
            github: githubBy('fxschwartz'),
          ),
        );
        final review = await reviews.next;

        expect(talkOf(review), ['description fxschwartz', 'review tvaldez']);
      },
    );

    test('when its snapshot comes, then its Conversation read again, '
        'then the app has the Conversation read again.', () async {
      api.reviewStreams[reviewPage]!.last
        ..add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(first),
            state: stateAt(first),
            github: githubBy('fxschwartz'),
          ),
        )
        ..add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.github,
            github: githubBy('octo-cat'),
          ),
        );
      await reviews.next;
      final review = await reviews.next;

      expect(talkOf(review), ['description octo-cat', 'review tvaldez']);
    });

    test(
      'when its snapshot comes with its Conversation, then a new head with none, '
      'then the app keeps its Conversation.',
      () async {
        api.reviewStreams[reviewPage]!.last
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: viewAt(first),
              state: stateAt(first),
              github: githubBy('fxschwartz'),
            ),
          )
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.head,
              view: viewAt(first),
              state: stateAt(first, marked: ['c1']),
            ),
          );
        await reviews.next;
        final review = await reviews.next;

        expect(talkOf(review), ['description fxschwartz', 'review tvaldez']);
      },
    );

    test(
      'when its snapshot comes with a thread GitHub resolved, '
      'then the app has the thread resolved, on line 11 of the picker.',
      () async {
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(first),
            state: stateAt(first),
            github: githubBy('fxschwartz'),
          ),
        );
        final review = await reviews.next;
        final thread = review.github!.threads.single;

        expect(
          (path: thread.path, line: thread.line, resolved: thread.resolved),
          (path: picker, line: 11, resolved: true),
        );
      },
    );

    test(
      "when its snapshot comes with tvaldez's review holding its comment 501, "
      "then the app's review holds comment 501 (A749).",
      () async {
        final github = githubBy('fxschwartz');
        github.talk.last.comments = [501];
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(first),
            state: stateAt(first),
            github: github,
          ),
        );
        final review = await reviews.next;

        expect(review.github!.talk.last.comments, [501]);
      },
    );

    test(
      "when its snapshot comes with tvaldez's review not saying its comments, as from a server before A749, "
      "then the app's review says none, its thread 501 still its own.",
      () async {
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(first),
            state: stateAt(first),
            github: githubBy('fxschwartz'),
          ),
        );
        final review = await reviews.next;
        final talk = review.github!.talk.last;

        expect(
          [talk.comments, talk.threads],
          [
            null,
            [501],
          ],
        );
      },
    );

    test(
      'when its snapshot comes with a thread outdated, written on lines 10 to 11, carrying their text as written, '
      "then the app's thread carries the text of lines 10 to 11 as written.",
      () async {
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(first),
            state: stateAt(first),
            github: githubBy('fxschwartz')
              ..threads = [
                outdatedWith(text: '  int picked = 0;\n  void keep() {}'),
              ],
          ),
        );
        final review = await reviews.next;

        expect(
          review.github!.threads.single.text,
          '  int picked = 0;\n  void keep() {}',
        );
      },
    );

    test(
      'when its snapshot comes with a thread outdated and no text, as from a server before S323, '
      "then the app's thread carries none.",
      () async {
        api.reviewStreams[reviewPage]!.last.add(
          wire.ReviewEvent(
            kind: wire.ReviewEventKind.snapshot,
            view: viewAt(first),
            state: stateAt(first),
            github: githubBy('fxschwartz')..threads = [outdatedWith()],
          ),
        );
        final review = await reviews.next;

        expect(review.github!.threads.single.text, isNull);
      },
    );

    test(
      "when its snapshot comes with a thread outdated and no text, then GitHub's part read again, the same thread now carrying its text, "
      "then the app's thread carries the text read again.",
      () async {
        api.reviewStreams[reviewPage]!.last
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: viewAt(first),
              state: stateAt(first),
              github: githubBy('fxschwartz')..threads = [outdatedWith()],
            ),
          )
          ..add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.github,
              github: githubBy('fxschwartz')
                ..threads = [
                  outdatedWith(text: '  int picked = 0;\n  void keep() {}'),
                ],
            ),
          );
        await reviews.next;
        await pumpEventQueue();

        expect(
          reviews.said.last.github!.threads.single.text,
          '  int picked = 0;\n  void keep() {}',
        );
      },
    );
  });

  group(
    "Given the server watching PR #212's review, you as you-there on GitHub,",
    () {
      late FakeApi api;
      late Heard<Review> reviews;

      setUp(() async {
        api = FakeApi();
        reviews = Heard(backendOver(api).watchReview(const PageId(reviewPage)));
        await pumpEventQueue();
      });

      test(
        'when its snapshot comes with your login and a thread outdated, written on lines 10 to 11, '
        'then the app has your login, and the thread on lines 10 to 11 as written, outdated.',
        () async {
          final github = githubBy('fxschwartz')
            ..login = 'you-there'
            ..threads = [
              wire.ReviewGitHubThread(
                id: 501,
                path: picker,
                originalLine: 11,
                originalStartLine: 10,
                side: wire.ReviewSide.head,
                commit: first,
                outdated: true,
                resolved: false,
                comments: [],
              ),
            ];
          api.reviewStreams[reviewPage]!.last.add(
            wire.ReviewEvent(
              kind: wire.ReviewEventKind.snapshot,
              view: viewAt(first),
              state: stateAt(first),
              github: github,
            ),
          );
          final review = await reviews.next;
          final thread = review.github!.threads.single;

          expect(
            (
              login: review.github!.login,
              written: (thread.originalStartLine, thread.originalLine),
              outdated: thread.outdated,
            ),
            (login: 'you-there', written: (10, 11), outdated: true),
          );
        },
      );
    },
  );

  group("Given the server holding PR #212's review,", () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test(
      'when Post review is sent approving, with a summary, '
      "then the server's Post takes the verdict, the summary and the sheet's stamp.",
      () async {
        await backend.postReview(
          const PageId(reviewPage),
          verdict: ReviewVerdict.approve,
          summary: 'Reads well.',
          stamp: 'stamp-212',
        );

        expect(api.calls.single, [
          'postReview',
          reviewPage,
          wire.ReviewVerdict.approve,
          'Reads well.',
          'stamp-212',
        ]);
      },
    );

    test('when the server refuses Post review, '
        'then the refusal comes in its words.', () async {
      api.reviewPostRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 'your pending comments moved on GitHub: Post sent nothing',
      );

      await expectLater(
        backend.postReview(
          const PageId(reviewPage),
          verdict: ReviewVerdict.comment,
          summary: '',
          stamp: 'stamp-212',
        ),
        throwsA(
          isA<Refused>().having(
            (refused) => refused.reason,
            'reason',
            'Your pending comments moved on GitHub: Post sent nothing.',
          ),
        ),
      );
    });

    test(
      "when Post's sheet is read, "
      'then the app has its comment on lines 12 to 13, marked as touched by a later commit.',
      () async {
        api.reviewPostSheets[reviewPage] = wire.ReviewPostSheet(
          login: 'you-there',
          repository: 'acme/rocket-sled',
          number: 212,
          notifies: ['fxschwartz'],
          review: wire.ReviewPostReview(
            commit: first,
            past: 1,
            comments: [
              wire.ReviewPostComment(
                note: 'n3',
                path: picker,
                line: 13,
                startLine: 12,
                side: wire.ReviewSide.head,
                body: 'Watch the pick here.',
                touched: true,
                moved: false,
              ),
            ],
          ),
          replies: [],
          waiting: 0,
          stamp: 'stamp-212',
        );

        final sheet = await backend.reviewPostSheet(const PageId(reviewPage));

        expect(
          sheet.review.comments.single,
          const ReviewPostComment(
            note: 'n3',
            path: picker,
            line: 13,
            startLine: 12,
            side: CodeSide.head,
            body: 'Watch the pick here.',
            touched: true,
          ),
        );
      },
    );

    test(
      'when Draft comment is clicked on your review, '
      "then the server's askSummary takes your words, and the app has its note asking a draft.",
      () async {
        final entry = await backend.askReviewSummary(
          const PageId(reviewPage),
          '',
        );

        expect(
          (
            call: api.calls.single.join(', '),
            path: entry.path,
            asks: entry.asksDraft,
          ),
          (
            call: 'askReviewSummary, $reviewPage, ',
            path: 'summary',
            asks: true,
          ),
        );
      },
    );
  });

  group(
    "Given the server holding PR #212's review and tvaldez's thread on its lines,",
    () {
      late FakeApi api;
      late Backend backend;

      setUp(() {
        api = FakeApi();
        backend = backendOver(api);
      });

      test(
        'when Draft comment is clicked in the thread with your words, '
        "then the server's noteOnGitHub takes them in thread 501 as Draft comment.",
        () async {
          await backend.noteOnGitHub(
            const PageId(reviewPage),
            501,
            'Say it keeps nothing',
            draft: true,
          );

          expect(api.calls.single, [
            'noteOnGitHub',
            reviewPage,
            501,
            'Say it keeps nothing',
            true,
          ]);
        },
      );

      test("when Draft comment is clicked in your note n3's thread, "
          "then the server's askDraft takes your words in it.", () async {
        await backend.askDraft(const PageId(reviewPage), 'n3', 'Say why');

        expect(api.calls.single, ['askDraft', reviewPage, 'n3', 'Say why']);
      });

      test(
        'when Draft comment is clicked in the thread with your words under their send id, '
        "then the server's noteOnGitHub takes them under that id (S491).",
        () async {
          await backend.noteOnGitHub(
            const PageId(reviewPage),
            501,
            'Say it keeps nothing',
            draft: true,
            sendId: 'w1-4',
          );

          expect(api.calls.single, [
            'noteOnGitHub',
            reviewPage,
            501,
            'Say it keeps nothing',
            true,
            'sendId: w1-4',
          ]);
        },
      );

      test(
        "when Draft comment is clicked in your note n3's thread under its send id, "
        "then the server's askDraft takes your words under that id (S491).",
        () async {
          await backend.askDraft(
            const PageId(reviewPage),
            'n3',
            'Say why',
            sendId: 'w1-5',
          );

          expect(api.calls.single, [
            'askDraft',
            reviewPage,
            'n3',
            'Say why',
            'sendId: w1-5',
          ]);
        },
      );

      test("when you send your edit of note n3's draft, "
          "then the server's editDraft takes its words.", () async {
        await backend.editDraft(const PageId(reviewPage), 'n3', 'Kept once.');

        expect(api.calls.single, ['editDraft', reviewPage, 'n3', 'Kept once.']);
      });

      test(
        "when you delete note n3's draft, then press Undo, "
        'then the server drops it, and brings back what it dropped (A670).',
        () async {
          final dropped = await backend.dropDraft(
            const PageId(reviewPage),
            'n3',
          );
          await backend.restoreUnposted(dropped!);

          expect(api.calls, [
            ['dropDraft', reviewPage, 'n3'],
            ['restoreUnposted', 'dropped $reviewPage/n3'],
          ]);
        },
      );

      test(
        "when you delete note n3's draft, the server older than the app, "
        'then its discardDraft takes it, with nothing to undo it by (A670).',
        () async {
          api.lacks.add('unposted.dropDraft');

          final dropped = await backend.dropDraft(
            const PageId(reviewPage),
            'n3',
          );

          expect(
            (dropped: dropped, last: api.calls.last.join(' ')),
            (dropped: null, last: 'discardDraft $reviewPage n3'),
          );
        },
      );

      test("when Make it the draft is clicked on its agent's answer n4, "
          "then the server's makeDraft takes the answer.", () async {
        await backend.makeItTheDraft(const PageId(reviewPage), 'n4');

        expect(api.calls.single, ['makeDraft', reviewPage, 'n4']);
      });

      test('when Resolve is clicked on the thread, '
          "then the server's resolveHere takes thread 501.", () async {
        await backend.resolveHere(const PageId(reviewPage), 501);

        expect(api.calls.single, ['resolveHere', reviewPage, 501]);
      });

      test(
        'when "It keeps nothing." is sent from the thread\'s box on Comment, '
        "then the server's commentOnGitHub takes it in thread 501 (gh-reply/p1 A).",
        () async {
          await backend.commentOnGitHub(
            const PageId(reviewPage),
            501,
            'It keeps nothing.',
          );

          expect(api.calls.single, [
            'commentOnGitHub',
            reviewPage,
            501,
            'It keeps nothing.',
          ]);
        },
      );

      test(
        "when Comment is chosen on the thread's box's switch, "
        "then the server's setBox keeps Comment as the review's choice (gh-reply/p1 A).",
        () async {
          await backend.setReviewBox(
            const PageId(reviewPage),
            ReviewBox.comment,
          );

          expect(api.calls.single, [
            'setReviewBox',
            reviewPage,
            wire.ReviewBox.comment,
          ]);
        },
      );
    },
  );

  test("Given the review's state as the server tells it, its box on Comment, "
      'when the app reads it, '
      "then the review's GitHub threads' boxes write comments.", () {
    final state = reviewStateOf(
      stateAt(first).copyWith(box: wire.ReviewBox.comment),
    );

    expect(state.box, ReviewBox.comment);
  });

  test(
    "Given the review's state as a server before S492 tells it, with no box, "
    'when the app reads it, '
    "then the review's GitHub threads' boxes write notes.",
    () {
      final state = reviewStateOf(stateAt(first));

      expect(state.box, ReviewBox.note);
    },
  );

  test("Given a draft its agent made in note n3's thread, "
      'when the app reads its entry, '
      'then it keeps it as a draft in that thread, with its words.', () {
    final entry = pageEntryOf(
      wire.PageEntry(
        id: 'n9',
        kind: wire.PageEntryKind.draft,
        at: DateTime.utc(2026, 12, 1),
        note: 'n3',
        text: 'Return before keeping it.',
      ),
    );

    expect(
      (kind: entry?.kind, note: entry?.note, words: entry?.words),
      (
        kind: PageEntryKind.draft,
        note: 'n3',
        words: 'Return before keeping it.',
      ),
    );
  });

  test("Given the draft you made of its agent's reply in note n3's thread, "
      'when the app reads its entry, '
      "then it keeps it as its agent's, and your word there (A717).", () {
    final entry = pageEntryOf(
      wire.PageEntry(
        id: 'n9',
        kind: wire.PageEntryKind.draft,
        at: DateTime.utc(2026, 12, 1),
        note: 'n3',
        text: 'Return before keeping it.',
        yourWord: true,
      ),
    );

    expect(
      (byYou: entry?.byYou, yourWord: entry?.yourWord),
      (byYou: false, yourWord: true),
    );
  });
}
