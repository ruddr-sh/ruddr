import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/thread_landing.dart' show CardRing;

import 'motion.dart' show opacityOf;
import 'pull_review_fixtures.dart';
import 'pull_reviews.dart';
import 'review_fixtures.dart';

// Reviews of PR #212 with comments on its lines, and the answers to them, as
// GitHub gives them (A749): each comment by its id, the review that holds it
// naming it, and an answer written by itself a review of its own.

/// [who]'s comment [id] on GitHub at [at], reading [body].
ReviewGitHubComment commentBy(
  String who,
  String body, {
  required int id,
  required DateTime at,
}) => ReviewGitHubComment(id: id, who: who, at: at, body: body);

/// GitHub's thread on the picker's [line], [comments] its first and those
/// after it; [outdated], its line gone from the head, or [resolved] there.
ReviewGitHubThread threadOn(
  int line,
  List<ReviewGitHubComment> comments, {
  bool outdated = false,
  bool resolved = false,
}) => ReviewGitHubThread(
  id: comments.first.id,
  path: ReviewPage.picker,
  line: outdated ? null : line,
  originalLine: line,
  side: CodeSide.head,
  commit: ReviewPage.second,
  outdated: outdated,
  resolved: resolved,
  comments: comments,
);

/// [who]'s review at [at], [state] its verdict and [body] its words, holding
/// [comments], by their ids, in [threads], by their first comments'.
ReviewTalk reviewBy(
  String who, {
  required DateTime at,
  required ReviewTalkState state,
  String? body,
  required List<int> threads,
  required List<int>? comments,
}) => ReviewTalk(
  kind: ReviewTalkKind.review,
  who: who,
  at: at,
  body: body,
  state: state,
  url:
      'https://github.com/acme/rocket-sled/pull/212#review-${at.toIso8601String()}',
  threads: threads,
  comments: comments,
);

/// [who]'s answer [comment] in the thread that [thread] began, at [at], a
/// review of its own, as GitHub keeps one written by itself.
ReviewTalk answerBy(
  String who, {
  required int comment,
  required int thread,
  required DateTime at,
}) => reviewBy(
  who,
  at: at,
  state: ReviewTalkState.commented,
  threads: [thread],
  comments: [comment],
);

/// PR #212 with tvaldez's review of the picker's first [lines] lines, each
/// "Comment on line 4." for 4, and mira-k's [answer] on line 1; null for none.
ReviewGitHub commentedOn({required int lines, required String? answer}) {
  final asked = DateTime.utc(2026, 11, 22, 16);
  final answered = DateTime.utc(2026, 11, 23, 12);
  final ids = [for (var line = 1; line <= lines; line++) 700 + line];
  return ReviewGitHub(
    login: 'you-there',
    talk: [
      PullReview.description,
      reviewBy(
        'tvaldez',
        at: asked,
        state: ReviewTalkState.commented,
        threads: ids,
        comments: ids,
      ),
      if (answer != null)
        answerBy('mira-k', comment: 801, thread: ids.first, at: answered),
    ],
    threads: [
      for (final (at, id) in ids.indexed)
        threadOn(at + 1, [
          commentBy('tvaldez', 'Comment on line ${at + 1}.', id: id, at: asked),
          if (answer != null && at == 0)
            commentBy('mira-k', answer, id: 801, at: answered),
        ]),
    ],
  );
}

/// The words in Conversation that hold [words].
Finder talkWords(String words) =>
    inConversation(find.textContaining(words, findRichText: true));

/// How opaque the ring is drawn round the answer that holds [words].
double ringRound(WidgetTester tester, String words) => opacityOf(
  tester,
  find.descendant(
    of: find.descendant(
      of: find.ancestor(of: talkWords(words), matching: find.byType(CardRing)),
      matching: find.byKey(CardRing.ring),
    ),
    matching: find.byType(DecoratedBox),
  ),
);

