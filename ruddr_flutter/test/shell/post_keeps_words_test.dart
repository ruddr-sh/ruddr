import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart' show DraftPlace;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../phone/review_pull_test.dart' show postAtFoot;
import '../support/app.dart' show FakeFrame, ctrlEnter;
import '../support/begun.dart' show heldIn;
import '../support/pages.dart' show letPageSettle;
import '../support/post_cards.dart' show postCardClose;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// An answer empties a box only of the words that went (A613): what you write
// while GitHub is slow to take them stays yours, in the box and on the server.

/// Where the server keeps what you write as PR #212's review's summary.
final _summaryAt = DraftPlace.page(ReviewPage.id, 'summary');

/// The summary's box on Post's sheet.
Finder get _summary => inPostSheet(find.byType(EditableText));

/// PR #212's review with a comment drafted, its Post answered by GitHub once
/// [answer] completes, after which nothing of it is left to post.
FakeBackend _slowPost(Completer<void> answer) {
  final backend = PullReview.backend(
    thread: [ReviewPage.note, PullReview.lineDrafted],
    sheet: PullReview.sheetOf(summary: null),
  );
  backend.reviewPostHeld = answer.future;
  backend.reviewPostSheetsAfter[ReviewPage.id] = PullReview.sheetOf(
    comments: const [],
    replies: const [],
    summary: null,
    stamp: 'stamp-213',
  );
  return backend;
}

/// PR #212's review with a comment drafted, and no summary.
FakeBackend _posts() => PullReview.backend(
  thread: [ReviewPage.note, PullReview.lineDrafted],
  sheet: PullReview.sheetOf(summary: null),
);

/// Writes [words] in the summary's box, in place of what it held, and lets the
/// pause pass after which they go to the server.
Future<void> _write(WidgetTester tester, String words) async {
  await tester.enterText(_summary, words);
  await tester.pump(draftPause);
  await tester.pump();
}

/// Design pages drafts another comment for GitHub in your note's thread, so
/// that Post review waits again.
Future<void> _draftsAnother(WidgetTester tester, FakeBackend backend) async {
  backend.draftInPageNote(
    ReviewPage.id,
    ReviewPage.note.id!,
    'Name the pick, too.',
  );
  await letPageSettle(tester);
}

