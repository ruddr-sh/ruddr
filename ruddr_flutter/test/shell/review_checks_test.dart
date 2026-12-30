import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_checks.dart' show CheckLine;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewProgress;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/fixtures.dart' show MadeUp;
import '../support/links.dart';
import '../support/motion.dart' show midMotion, settle;
import '../support/pages.dart' show letPageSettle, pagesTime;
import '../support/pull_asks.dart';
import '../support/pull_checks.dart';
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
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

    setUp(() => backend = PullChecks.backend(PullChecks.drawn));

    testWidgets('when it opens given the window, '
        'then Checks stands under Conversation, reading 1 of 14 failed.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      expect(
        (
          under:
              tester.getTopLeft(checksRow).dy >=
              tester.getBottomLeft(conversationRow).dy,
          read: checksRowRead(tester).join(' | '),
        ),
        (under: true, read: '✕ | Checks | 1 of 14 failed'),
      );
    });

    testWidgets('when it opens given the window, '
        "then how many failed is in the negative's ink.", (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      final words = find.text('1 of 14 failed');

      expect(
        tester.widget<Text>(words).style?.color,
        Palette.of(tester.element(words)).negative,
      );
    });

    testWidgets(
      'when Checks is clicked, '
      'then what failed stands first with its step, then what runs, and the rest on two lines.',
      (tester) async {
        await _openOnChecks(tester, backend);

        expect(checksRead(tester), [
          'Failed',
          '✕ | App tests · 3 of 4  failed at Run the tests | 6 min 12 s',
          'Running',
          '◌ | Server tests · 2 of 2 | 4 min so far',
          '11 passed',
          '1 skipped',
        ]);
      },
    );

    testWidgets(
      'when Checks is clicked, '
      "then the head says the commit they're of, and how many failed and run.",
      (tester) async {
        await _openOnChecks(tester, backend);

        expect(
          inReview(
            find.text(
              'Checks  on c2c2c2c, its last commit · 1 failed, 1 running',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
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
        PullChecks.reviewOf(PullChecks.drawn).withChecksMoved(
          ReviewChecksMove(
            head: ReviewPage.second,
            checks: 14,
            failedChecks: 1,
            failingCheck: PullChecks.failedName,
            moved: [PullChecks.ranOut],
          ),
        ),
      );
      await letPageSettle(tester);

      expect(checksRead(tester), [
        'Failed',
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
        double ran() => tester.getTopLeft(checkLine(PullChecks.runningName)).dy;
        final from = ran();

        backend.tellReview(
          PullChecks.reviewOf(PullChecks.drawn).withChecksMoved(
            ReviewChecksMove(
              head: ReviewPage.second,
              checks: 14,
              failedChecks: 1,
              failingCheck: PullChecks.failedName,
              moved: [PullChecks.ranOut],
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
          PullChecks.reviewOf(PullChecks.drawn).withChecksMoved(
            ReviewChecksMove(
              head: ReviewPage.second,
              checks: 14,
              runningChecks: 1,
              failedChecks: 1,
              failingCheck: PullChecks.failedName,
              moved: [
                ReviewChecksRow(
                  id: 'run/30',
                  name: PullChecks.runningName,
                  state: ReviewChecksState.running,
                  startedAt: pagesTime.subtract(const Duration(minutes: 1)),
                ),
              ],
              gone: [PullChecks.running.id],
            ),
          ),
        );
        await letPageSettle(tester);

        expect(checksRead(tester).sublist(2, 4), [
          'Running',
          '◌ | Server tests · 2 of 2 | 1 min so far',
        ]);
      },
    );

    testWidgets(
      'when Checks is clicked and a new commit comes with none of its checks yet, '
      'then No checks yet stands in their place, and the list has no row of them.',
      (tester) async {
        await _openOnChecks(tester, backend);

        backend.tellReview(
          PullReview.atThird().withChecks(
            PullChecks.of(const [], head: ReviewPage.third),
          ),
        );
        await letPageSettle(tester);

        expect(
          (
            none: inChecks(find.text('No checks yet')).evaluate().length,
            lines: find.byType(CheckLine).evaluate().length,
            row: checksRow.evaluate().length,
          ),
          (none: 1, lines: 0, row: 0),
        );
      },
    );

    testWidgets(
      'when Checks is clicked and a new commit comes before its checks are read, '
      "then the ones on show stay, said to be of c2c2c2c, no more its last commit's.",
      (tester) async {
        await _openOnChecks(tester, backend);

        backend.tellReview(PullReview.atThird().withChecks(PullChecks.drawn));
        await letPageSettle(tester);

        expect(
          inReview(
            find.text(
              'Checks  on c2c2c2c · 1 failed, 1 running',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('when Checks is clicked and the mouse rests on what failed, '
        'then it alone shows Ask an agent and Open on GitHub.', (tester) async {
      await _openOnChecks(tester, backend);

      await restOn(tester, checkLine(PullChecks.failedName));

      expect(
        [
          checkButtonsShown(tester, PullChecks.failedName).join(', '),
          checkButtonsShown(tester, PullChecks.runningName).join(', '),
        ],
        ['Ask an agent, Open on GitHub', ''],
      );
    });

    testWidgets('when Checks is clicked and the mouse rests on what failed, '
        'then its time stays where it stood.', (tester) async {
      await _openOnChecks(tester, backend);
      final before = tester.getRect(find.text('6 min 12 s'));

      await restOn(tester, checkLine(PullChecks.failedName));

      expect(tester.getRect(find.text('6 min 12 s')), before);
    });
  });

  testWidgets("Given PR #212's review on its checks, one failed, "
      'when the mouse rests on it and Open on GitHub is clicked, '
      'then its page opens in the browser.', (tester) async {
    final links = OpenedLinks();
    await startWithReview(
      tester,
      PullChecks.backend(PullChecks.drawn),
      overrides: [links.override],
    );
    await openReviewExpanded(tester);
    await openChecks(tester);

    await restOn(tester, checkLine(PullChecks.failedName));
    await tester.tap(checkButton(PullChecks.failedName, 'Open on GitHub'));
    await tester.pump();

    expect(links.opened, [
      (Uri.parse(PullChecks.failedUrl), LaunchMode.externalApplication),
    ]);
  });

  group(
    "Given PR #212's review, one of its 13 checks running and none failed,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullChecks.backend(
          PullChecks.of([
            PullChecks.running,
            ...PullChecks.passed,
            PullChecks.skipped,
          ]),
        ),
      );

      testWidgets('when it opens given the window, '
          'then Checks reads 12 of 13 done, beside a ring that turns.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(checksRowRead(tester), ['◌', 'Checks', '12 of 13 done']);
      });

      testWidgets('when it opens given the window, '
          "then how many are done is in the list's quiet ink.", (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        final words = find.text('12 of 13 done');
        expect(
          tester.widget<Text>(words).style?.color,
          Palette.of(tester.element(words)).ink3,
        );
      });
    },
  );

  group("Given PR #212's review, 11 of its checks passed and one skipped,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PullChecks.backend(
        PullChecks.of([...PullChecks.passed, PullChecks.skipped]),
      ),
    );

    testWidgets('when it opens given the window, '
        'then Checks reads Passed.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      expect(checksRowRead(tester), ['✓', 'Checks', 'Passed']);
    });

    testWidgets('when Checks is clicked, '
        'then the head says how they ended.', (tester) async {
      await _openOnChecks(tester, backend);

      expect(
        inReview(
          find.text(
            'Checks  on c2c2c2c, its last commit · 11 passed, 1 skipped',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets(
    "Given PR #212's review, a check of its neutral and one passed, "
    'when Checks is clicked, '
    'then the neutral one has a line of its own, 1 neutral, after 1 passed.',
    (tester) async {
      final backend = PullChecks.backend(
        PullChecks.of([
          PullChecks.passed.first,
          const ReviewChecksRow(
            id: 'run/20',
            name: 'Nightly',
            state: ReviewChecksState.neutral,
          ),
        ]),
      );

      await _openOnChecks(tester, backend);

      expect(checksRead(tester), ['1 passed', '1 neutral']);
    },
  );

  group(
    "Given PR #212's review, one of its 3 checks failed, one cancelled and one passed (S897),",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullChecks.backend(PullChecks.withCancelled));

      testWidgets('when it opens given the window, '
          'then Checks reads 1 of 3 failed, 1 cancelled.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(checksRowRead(tester), [
          '✕',
          'Checks',
          '1 of 3 failed, 1 cancelled',
        ]);
      });

      testWidgets(
        'when Checks is clicked, '
        'then the cancelled one stands under its own name after what failed, and the one that passed on a line that opens.',
        (tester) async {
          await _openOnChecks(tester, backend);

          expect(checksRead(tester), [
            'Failed',
            '✕ | App tests · 3 of 4  failed at Run the tests | 6 min 12 s',
            'Cancelled',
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
        () => backend = PullChecks.backend(
          PullChecks.of([PullChecks.passed.first, PullChecks.cancelled]),
        ),
      );

      testWidgets('when it opens given the window, '
          "then Checks reads 1 of 2 cancelled, in the negative's ink.", (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        final words = find.text('1 of 2 cancelled');
        expect(checksRowRead(tester), ['✕', 'Checks', '1 of 2 cancelled']);
        expect(
          tester.widget<Text>(words).style?.color,
          Palette.of(tester.element(words)).negative,
        );
      });
    },
  );

  testWidgets("Given PR #212's review, its last commit with no checks, "
      'when it opens given the window, '
      'then its list has no Checks.', (tester) async {
    final backend = PullChecks.backend(PullChecks.of(const []));
    await startWithReview(tester, backend);

    await openReviewExpanded(tester);

    expect(
      [conversationRow.evaluate().length, checksRow.evaluate().length],
      [1, 0],
    );
  });

  testWidgets(
    "Given PR #212's review on its checks, one failed with its step not read yet, "
    'when its step comes, '
    'then it stands after its name, and its time stays where it stood.',
    (tester) async {
      final failed = ReviewChecksRow(
        id: PullChecks.failed.id,
        name: PullChecks.failedName,
        state: ReviewChecksState.failed,
        startedAt: PullChecks.failed.startedAt,
        endedAt: PullChecks.failed.endedAt,
      );
      final checks = PullChecks.of([failed, PullChecks.running]);
      final backend = PullChecks.backend(checks);
      await _openOnChecks(tester, backend);
      final time = tester.getRect(find.text('6 min 12 s'));

      backend.tellReview(
        PullChecks.reviewOf(checks).withChecksMoved(
          ReviewChecksMove(
            head: ReviewPage.second,
            checks: 2,
            runningChecks: 1,
            failedChecks: 1,
            failingCheck: PullChecks.failedName,
            moved: [PullChecks.failed],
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
    "Given PR #212's review given the window, its checks not read yet, "
    'when they come, '
    'then its progress is on its way down as Checks comes over it, and ends under it.',
    (tester) async {
      final backend = PullChecks.backend(null);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      double progress() =>
          tester.getTopLeft(inReviewList(find.byType(ReviewProgress))).dy;
      final from = progress();

      backend.tellReview(PullChecks.reviewOf(PullChecks.drawn));
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      final midway = progress();
      await letPageSettle(tester);

      expect([from, midway, progress()], _rises);
    },
  );

  testWidgets("Given PR #212's review from a server that reads no checks, "
      'when it opens given the window, '
      'then its list has no Checks.', (tester) async {
    final backend = PullChecks.backend(null);
    await startWithReview(tester, backend);

    await openReviewExpanded(tester);

    expect(
      [conversationRow.evaluate().length, checksRow.evaluate().length],
      [1, 0],
    );
  });

  group("Given harbor's PR #5602, a check of it failed, its review no chat's,", () {
    late FakeBackend backend;

    setUp(
      () => backend = HarborAsk.backend(
        review: HarborAsk.review.withChecks(
          PullChecks.of([PullChecks.failed, PullChecks.running]),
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

      await askFromCheck(tester, PullChecks.failedName);

      expect(box(tester), 'App tests · 3 of 4 failed on #5602: find why.');
    });

    testWidgets('when Ask an agent on the check that runs is clicked, '
        'then the box asks how it ends.', (tester) async {
      await open(tester);

      await askFromCheck(tester, PullChecks.runningName);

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
        await askFromCheck(tester, PullChecks.failedName);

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
        await askFromCheck(tester, PullChecks.failedName);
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
      'when Ask an agent on the check that failed is clicked, New reviewer is clicked and Start reviewer is clicked, '
      'then a new chat starts from the ask and holds the review.',
      (tester) async {
        await open(tester);
        await askFromCheck(tester, PullChecks.failedName);
        await clickInSheet(tester, 'New reviewer');

        await clickInSheet(tester, 'Start reviewer');

        final (page, chat) = backend.reviewersStarted.single;
        expect(
          (
            page: page,
            holds: backend.agentPages
                .firstWhere((each) => each.id == HarborAsk.page)
                .chat,
            ask: backend.launched.single.$3,
          ),
          (
            page: HarborAsk.page,
            holds: chat,
            ask:
                'App tests · 3 of 4 failed on #5602: find why.\n\n'
                'https://github.com/harbor-dev/harbor/pull/5602',
          ),
        );
      },
    );

    testWidgets(
      "when Ask an agent on the check that failed is clicked, its words are changed, the sheet closed with Esc and Ask an agent on it clicked again, "
      "then the box holds your words, and the review's own ask is as it was.",
      (tester) async {
        await open(tester);
        await askFromCheck(tester, PullChecks.failedName);
        await tester.enterText(
          inAskSheet(find.byType(EditableText)),
          'Run it again, twice.',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        await askFromCheck(tester, PullChecks.failedName);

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
        await askFromCheck(tester, PullChecks.runningName);

        backend.tellReview(
          HarborAsk.review.withChecks(
            PullChecks.of([PullChecks.failed, PullChecks.ranOut]),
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
        await askFromCheck(tester, PullChecks.runningName);
        final before = tester.getTopLeft(checkLine(PullChecks.runningName));

        backend.tellReview(
          HarborAsk.review.withChecks(
            PullChecks.of([PullChecks.failed, PullChecks.ranOut]),
          ),
        );
        await settle(tester);

        expect(
          (
            at: tester.getTopLeft(checkLine(PullChecks.runningName)),
            read: checksRead(tester).skip(2).take(2).join(', '),
          ),
          (at: before, read: 'Running, ✓ | Server tests · 2 of 2 | 4 min 20 s'),
        );
      },
    );

    testWidgets(
      'when Ask an agent on the check that runs is clicked, the check passes and the sheet is closed with Esc, '
      'then it goes to 1 passed, and Running goes.',
      (tester) async {
        await open(tester);
        await askFromCheck(tester, PullChecks.runningName);
        backend.tellReview(
          HarborAsk.review.withChecks(
            PullChecks.of([PullChecks.failed, PullChecks.ranOut]),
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
        await askFromCheck(tester, PullChecks.failedName);
        await tester.enterText(
          inAskSheet(find.byType(EditableText)),
          'Run it again, twice.',
        );

        backend.tellReview(
          HarborAsk.review.withChecks(PullChecks.of(const [])),
        );
        await settle(tester);

        expect(
          askSheet.evaluate().isEmpty ? null : box(tester),
          'Run it again, twice.',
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
        review: HarborAsk.review.withChecks(PullChecks.of([PullChecks.failed])),
      );
      await startOnHarbor(tester, backend, at: pagesTime);
      await openPullFromRow(tester, 5602);
      await showReviewList(tester);
      await openChecks(tester);
      await askFromCheck(tester, PullChecks.failedName);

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

/// Three places of what glides down: where it stood, on its way, and where it
/// rests, each lower than the one before.
final _rises = predicate<List<double>>(
  (at) => at[0] < at[1] && at[1] < at[2],
  'moves down from the first, through the second, to the third',
);
