import 'dart:async';

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show GitHubThreadCard, NoteCard, PageBar;
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show FaceOf;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show DraftedBy, YourReviewCard;
import 'package:ruddr_flutter/src/shell/review_history.dart'
    show HistoryMark, HistoryMarkKind;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewProgress;
import 'package:ruddr_flutter/src/shell/review_post.dart' show PostReviewSheet;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/first_click.dart';

import '../support/begun.dart' show heldIn;
import '../support/handed_view.dart' show closeRuddr;
import '../support/keys.dart' show pressKey;
import '../support/long_lists.dart' show positionIn, takeListToFoot;
import '../support/motion.dart' show midMotion, motionLimit, settle;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_details.dart' show groundsAsFramesPass;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/wait_faces.dart' show agentFacesIn;
import 'review_itself_test.dart' show cardInList, itselfLine, openItsThread;
import 'review_threads_test.dart' show line13, tall;

// A PR's review (S258; A190; review.md, *One review for every source*: "A PR
// only adds its own parts: Conversation, GitHub's threads and Post
// review"): its list starts with Conversation, which shows the PR as GitHub
// keeps it in the code's place, its people's faces from GitHub, your review
// at its foot; Post review stands on its head, faded while nothing waits,
// and opens its sheet, which lists what leaves in order and as whom, and
// sends it once on your click.

/// [finder] in your review's card at Conversation's foot.
Finder yourReviewCard(Finder finder) =>
    find.descendant(of: find.byType(YourReviewCard), matching: finder);

/// Your review's box, while its pencil edits its summary in place.
Finder get yourReviewBox => yourReviewCard(find.byType(EditableText));

