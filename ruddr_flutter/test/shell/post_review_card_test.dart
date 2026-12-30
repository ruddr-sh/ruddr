import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart' show DraftInPlace;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ReviewConversation;
import 'package:ruddr_flutter/src/shell/review_post.dart'
    show ReviewPostSheetHost;

import '../support/begun.dart' show heldIn;
import '../support/code_read.dart' show readLineAt, topOf;
import '../support/drafts_in_place.dart' show pressInDraft, writeInDraft;
import '../support/keys.dart' show pressKey;
import '../support/motion.dart' show eachFrame, motionLimit, settle;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show setWindowSize;
import '../support/post_cards.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart' show readsSemantics;
import '../support/thread_cards.dart' show gitHubCardOfNote;

// Post review's card (A725; review.md, *Post review, from its button*;
// post-review/p1 A): it grows from its button and stands beside the code,
// which stays in use; your verdict and a word for the whole come first, then
// each comment by its first two lines, a click from its place in the code.

/// The review given the window on harbor.dart, whose code has the card's room
/// beside it.
Future<void> openBeside(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewOnFile(tester, 'harbor.dart');
}

/// The review docked beside its chat on harbor.dart, with room for the code
/// alone.
Future<void> openDocked(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewDockedOnFile(tester, 'harbor.dart');
}

/// The summary's box on the card.
Finder get summaryBox => inPostSheet(find.byType(EditableText));

