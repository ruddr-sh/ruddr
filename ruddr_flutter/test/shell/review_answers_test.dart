import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart' show SuggestedChange;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show GitHubThreadCard;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart' show deliver;
import '../support/long_lists.dart' show takeListToFoot;
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_answers.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';

// What others answer on a PR's lines, in its Conversation (A749; design page
// 148, B): whole under the comment it answers, in the card of the review that
// began the thread, and a line at its own time that says it came, which goes
// to it; in its card, for a review that says more. What you answer is one line.
// You are you-there on GitHub.

void main() {
  group(
    'Given PR #212, your review of it commenting "Could it stay null?" on line 13 and "Read it once?" on line 43, '
    'and mira-k answering "It stays null now." and "Right, read once and kept.", each by itself, one after the other,',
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
                state: ReviewTalkState.changesRequested,
                body: 'Two things on the lines.',
                threads: [601, 602],
                comments: [601, 602],
              ),
              answerBy('mira-k', comment: 611, thread: 601, at: answered),
              answerBy(
                'mira-k',
                comment: 612,
                thread: 602,
                at: answered.add(const Duration(minutes: 5)),
              ),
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
              threadOn(43, [
                commentBy('you-there', 'Read it once?', id: 602, at: asked),
                commentBy(
                  'mira-k',
                  'Right, read once and kept.',
                  id: 612,
                  at: answered.add(const Duration(minutes: 5)),
                ),
              ]),
            ],
          ),
        );
      });

      testWidgets(
        'when Conversation is clicked in its list, '
        'then each answer stands under the comment it answers, in your review.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await openConversation(tester);

          final tops = topsOf(tester, [
            talkWords('Two things on the lines.'),
            talkWords('Could it stay null?'),
            talkWords('It stays null now.'),
            talkWords('Read it once?'),
            talkWords('Right, read once and kept.'),
            talkWords('mira-k replied to 2 comments, above'),
          ]);
          expect(tops, orderedEquals(List.of(tops)..sort()));
        },
      );

      testWidgets('when Conversation is clicked in its list, '
          'then each answer says mira-k wrote it on Nov 23.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        expect(inConversation(find.text('mira-k  Nov 23')), findsNWidgets(2));
      });

      testWidgets('when Conversation is clicked in its list, '
          'then what you wrote on line 13 stays one line, with its place.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        expect(
          inConversation(
            find.text('Line 13  picker.dart · Could it stay null?'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Conversation is clicked in its list, '
          'then no card says that mira-k reviewed.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        expect(talkWords('mira-k  reviewed'), findsNothing);
      });

      testWidgets(
        "when the line that says mira-k replied is clicked in Conversation, "
        'then the first of the two answers stands in its ring, and the second in none.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openConversation(tester);

          await tester.tap(talkWords('mira-k replied to 2 comments, above'));
          await settle(tester);

          expect(
            (
              first: ringRound(tester, 'It stays null now.'),
              second: ringRound(tester, 'Right, read once and kept.'),
            ),
            (first: 1.0, second: 0.0),
          );
        },
      );

      testWidgets(
        "when the line that says mira-k replied is clicked in Conversation, and the ring's time passes, "
        'then no answer stands in a ring.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openConversation(tester);

          await tester.tap(talkWords('mira-k replied to 2 comments, above'));
          await settle(tester);
          await tester.pump(Motion.full.short + Motion.holdFor);
          await settle(tester);

          expect(
            (
              first: ringRound(tester, 'It stays null now.'),
              second: ringRound(tester, 'Right, read once and kept.'),
            ),
            (first: 0.0, second: 0.0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given PR #212, your comment "Could it stay null?" on line 13, forty comments after it, and mira-k\'s answer "It stays null now." last, '
    "when Conversation is at its foot and the line that says mira-k replied is clicked, "
    'then the answer stands in sight, in its ring.',
    (tester) async {
      final asked = DateTime.utc(2026, 11, 22, 16);
      final answered = DateTime.utc(2026, 11, 23, 12);
      await startWithReview(
        tester,
        PullReview.backend(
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
              for (var n = 1; n <= 40; n++)
                ReviewTalk(
                  kind: ReviewTalkKind.comment,
                  who: 'tvaldez',
                  at: asked.add(Duration(minutes: n)),
                  body: 'Comment $n on the picker.',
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
        ),
      );
      await openReviewExpanded(tester);
      await openConversation(tester);
      await takeListToFoot(tester, conversation);

      await tester.tap(talkWords('mira-k replied to 1 comment, above'));
      await settle(tester);

      expect(
        (
          inSight: tester.any(talkWords('It stays null now.').hitTestable()),
          ring: ringRound(tester, 'It stays null now.'),
        ),
        (inSight: true, ring: 1.0),
      );
    },
  );

  testWidgets(
    'Given PR #212, your comments on lines 13 and 43, and mira-k answering the first, pushing a commit, then answering the second, '
    'when Conversation is clicked in its list, '
    'then a line before the push and one after it each say mira-k replied to 1 comment.',
    (tester) async {
      final asked = DateTime.utc(2026, 11, 22, 16);
      final answered = DateTime.utc(2026, 11, 23, 12);
      await startWithReview(
        tester,
        PullReview.backend(
          github: ReviewGitHub(
            login: 'you-there',
            talk: [
              PullReview.description,
              reviewBy(
                'you-there',
                at: asked,
                state: ReviewTalkState.commented,
                threads: [601, 602],
                comments: [601, 602],
              ),
              answerBy('mira-k', comment: 611, thread: 601, at: answered),
              ReviewTalk(
                kind: ReviewTalkKind.push,
                who: 'Mira K',
                at: answered.add(const Duration(minutes: 5)),
                commits: const ['9d20b7c9d20b7c9d20b7c9d20b7c9d20b7c9d20b'],
              ),
              answerBy(
                'mira-k',
                comment: 612,
                thread: 602,
                at: answered.add(const Duration(minutes: 9)),
              ),
            ],
            threads: [
              threadOn(13, [
                commentBy('you-there', 'Null?', id: 601, at: asked),
                commentBy('mira-k', 'Null now.', id: 611, at: answered),
              ]),
              threadOn(43, [
                commentBy('you-there', 'Once?', id: 602, at: asked),
                commentBy(
                  'mira-k',
                  'Once now.',
                  id: 612,
                  at: answered.add(const Duration(minutes: 9)),
                ),
              ]),
            ],
          ),
        ),
      );
      await openReviewExpanded(tester);

      await openConversation(tester);

      final said = talkWords('mira-k replied to 1 comment, above');
      final tops = topsOf(tester, [
        said.first,
        talkWords('Mira K pushed 1 commit'),
        said.last,
      ]);
      expect(tops, orderedEquals(List.of(tops)..sort()));
    },
  );

  group('Given PR #212, your comment "Could it stay null?" on line 13, '
      'and tvaldez approving it with "Looks good to me.", answering "I\'d keep 0." on line 13 and commenting "Nit: one name for both." on line 43,', () {
    late FakeBackend backend;

    setUp(() {
      final asked = DateTime.utc(2026, 11, 22, 16);
      final approved = DateTime.utc(2026, 11, 23, 12);
      backend = PullReview.backend(
        github: ReviewGitHub(
          login: 'you-there',
          talk: [
            PullReview.description,
            reviewBy(
              'you-there',
              at: asked,
              state: ReviewTalkState.changesRequested,
              body: 'One thing on the lines.',
              threads: [601],
              comments: [601],
            ),
            reviewBy(
              'tvaldez',
              at: approved,
              state: ReviewTalkState.approved,
              body: 'Looks good to me.',
              threads: [601, 621],
              comments: [611, 621],
            ),
          ],
          threads: [
            threadOn(13, [
              commentBy('you-there', 'Could it stay null?', id: 601, at: asked),
              commentBy('tvaldez', "I'd keep 0.", id: 611, at: approved),
            ]),
            threadOn(43, [
              commentBy(
                'tvaldez',
                'Nit: one name for both.',
                id: 621,
                at: approved,
              ),
            ]),
          ],
        ),
      );
    });

    testWidgets(
      'when Conversation is clicked in its list, '
      "then tvaldez's answer stands under your comment, over the card that approves.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        final tops = topsOf(tester, [
          talkWords('Could it stay null?'),
          talkWords("I'd keep 0."),
          inConversation(find.text('Approved')),
          talkWords('Looks good to me.'),
        ]);
        expect(tops, orderedEquals(List.of(tops)..sort()));
      },
    );

    testWidgets(
      'when Conversation is clicked in its list, '
      'then the card that approves says under its words that it replied to 1 comment, above.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        final tops = topsOf(tester, [
          inConversation(find.text('Approved')),
          talkWords('Looks good to me.'),
          inConversation(find.text('Replied to 1 comment, above')),
          inConversation(find.text('Line 43  picker.dart')),
        ]);
        expect(tops, orderedEquals(List.of(tops)..sort()));
      },
    );

    testWidgets(
      'when what the approving card says it replied to is clicked in Conversation, '
      'then the answer stands in its ring.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);

        await tester.tap(
          inConversation(find.text('Replied to 1 comment, above')),
        );
        await settle(tester);

        expect(ringRound(tester, "I'd keep 0."), 1.0);
      },
    );

    testWidgets(
      'when Conversation is clicked in its list, '
      'then what tvaldez wrote on line 43 stands whole under its place, which names the line and the file alone.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        final tops = topsOf(tester, [
          inConversation(find.text('Line 43  picker.dart')),
          talkWords('Nit: one name for both.'),
        ]);
        expect(tops, orderedEquals(List.of(tops)..sort()));
      },
    );
  });

  group(
    'Given PR #212, tvaldez commenting "Nit: one name for both." on line 43, you answering "I\'d keep both." and "They differ." in two paragraphs, and tvaldez "Fine by me." after you,',
    () {
      late FakeBackend backend;

      setUp(() {
        final asked = DateTime.utc(2026, 11, 21, 12);
        final yours = DateTime.utc(2026, 11, 22, 12);
        final theirs = DateTime.utc(2026, 11, 23, 12);
        backend = PullReview.backend(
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
              answerBy('tvaldez', comment: 632, thread: 621, at: theirs),
            ],
            threads: [
              threadOn(43, [
                commentBy(
                  'tvaldez',
                  'Nit: one name for both.',
                  id: 621,
                  at: asked,
                ),
                commentBy(
                  'you-there',
                  "I'd keep both.\n\nThey differ.",
                  id: 631,
                  at: yours,
                ),
                commentBy('tvaldez', 'Fine by me.', id: 632, at: theirs),
              ]),
            ],
          ),
        );
      });

      testWidgets(
        'when Conversation is clicked in its list, '
        'then your answer is one line under the comment, and theirs stands whole under it.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await openConversation(tester);

          final tops = topsOf(tester, [
            talkWords('Nit: one name for both.'),
            inConversation(
              find.text("You  Nov 22 · I'd keep both. They differ."),
            ),
            inConversation(find.text('tvaldez  Nov 23')),
            talkWords('Fine by me.'),
          ]);
          expect(tops, orderedEquals(List.of(tops)..sort()));
        },
      );

      testWidgets('when your answer is clicked in Conversation, '
          "then its thread stands open in the code, in Conversation's place.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);

        await tester.tap(talkWords("I'd keep both. They differ."));
        await letPageSettle(tester);

        expect(
          (
            conversation: conversation.evaluate().length,
            thread: inReviewCode(
              find.byType(GitHubThreadCard),
            ).evaluate().length,
          ),
          (conversation: 0, thread: 1),
        );
      });
    },
  );

  testWidgets(
    'Given PR #212, your comment "Could it stay null?" on line 13, outdated since and resolved on GitHub, and mira-k\'s answer "It stays null now.", '
    'when Conversation is clicked in its list, '
    'then the answer stands under your comment, whose line says it is outdated and resolved.',
    (tester) async {
      final asked = DateTime.utc(2026, 11, 22, 16);
      final answered = DateTime.utc(2026, 11, 23, 12);
      await startWithReview(
        tester,
        PullReview.backend(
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
              threadOn(
                13,
                [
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
                ],
                outdated: true,
                resolved: true,
              ),
            ],
          ),
        ),
      );
      await openReviewExpanded(tester);

      await openConversation(tester);

      final row = inConversation(
        find.text('Outdated  picker.dart · Could it stay null?'),
      );
      expect(
        (
          resolved:
              tester.getCenter(inConversation(find.text('Resolved'))).dy ==
              tester.getCenter(row).dy,
          under:
              tester.getTopLeft(talkWords('It stays null now.')).dy >
              tester.getBottomLeft(row).dy,
        ),
        (resolved: true, under: true),
      );
    },
  );

  testWidgets(
    'Given PR #212, whose Conversation holds mira-k\'s answer "It stays null now." and not the review whose comment it answers, "Could it stay null?" on line 13, '
    'when Conversation is clicked in its list, '
    'then the answer keeps a card of its own, which says mira-k replied, over the comment it answers in one line.',
    (tester) async {
      final asked = DateTime.utc(2026, 11, 22, 16);
      final answered = DateTime.utc(2026, 11, 23, 12);
      await startWithReview(
        tester,
        PullReview.backend(
          github: ReviewGitHub(
            login: 'you-there',
            talk: [
              PullReview.description,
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
        ),
      );
      await openReviewExpanded(tester);

      await openConversation(tester);

      final tops = topsOf(tester, [
        inConversation(find.text('mira-k  replied · Nov 23')),
        inConversation(find.text('Line 13  picker.dart · Could it stay null?')),
        talkWords('It stays null now.'),
      ]);
      expect(tops, orderedEquals(List.of(tops)..sort()));
    },
  );

  testWidgets(
    'Given PR #212, whose Conversation holds your review of line 13 and not the one that began line 43\'s thread, and mira-k answering both in one review, "It stays null now." and "Read once and kept.", '
    'when Conversation is clicked in its list, '
    'then the first stands under your comment, and the second in a card of its own, which says it replied to 1 comment, above.',
    (tester) async {
      final asked = DateTime.utc(2026, 11, 22, 16);
      final answered = DateTime.utc(2026, 11, 23, 12);
      await startWithReview(
        tester,
        PullReview.backend(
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
              reviewBy(
                'mira-k',
                at: answered,
                state: ReviewTalkState.commented,
                threads: [601, 602],
                comments: [611, 612],
              ),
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
              threadOn(43, [
                commentBy('you-there', 'Read it once?', id: 602, at: asked),
                commentBy(
                  'mira-k',
                  'Read once and kept.',
                  id: 612,
                  at: answered,
                ),
              ]),
            ],
          ),
        ),
      );
      await openReviewExpanded(tester);

      await openConversation(tester);

      final tops = topsOf(tester, [
        talkWords('Could it stay null?'),
        talkWords('It stays null now.'),
        inConversation(find.text('mira-k  replied · Nov 23')),
        inConversation(find.text('Replied to 1 comment, above')),
        inConversation(find.text('Line 43  picker.dart · Read it once?')),
        talkWords('Read once and kept.'),
      ]);
      expect(tops, orderedEquals(List.of(tops)..sort()));
    },
  );

  testWidgets(
    "Given PR #212 from a server that doesn't say a review's comments, your comment \"Could it stay null?\" on line 13 answered by mira-k, "
    'when Conversation is clicked in its list, '
    'then your review and theirs each have the thread as one line, as before.',
    (tester) async {
      final asked = DateTime.utc(2026, 11, 22, 16);
      final answered = DateTime.utc(2026, 11, 23, 12);
      await startWithReview(
        tester,
        PullReview.backend(
          github: ReviewGitHub(
            login: 'you-there',
            talk: [
              PullReview.description,
              reviewBy(
                'you-there',
                at: asked,
                state: ReviewTalkState.commented,
                threads: [601],
                comments: null,
              ),
              reviewBy(
                'mira-k',
                at: answered,
                state: ReviewTalkState.commented,
                threads: [601],
                comments: null,
              ),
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
        ),
      );
      await openReviewExpanded(tester);

      await openConversation(tester);

      expect(
        inConversation(find.text('Line 13  picker.dart · Could it stay null?')),
        findsNWidgets(2),
      );
    },
  );

  testWidgets(
    "Given PR #212, your comment on line 42, and mira-k's answer suggesting `if (model == state) return state;` in its place, "
    'when Conversation is clicked in its list, '
    'then the answer stands as the change it makes to line 42.',
    (tester) async {
      final asked = DateTime.utc(2026, 11, 22, 16);
      final answered = DateTime.utc(2026, 11, 23, 12);
      await startWithReview(
        tester,
        PullReview.backend(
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
              threadOn(42, [
                commentBy('you-there', 'Return it?', id: 601, at: asked),
                commentBy(
                  'mira-k',
                  '```suggestion\n    if (model == state) return state;\n```',
                  id: 611,
                  at: answered,
                ),
              ]),
            ],
          ),
        ),
      );
      await openReviewExpanded(tester);

      await openConversation(tester);

      final change = tester.widget<SuggestedChange>(
        inConversation(find.byType(SuggestedChange)),
      );
      expect(
        (was: change.was, now: change.now),
        (
          was: '    if (model == state) return;',
          now: '    if (model == state) return state;',
        ),
      );
    },
  );

  group(
    'Given PR #212 in its Conversation, your comment "Could it stay null?" on line 13 with no answer yet, and twenty comments after it,',
    () {
      final asked = DateTime.utc(2026, 11, 22, 16);
      final answered = DateTime.utc(2026, 11, 23, 12);
      late FakeBackend backend;

      /// The PR as GitHub has it, with mira-k's [answer] on line 13 when
      /// given.
      ReviewGitHub gitHubWith({String? answer}) => ReviewGitHub(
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
          for (var n = 1; n <= 20; n++)
            ReviewTalk(
              kind: ReviewTalkKind.comment,
              who: 'tvaldez',
              at: asked.add(Duration(minutes: n)),
              body: 'Comment $n on the picker.',
            ),
          if (answer != null)
            answerBy('mira-k', comment: 611, thread: 601, at: answered),
        ],
        threads: [
          threadOn(13, [
            commentBy('you-there', 'Could it stay null?', id: 601, at: asked),
            if (answer != null)
              commentBy('mira-k', answer, id: 611, at: answered),
          ]),
        ],
      );

      setUp(() => backend = PullReview.backend(github: gitHubWith()));

      testWidgets('when mira-k\'s answer "It stays null now." comes, '
          'then it opens in under your comment, a step taller at each frame.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);

        backend.tellReview(
          PullReview.reviewOf(github: gitHubWith(answer: 'It stays null now.')),
        );
        final answer = talkWords('It stays null now.');
        await framesUntilFound(tester, answer);
        double opened() => tester.getSize(foldAround(answer)).height;
        final heights = [
          opened(),
          ...await eachFrame(tester, motionLimit, opened),
        ];

        expect(heights, stepsEachFrameTo(heights.last));
      });

      testWidgets(
        "when you've scrolled to the first of the twenty comments and mira-k's answer \"It stays null now.\" comes, "
        'then that comment stays where it stands.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openConversation(tester);
          final reading = talkWords('Comment 1 on the picker.');
          await Scrollable.ensureVisible(tester.element(reading));
          await letPageSettle(tester);
          final stood = tester.getTopLeft(reading).dy;

          backend.tellReview(
            PullReview.reviewOf(
              github: gitHubWith(answer: 'It stays null now.'),
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(tester.getTopLeft(reading).dy, moreOrLessEquals(stood));
        },
      );
    },
  );

  testWidgets(
    'Given PR #212, tvaldez commenting on thirty of its lines in one review, and Conversation scrolled to what they wrote on line 15, '
    'when mira-k\'s answer "It stays null now." comes on line 1, '
    'then what tvaldez wrote on line 15 stands where it stood at every frame.',
    (tester) async {
      final backend = PullReview.backend(
        github: commentedOn(lines: 30, answer: null),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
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