/// PR #212's Conversation as design page 148's B has it: your review asking
/// for changes, with three comments on the picker's lines, the first two
/// outdated since; mira-k's push, then an answer of theirs to each; and
/// tvaldez approving it with a comment on line 43.
FakeBackend answeredPull() {
  final asked = DateTime.utc(2026, 11, 22, 16);
  final answered = DateTime.utc(2026, 11, 23, 12);
  return PullReview.backend(
    github: ReviewGitHub(
      login: 'you-there',
      talk: [
        PullReview.description,
        reviewBy(
          'you-there',
          at: asked,
          state: ReviewTalkState.changesRequested,
          body:
              'The one picker is the right call. Three things on the lines '
              'before it lands.',
          threads: [601, 602, 603],
          comments: [601, 602, 603],
        ),
        ReviewTalk(
          kind: ReviewTalkKind.push,
          who: 'Mira K',
          at: answered,
          commits: const ['9d20b7c9d20b7c9d20b7c9d20b7c9d20b7c9d20b'],
        ),
        answerBy('mira-k', comment: 611, thread: 601, at: answered),
        answerBy('mira-k', comment: 612, thread: 602, at: answered),
        answerBy('mira-k', comment: 613, thread: 603, at: answered),
        reviewBy(
          'tvaldez',
          at: answered.add(const Duration(hours: 1)),
          state: ReviewTalkState.approved,
          body: 'Looks good to me.',
          threads: [621],
          comments: [621],
        ),
      ],
      threads: [
        threadOn(12, [
          commentBy(
            'you-there',
            'A missing model becomes the first here, which reads as a pick. '
                'Could it stay null, so the list shows none?',
            id: 601,
            at: asked,
          ),
          commentBy(
            'mira-k',
            'Good catch. It stays null now, and the list shows none.',
            id: 611,
            at: answered,
          ),
        ], outdated: true),
        threadOn(20, [
          commentBy(
            'you-there',
            'This reads the whole list again for each pick. Read once and '
                'pass it down?',
            id: 602,
            at: asked,
          ),
          commentBy(
            'mira-k',
            "Right: it's read once and kept. The test over 200 picks went "
                'from 4 s to 0.3 s.',
            id: 612,
            at: answered,
          ),
        ], outdated: true),
        threadOn(13, [
          commentBy(
            'you-there',
            'Could a test use a list with no model?',
            id: 603,
            at: asked,
          ),
          commentBy(
            'mira-k',
            'Added `no_model.csv`, with two rows and no model.',
            id: 613,
            at: answered,
          ),
        ]),
        threadOn(43, [
          commentBy(
            'tvaldez',
            'Nit: `models` could be an `Iterable`, as nothing here asks for '
                'its length. Fine to leave for the next change, which will '
                'touch it anyway.',
            id: 621,
            at: answered.add(const Duration(hours: 1)),
          ),
        ]),
      ],
    ),
  );
}

/// PR #212, tvaldez commenting on line 43, you answering in more words than one
/// line holds, and tvaldez approving it with an answer to that.
FakeBackend approvedAfterYourAnswer() {
  final asked = DateTime.utc(2026, 11, 21, 12);
  final yours = DateTime.utc(2026, 11, 22, 12);
  final approved = DateTime.utc(2026, 11, 23, 12);
  return PullReview.backend(
    github: ReviewGitHub(
      login: 'you-there',
      talk: [
        PullReview.description,
        reviewBy(
          'tvaldez',
          at: asked,
          state: ReviewTalkState.commented,
          threads: [621],
          comments: [621],
        ),
        answerBy('you-there', comment: 631, thread: 621, at: yours),
        reviewBy(
          'tvaldez',
          at: approved,
          state: ReviewTalkState.approved,
          body: 'Looks good to me.',
          threads: [621],
          comments: [632],
        ),
      ],
      threads: [
        threadOn(43, [
          commentBy(
            'tvaldez',
            'Nit: one name for both would read better here.',
            id: 621,
            at: asked,
          ),
          commentBy(
            'you-there',
            "I'd keep both: the first is what's picked, and the second what "
                'the list holds, which differ while it is read again after a '
                'change.',
            id: 631,
            at: yours,
          ),
          commentBy(
            'tvaldez',
            'Fine by me, then. Say so in a comment on the second.',
            id: 632,
            at: approved,
          ),
        ]),
      ],
    ),
  );
}