/// What each Post review sent, its verdict and its summary.
List<(ReviewVerdict, String)> sent(FakeBackend backend) => [
  for (final post in backend.reviewsPosted) (post.verdict, post.summary),
];

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window on harbor.dart, three comments drafted on two of its files,",
    () {
      late FakeBackend backend;

      setUp(() => backend = harborBackend(comments: threeComments));

      testWidgets(
        'when Post review on its bar is clicked and the frames pass, '
        "then the card grows under the button to its whole size, its top and its end where they stay, its end on the button's (post-review/p1 A).",
        (tester) async {
          await openBeside(tester, backend);

          await tester.tap(postOnHead);
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => tester.getRect(postSheet),
          );

          final button = tester.getRect(postOnHead);
          final rest = frames.last;
          expect(
            (
              grows: frames.first.width < rest.width,
              under: rest.top >= button.bottom,
              onItsEnd: (rest.right - button.right).abs() < .5,
              stays: frames.every(
                (each) => (each.topRight - rest.topRight).distance < .5,
              ),
            ),
            (grows: true, under: true, onItsEnd: true, stays: true),
          );
        },
      );

      testWidgets(
        'and line 120 at the top of the code, '
        'when Post review on its bar is clicked and the frames pass, '
        'then line 120 stands where it stood in every frame (post-review/p1 A).',
        (tester) async {
          await openBeside(tester, backend);
          await readLineAt(tester, reviewCode, 'line120', under: 5);
          final stood = topOf(tester, codeLine('line120'));

          await tester.tap(postOnHead);
          final tops = await eachFrame(
            tester,
            motionLimit,
            () => topOf(tester, codeLine('line120')),
          );

          expect(tops, everyElement(moreOrLessEquals(stood, epsilon: .5)));
        },
      );

      testWidgets('when Post review on its bar is clicked, '
          'then the code ends before the card.', (tester) async {
        await openBeside(tester, backend);

        await openPostSheet(tester);

        expect(
          tester.getRect(reviewCodeView).right,
          lessThanOrEqualTo(tester.getRect(postSheet).left),
        );
      });

      testWidgets(
        'when Post review on its bar is clicked and a line of the code is, '
        'then the card stays open (post-review/p1 A).',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);

          await tester.tap(codeLine('line5'));
          await letPageSettle(tester);

          expect(postSheet, findsOneWidget);
        },
      );

      testWidgets('when Post review on its bar is clicked twice, '
          'then the card folds back, the code as wide as it was.', (
        tester,
      ) async {
        await openBeside(tester, backend);
        final wide = tester.getRect(reviewCodeView).width;

        await openPostSheet(tester);
        await openPostSheet(tester);

        expect(
          (
            cards: postSheet.evaluate().length,
            code: tester.getRect(reviewCodeView).width,
          ),
          (cards: 0, code: wide),
        );
      });

      testWidgets(
        'when Post review on its bar is clicked, and the × of the card, '
        'then the card is gone.',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);

          await tester.tap(postCardClose);
          await letPageSettle(tester);

          expect(postSheet, findsNothing);
        },
      );

      testWidgets(
        'when Post review on its bar is clicked, a line of the code is, and Escape is pressed, '
        'then the card is gone, the review still there.',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);
          await tester.tap(codeLine('line5'));
          await letPageSettle(tester);

          await pressKey(tester, LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(
            (
              cards: postSheet.evaluate().length,
              reviews: theReview.evaluate().length,
            ),
            (cards: 0, reviews: 1),
          );
        },
      );

      testWidgets(
        'when Approve is picked on the card, Ready to land. written, the card closed and opened again, and Post review clicked on it, '
        'then the review is posted approving, with those words.',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);
          await tester.tap(inPostSheet(find.text('Approve')));
          await tester.enterText(summaryBox, 'Ready to land.');
          await tester.pump();

          await tester.tap(postCardClose);
          await letPageSettle(tester);
          await openPostSheet(tester);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(sent(backend), [(ReviewVerdict.approve, 'Ready to land.')]);
        },
      );

      testWidgets(
        'when Approve is picked on the card, the review posted, and one more comment drafted, '
        'then the card opens on Comment again.',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);
          await tester.tap(inPostSheet(find.text('Approve')));
          await tester.pump();
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          backend.tellPage(
            ReviewPage.id,
            backend
                .pageViewOf(ReviewPage.id)!
                .gained(draftOf('n1', 'One more thing.')),
          );
          await letPageSettle(tester);
          await openPostSheet(tester);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [for (final (verdict, _) in sent(backend)) verdict],
            [ReviewVerdict.approve, ReviewVerdict.comment],
          );
        },
      );

      testWidgets(
        'when Post review on its bar is clicked, '
        'then the verdict stands first, then the summary, then harbor.dart with its two comments, then tide.dart with its one (post-review/p1 A; A725).',
        (tester) async {
          await openBeside(tester, backend);

          await openPostSheet(tester);

          final tops = [
            tester.getTopLeft(inPostSheet(find.text('Approve'))).dy,
            tester.getTopLeft(summaryBox).dy,
            postFileTop(tester, 'harbor.dart'),
            tester.getTopLeft(postLine('Say why it waits here.')).dy,
            tester.getTopLeft(postLine('Close it on every way out.')).dy,
            postFileTop(tester, 'tide.dart'),
            tester.getTopLeft(postLine('Name the tide it reads.')).dy,
          ];
          expect(tops, orderedEquals(List.of(tops)..sort()));
        },
      );

      testWidgets(
        'when Post review on its bar is clicked, '
        "then each file's name is there once, with how many comments it has.",
        (tester) async {
          await openBeside(tester, backend);

          await openPostSheet(tester);

          int saying(String words) => inPostSheet(
            find.text(words, findRichText: true),
          ).evaluate().length;
          expect(
            (
              harbor: saying('harbor.dart'),
              two: saying('2 comments'),
              tide: saying('tide.dart'),
              one: saying('1 comment'),
            ),
            (harbor: 1, two: 1, tide: 1, one: 1),
          );
        },
      );

      testWidgets(
        'when Post review on its bar is clicked, '
        "then only who it goes as stands by its button, with your face's initials.",
        (tester) async {
          await openBeside(tester, backend);

          await openPostSheet(tester);

          expect(
            (
              as: inPostSheet(find.text('As you-there')).evaluate().length,
              where: inPostSheet(
                find.textContaining('rocket-sled'),
              ).evaluate().length,
              notified: inPostSheet(
                find.textContaining('notifies'),
              ).evaluate().length,
            ),
            (as: 1, where: 0, notified: 0),
          );
        },
      );

      testWidgets(
        "when Post review on its bar is clicked, and line 150's comment on the card, "
        'then the code shows line 150 with its thread open, you in it, and the card stays open, its line lit (post-review/p1 A).',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);

          await pressPostLine(tester, 'Close it on every way out.');

          expect(
            (
              line: codeLine('line150').hitTestable().evaluate().length,
              inIt: inThreadOf(tester, 'n2'),
              lit: isPicked(tester, 'Close it on every way out.'),
            ),
            (line: 1, inIt: true, lit: true),
          );
        },
      );

      testWidgets(
        "when line 150's comment is clicked on the card, and ↓ pressed, "
        "then tide.dart's comment is lit and the code is at its line 30.",
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);
          await pressPostLine(tester, 'Close it on every way out.');

          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await letPageSettle(tester);
          // The code goes to another file, whose lines are laid out first.
          await settle(tester);

          expect(
            (
              lit: isPicked(tester, 'Name the tide it reads.'),
              line: codeLine('line30 of tide').hitTestable().evaluate().length,
              inIt: inThreadOf(tester, 'n3'),
            ),
            (lit: true, line: 1, inIt: true),
          );
        },
      );

      testWidgets(
        "when line 150's comment is clicked on the card, and ↑ pressed, "
        'then the comment on lines 20 to 21 is lit and the code is at them.',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);
          await pressPostLine(tester, 'Close it on every way out.');

          await pressKey(tester, LogicalKeyboardKey.arrowUp);
          await letPageSettle(tester);

          expect(
            (
              lit: isPicked(tester, 'Say why it waits here.'),
              line: codeLine('line21').hitTestable().evaluate().length,
              inIt: inThreadOf(tester, 'n1'),
            ),
            (lit: true, line: 1, inIt: true),
          );
        },
      );

      testWidgets(
        'and the card open, Approve picked and Ready to land. written, '
        'when its agent drafts a comment on line 60, '
        'then the card lists it, and Post review sends your verdict and your words, at what was read again.',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);
          await tester.tap(inPostSheet(find.text('Approve')));
          await tester.enterText(summaryBox, 'Ready to land.');
          await tester.pump();
          final fourth = commentOn(
            harborFile,
            60,
            60,
            'Say which boat.',
            note: 'n4',
          );

          backend.reviewPostSheets[ReviewPage.id] = PullReview.sheetOf(
            comments: [...threeComments, fourth],
            replies: const [],
            summary: 'The harbor reads well.',
            stamp: 'stamp-213',
          );
          var view = backend.pageViewOf(ReviewPage.id)!;
          for (final entry in entriesOf(fourth)) {
            view = view.gained(entry);
          }
          backend.tellPage(ReviewPage.id, view);
          await letPageSettle(tester);
          final listed = postLine('Say which boat.').evaluate().length;
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            (listed: listed, posted: backend.reviewsPosted.single),
            (
              listed: 1,
              posted: (
                page: ReviewPage.id,
                verdict: ReviewVerdict.approve,
                summary: 'Ready to land.',
                stamp: 'stamp-213',
              ),
            ),
          );
        },
      );

      testWidgets(
        "and line 150's comment picked on the card, "
        'when that comment is edited in the code to Close it in a finally. and saved, '
        'then its line on the card reads that, the card open all along (post-review/p1 A).',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);
          await pressPostLine(tester, 'Close it on every way out.');
          final inCode = gitHubCardOfNote('n2');

          await tester.tap(
            find
                .descendant(of: inCode, matching: find.bySemanticsLabel('Edit'))
                .hitTestable(),
          );
          await letPageSettle(tester);
          final whileEdited = postSheet.evaluate().length;
          await writeInDraft(tester, inCode, 'Close it in a finally.');
          // What GitHub's read gives once the server has your edit.
          backend.reviewPostSheets[ReviewPage.id] = PullReview.sheetOf(
            comments: [
              threeComments.first,
              commentOn(
                harborFile,
                150,
                150,
                'Close it in a finally.',
                note: 'n2',
              ),
              threeComments.last,
            ],
            replies: const [],
            stamp: 'stamp-213',
          );
          await pressInDraft(tester, inCode, DraftInPlace.saveLabel);

          expect(
            (
              edited: [
                for (final (_, entry) in backend.reviewDrafts)
                  '${entry.note} ${entry.words}',
              ].join(', '),
              open: whileEdited,
              before: postLine('Close it on every way out.').evaluate().length,
              now: postLine('Close it in a finally.').evaluate().length,
            ),
            (edited: 'n2 Close it in a finally.', open: 1, before: 0, now: 1),
          );
        },
      );

      testWidgets(
        "and the card open, its agent's next draft on its way, "
        "when GitHub can't be read again as it comes, "
        'then the card keeps what it lists, saying why, and Post review takes no click.',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);

          backend.reviewPostSheets.remove(ReviewPage.id);
          backend.tellPage(
            ReviewPage.id,
            backend
                .pageViewOf(ReviewPage.id)!
                .gained(draftOf('n2', 'Close it in a finally.')),
          );
          await letPageSettle(tester);
          await tester.tap(postOnSheet, warnIfMissed: false);
          await letPageSettle(tester);

          expect(
            (
              listed: postLine('Close it on every way out.').evaluate().length,
              why: inPostSheet(
                find.text('GitHub is off on this server'),
              ).evaluate().length,
              posted: backend.reviewsPosted.length,
            ),
            (listed: 1, why: 1, posted: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window on its Conversation, its Post card open beside it, "
    'when the window is narrowed at once until the card stands over it and the frames pass, '
    'then Conversation has its least room in every one (A725).',
    (tester) async {
      await startWithReview(tester, harborBackend(comments: threeComments));
      await openReviewExpanded(tester);
      await openPostSheet(tester);
      final talk = find.byType(ReviewConversation);
      final beside =
          tester.getRect(talk).right <= tester.getRect(postSheet).left;

      setWindowSize(tester, const Size(1000, 800));
      final widths = await eachFrame(
        tester,
        motionLimit,
        () => tester.getSize(talk).width,
      );

      expect(
        (
          beside: beside,
          over: tester.getRect(postSheet).overlaps(tester.getRect(talk)),
          least: widths.every((wide) => wide >= ReviewPostSheetHost.codeLeast),
        ),
        (beside: true, over: true, least: true),
      );
    },
  );

  group(
    "Given PR #212's review docked beside its chat on harbor.dart, with no room for the code beside the card, three comments drafted,",
    () {
      late FakeBackend backend;

      setUp(() => backend = harborBackend(comments: threeComments));

      testWidgets('when Post review on its bar is clicked, '
          'then the card stands over the code, which stays as wide.', (
        tester,
      ) async {
        await openDocked(tester, backend);
        final code = tester.getRect(reviewCodeView);

        await openPostSheet(tester);

        expect(
          (
            code: tester.getRect(reviewCodeView).width,
            over: tester.getRect(postSheet).overlaps(code),
          ),
          (code: code.width, over: true),
        );
      });

      testWidgets(
        "when line 150's comment is clicked on the card, "
        'then the card folds, and the code shows line 150 with its thread open, you in it (post-review/p1 A).',
        (tester) async {
          await openDocked(tester, backend);
          await openPostSheet(tester);

          await pressPostLine(tester, 'Close it on every way out.');

          expect(
            (
              cards: postSheet.evaluate().length,
              line: codeLine('line150').hitTestable().evaluate().length,
              inIt: inThreadOf(tester, 'n2'),
            ),
            (cards: 0, line: 1, inIt: true),
          );
        },
      );

      testWidgets(
        "when Approve is picked, Ready to land. written, line 150's comment clicked on the card, and Post review on the bar, "
        'then the card is back with your words, that comment lit, and your verdict to post.',
        (tester) async {
          await openDocked(tester, backend);
          await openPostSheet(tester);
          await tester.tap(inPostSheet(find.text('Approve')));
          await tester.enterText(summaryBox, 'Ready to land.');
          await tester.pump();

          await pressPostLine(tester, 'Close it on every way out.');
          await openPostSheet(tester);
          final back = (
            words: heldIn(tester, summaryBox),
            lit: isPicked(tester, 'Close it on every way out.'),
          );
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            (back: back, sent: backend.reviewsPosted.single.verdict),
            (
              back: (words: 'Ready to land.', lit: true),
              sent: ReviewVerdict.approve,
            ),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review, three comments and the summary The harbor reads well. drafted,",
    () {
      late FakeBackend backend;

      setUp(() => backend = harborBackend(comments: threeComments));

      /// What GitHub's read gives from now on: the summary [summary], stamped
      /// [stamp].
      void drafts(String summary, {required String stamp}) =>
          backend.reviewPostSheets[ReviewPage.id] = PullReview.sheetOf(
            comments: threeComments,
            replies: const [],
            summary: summary,
            stamp: stamp,
          );

      testWidgets(
        "when the card opens while GitHub is slow, an agent's draft has it read again, the first read comes with the old summary, then the second with Hold it for the tide., and Post review is clicked, "
        "then the review goes with the second read's summary and stamp.",
        (tester) async {
          final first = Completer<void>();
          final second = Completer<void>();
          backend.reviewPostSheetHeld = first.future;
          await openBeside(tester, backend);
          await tester.tap(postOnHead);
          await tester.pump();
          backend.reviewPostSheetHeld = second.future;
          backend.tellPage(
            ReviewPage.id,
            backend
                .pageViewOf(ReviewPage.id)!
                .gained(draftOf('n2', 'Close it in a finally.')),
          );
          await tester.pump();
          await tester.pump();

          first.complete();
          await tester.pump();
          drafts('Hold it for the tide.', stamp: 'stamp-213');
          second.complete();
          await letPageSettle(tester);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            (
              reads: backend.reviewPostSheetReads[ReviewPage.id],
              posted: [
                for (final post in backend.reviewsPosted)
                  '${post.stamp} ${post.summary}',
              ].join(', '),
            ),
            (reads: 2, posted: 'stamp-213 Hold it for the tide.'),
          );
        },
      );

      testWidgets(
        'when its summary is emptied on the card, the card closed with its × and opened again, '
        'then the summary is empty still (post-review/p1 A).',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);
          await tester.enterText(summaryBox, '');
          await tester.pump();

          await tester.tap(postCardClose);
          await letPageSettle(tester);
          await openPostSheet(tester);

          expect(heldIn(tester, summaryBox), '');
        },
      );

      testWidgets(
        "and the review docked, line 150's comment clicked on the card, and Hold it for the tide. drafted meanwhile, "
        'when the card is opened again while GitHub is slow, its summary emptied there, the read comes, and Post review is clicked, '
        'then the review goes with no summary, at what was read.',
        (tester) async {
          await openDocked(tester, backend);
          await openPostSheet(tester);
          await pressPostLine(tester, 'Close it on every way out.');
          drafts('Hold it for the tide.', stamp: 'stamp-213');
          final read = Completer<void>();
          backend.reviewPostSheetHeld = read.future;

          await openPostSheet(tester);
          final stood = heldIn(tester, summaryBox);
          await tester.enterText(summaryBox, '');
          await tester.pump();
          read.complete();
          await letPageSettle(tester);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            (
              stood: stood,
              posted: [
                for (final post in backend.reviewsPosted)
                  (post.stamp, post.summary),
              ].join(', '),
            ),
            (stood: 'The harbor reads well.', posted: '(stamp-213, )'),
          );
        },
      );

      testWidgets(
        "and the review docked, line 150's comment clicked on the card, and Hold it for the tide. drafted meanwhile, "
        'when the card is opened again while GitHub is slow, its summary changed there and put back, the read comes, and Post review is clicked, '
        'then the review goes with the summary you put back, at what was read.',
        (tester) async {
          await openDocked(tester, backend);
          await openPostSheet(tester);
          await pressPostLine(tester, 'Close it on every way out.');
          drafts('Hold it for the tide.', stamp: 'stamp-213');
          final read = Completer<void>();
          backend.reviewPostSheetHeld = read.future;

          await openPostSheet(tester);
          await tester.enterText(summaryBox, 'The harbor reads well, mostly.');
          await tester.pump();
          await tester.enterText(summaryBox, 'The harbor reads well.');
          await tester.pump();
          read.complete();
          await letPageSettle(tester);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [
              for (final post in backend.reviewsPosted)
                (post.stamp, post.summary),
            ],
            [('stamp-213', 'The harbor reads well.')],
          );
        },
      );

      testWidgets(
        'when its summary is emptied on the card, the card closed, Hold it for the tide. drafted in its place, and the card opened again, '
        'then the summary reads Hold it for the tide.',
        (tester) async {
          await openBeside(tester, backend);
          await openPostSheet(tester);
          await tester.enterText(summaryBox, '');
          await tester.pump();

          await tester.tap(postCardClose);
          await letPageSettle(tester);
          drafts('Hold it for the tide.', stamp: 'stamp-213');
          await openPostSheet(tester);

          expect(heldIn(tester, summaryBox), 'Hold it for the tide.');
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review, forty comments drafted, its Post card scrolled to the last, "
    'when its × is clicked, and Post review on its bar, '
    'then the last comment stands where it stood (post-review/p1 A).',
    (tester) async {
      final backend = harborBackend(
        comments: [
          for (var n = 1; n <= 40; n++)
            commentOn(harborFile, n * 5, n * 5, 'Comment $n.', note: 'n$n'),
        ],
      );
      await openBeside(tester, backend);
      await openPostSheet(tester);
      await tester.ensureVisible(postLine('Comment 40.'));
      await letPageSettle(tester);
      final stood = topOf(tester, postLine('Comment 40.'));

      await tester.tap(postCardClose);
      await letPageSettle(tester);
      await openPostSheet(tester);

      expect(
        topOf(tester, postLine('Comment 40.')),
        moreOrLessEquals(stood, epsilon: .5),
      );
    },
  );

  testWidgets(
    "Given PR #212's review, one comment drafted on ten lines of words and one on three, "
    'when Post review on its bar is clicked, '
    'then the long one takes no more room on the card than the short one (post-review/p1 A).',
    (tester) async {
      final backend = harborBackend(
        comments: [
          commentOn(
            harborFile,
            20,
            20,
            [
              'Say why it waits here, and not over there by the gate, where '
                  'the tide comes in first.',
              for (var n = 2; n <= 10; n++) 'And this is line $n.',
            ].join('\n\n'),
            note: 'n1',
          ),
          commentOn(
            harborFile,
            150,
            150,
            'Close it on every way out of the harbor, the early one too, as '
            'the gate is left up.\n\nAnd the lamp.\n\nAnd the bell.',
            note: 'n2',
          ),
        ],
      );
      await openBeside(tester, backend);

      await openPostSheet(tester);

      expect(
        tester.getSize(postLine('Say why it waits here')).height,
        tester.getSize(postLine('Close it on every way out')).height,
      );
    },
  );

  testWidgets(
    "Given PR #212's review, tide.dart's comment on lines that changed since, and harbor.dart's file changed by a later commit, "
    'when Post review on its bar is clicked, '
    "then tide.dart's stands first, saying to draft it again, harbor.dart's says its file changed under its words, and Post review takes no click.",
    (tester) async {
      final backend = harborBackend(
        comments: [
          commentOn(
            harborFile,
            150,
            150,
            'Close it on every way out.',
            note: 'n2',
            touched: true,
          ),
          commentOn(
            tideFile,
            30,
            30,
            'Name the tide it reads.',
            note: 'n3',
            moved: true,
          ),
        ],
      );
      await openBeside(tester, backend);

      await openPostSheet(tester);
      await tester.tap(postOnSheet, warnIfMissed: false);
      await letPageSettle(tester);

      double top(String words) => tester
          .getTopLeft(
            inPostSheet(find.textContaining(words, findRichText: true)),
          )
          .dy;
      expect(
        (
          first:
              postFileTop(tester, 'tide.dart') <
              postFileTop(tester, 'harbor.dart'),
          why:
              top('Its lines changed: draft it again') <
              top('Name the tide it reads.'),
          changed:
              top('Its file changed since') > top('Close it on every way out.'),
          posted: backend.reviewsPosted.length,
        ),
        (first: true, why: true, changed: true, posted: 0),
      );
    },
  );

  testWidgets(
    "Given PR #212's review, its comments drafted 2 commits before its head, "
    'when Post review on its bar is clicked, '
    'then 2 commits came since stands by its button, in place of who it goes as.',
    (tester) async {
      final backend = harborBackend(comments: threeComments, past: 2);
      await openBeside(tester, backend);

      await openPostSheet(tester);

      expect(
        (
          came: inPostSheet(
            find.text('2 commits came since'),
          ).evaluate().length,
          as: inPostSheet(find.text('As you-there')).evaluate().length,
        ),
        (came: 1, as: 0),
      );
    },
  );

  testWidgets(
    "Given PR #212's review, its card open with Approve picked and Ready to land. written, "
    'when a third commit comes to the PR, '
    'then the card says so by its button, your words as you wrote them.',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.note, PullReview.lineDrafted],
        sheet: PullReview.sheetOf(replies: const []),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await openPostSheet(tester);
      await tester.tap(inPostSheet(find.text('Approve')));
      await tester.enterText(summaryBox, 'Ready to land.');
      await tester.pump();

      backend.reviewPostSheets[ReviewPage.id] = PullReview.sheetOf(
        replies: const [],
        past: 1,
        stamp: 'stamp-213',
      );
      backend.tellReview(PullReview.atThird());
      await letPageSettle(tester);

      expect(
        (
          came: inPostSheet(find.text('1 commit came since')).evaluate().length,
          words: heldIn(tester, summaryBox),
        ),
        (came: 1, words: 'Ready to land.'),
      );
    },
  );

  testWidgets(
    "Given PR #212's review, one begun on GitHub with a comment on line 150, and a draft here behind it, "
    'when Post review on its bar is clicked, and that comment on the card, '
    'then a line over it says the one on GitHub goes first, and the code shows line 150.',
    (tester) async {
      final begun = commentOn(
        harborFile,
        150,
        150,
        'Close it on every way out.',
        id: 77,
      );
      final backend = harborBackend(
        comments: [begun],
        github: PullReview.githubOf(
          threads: const [],
          pending: ReviewPending(
            id: 77,
            commit: ReviewPage.second,
            comments: [begun],
          ),
        ),
        pendingId: 77,
        waiting: 1,
      );
      await openBeside(tester, backend);
      await openPostSheet(tester);
      final said = tester.getTopLeft(
        inPostSheet(
          find.text(
            'The review you began on GitHub is posted first. 1 draft here '
            'stays for the next one.',
          ),
        ),
      );

      await pressPostLine(tester, 'Close it on every way out.');

      expect(
        (
          over: said.dy < tester.getTopLeft(postLine('Close it')).dy,
          line: codeLine('line150').hitTestable().evaluate().length,
        ),
        (over: true, line: 1),
      );
    },
  );

  testWidgets(
    "Given PR #212's review on harbor.dart, a reply of yours drafted in tvaldez's thread on its line 60, "
    'when Post review on its bar is clicked, and that reply on the card, '
    'then it stands under harbor.dart as a reply, and the code shows line 60.',
    (tester) async {
      final backend = harborBackend(
        comments: [threeComments.first],
        github: PullReview.githubOf(
          threads: [
            ReviewGitHubThread(
              id: 501,
              path: harborFile,
              line: 60,
              side: CodeSide.head,
              commit: ReviewPage.second,
              comments: PullReview.thread.comments,
            ),
          ],
        ),
      );
      await backend.commentOnGitHub(ReviewPage.id, 501, 'It waits for ice.');
      await openBeside(tester, backend);
      await readLineAt(tester, reviewCode, 'line150', under: 5);
      await openPostSheet(tester);

      await pressPostLine(tester, 'It waits for ice.');

      expect(
        (
          counted: inPostSheet(
            find.text('1 comment, 1 reply'),
          ).evaluate().length,
          line: codeLine('line60').hitTestable().evaluate().length,
        ),
        (counted: 1, line: 1),
      );
    },
  );

  group(
    "Given PR #212's review given the window, in Conversation, three comments drafted,",
    () {
      late FakeBackend backend;

      setUp(() => backend = harborBackend(comments: threeComments));

      /// Clicks Post review at your review's foot there; where that stood.
      Future<Rect> openThere(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);
        await tester.ensureVisible(postInConversation);
        await letPageSettle(tester);
        final button = tester.getRect(postInConversation);
        await tester.tap(postInConversation);
        await letPageSettle(tester);
        return button;
      }

      testWidgets(
        "when Post review at your review's foot is clicked, "
        "then the card stands by that button, its end on the button's, and Conversation keeps its width (corners/p1 C).",
        (tester) async {
          final button = await openThere(tester);

          final card = tester.getRect(postSheet);
          expect(
            (
              by: card.top >= button.bottom || card.bottom <= button.top,
              onItsEnd: (card.right - button.right).abs() < .5,
              stays: tester.getRect(postInConversation) == button,
            ),
            (by: true, onItsEnd: true, stays: true),
          );
        },
      );

      testWidgets(
        "when Post review at your review's foot is clicked, line 150's comment on the card, and the frames pass, "
        "then the one card goes on open from there to under the bar's button, never back, and the code ends before it.",
        (tester) async {
          await openThere(tester);
          final stood = tester.getRect(postSheet);

          await tester.tap(postLine('Close it on every way out.'));
          final frames = await eachFrame(
            tester,
            motionLimit * 2,
            () => tester.getRect(postSheet),
          );
          await letPageSettle(tester);

          final button = tester.getRect(postOnHead);
          final card = tester.getRect(postSheet);
          // How much of its way is left, whichever of the two is higher.
          final way = (card.top - stood.top).sign;
          final left = [
            for (final each in [stood, ...frames]) (card.top - each.top) * way,
          ];
          expect(
            (
              onItsWay: left.any((each) => each > 1 && each < left.first - 1),
              neverBack: [
                for (final (at, each) in left.indexed.skip(1))
                  if (each > left[at - 1] + .5) each,
              ].length,
              under: card.top >= button.bottom,
              onItsEnd: (card.right - button.right).abs() < .5,
              besideCode: tester.getRect(reviewCodeView).right <= card.left,
              line: codeLine('line150').hitTestable().evaluate().length,
            ),
            (
              onItsWay: true,
              neverBack: 0,
              under: true,
              onItsEnd: true,
              besideCode: true,
              line: 1,
            ),
          );
        },
      );

      testWidgets("when Post review at your review's foot is clicked twice, "
          'then the card is gone.', (tester) async {
        await openThere(tester);

        await tester.tap(postInConversation);
        await letPageSettle(tester);

        expect(postSheet, findsNothing);
      });
    },
  );
}
