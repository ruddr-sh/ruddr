import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhonePill;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/begun.dart' show heldIn;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/post_cards.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_phone_test.dart' show phoneThreads;
import 'review_pull_test.dart' show postAtFoot;

// Post review's sheet on the phone (A725; review.md, *Post review, from its
// button*): the card's order, in a sheet; a tap on a comment goes to it in the
// code, whose foot has Post review then, back to the sheet as you left it.

/// Opens the review and its sheet from its list's foot.
Future<void> openSheet(WidgetTester tester, FakeBackend backend) async {
  await openReviewOnPhone(tester, backend);
  await tester.tap(postAtFoot);
  await letPageSettle(tester);
}

/// Opens the review's Conversation, and its sheet from your review's foot there.
Future<void> openFromConversation(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await openReviewOnPhone(tester, backend);
  await openConversation(tester);
  await tester.ensureVisible(postInConversation);
  await letPageSettle(tester);
  await tester.tap(postInConversation);
  await letPageSettle(tester);
}

/// Goes back once, as Android's Back does, and waits out what it moves.
Future<void> goBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await letPageSettle(tester);
}

/// The summary's box on the sheet.
Finder get summaryBox => inPostSheet(find.byType(EditableText));

void main() {
  readsSemantics();

  group(
    "Given PR #212's review on the phone, three comments drafted on two of its files,",
    () {
      late FakeBackend backend;

      setUp(() => backend = harborBackend(comments: threeComments));

      testWidgets(
        "when Post review at its list's foot is tapped, "
        'then the verdict stands first, then the summary, then harbor.dart with its two comments, then tide.dart with its one (post-review/p1 A; A725).',
        (tester) async {
          await openSheet(tester, backend);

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
        "when line 150's comment is tapped on its sheet, "
        'then the sheet goes, and its thread stands over the code at line 150.',
        (tester) async {
          await openSheet(tester, backend);

          await pressPostLine(tester, 'Close it on every way out.');
          await settle(tester);

          expect(
            (
              sheets: postSheet.evaluate().length,
              thread: inReviewSheet(
                find.textContaining(
                  'Close it on every way out.',
                  findRichText: true,
                ),
              ).evaluate().isNotEmpty,
              line: phoneLine('line150').hitTestable().evaluate().length,
            ),
            (sheets: 0, thread: true, line: 1),
          );
        },
      );

      testWidgets(
        "when line 150's comment is tapped on its sheet, and you go back from its thread, "
        "then the code's foot has Post review with its 3, under the pill.",
        (tester) async {
          await openSheet(tester, backend);
          await pressPostLine(tester, 'Close it on every way out.');

          await goBack(tester);

          expect(
            (
              waits: tester.widget<Button>(postAtFoot).count,
              tapped: postAtFoot.hitTestable().evaluate().length,
              under:
                  tester.getRect(postAtFoot).top >=
                  tester.getRect(find.byType(ReviewPhonePill)).bottom,
              line: phoneLine('line150').hitTestable().evaluate().length,
            ),
            (waits: 3, tapped: 1, under: true, line: 1),
          );
        },
      );

      testWidgets(
        "when Approve is picked and Ready to land. written on its sheet, line 150's comment tapped, its thread left, and Post review tapped at the code's foot, "
        'then the sheet is back with your words, that comment lit, and your verdict to post.',
        (tester) async {
          await openSheet(tester, backend);
          await tester.tap(inPostSheet(find.text('Approve')));
          await tester.enterText(summaryBox, 'Ready to land.');
          await tester.pump();
          await pressPostLine(tester, 'Close it on every way out.');
          await goBack(tester);

          await tester.tap(postAtFoot);
          await letPageSettle(tester);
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

      testWidgets(
        "when Approve is picked and Ready to land. written on its sheet, line 150's comment tapped, and you go back from its thread, then from the code, "
        'then the sheet is back as you left it, that comment lit (patches/c2).',
        (tester) async {
          await openSheet(tester, backend);
          await tester.tap(inPostSheet(find.text('Approve')));
          await tester.enterText(summaryBox, 'Ready to land.');
          await tester.pump();
          await pressPostLine(tester, 'Close it on every way out.');
          await goBack(tester);

          await goBack(tester);

          expect(
            (
              words: heldIn(tester, summaryBox),
              lit: isPicked(tester, 'Close it on every way out.'),
            ),
            (words: 'Ready to land.', lit: true),
          );
        },
      );

      testWidgets(
        "when Post review is tapped at your review's foot in Conversation, line 150's comment on its sheet, and you go back from its thread and from the code, "
        'then the sheet is back over Conversation, that comment lit (patches/c2).',
        (tester) async {
          await openFromConversation(tester, backend);
          await pressPostLine(tester, 'Close it on every way out.');
          await goBack(tester);

          await goBack(tester);

          expect(
            (
              lit: isPicked(tester, 'Close it on every way out.'),
              under: conversation.evaluate().length,
            ),
            (lit: true, under: 1),
          );
        },
      );

      testWidgets(
        "when Post review is tapped at your review's foot in Conversation, line 150's comment on its sheet, and you go back from its thread, from the code and from the sheet, "
        'then Conversation is there, no sheet over it (patches/c2).',
        (tester) async {
          await openFromConversation(tester, backend);
          await pressPostLine(tester, 'Close it on every way out.');
          await goBack(tester);
          await goBack(tester);

          await goBack(tester);

          expect(
            (
              sheets: postSheet.evaluate().length,
              shows: conversation.hitTestable().evaluate().length,
            ),
            (sheets: 0, shows: 1),
          );
        },
      );

      testWidgets(
        "when the code of harbor.dart is open, its threads' list over it, Post review tapped there, line 150's comment on its sheet, and you go back from its thread, from the code, from the sheet and from the list, "
        'then the code of harbor.dart is there again (patches/c2).',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'harbor.dart');
          await tester.tap(phoneThreads);
          await letPageSettle(tester);
          await tester.tap(postAtFoot);
          await letPageSettle(tester);
          await pressPostLine(tester, 'Close it on every way out.');
          await goBack(tester);
          await goBack(tester);
          await goBack(tester);

          await goBack(tester);

          expect(
            (
              sheets: postSheet.evaluate().length,
              code: phoneCode.hitTestable().evaluate().length,
            ),
            (sheets: 0, code: 1),
          );
        },
      );

      testWidgets(
        "when line 150's comment is tapped on its sheet, and you go back from its thread, from the code and from the sheet, "
        'then the list is there, no sheet over it (patches/c2).',
        (tester) async {
          await openSheet(tester, backend);
          await pressPostLine(tester, 'Close it on every way out.');
          await goBack(tester);
          await goBack(tester);

          await goBack(tester);

          expect(
            (
              sheets: postSheet.evaluate().length,
              file: inReviewList(
                find.text('harbor.dart'),
              ).hitTestable().evaluate().isNotEmpty,
            ),
            (sheets: 0, file: true),
          );
        },
      );

      testWidgets('when harbor.dart is tapped in its list, '
          "then the code's foot has no Post review.", (tester) async {
        await openReviewOnPhone(tester, backend);

        await openOnPhone(tester, 'harbor.dart');

        expect(postAtFoot.hitTestable(), findsNothing);
      });

      testWidgets(
        "when line 150's comment is tapped on its sheet, you go back to the sheet and to its list, and harbor.dart is tapped there, "
        "then the code's foot has no Post review.",
        (tester) async {
          await openSheet(tester, backend);
          await pressPostLine(tester, 'Close it on every way out.');
          await goBack(tester);
          await goBack(tester);
          await goBack(tester);

          await openOnPhone(tester, 'harbor.dart');

          expect(postAtFoot.hitTestable(), findsNothing);
        },
      );
    },
  );
}
