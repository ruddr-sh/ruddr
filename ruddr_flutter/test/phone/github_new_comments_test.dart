import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/review_threads_stand_test.dart' show sentBackend;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_lines.dart';
import 'review_agent_notes_test.dart' show sheetThread;
import 'review_find_test.dart' show goBack;
import 'review_one_list_test.dart' show tapThreadsInSheet;

// What's new to you in GitHub's thread on a pull request's lines, on the phone
// (A763), as test/shell/github_new_comments_test.dart holds it on the desktop:
// one mark of what you've seen for all your devices, and the sheet, whose
// thread you leave as it goes.

/// Opens the thread on the picker's lines 42 to 43 in the sheet, from the
/// review's list on its Threads.
Future<void> openTheThread(WidgetTester tester) async {
  await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
  await letPageSettle(tester);
}

/// Opens the review from its chat, its list on its Threads.
Future<void> openTheReview(WidgetTester tester) async {
  await tester.tap(find.text('Open review'));
  await letPageOpen(tester);
  await showItsThreads(tester);
}

/// Shows the Threads of the review's list.
Future<void> showItsThreads(WidgetTester tester) async {
  await tester.tap(threadsKey);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review on the phone, and tvaldez's thread on GitHub on lines 42 to 43, four comments with none of yours, the last two come since you last had the review in front of you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = gitHubSaying([
          them('Why return when the model is picked already?'),
          them(long('It could come first.')),
          them(long('Or the list could say it.')),
          them('Which do you prefer?'),
        ], seen: 2),
      );

      testWidgets(
        'when its thread opens in its sheet, '
        "then each of the two stands whole, and the one before them that isn't its first is a line.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await showItsThreads(tester);

          await openTheThread(tester);

          expect(standsIn(tester, sheetThread), [
            'Why return when the model is picked already?',
            'line It could come first.',
            'Or the list could say it.',
            'Which do you prefer?',
          ]);
        },
      );

      testWidgets(
        'when its thread opens in its sheet, and you go back to the threads and into it again, '
        "then the first of the two is a line, over the thread's newest answer.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await showItsThreads(tester);
          await openTheThread(tester);

          await tapThreadsInSheet(tester);
          await openTheThread(tester);

          expect(standsIn(tester, sheetThread).skip(1), [
            'line It could come first.',
            'line Or the list could say it.',
            'Which do you prefer?',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review looked at on the phone and left, tvaldez's thread on GitHub on lines 42 to 43 with two comments then, and two more since, which you read on your PC, "
    'when you look at it on the phone again, its thread in its sheet, '
    "then the first of the two is a line, over the thread's newest answer.",
    (tester) async {
      final said = [
        them('Why return when the model is picked already?'),
        them(long('It could come first.')),
      ];
      final backend = gitHubSaying(said, seen: 2);
      await openReviewOnPhone(tester, backend);
      await goBack(tester);
      backend.tellReview(
        gitHubReviewSaying([
          ...said,
          them(long('Or the list could say it.')),
          them('Which do you prefer?'),
        ], seen: 2),
      );
      await backend.seenReviewGitHub(ReviewPage.id, gitHubSaidAt(4));
      await letPageSettle(tester);

      await openTheReview(tester);
      await openTheThread(tester);

      expect(standsIn(tester, sheetThread).skip(1), [
        'line It could come first.',
        'line Or the list could say it.',
        'Which do you prefer?',
      ]);
    },
  );

  testWidgets(
    "Given a review on the phone, and your note on lines 42 to 43 with its agent's answer, its thread in its sheet as you asked again there and were answered, "
    'when you go back to the threads and into it again, '
    'then the first answer, which stood whole while you were in it, is a line.',
    (tester) async {
      final said = [
        you('Return before keeping it?'),
        them(long('Yes, a second pick keeps nothing.')),
      ];
      final backend = sentBackend(noteSaying(said));
      await openReviewOnPhone(tester, backend);
      await showItsThreads(tester);
      await openTheThread(tester);
      backend.tellPage(
        ReviewPage.id,
        ReviewPage.viewOf(
          noteSaying([
            ...said,
            you('And when the model is null?'),
            them('It never is.'),
          ]),
        ),
      );
      await letPageSettle(tester);

      await tapThreadsInSheet(tester);
      await openTheThread(tester);

      expect(standsIn(tester, sheetThread), [
        'Return before keeping it?',
        'line Yes, a second pick keeps nothing.',
        'And when the model is null?',
        'It never is.',
      ]);
    },
  );
}
