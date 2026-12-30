import 'dart:io' show SocketException;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/calls.dart' show FakePresence;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/thread_lines.dart';
import 'review_github_threads_test.dart' show gitHubCard;
import 'seen_in_front_test.dart' show atThePc, onEachDesktop;

// What's new to you in GitHub's thread on a pull request's lines (A763;
// threads.md, *A long thread, at a glance*): each comment of others' that came
// after you last had its review in front of you, on any device, stands whole in
// it, until you leave the thread, or the review.

void main() {
  group(
    "Given PR #212's review, and tvaldez's thread on GitHub on lines 42 to 43, four comments with none of yours, the last two come since you last had the review in front of you,",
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
        'when it opens given the window, '
        "then each of the two stands whole, and the one before them that isn't its first is a line.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewOnFile(tester, 'picker.dart');

          expect(standsIn(tester, gitHubCard), [
            'Why return when the model is picked already?',
            'line It could come first.',
            'Or the list could say it.',
            'Which do you prefer?',
          ]);
        },
      );

      testWidgets('when it opens on another file, and that file then, '
          'then each of the two stands whole.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewOnFile(tester, 'picker_test.dart');
        await tester.tap(inReviewList(find.text('picker.dart')).first);
        await letPageSettle(tester);

        expect(standsIn(tester, gitHubCard).skip(2), [
          'Or the list could say it.',
          'Which do you prefer?',
        ]);
      });

      testWidgets('when it opens given the window, '
          'then the server is told once that you saw up to the last.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewOnFile(tester, 'picker.dart');

        expect(backend.reviewsGitHubSeen, [(ReviewPage.id, gitHubSaidAt(4))]);
      });

      testWidgets('when it opens given the window, and you go into the thread, '
          'then each of the two stands whole still.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');

        await openWhole(tester, gitHubCard);

        expect(standsIn(tester, gitHubCard).skip(2), [
          'Or the list could say it.',
          'Which do you prefer?',
        ]);
      });

      testWidgets(
        'when it opens given the window, and you go into the thread and leave it with Escape, '
        "then the first of the two is a line, over the thread's newest answer.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openWhole(tester, gitHubCard);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(standsIn(tester, gitHubCard).skip(1), [
            'line It could come first.',
            'line Or the list could say it.',
            'Which do you prefer?',
          ]);
        },
      );

      testWidgets(
        'when it opens given the window, and is closed and opened again, '
        "then the first of the two is a line, over the thread's newest answer.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await closeSidePanel(tester);
          await openReviewOnFile(tester, 'picker.dart');

          expect(standsIn(tester, gitHubCard).skip(1), [
            'line It could come first.',
            'line Or the list could say it.',
            'Which do you prefer?',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, and tvaldez's thread on GitHub on lines 42 to 43, two comments, both seen, "
    'when two more come, '
    'then each of the two stands whole.',
    (tester) async {
      final said = [
        them('Why return when the model is picked already?'),
        them(long('It could come first.')),
      ];
      final backend = gitHubSaying(said, seen: 2);
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');

      backend.tellReview(
        gitHubReviewSaying([
          ...said,
          them(long('Or the list could say it.')),
          them('Which do you prefer?'),
        ], seen: 2),
      );
      await letPageSettle(tester);

      expect(standsIn(tester, gitHubCard).skip(2), [
        'Or the list could say it.',
        'Which do you prefer?',
      ]);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on lines 42 to 43 with two comments, both seen, and you in it as a commit is pushed and two more come, which wait behind it, "
    'when you leave the thread with Escape, '
    'then each of the two, never drawn before, stands whole (review/p5 D).',
    (tester) async {
      final said = [
        them('Why return when the model is picked already?'),
        them(long('It could come first.')),
      ];
      final backend = gitHubSaying(said, seen: 2);
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);
      backend.tellReview(
        PullReview.atThird(
          github: gitHubPartsSaying([
            ...said,
            them(long('Or the list could say it.')),
            them('Which do you prefer?'),
          ]),
          gitHubSeenAt: gitHubSaidAt(2),
        ),
      );
      await letPageSettle(tester);
      final drawnBefore = standsIn(tester, gitHubCard).length;

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(
        (
          drawnBefore: drawnBefore,
          stands: standsIn(tester, gitHubCard).join('\n'),
        ),
        (
          drawnBefore: 2,
          stands: [
            'Why return when the model is picked already?',
            'line It could come first.',
            'Or the list could say it.',
            'Which do you prefer?',
          ].join('\n'),
        ),
      );
    },
  );

  testWidgets(
    "Given PR #212's review, and tvaldez's thread on GitHub on lines 42 to 43, two comments, the last come since you last had the review in front of you, "
    "when it opens docked beside its chat, the server dropping as it's told that you saw them, and is reached again, "
    'then the server keeps that you saw both.',
    (tester) async {
      final backend =
          gitHubSaying([
              them('Why return when the model is picked already?'),
              them('It could come first.'),
            ], seen: 1)
            ..reviewGitHubSeenFailure = const SocketException(
              'Connection reset by peer',
            );
      await startWithReview(tester, backend);

      await openReviewDocked(tester);
      final reported = tester.takeException();
      backend.loseServer(after: const Duration(seconds: 3));
      await tester.pump();
      backend.reachServer();
      await letPageSettle(tester);

      expect(
        (
          reported: reported is SocketException,
          seen: backend.reviewOf(ReviewPage.id)?.state.gitHubSeenAt,
        ),
        (reported: true, seen: gitHubSaidAt(2)),
      );
    },
  );

  testWidgets(
    "Given PR #212's review never had in front of you, and tvaldez's thread on GitHub on lines 42 to 43, two comments of theirs, then yours, written on GitHub, then two more of theirs, "
    'when it opens given the window, '
    'then the one before yours is a line, and yours and each after it stand whole.',
    (tester) async {
      final backend = gitHubSaying([
        them('Why return when the model is picked already?'),
        them(long('It could come first.')),
        you(long('It does now.')),
        them(long('Or the list could say it.')),
        them('Which do you prefer?'),
      ], seen: 0);
      await startWithReview(tester, backend);

      await openReviewOnFile(tester, 'picker.dart');

      expect(standsIn(tester, gitHubCard), [
        'Why return when the model is picked already?',
        'line It could come first.',
        'It does now.',
        'Or the list could say it.',
        'Which do you prefer?',
      ]);
    },
  );

  testWidgets(
    "Given PR #212's review docked beside its chat, tvaldez's thread on GitHub in it all seen, and you in your editor since, in another window, "
    'when another comment comes there, '
    "then the server isn't told that you saw it.",
    (tester) async {
      final said = [them('Why return when the model is picked already?')];
      final backend = gitHubSaying(said, seen: 1);
      final frame = FakeFrame();
      await startWithReview(
        tester,
        backend,
        frame: frame,
        overrides: atThePc(FakePresence()),
      );
      await openReviewDocked(tester);
      frame.focused.value = false;
      await letPageSettle(tester);

      backend.tellReview(
        gitHubReviewSaying([...said, them('Which do you prefer?')], seen: 1),
      );
      await letPageSettle(tester);

      expect(backend.reviewsGitHubSeen, isEmpty);
    },
    variant: onEachDesktop,
  );
}
