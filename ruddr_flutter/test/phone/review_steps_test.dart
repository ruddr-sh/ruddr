import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/review_arrival.dart';
import 'package:ruddr_flutter/src/shell/review_conversation.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';
import 'package:ruddr_flutter/src/shell/review_post.dart' show PhoneReviewFoot;

import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/pull_reviews.dart' show conversationRow;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/review_steps.dart';
import '../support/reviews.dart' show openReviewOnPhone;

// A PR's review as it comes, on the phone (A662; github.md, *Its steps stand
// in its list*: "On the phone they stand in the review's list, as on the
// desktop"; design page 138's `#phone`).

/// [words] at the review's foot.
Finder _atFoot(String words) => find.descendant(
  of: find.byType(PhoneReviewFoot),
  matching: find.text(words),
);

void main() {
  group("Given harbor's PRs on the phone,", () {
    testWidgets(
      "when PR #5602's row is tapped, its server yet to say which page it's on, "
      'then its screen has its title, its checks and its steps already (A662).',
      (tester) async {
        final review = ComingReview();
        review.backend.pullOpensAfter = Completer<void>().future;
        await startOnHarborPhone(tester, review.backend);

        await openComing(tester);

        expect(
          (
            title: find
                .text(HarborAsk.pull.title)
                .hitTestable()
                .evaluate()
                .length,
            keys: openedKeys(tester).join(' / '),
          ),
          (title: 1, keys: 'Files / Threads / Commits / Checks ✓'),
        );
        expect(stepsSay(tester), [
          'Conversation and checks, going',
          'Code, going',
          'Files, to come',
          'Packages, to come',
        ]);
      },
    );

    testWidgets(
      "when PR #5602's row is tapped, and Commits before its server says which page it's on, "
      'then its list goes to Commits, its steps alone in it (review-list/p1 A).',
      (tester) async {
        final review = ComingReview();
        review.backend.pullOpensAfter = Completer<void>().future;
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);

        await pressOpenedKey(tester, 'Commits');

        expect(openedList(tester), (
          key: 'Commits',
          conversation: false,
          steps: true,
          find: false,
        ));
      },
    );

    testWidgets(
      "when PR #5602's row is tapped, and Checks before its server says which page it's on, which it then does, "
      'then its list goes to its checks, its Find finding one of them, and stays there (review-list/p1 A).',
      (tester) async {
        final review = ComingReview();
        final page = Completer<void>();
        review.backend.pullOpensAfter = page.future;
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);

        await pressOpenedKey(tester, 'Checks');
        final before = openedList(tester);
        page.complete();
        await letCome(tester);

        const checks = (
          key: 'Checks',
          conversation: false,
          steps: false,
          find: true,
        );
        expect(before, checks);
        expect(openedList(tester), checks);
      },
    );

    testWidgets("when PR #5602's row is tapped, its files on their way, "
        'then Ask an agent stands alone at its foot (A662).', (tester) async {
      final review = ComingReview();
      await startOnHarborPhone(tester, review.backend);

      await openComing(tester);

      expect(
        (
          ask: _atFoot('Ask an agent').hitTestable().evaluate().length,
          post: _atFoot('Post review').evaluate().length,
        ),
        (ask: 1, post: 0),
      );
    });

    testWidgets(
      'when its conversation comes before its files, and its row is tapped, '
      'then the conversation is read (A662).',
      (tester) async {
        final review = ComingReview();
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);
        review
          ..tells(coming: fetched(1240))
          ..talks();
        await waitOutMotion(tester);

        await tester.tap(conversationRow);
        await waitOutMotion(tester);

        expect(
          find.byType(ReviewTalkItem).hitTestable().evaluate(),
          isNotEmpty,
        );
      },
    );

    testWidgets(
      "when its server can't bring its code in after its conversation came, "
      'then Code says why, with Try again, its checks over it still (A662).',
      (tester) async {
        final review = ComingReview();
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);
        review
          ..tells(coming: fetched(1240))
          ..talks();
        await waitOutMotion(tester);

        review.fails(
          const Refused("GitHub didn't send its code.", passes: true),
        );
        await waitOutMotion(tester);

        expect(
          (
            steps: stepsSay(tester).take(2).join(' · '),
            why: find.text("GitHub didn't send its code.").evaluate().length,
            again: find.text('Try again').hitTestable().evaluate().length,
            checks: openedKeys(tester).last,
          ),
          (
            steps: 'Conversation and checks, done · Code, failed',
            why: 1,
            again: 1,
            checks: 'Checks ✓',
          ),
        );
      },
    );

    testWidgets(
      "when its server can't bring its code in, Try again is tapped, and its files come, "
      "then they take the steps' place (A662).",
      (tester) async {
        final review = ComingReview();
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);
        await pressOpenedKey(tester, 'Files');
        review
          ..tells(coming: fetched(1240))
          ..talks();
        await waitOutMotion(tester);
        review.fails(
          const Refused("GitHub didn't send its code.", passes: true),
        );
        await waitOutMotion(tester);

        await tester.tap(find.text('Try again'));
        await waitOutMotion(tester);
        review.comes();
        await letCome(tester);

        expect(
          (
            steps: reviewSteps.evaluate().length,
            files: find.byType(ReviewFileRow).evaluate().isNotEmpty,
          ),
          (steps: 0, files: true),
        );
      },
    );

    testWidgets(
      "when its files are in, one of its packages couldn't be prepared, and its line is tapped, "
      'then its tip says which names open, which package it is, and why (L768).',
      (tester) async {
        final review = ComingReview();
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);
        review
          ..comes()
          ..tells(
            coming: packagesFailed({
              'packages/harbor_cli': 'No version of rope fits.',
            }),
          );
        await waitOutMotion(tester);

        await tester.tap(find.text('Code navigation is partial'));
        await waitOutMotion(tester);

        expect(tipSays(tester), [
          "Names of the same package open. Those of other packages don't.",
          'harbor_cli: No version of rope fits.',
        ]);
      },
    );

    testWidgets(
      "when its files are in, one of its packages couldn't be prepared, and Try again is tapped, "
      'then its server is asked for them once (L725).',
      (tester) async {
        final review = ComingReview();
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);
        review
          ..comes()
          ..tells(
            coming: packagesFailed({
              'packages/harbor_cli': 'No version of rope fits.',
            }),
          );
        await waitOutMotion(tester);

        await tester.tap(packagesAgain);
        await waitOutMotion(tester);

        expect(review.backend.packagesAskedAgain, [HarborAsk.page]);
      },
    );

    testWidgets(
      'when its files are in, its packages wait for your word, and their line is tapped, '
      'then its tip says what turning it on gives, and what it runs.',
      (tester) async {
        final review = ComingReview();
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);
        review
          ..comes()
          ..tells(coming: packagesWait);
        await waitOutMotion(tester);

        await tester.tap(find.text('Code navigation is off'));
        await waitOutMotion(tester);

        expect(tipSays(tester), [
          "Turn it on to see a name's card and open its definition. It needs this pull request's packages, and getting them can run its code on your PC.",
        ]);
      },
    );

    testWidgets(
      'when its files are in, its packages wait for your word, and Turn on is tapped, '
      'then its server is told once.',
      (tester) async {
        final review = ComingReview();
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);
        review
          ..comes()
          ..tells(coming: packagesWait);
        await waitOutMotion(tester);

        await tester.tap(packagesTurnOn);
        await waitOutMotion(tester);

        expect(review.backend.packagesPrepared, [HarborAsk.page]);
      },
    );

    testWidgets(
      "when its files are in, their folder couldn't be made, and its line is tapped, "
      'then its tip says why (S933).',
      (tester) async {
        final review = ComingReview();
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);
        review
          ..comes()
          ..tells(
            coming: folderFailed("There's no room left for it on this PC."),
          );
        await waitOutMotion(tester);

        await tester.tap(find.text("Its folder couldn't be made"));
        await waitOutMotion(tester);

        expect(tipSays(tester), ["There's no room left for it on this PC."]);
      },
    );

    testWidgets(
      "when its files are in, their folder couldn't be made, and Try again is tapped, "
      'then its server is asked for it once (S933).',
      (tester) async {
        final review = ComingReview();
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);
        review
          ..comes()
          ..tells(
            coming: folderFailed("There's no room left for it on this PC."),
          );
        await waitOutMotion(tester);

        await tester.tap(packagesAgain);
        await waitOutMotion(tester);

        expect(review.backend.packagesAskedAgain, [HarborAsk.page]);
      },
    );

    testWidgets('when a push while its code comes has git fetch it anew, '
        'then Code counts it anew, what GitHub said done still (A662).', (
      tester,
    ) async {
      final review = ComingReview();
      await startOnHarborPhone(tester, review.backend);
      await openComing(tester);
      review
        ..tells(coming: const ReviewComing(ReviewComingStep.files))
        ..talks();
      await waitOutMotion(tester);

      review.tells(coming: fetched(200));
      await waitOutMotion(tester);

      expect(stepsSay(tester).take(2), [
        'Conversation and checks, done',
        'Code, going, 200 of 2,918 objects',
      ]);
    });

    testWidgets('when its server goes out of reach while its code comes, '
        'then its steps stand still, Code waiting for the server (A662).', (
      tester,
    ) async {
      final review = ComingReview();
      await startOnHarborPhone(tester, review.backend);
      await openComing(tester);
      review
        ..tells(coming: fetched(1240))
        ..talks();
      await waitOutMotion(tester);

      await loseReach(tester, review);

      expect(
        (code: stepsSay(tester)[1], turns: stepsTurn(tester)),
        (code: 'Code, going, Waiting for the server', turns: false),
      );
    });

    testWidgets(
      'when its files come with three of its seven packages prepared, '
      "then they take the steps' place, its packages on a line over its foot (A662).",
      (tester) async {
        final review = ComingReview();
        await startOnHarborPhone(tester, review.backend);
        await openComing(tester);
        await pressOpenedKey(tester, 'Files');
        review.tells(coming: const ReviewComing(ReviewComingStep.files));
        await waitOutMotion(tester);

        review
          ..tells(coming: packagesAt(3))
          ..comes();
        await letCome(tester);
        await waitOutMotion(tester);

        expect(
          (
            steps: reviewSteps.evaluate().length,
            files: find.byType(ReviewFileRow).evaluate().isNotEmpty,
            line: packagesSay(tester),
            over:
                tester.getBottomLeft(find.text('Packages, 3 of 7')).dy <
                tester.getTopLeft(find.byType(PhoneReviewFoot)).dy,
          ),
          (steps: 0, files: true, line: 'Packages, 3 of 7', over: true),
        );
      },
    );
  });

  testWidgets(
    "Given a chat's own review, on a server that tells steps, "
    'when it opens on the phone, its server at its files, '
    'then its steps stand in its list, its files and its packages alone (A662).',
    (tester) async {
      final review = ComingReview(
        backend: ReviewPage.backend(),
        page: ReviewPage.id,
      );

      await openReviewOnPhone(tester, review.backend);
      review.tells(coming: const ReviewComing(ReviewComingStep.files));
      await waitOutMotion(tester);

      expect(
        find.descendant(of: find.byType(ReviewList), matching: reviewSteps),
        findsOneWidget,
      );
      expect(stepsSay(tester), ['Files, going', 'Packages, to come']);
    },
  );
}