/// Clicks the pencil on your review's head, writes [words] in its box in
/// place of the summary's, saves them, and waits out what each moves.
Future<void> editSummaryTo(WidgetTester tester, String words) async {
  await tester.tap(yourReviewCard(find.bySemanticsLabel('Edit')));
  await letPageSettle(tester);
  await tester.enterText(yourReviewBox, words);
  await tester.pump();
  await tester.tap(yourReviewCard(find.text(DraftInPlace.saveLabel)));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group("Given PR #212's review, its Conversation as GitHub keeps it,", () {
    late FakeBackend backend;

    setUp(() => backend = PullReview.backend());

    testWidgets('when it opens given the window, '
        "then Conversation is its list's first row, above its progress.", (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      expect(
        tester.getBottomLeft(conversationRow).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(inReviewList(find.byType(ReviewProgress))).dy,
        ),
      );
    });

    testWidgets(
      "when its card's Open review is clicked in Design pages' chat, "
      'then it opens beside the chat on its Conversation, what the PR says first (github-prs/p3 A).',
      (tester) async {
        await startWithReview(tester, backend);

        await tester.tap(find.text('Open review'));
        await letPageSettle(tester);
        await letPageSettle(tester);

        expect(
          inConversation(
            find.textContaining(
              PullReview.description.body!,
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when Conversation is clicked in its list, '
      "then fxschwartz's description, the push, tvaldez's review, the comment and the force push stand in that order.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        final tops = topsOf(tester, [
          inConversation(
            find.textContaining('keeps the model you pick', findRichText: true),
          ),
          inConversation(find.text('F. Schwartz pushed 1 commit a1a1a1a')),
          inConversation(
            find.textContaining('One question on the pick', findRichText: true),
          ),
          inConversation(
            find.textContaining('Answered on the lines', findRichText: true),
          ),
          inConversation(find.text('fxschwartz force-pushed')),
        ]);
        expect(tops, orderedEquals(List.of(tops)..sort()));
      },
    );

    testWidgets('when Conversation is clicked in its list, '
        "then fxschwartz's force push leads with History's dashed ring.", (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await openConversation(tester);

      expect(
        tester
            .widget<HistoryMark>(
              find.descendant(
                of: find
                    .ancestor(
                      of: inConversation(find.text('fxschwartz force-pushed')),
                      matching: find.byType(Row),
                    )
                    .first,
                matching: find.byType(HistoryMark),
              ),
            )
            .kind,
        HistoryMarkKind.push,
      );
    });

    testWidgets(
      'when Conversation is clicked in its list, '
      "then tvaldez's review is tagged Commented and links its thread on lines 42 to 43 of picker.dart.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        expect(
          (
            tag: inConversation(find.text('Commented')).evaluate().length,
            link: inConversation(
              find.text(
                'Lines 42–43  picker.dart · '
                'Why return when the model is picked already?',
              ),
            ).evaluate().length,
          ),
          (tag: 1, link: 1),
        );
      },
    );

    testWidgets(
      "when tvaldez's link to lines 42 to 43 is clicked in Conversation, "
      "then the code shows the picker's line 42 in Conversation's place.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);

        await tester.tap(
          inConversation(
            find.textContaining('Lines 42–43', findRichText: true),
          ),
        );
        await letPageSettle(tester);

        expect(
          (
            conversation: conversation.evaluate().length,
            line: codeLine('    if (model == state) return;').evaluate().length,
          ),
          (conversation: 0, line: 1),
        );
      },
    );

    testWidgets(
      "when tvaldez's link to lines 42 to 43 is clicked in Conversation, and the frames pass as the code goes there, "
      "then its card stands open under them, and the picker's line 42 keeps its one ground at every frame (L723).",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);

        await tester.tap(
          inConversation(
            find.textContaining('Lines 42–43', findRichText: true),
          ),
        );
        final drawn = await groundsAsFramesPass(
          tester,
          ['    if (model == state) return;'],
          frames: 24,
          step: Motion.full.short ~/ 4,
        );

        expect(
          (
            card: tester.any(inReviewCode(find.byType(GitHubThreadCard))),
            drawn: drawn.single,
          ),
          (card: true, drawn: (grounds: 1, flash: 0.0)),
        );
      },
    );

    testWidgets(
      'when Conversation is clicked in its list, '
      "then fxschwartz's face is asked of GitHub at the description's avatar.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        expect(
          inConversation(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Image &&
                  widget.image is NetworkImage &&
                  (widget.image as NetworkImage).url == PullReview.authorFace,
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when Conversation is clicked in its list, '
      "then each face shows its person's initials while its avatar doesn't load, FX for fxschwartz and TV for tvaldez.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        expect(
          (
            fx: inConversation(find.text('FX')).evaluate().length,
            tv: inConversation(find.text('TV')).evaluate().length,
          ),
          (fx: 2, tv: 1),
        );
      },
    );

    testWidgets('when it opens given the window, '
        'then Post review on its head is faded.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      expect(tester.widget<Button>(postOnHead).onPressed, isNull);
    });

    testWidgets(
      'when Draft comment is clicked on your review in Conversation, '
      "then the review's agent is asked for its summary, in your review's summary's thread.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);

        await tester.tap(inConversation(find.text('Draft comment')));
        await letPageSettle(tester);

        expect(
          [
            for (final (page, entry) in backend.pageNotes)
              (page, entry.kind, entry.path, entry.asksDraft),
          ],
          [(ReviewPage.id, PageEntryKind.note, 'summary', true)],
        );
      },
    );
  });

  testWidgets(
    "Given PR #212's Conversation at 14:31 on 6 November, your login fxschwartz, which opened it the day before, force-pushed at 13:10 and commented at 13:20, tvaldez's review of 3 November between them, "
    'when Conversation is clicked in its list, '
    'then yours say You, each says its hour that day, Yesterday or its date, and tvaldez is named (L719).',
    (tester) async {
      final backend = PullReview.backend(
        github: ReviewGitHub(
          login: 'FXSchwartz',
          talk: [
            ReviewTalk(
              kind: ReviewTalkKind.description,
              who: 'fxschwartz',
              at: DateTime(2026, 11, 5, 9),
              body: 'The picker keeps the model you pick.',
            ),
            ReviewTalk(
              kind: ReviewTalkKind.review,
              who: 'tvaldez',
              at: DateTime(2026, 11, 3, 9),
              body: 'Reads well.',
            ),
            ReviewTalk(
              kind: ReviewTalkKind.forcePush,
              who: 'fxschwartz',
              at: DateTime(2026, 11, 6, 13, 10),
              commits: const [ReviewPage.second],
            ),
            ReviewTalk(
              kind: ReviewTalkKind.comment,
              who: 'fxschwartz',
              at: DateTime(2026, 11, 6, 13, 20),
              body: 'Answered on the lines.',
            ),
          ],
          threads: const [],
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await openConversation(tester);

      expect(
        [
          for (final said in [
            'You  opened it · Yesterday',
            'tvaldez  reviewed · Nov 3',
            'You force-pushed',
            '13:10',
            'You  commented · 13:20',
          ])
            inConversation(find.text(said)).evaluate().length,
        ],
        [1, 1, 1, 1, 1],
      );
    },
  );

  testWidgets(
    "Given PR #212's Conversation holding two force pushes by fxschwartz in one second, to c2c2c2c then to a1a1a1a, "
    'when Conversation is clicked in its list, '
    'then both force pushes stand in it.',
    (tester) async {
      final pushedAt = DateTime.utc(2026, 11, 23, 10);
      final backend = PullReview.backend(
        github: ReviewGitHub(
          talk: [
            PullReview.description,
            ReviewTalk(
              kind: ReviewTalkKind.forcePush,
              who: 'fxschwartz',
              at: pushedAt,
              commits: const [ReviewPage.second],
            ),
            ReviewTalk(
              kind: ReviewTalkKind.forcePush,
              who: 'fxschwartz',
              at: pushedAt,
              commits: const [ReviewPage.first],
            ),
          ],
          threads: [PullReview.thread],
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await openConversation(tester);

      expect(
        inConversation(find.text('fxschwartz force-pushed')),
        findsNWidgets(2),
      );
    },
  );

  testWidgets(
    "Given PR #212's Conversation holding fxschwartz's force push to c2c2c2c over a1a1a1a and d4d4d4d, the two commits it replaced, "
    'when Conversation is clicked in its list, '
    'then its line says fxschwartz force-pushed, 2 commits replaced, a1a1a1a and d4d4d4d (S374).',
    (tester) async {
      final backend = PullReview.backend(
        github: ReviewGitHub(
          talk: [
            PullReview.description,
            ReviewTalk(
              kind: ReviewTalkKind.forcePush,
              who: 'fxschwartz',
              at: DateTime.utc(2026, 11, 23, 10),
              commits: const [ReviewPage.second],
              replaced: const [
                ReviewPage.first,
                'd4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4',
              ],
            ),
          ],
          threads: [PullReview.thread],
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await openConversation(tester);

      expect(
        inConversation(
          find.text(
            'fxschwartz force-pushed: 2 commits replaced a1a1a1a d4d4d4d',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the review with your summary drafted, The pick reads well. written in your review's box in its place, "
    "when you quit Ruddr, open the review's Conversation again and save what your review's box holds, "
    'then the server keeps it as your edit of the summary.',
    (tester) async {
      final backend = PullReview.backend(
        thread: [
          ReviewPage.note,
          PullReview.summaryAsked,
          PullReview.summaryDrafted,
        ],
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await openConversation(tester);
      await tester.tap(yourReviewCard(find.bySemanticsLabel('Edit')));
      await letPageSettle(tester);
      await tester.enterText(yourReviewBox, 'The pick reads well.');
      await tester.pump();

      await closeRuddr(tester);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await openConversation(tester);
      await tester.tap(yourReviewCard(find.text(DraftInPlace.saveLabel)));
      await letPageSettle(tester);

      expect(
        [
          for (final (_, entry) in backend.reviewDrafts)
            (entry.note, entry.words, entry.byYou),
        ],
        [('n8', 'The pick reads well.', true)],
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, forty comments in its Conversation, "
    "and your summary drafted, The pick reads well. written in your review's box, its caret moved back before well., "
    'when Conversation is taken to its top and back to its foot, '
    "then your review's box still holds the focus, its caret before well.",
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [
            ReviewPage.note,
            PullReview.summaryAsked,
            PullReview.summaryDrafted,
          ],
          github: ReviewGitHub(
            talk: [
              PullReview.description,
              for (var n = 1; n <= 40; n++)
                ReviewTalk(
                  kind: ReviewTalkKind.comment,
                  who: 'tvaldez',
                  at: DateTime.utc(2026, 11, 22, 16, n),
                  body: 'Comment $n on the picker.',
                ),
            ],
            threads: [PullReview.thread],
          ),
        ),
      );
      await openReviewExpanded(tester);
      await openConversation(tester);
      await takeListToFoot(tester, conversation);
      await tester.tap(yourReviewCard(find.bySemanticsLabel('Edit')));
      await letPageSettle(tester);
      await tester.enterText(yourReviewBox, 'The pick reads well.');
      for (final _ in 'well.'.split('')) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      }
      await tester.pump();

      positionIn(tester, conversation).jumpTo(0);
      await settle(tester);
      await takeListToFoot(tester, conversation);

      final field =
          yourReviewBox.evaluate().singleOrNull?.widget as EditableText?;
      expect(
        (
          focused: field?.focusNode.hasFocus,
          caret: field?.controller.selection,
        ),
        (
          focused: true,
          caret: TextSelection.collapsed(offset: 'The pick reads '.length),
        ),
      );
    },
  );

  group('Given the review with your summary and a comment on lines 42 to 43 drafted, '
      "and Post's sheet holding two comments on lines and a reply,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PullReview.backend(
        thread: [
          ReviewPage.note,
          PullReview.summaryAsked,
          PullReview.summaryDrafted,
          PullReview.lineDrafted,
        ],
        sheet: PullReview.sheetOf(),
      ),
    );

    testWidgets('when it opens given the window, '
        'then Post review on its head counts the one comment it sends.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      expect(
        tester.getSemantics(
          find.descendant(
            of: inReview(find.byType(PageBar)),
            matching: find.bySemanticsLabel(PostReviewSheet.title),
          ),
        ),
        isSemantics(
          label: PostReviewSheet.title,
          isButton: true,
          isEnabled: true,
          value: '1',
        ),
      );
    });

    testWidgets(
      'when Conversation is clicked in its list, '
      'then your review carries its pencil on its head and no Draft comment on its foot.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        expect(
          (
            pencil: yourReviewCard(
              find.bySemanticsLabel('Edit'),
            ).evaluate().length,
            draftComment: yourReviewCard(
              find.text('Draft comment'),
            ).evaluate().length,
          ),
          (pencil: 1, draftComment: 0),
        );
      },
    );

    testWidgets(
      "when Conversation is clicked in its list, and the pencil on your review's head, "
      'then your review holds a box in place of its words, the summary its agent drafted in it.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);

        await tester.tap(yourReviewCard(find.bySemanticsLabel('Edit')));
        await letPageSettle(tester);

        expect(
          tester.widget<EditableText>(yourReviewBox).controller.text,
          PullReview.summaryDrafted.words,
        );
      },
    );

    testWidgets(
      "when Conversation is clicked in its list, the pencil on your review's head, and its words saved changed, "
      'then the server keeps them as your edit of the summary.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);

        await editSummaryTo(tester, 'The pick reads well.');

        expect(
          [
            for (final (_, entry) in backend.reviewDrafts)
              (entry.note, entry.words, entry.byYou),
          ],
          [('n8', 'The pick reads well.', true)],
        );
      },
    );

    testWidgets(
      "when Conversation is clicked in its list, the pencil on your review's head, and its words saved changed, "
      "then your review reads them as you edited them, no longer drafted by its agent.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);

        await editSummaryTo(tester, 'The pick reads well.');

        expect(
          (
            words: yourReviewCard(
              find.textContaining('The pick reads well.', findRichText: true),
            ).evaluate().length,
            edited: yourReviewCard(
              find.text('as you edited it'),
            ).evaluate().length,
            drafted: yourReviewCard(
              find.textContaining('drafted by'),
            ).evaluate().length,
            box: yourReviewBox.evaluate().length,
          ),
          (words: 1, edited: 1, drafted: 0, box: 0),
        );
      },
    );

    testWidgets(
      "when Conversation is clicked in its list, the pencil on your review's head, other words written in its box and Escape pressed, "
      'then your review holds the summary its agent drafted again, its box gone and nothing sent.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);
        await tester.tap(yourReviewCard(find.bySemanticsLabel('Edit')));
        await letPageSettle(tester);
        await tester.enterText(yourReviewBox, 'Not this.');
        await tester.pump();

        await pressKey(tester, LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          (
            words: yourReviewCard(
              find.textContaining(
                'The pick reads well; one early return',
                findRichText: true,
              ),
            ).evaluate().length,
            box: yourReviewBox.evaluate().length,
            sent: backend.reviewDrafts.length,
          ),
          (words: 1, box: 0, sent: 0),
        );
      },
    );

    testWidgets('when Conversation is clicked in its list, '
        'then your review at its foot holds the summary its agent drafted.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await openConversation(tester);

      expect(
        inConversation(
          find.textContaining(
            'The pick reads well; one early return',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'when Conversation is clicked in its list, '
      "then your review says drafted by Design pages, with Design pages' face (A432; n33).",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        final by = yourReviewCard(find.byType(DraftedBy));
        expect(
          (
            name: find
                .descendant(of: by, matching: find.text('Design pages'))
                .evaluate()
                .length,
            face: tester.widget<FaceOf>(agentFacesIn(by)).chat,
          ),
          (name: 1, face: ReviewPage.chat.id),
        );
      },
    );

    testWidgets(
      'when Post review on its head is clicked and the first frame after draws, '
      "then its sheet stands at its full width above the window's top, from where it comes down (corners/p2 A).",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(postOnHead);
        await tester.pump();
        final first = tester.getRect(postSheet);
        await tester.pump(motionLimit);
        final rest = tester.getRect(postSheet);

        // What it shows comes as it reads the review: its width alone is
        // whole from the first frame.
        expect(first.width, moreOrLessEquals(rest.width));
        expect(first.bottom, lessThanOrEqualTo(precisionErrorTolerance));
        expect(rest.top, greaterThan(first.top));
      },
    );

    testWidgets(
      "when Conversation is clicked in its list, Post review at your review's foot is clicked and the first frame after draws, "
      "then its sheet stands at its full width above the window's top, from where it comes down (corners/p2 A).",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);
        await tester.ensureVisible(postInConversation);
        await letPageSettle(tester);

        await tester.tap(postInConversation);
        await tester.pump();
        final first = tester.getRect(postSheet);
        await tester.pump(motionLimit);
        final rest = tester.getRect(postSheet);

        // What it shows comes as it reads the review: its width alone is
        // whole from the first frame.
        expect(first.width, moreOrLessEquals(rest.width));
        expect(first.bottom, lessThanOrEqualTo(precisionErrorTolerance));
        expect(rest.top, greaterThan(first.top));
      },
    );

    testWidgets(
      'when Post review on its head is clicked while GitHub reads the sheet, and the sheet comes before it has come down, '
      'then its top goes on down from where it stood, never back up (corners/p2 A).',
      (tester) async {
        final read = Completer<void>();
        backend.reviewPostSheetHeld = read.future;
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(postOnHead);
        await tester.pump();
        await tester.pump(midMotion);
        final before = tester.getRect(postSheet);
        read.complete();
        await tester.pump();
        await tester.pump();
        final after = tester.getRect(postSheet);

        // What came grew it on its way.
        expect(after.height, greaterThan(before.height));
        expect(after.top, greaterThanOrEqualTo(before.top));
      },
    );

    testWidgets(
      'when Post review on its head is clicked, its sheet closed with Escape once it shows its drafts, and Post review clicked again while GitHub reads the sheet, '
      "then its first frame stands with its foot on the window's top, from its own height (corners/p2 A).",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openPostSheet(tester);
        final whole = tester.getRect(postSheet);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        final read = Completer<void>();
        addTearDown(read.complete);
        backend.reviewPostSheetHeld = read.future;

        await tester.tap(postOnHead);
        await tester.pump();
        final first = tester.getRect(postSheet);

        // It opens shorter than it closed, its drafts on their way.
        expect(first.height, lessThan(whole.height));
        expect(first.bottom, moreOrLessEquals(0));
      },
    );

    testWidgets(
      'when Post review on its head is clicked, '
      'then its sheet lists the comment on lines 12 to 13, the one on lines 42 to 43, then the reply, in that order.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openPostSheet(tester);

        final tops = topsOf(tester, [
          inPostSheet(
            find.textContaining('Watch the pick here', findRichText: true),
          ),
          inPostSheet(
            find.textContaining('Return before keeping it', findRichText: true),
          ),
          inPostSheet(
            find.textContaining(
              'a second pick of the same model',
              findRichText: true,
            ),
          ),
        ]);
        expect(tops, orderedEquals(List.of(tops)..sort()));
      },
    );

    testWidgets(
      'when Post review on its head is clicked, '
      'then its sheet says it goes as you-there on acme/rocket-sled, and whom GitHub notifies.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openPostSheet(tester);

        expect(
          inPostSheet(
            find.text(
              'As you-there, on acme/rocket-sled. '
              'GitHub notifies fxschwartz and tvaldez.',
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when Post review on its head is clicked, '
      "then its sheet marks the comment whose file a later commit changes, and says where the review lands.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openPostSheet(tester);

        expect(
          (
            touched: inPostSheet(
              find.text('Its file changed since'),
            ).evaluate().length,
            lands: inPostSheet(
              find.text('Lands on c2c2c2c.'),
            ).evaluate().length,
          ),
          (touched: 1, lands: 1),
        );
      },
    );

    testWidgets(
      'when Post review is clicked on its sheet twice while GitHub answers, '
      "then the review is posted once, as a comment with its summary and the sheet's stamp.",
      (tester) async {
        final answer = Completer<void>();
        backend.reviewPostHeld = answer.future;
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openPostSheet(tester);

        await tester.tap(postOnSheet);
        await tester.pump();
        await tester.tap(postOnSheet, warnIfMissed: false);
        await tester.pump();
        answer.complete();
        await letPageSettle(tester);

        expect(backend.reviewsPosted, [
          (
            page: ReviewPage.id,
            verdict: ReviewVerdict.comment,
            summary: 'The pick reads well.',
            stamp: 'stamp-212',
          ),
        ]);
      },
    );

    testWidgets('when Post review is clicked on its sheet, '
        'then the sheet closes.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await openPostSheet(tester);

      await tester.tap(postOnSheet);
      await letPageSettle(tester);

      expect(postSheet, findsNothing);
    });

    testWidgets(
      'when Approve is picked and Post review is clicked on its sheet, '
      'then the review is posted approving.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openPostSheet(tester);

        await tester.tap(inPostSheet(find.text('Approve')));
        await tester.pump();
        await tester.tap(postOnSheet);
        await letPageSettle(tester);

        expect(
          [for (final post in backend.reviewsPosted) post.verdict],
          [ReviewVerdict.approve],
        );
      },
    );
  });

  group(
    "Given the review with a comment drafted, Post's sheet opened on its summary, The pick reads well.,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          sheet: PullReview.sheetOf(summary: 'The pick reads well.'),
        );
      });

      Future<void> openIt(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openPostSheet(tester);
      }

      /// Closes the sheet, has its summary drafted again, and opens it.
      Future<void> draftAgainMeanwhile(WidgetTester tester) async {
        await pressKey(tester, LogicalKeyboardKey.escape);
        await letPageSettle(tester);
        backend.reviewPostSheets[ReviewPage.id] = PullReview.sheetOf(
          summary: 'Drafted again: hold it.',
          stamp: 'stamp-213',
        );
        await openPostSheet(tester);
      }

      testWidgets(
        'when the sheet is closed, its summary drafted again, and Post review clicked on the sheet opened again, '
        'then the review is posted with the summary as drafted last.',
        (tester) async {
          await openIt(tester);

          await draftAgainMeanwhile(tester);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [for (final post in backend.reviewsPosted) post.summary],
            ['Drafted again: hold it.'],
          );
        },
      );

      testWidgets(
        'when Ready to merge. is written as the summary, the sheet closed, its summary drafted again and the sheet opened again, '
        'then its box holds Ready to merge.',
        (tester) async {
          await openIt(tester);
          await tester.enterText(
            inPostSheet(find.byType(EditableText)),
            'Ready to merge.',
          );
          await tester.pump();

          await draftAgainMeanwhile(tester);

          expect(
            heldIn(tester, inPostSheet(find.byType(EditableText))),
            'Ready to merge.',
          );
        },
      );

      testWidgets(
        'when the summary is emptied and Post review clicked on its sheet, '
        'then the review is posted with no summary.',
        (tester) async {
          await openIt(tester);

          await tester.enterText(inPostSheet(find.byType(EditableText)), '');
          await tester.pump();
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [for (final post in backend.reviewsPosted) post.summary],
            [''],
          );
        },
      );
    },
  );

  group(
    'Given the review with a comment drafted, the server refusing its first Post before sending any of it as the pending comments moved, its sheet then read at stamp-213 with its summary drafted again,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          sheet: PullReview.sheetOf(summary: 'The pick reads well.'),
        );
        backend.reviewPostRefusals[ReviewPage.id] = [
          'your pending comments moved on GitHub: Post sent nothing',
        ];
        backend.reviewPostSheetsAfter[ReviewPage.id] = PullReview.sheetOf(
          summary: 'The pick reads well, its early return explained.',
          stamp: 'stamp-213',
        );
      });

      testWidgets('when Post review is clicked on its sheet, '
          'then the sheet stays open, saying why.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openPostSheet(tester);

        await tester.tap(postOnSheet);
        await letPageSettle(tester);

        expect(
          inPostSheet(
            find.text(
              'your pending comments moved on GitHub: Post sent nothing',
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when Post review is clicked on its sheet twice, the sheet read again between, '
        'then the second Post goes with the stamp read again.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openPostSheet(tester);

          await tester.tap(postOnSheet);
          await letPageSettle(tester);
          await tester.pump(Clicks.within);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [for (final post in backend.reviewsPosted) post.stamp],
            ['stamp-212', 'stamp-213'],
          );
        },
      );

      testWidgets(
        'when Approve is picked, My review of the changed code written as the summary and Post review clicked on its sheet twice, '
        'then the second Post goes approving, with the summary you wrote.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openPostSheet(tester);

          await tester.tap(inPostSheet(find.text('Approve')));
          await tester.enterText(
            inPostSheet(find.byType(EditableText)),
            'My review of the changed code.',
          );
          await tester.pump();
          await tester.tap(postOnSheet);
          await letPageSettle(tester);
          await tester.pump(Clicks.within);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [
              for (final post in backend.reviewsPosted)
                (post.verdict, post.summary),
            ],
            [
              (ReviewVerdict.approve, 'My review of the changed code.'),
              (ReviewVerdict.approve, 'My review of the changed code.'),
            ],
          );
        },
      );

      testWidgets(
        'when Post review is clicked on its sheet twice, its summary left as drafted, '
        'then the second Post goes with the summary as the sheet opened with it.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openPostSheet(tester);

          await tester.tap(postOnSheet);
          await letPageSettle(tester);
          await tester.pump(Clicks.within);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [for (final post in backend.reviewsPosted) post.summary],
            ['The pick reads well.', 'The pick reads well.'],
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review with a comment drafted, the server failing its first Post before any write as GitHub can't be read, "
    'when Approve is picked, Ready to merge written as the summary and Post review clicked on its sheet twice, '
    'then the second Post goes approving, with the summary you wrote.',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.note, PullReview.lineDrafted],
        sheet: PullReview.sheetOf(summary: 'The pick reads well.'),
      );
      backend.reviewPostRefusals[ReviewPage.id] = [
        "GitHub can't be read: connection reset",
      ];
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await openPostSheet(tester);

      await tester.tap(inPostSheet(find.text('Approve')));
      await tester.enterText(
        inPostSheet(find.byType(EditableText)),
        'Ready to merge.',
      );
      await tester.pump();
      await tester.tap(postOnSheet);
      await letPageSettle(tester);
      await tester.pump(Clicks.within);
      await tester.tap(postOnSheet);
      await letPageSettle(tester);

      expect(
        [
          for (final post in backend.reviewsPosted)
            (post.verdict, post.summary),
        ],
        [
          (ReviewVerdict.approve, 'Ready to merge.'),
          (ReviewVerdict.approve, 'Ready to merge.'),
        ],
      );
    },
  );

  group(
    'Given the review with a comment drafted, the server refusing its first Post as GitHub took the review but not its reply, its sheet then holding the reply alone,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          sheet: PullReview.sheetOf(),
        );
        backend.reviewPostRefusals[ReviewPage.id] = [
          'GitHub took your review, but not your reply on picker.dart 43: '
              'try again. It and the replies after it stay drafts',
        ];
        backend.reviewPostSheetsAfter[ReviewPage.id] = PullReview.sheetOf(
          comments: const [],
          summary: null,
          stamp: 'reply-alone',
        );
      });

      testWidgets(
        'when Approve is picked, Ready to merge written as the summary and Post review clicked on its sheet twice, '
        'then the second Post goes approving, with the summary you wrote, to the sheet read again.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openPostSheet(tester);

          await tester.tap(inPostSheet(find.text('Approve')));
          await tester.enterText(
            inPostSheet(find.byType(EditableText)),
            'Ready to merge.',
          );
          await tester.pump();
          await tester.tap(postOnSheet);
          await letPageSettle(tester);
          await tester.pump(Clicks.within);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [
              for (final post in backend.reviewsPosted)
                (post.verdict, post.summary, post.stamp),
            ],
            [
              (ReviewVerdict.approve, 'Ready to merge.', 'stamp-212'),
              (ReviewVerdict.approve, 'Ready to merge.', 'reply-alone'),
            ],
          );
        },
      );
    },
  );

  group(
    "Given the review with a comment drafted, the server's answer to its first Post lost on its way after 30 seconds,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          sheet: PullReview.sheetOf(),
        );
        backend.reviewPostRefusals[ReviewPage.id] = [
          TimeoutException('reviews.post', const Duration(seconds: 30)),
        ];
      });

      testWidgets(
        'when Post review is clicked on its sheet, '
        "then the sheet stays open, saying the server didn't answer in 30 s.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openPostSheet(tester);

          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            inPostSheet(find.text("The server didn't answer in 30 s")),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Post review is clicked on its sheet, '
          'then its sheet is read again.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openPostSheet(tester);

        await tester.tap(postOnSheet);
        await letPageSettle(tester);

        expect(backend.reviewPostSheetReads[ReviewPage.id], 2);
      });

      testWidgets(
        'when Approve is picked, Ready to merge written as the summary and Post review clicked on its sheet twice, '
        'then the second Post goes approving, with the summary you wrote.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openPostSheet(tester);

          await tester.tap(inPostSheet(find.text('Approve')));
          await tester.enterText(
            inPostSheet(find.byType(EditableText)),
            'Ready to merge.',
          );
          await tester.pump();
          await tester.tap(postOnSheet);
          await letPageSettle(tester);
          await tester.pump(Clicks.within);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [
              for (final post in backend.reviewsPosted)
                (post.verdict, post.summary),
            ],
            [
              (ReviewVerdict.approve, 'Ready to merge.'),
              (ReviewVerdict.approve, 'Ready to merge.'),
            ],
          );
        },
      );
    },
  );

  testWidgets(
    'Given the review given the window, with your note on it, '
    "when Threads and the review's row are clicked in its list, "
    "then its card stands alone in the code's place, and none in the list (review-r5's Threads).",
    (tester) async {
      final backend = PullReview.backend(thread: [ReviewPage.itselfNote]);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await openItsThread(tester);

      expect(
        (
          alone: inThreadAlone(find.byType(NoteCard)).evaluate().length,
          list: cardInList.evaluate().length,
        ),
        (alone: 1, list: 0),
      );
    },
  );

  testWidgets(
    'Given the review with your note on it, its line in the chat, the review itself still on its way, '
    "when its note's line is clicked in the chat, and the review comes, "
    'then the note stands open at the top of Conversation.',
    (tester) async {
      // Held in the test's own time, which its pumps move.
      final arrives = Completer<void>();
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(sentUpTo: 9),
        view: ReviewPage.viewOf([ReviewPage.itselfNote]),
        lines: [ReviewPage.itselfLine],
        review: PullReview.reviewOf(),
      )..reviewsHeld = arrives.future;
      await startWithReview(tester, backend);

      await tester.tap(itselfLine);
      await letPageSettle(tester);
      arrives.complete();
      await letPageSettle(tester);

      expect(inConversation(find.byType(NoteCard)), findsOneWidget);
    },
  );

  group(
    "Given the review with a comment drafted, its sheet read as fxschwartz, the PR's author,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          sheet: PullReview.sheetOf(login: 'fxschwartz'),
        ),
      );

      testWidgets(
        'when Post review on its head is clicked, '
        'then its sheet offers Comment alone, saying a PR of yours posts as a comment.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await openPostSheet(tester);

          expect(
            (
              approve: inPostSheet(find.text('Approve')).evaluate().length,
              says: inPostSheet(
                find.text('GitHub takes only comments on your own PR'),
              ).evaluate().length,
            ),
            (approve: 0, says: 1),
          );
        },
      );
    },
  );

  group(
    'Given your review begun on GitHub with one comment, its sheet landing 2 commits behind the head, one draft here waiting behind it,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          github: PullReview.githubOf(
            pending: const ReviewPending(
              id: 77,
              commit: ReviewPage.first,
              comments: [PullReview.firstComment],
            ),
          ),
          sheet: PullReview.sheetOf(
            comments: const [PullReview.firstComment],
            replies: const [],
            pendingId: 77,
            past: 2,
            waiting: 1,
          ),
        ),
      );

      testWidgets(
        'when Post review on its head is clicked, '
        'then its sheet says where it lands, and that the draft here stays for the next one.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await openPostSheet(tester);

          expect(
            (
              lands: inPostSheet(
                find.text('Lands on c2c2c2c, 2 commits behind the head.'),
              ).evaluate().length,
              waits: inPostSheet(
                find.text(
                  'The review you began on GitHub is posted first. 1 draft here '
                  'stays for the next one.',
                ),
              ).evaluate().length,
            ),
            (lands: 1, waits: 1),
          );
        },
      );
    },
  );

  // Going to a thread, its card open under its lines says where the code is:
  // nothing lights them (review/p4 A; L723).
  group(
    "Given PR #212's review given a window 1600 tall, tvaldez's thread on the picker's lines 13 to 42, across its two changes,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          github: PullReview.githubOf(
            threads: [
              ReviewGitHubThread(
                id: 501,
                path: ReviewPage.picker,
                line: 42,
                startLine: 13,
                side: CodeSide.head,
                commit: ReviewPage.second,
                comments: PullReview.thread.comments,
              ),
            ],
          ),
        ),
      );

      testWidgets(
        'when Threads and its row are clicked in its list, and the frames pass as the code goes there, '
        "then its card stands open under them, and the picker's line 13 and line 42 keep their one ground at every frame (L723).",
        (tester) async {
          await startWithReview(tester, backend, size: tall);
          await openReviewExpanded(tester);
          await tester.tap(threadsKey);
          await letPageSettle(tester);

          await tester.tap(inReviewList(findWords('Lines 13–42  picker.dart')));
          final drawn = await groundsAsFramesPass(
            tester,
            [line13, '    if (model == state) return;'],
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            [
              for (final line in drawn)
                (
                  card: tester.any(inReviewCode(find.byType(GitHubThreadCard))),
                  drawn: line,
                ),
            ],
            [
              (card: true, drawn: (grounds: 1, flash: 0.0)),
              (card: true, drawn: (grounds: 1, flash: 0.0)),
            ],
          );
        },
      );

      testWidgets(
        "when tvaldez's link to lines 13 to 42 is clicked in Conversation, and the frames pass as the code goes there, "
        "then its card stands open under them, and the picker's line 13 and line 42 keep their one ground at every frame (L723).",
        (tester) async {
          await startWithReview(tester, backend, size: tall);
          await openReviewExpanded(tester);
          await openConversation(tester);

          await tester.tap(
            inConversation(
              find.textContaining('Lines 13–42', findRichText: true),
            ),
          );
          final drawn = await groundsAsFramesPass(
            tester,
            [line13, '    if (model == state) return;'],
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            [
              for (final line in drawn)
                (
                  card: tester.any(inReviewCode(find.byType(GitHubThreadCard))),
                  drawn: line,
                ),
            ],
            [
              (card: true, drawn: (grounds: 1, flash: 0.0)),
              (card: true, drawn: (grounds: 1, flash: 0.0)),
            ],
          );
        },
      );
    },
  );
}
