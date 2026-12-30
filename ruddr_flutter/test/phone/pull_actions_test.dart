import 'dart:async';

import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewTalkState;
import 'package:ruddr_flutter/src/shell/page_acts.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;
import 'package:ruddr_flutter/src/shell/pull_actions.dart';
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ThreadLink;
import 'package:ruddr_flutter/src/shell/thread_says.dart'
    show resolvedHereLabel, resolvedLabel;
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyphs;

import '../support/chat_menu.dart' show inMenuToast;
import '../support/descendant.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/pages.dart' show letPageSettle;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk, openPullFromRow;
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/pull_standing.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_choice_head_test.dart' show openThreadOnSheet;
import 'review_github_threads_test.dart' show inSheetThread;

// A pull request's own actions on GitHub on the phone (A787; review.md, *A pull
// request's own actions stand where each shows*; pull-actions/p1 A): its state
// beside the project, its menu and Close in sheets, its reviewers on a line of
// their own, ✓ on a thread, and a row's menu in the project's list. The
// desktop's: test/shell/pull_state_test.dart, pull_reviewers_test.dart,
// pull_threads_on_github_test.dart and pull_row_actions_test.dart.

const _on = PullOfReview(ReviewPage.id);

const _refusal = Refused(
  'GitHub refused this: “Resource not accessible by integration.” Nothing was '
  'closed.',
);

/// Opens the review on [backend] on the phone, on its Conversation.
Future<void> _opensConversation(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await openReviewOnPhone(tester, backend);
  await openConversation(tester);
}

/// Opens the review on [backend] on the phone, and Close's card from its state.
Future<void> _opensClose(WidgetTester tester, FakeBackend backend) async {
  await openReviewOnPhone(tester, backend);
  await openStateMenu(tester);
  await pickInMenu(tester, 'Close…');
}

/// What GitHub was asked of a thread, in order: resolved, or opened again.
List<String> _asked(FakeBackend backend) => [
  for (final (_, thread, :resolved) in backend.gitHubThreadsMoved)
    '$thread ${resolved ? 'resolved' : 'opened'}',
];

