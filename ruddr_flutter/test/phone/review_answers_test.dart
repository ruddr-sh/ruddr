import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_answers.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';

// What others answer on a PR's lines, in its Conversation on the phone, the
// desktop's own (A749; design page 148, B). You are you-there on GitHub.

void main() {
  group(
    'Given PR #212 on the phone, your comment "Could it stay null?" on line 13, and mira-k\'s answer "It stays null now.",',
    () {
      late FakeBackend backend;

      setUp(() {
        final asked = DateTime.utc(2026, 11, 22, 16);
        final answered = DateTime.utc(2026, 11, 23, 12);
        backend = PullReview.backend(
          github: ReviewGitHub(
            login: 'you-there',
            talk: [
              PullReview.description,
              reviewBy(
                'you-there',
                at: asked,
                state: ReviewTalkState.commented,
                threads: [601],
                comments: [601],
              ),
              answerBy('mira-k', comment: 611, thread: 601, at: answered),
            ],
            threads: [
              threadOn(13, [
                commentBy(
                  'you-there',
                  'Could it stay null?',
                  id: 601,
                  at: asked,
                ),
                commentBy(
                  'mira-k',
                  'It stays null now.',
                  id: 611,
                  at: answered,
                ),
              ]),
            ],
          ),
        );
      });

      testWidgets(
        'when Conversation is tapped in its list, '
        'then the answer stands under your comment, over the line that says mira-k replied.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openConversation(tester);

          final tops = topsOf(tester, [
            talkWords('Could it stay null?'),
            talkWords('It stays null now.'),
            talkWords('mira-k replied to 1 comment, above'),
          ]);
          expect(tops, orderedEquals(List.of(tops)..sort()));
        },
      );

      testWidgets(
        'when the line that says mira-k replied is tapped in Conversation, '
        'then the answer stands in its ring.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openConversation(tester);

          await tester.tap(talkWords('mira-k replied to 1 comment, above'));
          await settle(tester);

          expect(ringRound(tester, 'It stays null now.'), 1.0);
        },
      );
    },
  );

  testWidgets(
    'Given PR #212 on the phone, tvaldez commenting on thirty of its lines in one review, and Conversation scrolled to what they wrote on line 15, '
    'when mira-k\'s answer "It stays null now." comes on line 1, '
    'then what tvaldez wrote on line 15 stands where it stood at every frame.',
    (tester) async {
      final backend = PullReview.backend(
        github: commentedOn(lines: 30, answer: null),
      );
      await openReviewOnPhone(tester, backend);
      await openConversation(tester);
      final reading = talkWords('Comment on line 15.');
      await Scrollable.ensureVisible(tester.element(reading));
      await letPageSettle(tester);
      double stands() => tester.getTopLeft(reading).dy;
      final stood = stands();

      backend.tellReview(
        PullReview.reviewOf(
          github: commentedOn(lines: 30, answer: 'It stays null now.'),
        ),
      );
      await framesUntilFound(tester, talkWords('It stays null now.'));
      final frames = [
        stands(),
        ...await eachFrame(tester, motionLimit, stands),
      ];

      expect(frames, everyElement(moreOrLessEquals(stood)));
    },
  );
}
