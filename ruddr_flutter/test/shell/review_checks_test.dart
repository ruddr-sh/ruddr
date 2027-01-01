import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_checks.dart' show CheckLine;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/descendant.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/links.dart';
import '../support/motion.dart' show midMotion, settle;
import '../support/pages.dart' show letPageSettle, pagesTime;
import '../support/pull_asks.dart';
import '../support/pull_checks.dart';
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/threads.dart' show restOn;

// A PR's checks in its review on the desktop (A488; github-prs/p5 A; design
// page 98's `#pr-checks`): a row under Conversation in the lane's own words,
// and in the code's place what failed first, what runs, and the rest folded;
// each asks an agent about itself, and opens on GitHub.

/// Opens PR #212's review of [backend] given the window, on its checks.
Future<void> _openOnChecks(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await openChecksAlone(tester);
}

void main() {
  group("Given PR #212's review, one of its 14 checks failed and one running,", () {
    late FakeBackend backend;

    setUp(() => backend = MadeChecks.backend(MadeChecks.drawn));

    testWidgets(
      'when it opens given the window, '
      'then its last key is Checks, the ring of them with the 1 that failed so far (review-list/p1 A).',
      (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(reviewKeysRead(tester), [
          'Files 2',
          'Threads 1',
          'Commits 2',
          'Checks ○ 1',
        ]);
      },
    );

    testWidgets('when it opens given the window, '
        "then how many failed is in the negative's ink on its key.", (
      tester,
    ) async {
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);

      final count = descendant(of: checksKey, matching: find.text('1'));
      expect(
        tester.widget<Text>(count).style?.color,
        Palette.of(tester.element(count)).negative,
      );
    });

    testWidgets(
      'when Checks is clicked, '
      'then what failed stands first with its step, then what runs, and the rest on two lines.',
      (tester) async {
        await _openOnChecks(tester, backend);

        expect(checksRead(tester), [
          'Failed | 1',
          '✕ | App tests · 3 of 4  failed at Run the tests | 6 min 12 s',
          'Running | 1',
          '◌ | Server tests · 2 of 2 | 4 min so far',
          '11 passed',
          '1 skipped',
        ]);
      },
    );

    testWidgets('when Checks is clicked, then 11 passed, '
        'then the eleven stand under their line by their names.', (
      tester,
    ) async {
      await _openOnChecks(tester, backend);

      await tester.tap(find.text('11 passed'));
      await letPageSettle(tester);

      final read = checksRead(tester);
      expect(read.sublist(read.indexOf('11 passed')), [
        '11 passed',
        '✓ | Analyze | 1 min 48 s',
        '✓ | App tests · 1 of 4 | 6 min 4 s',
        '✓ | App tests · 2 of 4 | 5 min 51 s',
        '✓ | App tests · 4 of 4 | 6 min 20 s',
        '✓ | Changelog | 14 s',
        '✓ | Client tests | 1 min 9 s',
        '✓ | Contributor agreement | 3 s',
        '✓ | Format | 22 s',
        '✓ | Server tests · 1 of 2 | 7 min 32 s',
        '✓ | Windows build | 11 min 2 s',
        '✓ | macOS build | 9 min 44 s',
        '1 skipped',
      ]);
    });

    testWidgets(
      'when Checks is clicked, then 11 passed, '
      'then 1 skipped is on its way down as they open, and ends under them.',
      (tester) async {
        await _openOnChecks(tester, backend);
        double skipped() => tester.getTopLeft(find.text('1 skipped')).dy;
        final from = skipped();

        await tester.tap(find.text('11 passed'));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = skipped();
        await letPageSettle(tester);

        expect([from, midway, skipped()], _rises);
      },
    );

    testWidgets('when Checks is clicked and a minute passes, '
        'then what runs counts on to 5 min so far.', (tester) async {
      await _openOnChecks(tester, backend);

      await tester.pump(const Duration(minutes: 1));
      await tester.pump();

      expect(inChecks(find.text('5 min so far')), findsOneWidget);
    });

    testWidgets('when Checks is clicked and the one that ran passes, '
        'then Running goes and 12 passed stands in place of 11.', (
      tester,
    ) async {
      await _openOnChecks(tester, backend);

      backend.tellReview(
        MadeChecks.reviewOf(MadeChecks.drawn).withChecksMoved(
          ReviewChecksMove(
            head: ReviewPage.second,
            checks: 14,
            failedChecks: 1,
            failingCheck: MadeChecks.failedName,
            moved: [MadeChecks.ranOut],
          ),
        ),
      );
      await letPageSettle(tester);

      expect(checksRead(tester), [
        'Failed | 1',
        '✕ | App tests · 3 of 4  failed at Run the tests | 6 min 12 s',
        '12 passed',
        '1 skipped',
      ]);
    });

    testWidgets(
      'when Checks is clicked, 11 passed is opened and the one that ran passes, '
      'then it is on its way to its place among them, and ends there.',
      (tester) async {
        await _openOnChecks(tester, backend);
        await tester.tap(find.text('11 passed'));
        await letPageSettle(tester);
        double ran() => tester.getTopLeft(checkLine(MadeChecks.runningName)).dy;
        final from = ran();

        backend.tellReview(
          MadeChecks.reviewOf(MadeChecks.drawn).withChecksMoved(
            ReviewChecksMove(
              head: ReviewPage.second,
              checks: 14,
              failedChecks: 1,
              failingCheck: MadeChecks.failedName,
              moved: [MadeChecks.ranOut],
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final midway = ran();
        await letPageSettle(tester);

        expect([from, midway, ran()], _rises);
      },
    );

    testWidgets(
      'when Checks is clicked and the one that ran is run again, '
      'then the new one stands under Running in its place, its time from its own start.',
      (tester) async {
        await _openOnChecks(tester, backend);

        backend.tellReview(
          MadeChecks.reviewOf(MadeChecks.drawn).withChecksMoved(
            ReviewChecksMove(
              head: ReviewPage.second,
              checks: 14,
              runningChecks: 1,
              failedChecks: 1,
              failingCheck: MadeChecks.failedName,
              moved: [
                ReviewChecksRow(
                  id: 'run/30',
                  name: MadeChecks.runningName,
                  state: ReviewChecksState.running,
                  startedAt: pagesTime.subtract(const Duration(minutes: 1)),
                ),
              ],
              gone: [MadeChecks.running.id],
            ),
          ),
        );
        await letPageSettle(tester);

        expect(checksRead(tester).sublist(2, 4), [
          'Running | 1',
          '◌ | Server tests · 2 of 2 | 1 min so far',
        ]);
      },
    );

    testWidgets(
      'when Checks is clicked and a new commit comes with none of its checks yet, '
      'then its key goes, and the list goes to Threads (review-list/p1 A).',
      (tester) async {
        await _openOnChecks(tester, backend);

        backend.tellReview(
          PullReview.atThird().withChecks(
            MadeChecks.of(const [], head: ReviewPage.third),
          ),
        );
        await letPageSettle(tester);

        expect(
          (
            keys: checksKey.evaluate().length,
            lines: find.byType(CheckLine).evaluate().length,
            chosen: reviewKeyChosen(tester),
          ),
          (keys: 0, lines: 0, chosen: 'Threads'),
        );
      },
    );

    testWidgets(
      'when Checks is clicked and a new commit comes before its checks are read, '
      'then the ones on show stay until they are.',
      (tester) async {
        await _openOnChecks(tester, backend);

        backend.tellReview(PullReview.atThird().withChecks(MadeChecks.drawn));
        await letPageSettle(tester);

        expect(checksRead(tester), [
          'Failed | 1',
          '✕ | App tests · 3 of 4  failed at Run the tests | 6 min 12 s',
          'Running | 1',
          '◌ | Server tests · 2 of 2 | 4 min so far',
          '11 passed',
          '1 skipped',
        ]);
      },
    );

    testWidgets('when Checks is clicked and the mouse rests on what failed, '
        'then it alone shows Ask an agent and Open on GitHub.', (tester) async {
      await _openOnChecks(tester, backend);

      await restOn(tester, checkLine(MadeChecks.failedName));

      expect(
        [
          checkButtonsShown(tester, MadeChecks.failedName).join(', '),
          checkButtonsShown(tester, MadeChecks.runningName).join(', '),
        ],
        ['Ask an agent, Open on GitHub', ''],
      );
    });

    testWidgets('when Checks is clicked and the mouse rests on what failed, '
        'then its time stays where it stood.', (tester) async {
      await _openOnChecks(tester, backend);
      final before = tester.getRect(find.text('6 min 12 s'));

      await restOn(tester, checkLine(MadeChecks.failedName));

      expect(tester.getRect(find.text('6 min 12 s')), before);
    });
  });

  testWidgets("Given PR #212's review on its checks, one failed, "
      'when the mouse rests on it and Open on GitHub is clicked, '
      'then its page opens in the browser.', (tester) async {
    final links = OpenedLinks();
    await startWithReview(
      tester,
      MadeChecks.backend(MadeChecks.drawn),
      overrides: [links.override],
    );
    await openReviewExpanded(tester);
    await openChecks(tester);

    await restOn(tester, checkLine(MadeChecks.failedName));
    await tester.tap(checkButton(MadeChecks.failedName, 'Open on GitHub'));
    await tester.pump();

    expect(links.opened, [
      (Uri.parse(MadeChecks.failedUrl), LaunchMode.externalApplication),
    ]);
  });

  group(
    "Given PR #212's review, one of its 13 checks running and none failed,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = MadeChecks.backend(
          MadeChecks.of([
            MadeChecks.running,
            ...MadeChecks.passed,
            MadeChecks.skipped,
          ]),
        ),
      );

      testWidgets('when it opens given the window, '
          'then its key is the ring of them, with the 1 that is left.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(checksKeyRead(tester), '○ 1');
      });
    },
  );

  group("Given PR #212's review, 11 of its checks passed and one skipped,", () {
    late FakeBackend backend;

    setUp(
      () => backend = MadeChecks.backend(
        MadeChecks.of([...MadeChecks.passed, MadeChecks.skipped]),
      ),
    );

    testWidgets('when it opens given the window, '
        'then its key is a ✓, with no count.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      expect(checksKeyRead(tester), '✓');
    });
  });

  testWidgets("Given PR #212's review, a check of its neutral and one passed, "
      'when Checks is clicked, '
      'then each is a row, the neutral one with a – where the other has a ✓.', (
    tester,
  ) async {
    final backend = MadeChecks.backend(
      MadeChecks.of([
        MadeChecks.passed.first,
        const ReviewChecksRow(
          id: 'run/20',
          name: 'Nightly',
          state: ReviewChecksState.neutral,
        ),
      ]),
    );

    await _openOnChecks(tester, backend);

    expect(checksRead(tester), [
      '✓ | ${MadeChecks.passed.first.name} | 6 min',
      '– | Nightly',
    ]);
  });

  group(
    "Given PR #212's review, one of its 3 checks failed, one cancelled and one passed (S897),",
    () {
      late FakeBackend backend;

      setUp(() => backend = MadeChecks.backend(MadeChecks.withCancelled));

      testWidgets('when it opens given the window, '
          'then its key is a ✕ with the 1 that failed.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(checksKeyRead(tester), '✕ 1');
      });

      testWidgets(
        'when Checks is clicked, '
        'then the cancelled one stands under its own name after what failed, and the one that passed on a line that opens.',
        (tester) async {
          await _openOnChecks(tester, backend);

          expect(checksRead(tester), [
            'Failed | 1',
            '✕ | App tests · 3 of 4  failed at Run the tests | 6 min 12 s',
            'Cancelled | 1',
            '✕ | Linux build | 2 min 5 s',
            '1 passed',
          ]);
        },
      );
    },
  );

  group(
    "Given PR #212's review, one of its 2 checks cancelled and the other passed (S897),",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = MadeChecks.backend(
          MadeChecks.of([MadeChecks.passed.first, MadeChecks.cancelled]),
        ),
      );

      testWidgets(
        'when it opens given the window, '
        "then its key is a ✕ with the 1 that was cancelled, in the negative's ink.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          final count = descendant(of: checksKey, matching: find.text('1'));
          expect(checksKeyRead(tester), '✕ 1');
          expect(
            tester.widget<Text>(count).style?.color,
            Palette.of(tester.element(count)).negative,
          );
        },
      );
    },
  );

  testWidgets("Given PR #212's review, its last commit with no checks, "
      'when it opens given the window, '
      'then its list has no Checks key.', (tester) async {
    final backend = MadeChecks.backend(MadeChecks.of(const []));
    await startWithReview(tester, backend);

    await openReviewExpanded(tester);

    expect(reviewKeysRead(tester), ['Files 2', 'Threads 1', 'Commits 2']);
  });

  testWidgets(
    "Given PR #212's review on its checks, one failed with its step not read yet, "
    'when its step comes, '
    'then it stands after its name, and its time stays where it stood.',
    (tester) async {
      final failed = ReviewChecksRow(
        id: MadeChecks.failed.id,
        name: MadeChecks.failedName,
        state: ReviewChecksState.failed,
        startedAt: MadeChecks.failed.startedAt,
        endedAt: MadeChecks.failed.endedAt,
      );
      final checks = MadeChecks.of([failed, MadeChecks.running]);
      final backend = MadeChecks.backend(checks);
      await _openOnChecks(tester, backend);
      final time = tester.getRect(find.text('6 min 12 s'));

      backend.tellReview(
        MadeChecks.reviewOf(checks).withChecksMoved(
          ReviewChecksMove(
            head: ReviewPage.second,
            checks: 2,
            runningChecks: 1,
            failedChecks: 1,
            failingCheck: MadeChecks.failedName,
            moved: [MadeChecks.failed],
          ),
        ),
      );
      await letPageSettle(tester);

      expect(
        (
          read: checksRead(tester)[1],
          time: tester.getRect(find.text('6 min 12 s')),
        ),
        (
          read: '✕ | App tests · 3 of 4  failed at Run the tests | 6 min 12 s',
          time: time,
        ),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its last commit with no checks yet, "
    'when the first of them come, '
    'then the keys beside Checks are on their way to the room it leaves them as it comes, and end there.',
    (tester) async {
      final backend = MadeChecks.backend(MadeChecks.of(const []));
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      double beside() => tester.getCenter(reviewKey('Commits')).dx;
      final from = beside();

      backend.tellReview(MadeChecks.reviewOf(MadeChecks.drawn));
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      final midway = beside();
      await letPageSettle(tester);

      expect([beside(), midway, from], _rises);
    },
  );

  testWidgets("Given PR #212's review from a server that reads no checks, "
      'when it opens given the window, '
      'then its list has no Checks key.', (tester) async {
    final backend = MadeChecks.backend(null);
    await startWithReview(tester, backend);

    await openReviewExpanded(tester);

    expect(reviewKeysRead(tester), ['Files 2', 'Threads 1', 'Commits 2']);
  });

  group("Given harbor's PR #5602, a check of it failed, its review no chat's,", () {
    late FakeBackend backend;

    setUp(
      () => backend = HarborAsk.backend(
        review: HarborAsk.review.withChecks(
          MadeChecks.of([MadeChecks.failed, MadeChecks.running]),
        ),
      ),
    );

    /// Opens the review from its row, on its checks.
    Future<void> open(WidgetTester tester) async {
      await startOnHarbor(tester, backend, at: pagesTime);
      await openPullFromRow(tester, 5602);
      await showReviewList(tester);
      await openChecks(tester);
    }

    /// What the ask's box holds.
    String box(WidgetTester tester) => tester
        .widget<EditableText>(inAskSheet(find.byType(EditableText)))
        .controller
        .text;

    testWidgets('when Ask an agent on the check that failed is clicked, '
        'then the box holds App tests · 3 of 4 failed on #5602: find why.', (
      tester,
    ) async {
      await open(tester);

      await askFromCheck(tester, MadeChecks.failedName);

      expect(box(tester), 'App tests · 3 of 4 failed on #5602: find why.');
    });

    testWidgets('when Ask an agent on the check that runs is clicked, '
        'then the box asks how it ends.', (tester) async {
      await open(tester);

      await askFromCheck(tester, MadeChecks.runningName);

      expect(
        box(tester),
        'Server tests · 2 of 2 still runs on #5602: tell me how it ends.',
      );
    });

    testWidgets(
      'when Ask an agent on the check that failed is clicked and Docs pass is clicked, '
      "then Docs pass is sent the ask with the PR's address.",
      (tester) async {
        await open(tester);
        await askFromCheck(tester, MadeChecks.failedName);

        await clickInSheet(tester, 'Docs pass');

        expect(backend.sent.lastOrNull, (
          MadeUp.docsPass.id,
          'App tests · 3 of 4 failed on #5602: find why.\n\n'
              'https://github.com/harbor-dev/harbor/pull/5602',
        ));
      },
    );

    testWidgets(
      "when Ask an agent on the check that failed is clicked, Docs pass is clicked and Undo is clicked, "
      "then the review's own Ask an agent starts from the review's own ask.",
      (tester) async {
        await open(tester);
        await askFromCheck(tester, MadeChecks.failedName);
        await clickInSheet(tester, 'Docs pass');
        await tester.tap(find.text('Undo'));
        await settle(tester);

        await askFromReview(tester);

        expect(
          box(tester),
          'Review #5602: read its change, then leave your notes on its lines.',
        );
      },
    );

    testWidgets(
      'when Ask an agent on the check that failed is clicked, New chat is clicked and Start chat is clicked, '
      'then a new chat with no role starts from the ask and holds the review (A806).',
      (tester) async {
        await open(tester);
        await askFromCheck(tester, MadeChecks.failedName);
        await clickInSheet(tester, 'New chat');

        await clickInSheet(tester, 'Start chat');

        final (page, chat) = backend.reviewersStarted.single;
        expect(
          (
            page: page,
            holds: backend.agentPages
                .firstWhere((each) => each.id == HarborAsk.page)
                .chat,
            ask: backend.launched.single.$3,
            role: backend.launched.single.$5,
          ),
          (
            page: HarborAsk.page,
            holds: chat,
            ask:
                'App tests · 3 of 4 failed on #5602: find why.\n\n'
                'https://github.com/harbor-dev/harbor/pull/5602',
            role: null,
          ),
        );
      },
    );

    testWidgets(
      "when Ask an agent on the check that failed is clicked, its words are changed, the sheet closed with Esc and Ask an agent on it clicked again, "
      "then the box holds your words, and the review's own ask is as it was.",
      (tester) async {
        await open(tester);
        await askFromCheck(tester, MadeChecks.failedName);
        await tester.enterText(
          inAskSheet(find.byType(EditableText)),
          'Run it again, twice.',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        await askFromCheck(tester, MadeChecks.failedName);

        expect(
          (box: box(tester), kept: backend.reviewAsksSet.length),
          (box: 'Run it again, twice.', kept: 0),
        );
      },
    );

    testWidgets(
      'when Ask an agent on the check that runs is clicked and the check passes, '
      'then the sheet stays open on the words it had.',
      (tester) async {
        await open(tester);
        await askFromCheck(tester, MadeChecks.runningName);

        backend.tellReview(
          HarborAsk.review.withChecks(
            MadeChecks.of([MadeChecks.failed, MadeChecks.ranOut]),
          ),
        );
        await settle(tester);

        expect(
          askSheet.evaluate().isEmpty ? null : box(tester),
          'Server tests · 2 of 2 still runs on #5602: tell me how it ends.',
        );
      },
    );

    testWidgets(
      'when Ask an agent on the check that runs is clicked and the check passes, '
      'then it stays where it stood under Running, now passed, as long as its sheet is open.',
      (tester) async {
        await open(tester);
        await askFromCheck(tester, MadeChecks.runningName);
        final before = tester.getTopLeft(checkLine(MadeChecks.runningName));

        backend.tellReview(
          HarborAsk.review.withChecks(
            MadeChecks.of([MadeChecks.failed, MadeChecks.ranOut]),
          ),
        );
        await settle(tester);

        expect(
          (
            at: tester.getTopLeft(checkLine(MadeChecks.runningName)),
            read: checksRead(tester).skip(2).take(2).join(', '),
          ),
          (
            at: before,
            read: 'Running | 1, ✓ | Server tests · 2 of 2 | 4 min 20 s',
          ),
        );
      },
    );

    testWidgets(
      'when Ask an agent on the check that runs is clicked, the check passes and the sheet is closed with Esc, '
      'then it goes to 1 passed, and Running goes.',
      (tester) async {
        await open(tester);
        await askFromCheck(tester, MadeChecks.runningName);
        backend.tellReview(
          HarborAsk.review.withChecks(
            MadeChecks.of([MadeChecks.failed, MadeChecks.ranOut]),
          ),
        );
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(checksRead(tester).skip(2), ['1 passed']);
      },
    );

    testWidgets(
      'when Ask an agent on the check that failed is clicked, its words are changed and a new commit comes with no checks yet, '
      'then the sheet stays open on your words.',
      (tester) async {
        await open(tester);
        await askFromCheck(tester, MadeChecks.failedName);
        await tester.enterText(
          inAskSheet(find.byType(EditableText)),
          'Run it again, twice.',
        );

        backend.tellReview(
          HarborAsk.review.withChecks(MadeChecks.of(const [])),
        );
        await settle(tester);

        expect(
          askSheet.evaluate().isEmpty ? null : box(tester),
          'Run it again, twice.',
        );
      },
    );

    testWidgets(
      'when Ask an agent on the check that failed is clicked, a new commit comes with no checks yet and Escape is pressed, '
      'then the sheet closes, and the list goes to Threads (review-list/p1 A).',
      (tester) async {
        await open(tester);
        await askFromCheck(tester, MadeChecks.failedName);
        backend.tellReview(
          HarborAsk.review.withChecks(MadeChecks.of(const [])),
        );
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          (sheets: askSheet.evaluate().length, key: reviewKeyChosen(tester)),
          (sheets: 0, key: 'Threads'),
        );
      },
    );
  });

  testWidgets(
    "Given harbor's PR #5602, a check of it failed, its review Docs pass's, "
    'when Ask an agent on it is clicked and Docs pass is clicked, '
    'then Docs pass is sent the ask, and the toast has no Undo, as the review was its already.',
    (tester) async {
      final backend = HarborAsk.backend(
        heldBy: MadeUp.docsPass.id,
        review: HarborAsk.review.withChecks(MadeChecks.of([MadeChecks.failed])),
      );
      await startOnHarbor(tester, backend, at: pagesTime);
      await openPullFromRow(tester, 5602);
      await showReviewList(tester);
      await openChecks(tester);
      await askFromCheck(tester, MadeChecks.failedName);

      await clickInSheet(tester, 'Docs pass');

      expect(
        (
          sent: backend.sent.lastOrNull?.$1,
          toast: find.text('Sent to Docs pass').evaluate().length,
          undo: find.text('Undo').evaluate().length,
        ),
        (sent: MadeUp.docsPass.id, toast: 1, undo: 0),
      );
    },
  );
}

/// Three places of what glides, each further on than the one before.
final _rises = predicate<List<double>>(
  (at) => at[0] < at[1] && at[1] < at[2],
  'moves from the first, through the second, to the third',
);
