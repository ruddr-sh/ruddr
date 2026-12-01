import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show pageEntryOf;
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
  });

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
            'your pending comments moved on GitHub: Post sent nothing',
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
}