void main() {
  readsSemantics();

  group(
    "Given PR #212's review on the phone, a draft on GitHub, which lets you make it ready and close it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pullStands(
          const PullStanding(
            state: PullState.draft,
            may: {PullAct.ready, PullAct.close},
            login: 'you-there',
          ),
        ),
      );

      testWidgets(
        'when it is opened, '
        'then Draft stands under its title in its head, whole (pull-actions/p1 A).',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          final head = inReview(find.byType(PagePhoneBar));
          expect(
            (
              reads: chipReads(tester),
              whole: drawnWhole(tester, 'Draft', within: pullChip),
              under:
                  tester.getCenter(pullChip).dy >=
                  tester
                      .getBottomLeft(
                        descendant(
                          of: head,
                          matching: find.textContaining(PullReview.title),
                        ),
                      )
                      .dy,
              inHead: descendant(
                of: head,
                matching: find.byType(PullStateChip),
              ).evaluate().length,
            ),
            (reads: 'Draft', whole: true, under: true, inHead: 1),
          );
        },
      );

      testWidgets(
        'when its state is tapped, '
        'then a sheet offers Ready for review and Close, and says what GitHub does with it.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openStateMenu(tester);

          expect(menuReads(tester), [
            '#212',
            'Ready for review',
            'GitHub asks its code owners too',
            'Close…',
          ]);
        },
      );

      testWidgets('when Ready for review is tapped, GitHub yet to take it, '
          'then it reads Open at once, and GitHub is asked for that alone.', (
        tester,
      ) async {
        final takes = Completer<void>();
        addTearDown(takes.complete);
        backend.gitHubTakes.add(takes.future);
        await openReviewOnPhone(tester, backend);
        await openStateMenu(tester);

        await pickInMenu(tester, 'Ready for review');

        expect(chipReads(tester), 'Open');
        expect(backend.pullMoves, [(_on, PullAct.ready, null)]);
      });

      testWidgets(
        'when Ready for review is tapped, and GitHub refuses it, '
        "then it reads Draft again, and the toast says why in GitHub's words.",
        (tester) async {
          backend.gitHubRefusal = _refusal;
          await openReviewOnPhone(tester, backend);
          await openStateMenu(tester);

          await pickInMenu(tester, 'Ready for review');
          final reported = tester.takeException();

          expect(chipReads(tester), 'Draft');
          expect(toastReads(tester), [
            'Ready for review #212',
            _refusal.reason,
          ]);
          expect('$reported', '$_refusal');
        },
      );

      testWidgets(
        "when Close is tapped on its card with no word, "
        'then GitHub closes it with none, the sheet goes, and it reads Closed.',
        (tester) async {
          await _opensClose(tester, backend);

          await pressInCloseCard(tester, 'Close');

          expect(backend.pullMoves, [(_on, PullAct.close, null)]);
          expect(
            (cards: closeCard.evaluate().length, reads: chipReads(tester)),
            (cards: 0, reads: 'Closed'),
          );
        },
      );

      testWidgets(
        'when #240 has it now. is written on its card and Close tapped, and GitHub refuses it, '
        "then the sheet stays with your word and GitHub's, and it reads Draft still.",
        (tester) async {
          backend.gitHubRefusal = _refusal;
          await _opensClose(tester, backend);
          await writeWord(tester, '#240 has it now.');

          await pressInCloseCard(tester, 'Close');

          expect(backend.pullMoves, [(_on, PullAct.close, '#240 has it now.')]);
          expect(
            (
              word: wordKept(tester),
              why: inCloseCard(find.text(_refusal.reason)).evaluate().length,
              reads: chipReads(tester),
            ),
            (word: '#240 has it now.', why: 1, reads: 'Draft'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review on a phone 320 wide, merged on GitHub, which lets you do nothing to it, "
    'when its state is tapped, '
    'then Merged reads whole, and no sheet comes.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        pullStands(const PullStanding(state: PullState.merged)),
        size: const Size(320, 640),
      );

      await openStateMenu(tester);

      expect(
        (
          whole: drawnWhole(tester, 'Merged', within: pullChip),
          menus: pullMenu.evaluate().length,
        ),
        (whole: true, menus: 0),
      );
    },
  );

  group(
    "Given PR #212's review on the phone, tvaldez's approval on 4 November and mira-k yet to answer an ask, GitHub suggesting fxschwartz, who changed its files,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            pullStands(
                PullStanding(
                  state: PullState.open,
                  may: const {PullAct.ask},
                  login: 'you-there',
                  reviewers: [
                    PullReviewer(
                      name: 'tvaldez',
                      said: ReviewTalkState.approved,
                      saidAt: DateTime(2026, 11, 4, 11),
                    ),
                    PullReviewer(
                      name: 'mira-k',
                      asked: true,
                      askedAt: DateTime(2026, 11, 4, 9),
                    ),
                  ],
                ),
              )
              ..peopleSuggested = const [
                PullPerson(name: 'fxschwartz', changedFiles: true),
              ],
      );

      testWidgets(
        'when its Conversation is opened, '
        'then they stand on a line named Reviewers over it, ✓ and a ring at their corners (pull-actions/p1 A).',
        (tester) async {
          await _opensConversation(tester, backend);

          expect(facesIn(tester, reviewersShown), [
            (name: 'tvaldez', asked: false, mark: Glyphs.check),
            (name: 'mira-k', asked: true, mark: null),
          ]);
          expect(
            (
              named: descendant(
                of: reviewersShown,
                matching: find.text(PullReviewers.lineLabel),
              ).evaluate().length,
              over:
                  tester.getBottomLeft(reviewersShown).dy <=
                  tester.getTopLeft(conversation).dy,
            ),
            (named: 1, over: true),
          );
        },
      );

      testWidgets(
        'when Ask for a review is tapped, fxschwartz and tvaldez ticked and Ask 2 tapped, '
        'then GitHub is asked for both, the sheet goes, and all three stand on the line, asked.',
        (tester) async {
          await _opensConversation(tester, backend);
          await openAsk(tester);
          await tick(tester, 'fxschwartz');
          await tick(tester, 'tvaldez');

          await pressInAskCard(tester, 'Ask 2');

          expect(
            [
              for (final (on, people, _) in backend.reviewAsks)
                (on, people.join(', ')),
            ],
            [(_on, 'fxschwartz, tvaldez')],
          );
          expect(askCard, findsNothing);
          expect(
            [
              for (final each in facesIn(tester, reviewersShown))
                if (each.asked) each.name,
            ],
            ['tvaldez', 'mira-k', 'fxschwartz'],
          );
        },
      );

      testWidgets("when Ask for a review is tapped, and ✕ on mira-k's row, "
          'then the ask is taken back, and tvaldez stands alone on the line.', (
        tester,
      ) async {
        await _opensConversation(tester, backend);
        await openAsk(tester);

        await tester.tap(
          inAskCard(find.bySemanticsLabel("Take back mira-k's ask")),
        );
        await letPageSettle(tester);

        expect(backend.asksTakenBack, [(_on, 'mira-k', team: false)]);
        expect(
          [for (final each in facesIn(tester, reviewersShown)) each.name],
          ['tvaldez'],
        );
      });
    },
  );

  group(
    "Given PR #212's review on the phone, tvaldez's thread on the picker's lines 42 to 43, which GitHub lets you resolve,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pullStands(
          const PullStanding(state: PullState.open, login: 'you-there'),
          threads: [tvaldezThread(canMove: true)],
        ),
      );

      testWidgets(
        'when Resolve on GitHub is tapped on its sheet, '
        'then GitHub is asked for it, and the toast has Undo (pull-actions/p1 A).',
        (tester) async {
          await openThreadOnSheet(tester, backend, size: const Size(390, 844));

          await tester.tap(
            inSheetThread(find.bySemanticsLabel(resolveOnGitHubLabel)),
          );
          await letPageSettle(tester);

          expect(_asked(backend), ['501 resolved']);
          expect(toastReads(tester), [resolvedOnGitHub, 'Undo']);
        },
      );

      testWidgets(
        'when Resolve on GitHub is tapped on its line in Conversation, then Undo in the toast, '
        'then GitHub is asked to open it, and its line can be ticked again.',
        (tester) async {
          await _opensConversation(tester, backend);
          final line = inConversation(find.byType(ThreadLink));
          Finder onLine(Finder finder) =>
              descendant(of: line, matching: finder);
          await tester.ensureVisible(line);
          await letPageSettle(tester);
          await tester.tap(onLine(find.bySemanticsLabel(resolveOnGitHubLabel)));
          await letPageSettle(tester);

          await tester.tap(inMenuToast(find.text('Undo')));
          await letPageSettle(tester);

          expect(_asked(backend), ['501 resolved', '501 opened']);
          expect(
            (
              ticks: onLine(
                find.bySemanticsLabel(resolveOnGitHubLabel),
              ).evaluate().length,
              resolved: onLine(find.text(resolvedLabel)).evaluate().length,
            ),
            (ticks: 1, resolved: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, tvaldez's thread, which you resolved here alone before, and GitHub lets you resolve, "
    'when Resolve on GitHub too is tapped on its line in Conversation, then Undo in the toast, '
    'then GitHub has it open, and its line says Resolved here, ✓ beside it.',
    (tester) async {
      final backend = pullStands(
        const PullStanding(state: PullState.open, login: 'you-there'),
        threads: [tvaldezThread(canMove: true)],
        thread: resolvedHere,
      );
      await _opensConversation(tester, backend);
      final line = inConversation(find.byType(ThreadLink));
      Finder onLine(Finder finder) => descendant(of: line, matching: finder);
      await tester.ensureVisible(line);
      await letPageSettle(tester);

      await tester.tap(onLine(find.bySemanticsLabel(resolveOnGitHubTooLabel)));
      await letPageSettle(tester);
      await tester.tap(inMenuToast(find.text('Undo')));
      await letPageSettle(tester);

      expect(_asked(backend), ['501 resolved', '501 opened']);
      expect(
        (
          here: onLine(find.text(resolvedHereLabel)).evaluate().length,
          ticks: onLine(
            find.bySemanticsLabel(resolveOnGitHubTooLabel),
          ).evaluate().length,
        ),
        (here: 1, ticks: 1),
      );
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, tvaldez's thread, which GitHub doesn't let you resolve, "
    'when Resolve here is tapped on its sheet, '
    'then it is resolved here alone.',
    (tester) async {
      final backend = pullStands(
        const PullStanding(state: PullState.open),
        threads: [tvaldezThread(canMove: false)],
      );
      await openThreadOnSheet(tester, backend, size: const Size(390, 844));

      await tester.tap(inSheetThread(find.bySemanticsLabel(resolveHereLabel)));
      await letPageSettle(tester);

      expect(backend.reviewThreadsResolved, [(ReviewPage.id, 501)]);
      expect(_asked(backend), isEmpty);
    },
  );

  testWidgets(
    "Given harbor's PR #5602 on the phone, a draft, whose review nobody opened before, "
    'when its row is tapped, its page yet to come, '
    'then Draft stands beside harbor under its title already.',
    (tester) async {
      final comes = Completer<void>();
      addTearDown(comes.complete);
      final backend = HarborAsk.backend()
        ..tellsReviewSteps = true
        ..pullOpensAfter = comes.future
        ..tellPullRequests(MadeUp.harbor.id, [
          HarborPulls.tideTables.standingAs(
            const PullStanding(
              state: PullState.draft,
              may: {PullAct.ready, PullAct.close},
            ),
          ),
        ]);
      await startOnHarborPhone(tester, backend);
      await tester.tap(prFold('1 draft'));
      await waitOutMotion(tester);

      await openPullFromRow(tester, HarborPulls.tideTables.number);

      final head = find.byType(PullUnderTitle);
      expect(
        (
          project: descendant(
            of: head,
            matching: find.text(MadeUp.harbor.name),
          ).evaluate().length,
          state: descendant(
            of: head,
            matching: find.widgetWithText(PullStateMark, 'Draft'),
          ).evaluate().length,
          reviews: theReview.evaluate().length,
        ),
        (project: 1, state: 1, reviews: 0),
      );
    },
  );

  group(
    "Given harbor's PRs on the phone, #1, open on GitHub, and the draft #2 in its fold,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 9).standingAs(
            const PullStanding(
              state: PullState.open,
              may: {PullAct.draft, PullAct.close, PullAct.ask},
              login: 'harbor-owner',
            ),
          ),
          pr(2, days: 8, draft: true).standingAs(
            const PullStanding(
              state: PullState.draft,
              may: {PullAct.ready, PullAct.close},
              login: 'harbor-owner',
            ),
          ),
        ]),
      );

      testWidgets(
        "when #1's row is pressed long, "
        'then its sheet holds what it did, then what you do to it on GitHub, Close last (pull-actions/p1 A).',
        (tester) async {
          await startOnHarborPhone(tester, backend);

          await pressRowLong(tester, 1);

          expect(menuReads(tester).skip(2), [
            'Ask an agent',
            'Pin',
            'Ignore',
            'Open on GitHub',
            'Back to a draft',
            "It can't be merged until it's ready",
            PullReviewers.askLabel,
            'Close…',
          ]);
        },
      );

      testWidgets(
        "when #1's row is pressed long, Close… tapped, and Close on its card, "
        'then GitHub closes it, and its row leaves the list.',
        (tester) async {
          await startOnHarborPhone(tester, backend);
          await pressRowLong(tester, 1);
          await tapInRowMenu(tester, 'Close…');

          await pressInCloseCard(tester, 'Close');
          await waitOutMotion(tester);

          expect(backend.pullMoves, [
            (PullOfProject(MadeUp.harbor.id, 1), PullAct.close, null),
          ]);
          expect(laneRead(tester), [
            '1 draft, never your move until marked ready',
          ]);
        },
      );

      testWidgets('when the fold of drafts is opened, '
          "then Draft stands on #2's row, and nowhere on #1's.", (
        tester,
      ) async {
        await startOnHarborPhone(tester, backend);

        await tester.tap(prFold('1 draft'));
        await waitOutMotion(tester);

        Finder markOn(int number) => find.descendant(
          of: prRow(number),
          matching: find.widgetWithText(PullStateMark, 'Draft'),
        );
        expect(
          (
            second: markOn(2).evaluate().length,
            first: markOn(1).evaluate().length,
          ),
          (second: 1, first: 0),
        );
      });
    },
  );
}