/// GitHub answers [answer]'s Post, and what's in the box is written to the
/// server.
Future<void> _answers(WidgetTester tester, Completer<void> answer) async {
  answer.complete();
  await letPageSettle(tester);
  await tester.pump(draftPause);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given "Use the stable parse." written as the summary of PR #212\'s review, and Post review clicked on its sheet, GitHub slow to answer,',
    () {
      late Completer<void> answer;
      late FakeBackend backend;

      Future<void> given(WidgetTester tester) async {
        // Made in the test's own zone, whose clock its answer keeps to.
        answer = Completer<void>();
        backend = _slowPost(answer);
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openPostSheet(tester);
        await _write(tester, 'Use the stable parse.');
        await tester.tap(postOnSheet);
        await tester.pump();
      }

      testWidgets(
        'when "Check the fixtures too." is added in its box, GitHub takes the review, and another comment is drafted, '
        'then the first words went, and the box holds all you wrote as the sheet opens again, on the server too.',
        (tester) async {
          await given(tester);

          await _write(tester, 'Use the stable parse. Check the fixtures too.');
          await _answers(tester, answer);
          await _draftsAnother(tester, backend);
          await openPostSheet(tester);

          expect(
            (
              went: backend.reviewsPosted.single.summary,
              box: heldIn(tester, _summary),
              draft: backend.boxDrafts.heldAt(_summaryAt)?.text,
            ),
            (
              went: 'Use the stable parse.',
              box: 'Use the stable parse. Check the fixtures too.',
              draft: 'Use the stable parse. Check the fixtures too.',
            ),
          );
        },
      );

      testWidgets(
        'when GitHub takes the review with nothing more written, and another comment is drafted, '
        'then the box is empty as the sheet opens again, on the server too.',
        (tester) async {
          await given(tester);

          await _answers(tester, answer);
          await _draftsAnother(tester, backend);
          await openPostSheet(tester);

          expect(
            (
              went: backend.reviewsPosted.single.summary,
              box: heldIn(tester, _summary),
              draft: backend.boxDrafts.heldAt(_summaryAt)?.text ?? '',
            ),
            (went: 'Use the stable parse.', box: '', draft: ''),
          );
        },
      );

      testWidgets(
        'when its sheet is closed with its ×, GitHub takes the review, and another comment is drafted, '
        'then the box is empty as the sheet opens again, on the server too.',
        (tester) async {
          await given(tester);

          await tester.tap(postCardClose);
          await letPageSettle(tester);
          await _answers(tester, answer);
          await _draftsAnother(tester, backend);
          await openPostSheet(tester);

          expect(
            (
              box: heldIn(tester, _summary),
              draft: backend.boxDrafts.heldAt(_summaryAt)?.text ?? '',
            ),
            (box: '', draft: ''),
          );
        },
      );

      testWidgets(
        'when "Check the fixtures too." is added in its box, and GitHub refuses the review, '
        'then its sheet stays open with all you wrote, on the server too.',
        (tester) async {
          await given(tester);
          backend.reviewPostRefusals[ReviewPage.id] = [
            "GitHub can't be read: connection reset",
          ];

          await _write(tester, 'Use the stable parse. Check the fixtures too.');
          await _answers(tester, answer);

          expect(
            (
              box: heldIn(tester, _summary),
              draft: backend.boxDrafts.heldAt(_summaryAt)?.text,
            ),
            (
              box: 'Use the stable parse. Check the fixtures too.',
              draft: 'Use the stable parse. Check the fixtures too.',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Post\'s sheet open on PR #212\'s review, "Use the stable parse." written as its summary, '
    'when Ctrl+Enter is pressed, '
    'then the review is posted with it, and the sheet closes (A702).',
    (tester) async {
      final backend = _posts();
      await startWithReview(tester, backend, frame: FakeFrame());
      await openReviewExpanded(tester);
      await openPostSheet(tester);
      await tester.enterText(_summary, 'Use the stable parse.');

      await ctrlEnter(tester);
      await letPageSettle(tester);

      expect(backend.reviewsPosted.single.summary, 'Use the stable parse.');
      expect(postSheet, findsNothing);
    },
  );

  testWidgets(
    "Given Post's sheet open on PR #212's review with nothing drafted and no summary, "
    'when Ctrl+Enter is pressed in its box, '
    'then nothing is posted, and the sheet stays (A702).',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.note, PullReview.lineDrafted],
        sheet: PullReview.sheetOf(
          comments: const [],
          replies: const [],
          summary: null,
        ),
      );
      await startWithReview(tester, backend, frame: FakeFrame());
      await openReviewExpanded(tester);
      await openPostSheet(tester);
      await tester.showKeyboard(_summary);

      await ctrlEnter(tester);
      await letPageSettle(tester);

      expect(
        (
          posted: backend.reviewsPosted.length,
          open: postSheet.evaluate().length,
        ),
        (posted: 0, open: 1),
      );
    },
  );

  testWidgets(
    'Given Post\'s sheet open on PR #212\'s review on the phone, "Use the stable parse." written as its summary, '
    'when Ctrl+Enter is pressed on its keyboard, '
    'then the review is posted with it (A702).',
    (tester) async {
      final backend = _posts();
      await openReviewOnPhone(tester, backend);
      await tester.tap(postAtFoot);
      await letPageSettle(tester);
      await tester.enterText(_summary, 'Use the stable parse.');

      await ctrlEnter(tester);
      await letPageSettle(tester);

      expect(backend.reviewsPosted.single.summary, 'Use the stable parse.');
    },
  );

  testWidgets(
    'Given "Use the stable parse." written as the summary of PR #212\'s review on the phone, and Post review tapped on its sheet, GitHub slow to answer, '
    'when "Check the fixtures too." is added in its box, GitHub takes the review, and another comment is drafted, '
    'then the first words went, and the box holds all you wrote as the sheet opens again, on the server too.',
    (tester) async {
      final answer = Completer<void>();
      final backend = _slowPost(answer);
      await openReviewOnPhone(tester, backend);
      await tester.tap(postAtFoot);
      await letPageSettle(tester);
      await _write(tester, 'Use the stable parse.');
      await tester.tap(postOnSheet);
      await tester.pump();

      await _write(tester, 'Use the stable parse. Check the fixtures too.');
      await _answers(tester, answer);
      await _draftsAnother(tester, backend);
      await tester.tap(postAtFoot);
      await letPageSettle(tester);

      expect(
        (
          went: backend.reviewsPosted.single.summary,
          box: heldIn(tester, _summary),
          draft: backend.boxDrafts.heldAt(_summaryAt)?.text,
        ),
        (
          went: 'Use the stable parse.',
          box: 'Use the stable parse. Check the fixtures too.',
          draft: 'Use the stable parse. Check the fixtures too.',
        ),
      );
    },
  );
}
