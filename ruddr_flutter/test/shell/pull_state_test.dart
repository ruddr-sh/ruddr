import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageBar;
import 'package:ruddr_flutter/src/shell/pull_actions.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart' show PullOpening;

import '../support/chat_menu.dart' show menuToast;
import '../support/descendant.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/motion.dart' show eachFrame, motionLimit, stepsEachFrameTo;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/pull_standing.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';

// A pull request's state, a chip after its title in its review's bar, whose
// click changes it, and Close, which asks first (A787; review.md, *A pull
// request's own actions stand where each shows*; pull-actions/p1 A). The
// phone's: test/phone/pull_actions_test.dart; a row's of the project's list:
// test/shell/pull_row_actions_test.dart.

const _on = PullOfReview(ReviewPage.id);

/// Why GitHub refuses it, in its words.
const _refusal = Refused(
  'GitHub refused this: “Draft pull requests are not supported in this '
  'repository.” #212 stands as it did.',
);

const _long =
    'Pick a model from the list, and keep the pick as the list is read again';

/// Opens the review on [backend], given the window, on its Conversation.
Future<void> _opens(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await openConversation(tester);
}

/// The same, with Close's card open.
Future<void> _opensClose(WidgetTester tester, FakeBackend backend) async {
  await _opens(tester, backend);
  await openStateMenu(tester);
  await pickInMenu(tester, 'Close…');
}

void main() {
  group(
    "Given PR #212's review given the window, a draft on GitHub, which lets you make it ready and close it,",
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
        'then Draft stands right after its title, on its line (pull-actions/p1 A).',
        (tester) async {
          await _opens(tester, backend);

          final bar = inReview(find.byType(PageBar));
          final title = tester.getRect(
            descendant(
              of: bar,
              matching: find.textContaining(PullReview.title),
            ).first,
          );
          final chip = tester.getRect(pullChip);
          expect(
            (
              says: chipReads(tester),
              after: chip.left >= title.right,
              online: chip.top < title.bottom && chip.bottom > title.top,
              inBar: descendant(
                of: bar,
                matching: find.byType(PullStateChip),
              ).evaluate().length,
            ),
            (says: 'Draft', after: true, online: true, inBar: 1),
          );
        },
      );

      testWidgets(
        'when its state is clicked, '
        'then it offers Ready for review and Close, and says what GitHub does with it.',
        (tester) async {
          await _opens(tester, backend);

          await openStateMenu(tester);

          expect(menuReads(tester), [
            'Ready for review',
            'GitHub asks its code owners too',
            'Close…',
          ]);
        },
      );

      testWidgets('when Ready for review is clicked, GitHub yet to take it, '
          'then it reads Open at once.', (tester) async {
        final takes = Completer<void>();
        addTearDown(takes.complete);
        backend.gitHubTakes.add(takes.future);
        await _opens(tester, backend);
        await openStateMenu(tester);

        await pickInMenu(tester, 'Ready for review');

        expect(chipReads(tester), 'Open');
      });

      testWidgets('when Ready for review is clicked, '
          'then GitHub is asked for that alone, once.', (tester) async {
        await _opens(tester, backend);
        await openStateMenu(tester);

        await pickInMenu(tester, 'Ready for review');

        expect(backend.pullMoves, [(_on, PullAct.ready, null)]);
      });

      testWidgets(
        'when Ready for review is clicked, and GitHub refuses it, '
        "then it reads Draft again, and the toast says why in GitHub's words.",
        (tester) async {
          backend.gitHubRefusal = _refusal;
          await _opens(tester, backend);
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

      testWidgets('when Ready for review is clicked, '
          'then its room goes from Draft to Open a step a frame.', (
        tester,
      ) async {
        await _opens(tester, backend);
        await openStateMenu(tester);
        double wide() => tester.getSize(pullChip).width;
        final draft = wide();

        await tester.tap(
          descendant(of: pullMenu, matching: find.text('Ready for review')),
        );
        await tester.pump();
        final widths = await eachFrame(tester, motionLimit, wide);

        expect(widths.last, isNot(draft));
        expect(widths, stepsEachFrameTo(widths.last));
      });
    },
  );

  group(
    "Given PR #212's review given the window, open on GitHub, which lets you turn it back into a draft and close it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pullStands(
          const PullStanding(
            state: PullState.open,
            may: {PullAct.draft, PullAct.close},
            login: 'you-there',
          ),
        ),
      );

      testWidgets(
        'when its state is clicked, '
        'then it offers Back to a draft and Close, and says what GitHub does with it.',
        (tester) async {
          await _opens(tester, backend);

          await openStateMenu(tester);

          expect(menuReads(tester), [
            'Back to a draft',
            "It can't be merged until it's ready",
            'Close…',
          ]);
        },
      );

      testWidgets('when Back to a draft is clicked, '
          'then it reads Draft, and GitHub is asked for that alone.', (
        tester,
      ) async {
        await _opens(tester, backend);
        await openStateMenu(tester);

        await pickInMenu(tester, 'Back to a draft');

        expect(chipReads(tester), 'Draft');
        expect(backend.pullMoves, [(_on, PullAct.draft, null)]);
      });

      testWidgets(
        'when Close… is clicked, '
        'then a card asks first, says what closing does and who it goes as, and nothing went to GitHub.',
        (tester) async {
          await _opens(tester, backend);
          await openStateMenu(tester);

          await pickInMenu(tester, 'Close…');

          expect(
            (
              asks: inCloseCard(find.text('Close #212?')).evaluate().length,
              does: inCloseCard(
                find.text(PullCloseCard.does),
              ).evaluate().length,
              as: inCloseCard(
                find.textContaining('you-there'),
              ).evaluate().length,
              word: wordKept(tester),
              moves: backend.pullMoves.length,
            ),
            (asks: 1, does: 1, as: 1, word: '', moves: 0),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, open on GitHub, and Close's card asking,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pullStands(
          const PullStanding(
            state: PullState.open,
            may: {PullAct.draft, PullAct.close},
            login: 'you-there',
          ),
        ),
      );

      testWidgets('when two lines are written in it, '
          'then it grows by the second, its box having room for one.', (
        tester,
      ) async {
        await _opensClose(tester, backend);
        final stood = tester.getSize(closeCard).height;

        await writeWord(tester, '#240 has it now.\nThanks.');

        expect(tester.getSize(closeCard).height, greaterThan(stood));
      });

      testWidgets(
        'when Close is clicked with no word, '
        'then GitHub closes it with none, the card goes, and it reads Closed.',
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

      testWidgets('when #240 has it now. is written in it and Close clicked, '
          'then the word goes with the close.', (tester) async {
        await _opensClose(tester, backend);
        await writeWord(tester, '#240 has it now.');

        await pressInCloseCard(tester, 'Close');

        expect(backend.pullMoves, [(_on, PullAct.close, '#240 has it now.')]);
      });

      testWidgets(
        'when #240 has it now. is written in it and Close clicked, and GitHub refuses it, '
        "then the card stays with your word and GitHub's, and it reads Open still.",
        (tester) async {
          backend.gitHubRefusal = _refusal;
          await _opensClose(tester, backend);
          await writeWord(tester, '#240 has it now.');

          await pressInCloseCard(tester, 'Close');

          expect(
            (
              word: wordKept(tester),
              why: inCloseCard(find.text(_refusal.reason)).evaluate().length,
              reads: chipReads(tester),
              toasts: menuToast.evaluate().length,
            ),
            (word: '#240 has it now.', why: 1, reads: 'Open', toasts: 0),
          );
        },
      );

      testWidgets(
        'when #240 has it now. is written in it, Cancel clicked, and Close… again, '
        'then your word stands in it, and nothing went to GitHub.',
        (tester) async {
          await _opensClose(tester, backend);
          await writeWord(tester, '#240 has it now.');

          await pressInCloseCard(tester, 'Cancel');
          await openStateMenu(tester);
          await pickInMenu(tester, 'Close…');

          expect(
            (word: wordKept(tester), moves: backend.pullMoves.length),
            (word: '#240 has it now.', moves: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, closed on GitHub, which lets you open it again, "
    'when its state is clicked and Open again picked, '
    'then it reads Open, and GitHub is asked for that alone.',
    (tester) async {
      final backend = pullStands(
        const PullStanding(
          state: PullState.closed,
          may: {PullAct.reopen},
          login: 'you-there',
        ),
      );
      await _opens(tester, backend);

      await openStateMenu(tester);
      await pickInMenu(tester, 'Open again');

      expect(chipReads(tester), 'Open');
      expect(backend.pullMoves, [(_on, PullAct.reopen, null)]);
    },
  );

  group(
    "Given PR #212's review given the window, closed on GitHub as the draft it was, which it doesn't say while it's closed,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pullStands(
          const PullStanding(
            state: PullState.closed,
            may: {PullAct.reopen},
            login: 'you-there',
          ),
        )..reopensAsDraft = true,
      );

      testWidgets(
        'when its state is clicked and Open again picked, '
        'then it reads Draft once GitHub answers, and offers to make it ready.',
        (tester) async {
          await _opens(tester, backend);
          await openStateMenu(tester);

          await pickInMenu(tester, 'Open again');
          await openStateMenu(tester);

          expect(chipReads(tester), 'Draft');
          expect(menuReads(tester), contains('Ready for review'));
        },
      );

      testWidgets(
        'when Open again is picked, and someone merges it on GitHub since, '
        'then it reads Merged.',
        (tester) async {
          await _opens(tester, backend);
          await openStateMenu(tester);
          await pickInMenu(tester, 'Open again');

          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .withPullStanding(const PullStanding(state: PullState.merged)),
          );
          await letPageSettle(tester);

          expect(chipReads(tester), 'Merged');
        },
      );
    },
  );

  testWidgets("Given PR #212's review given the window, merged on GitHub, "
      'when its state is clicked, '
      'then it says Merged, and offers nothing.', (tester) async {
    await _opens(
      tester,
      pullStands(const PullStanding(state: PullState.merged)),
    );

    await openStateMenu(tester);

    expect(
      (reads: chipReads(tester), menus: pullMenu.evaluate().length),
      (reads: 'Merged', menus: 0),
    );
  });

  testWidgets(
    "Given PR #212's review given the window, open on GitHub, which lets you ask for reviews alone, "
    'when its state is clicked, '
    'then it says Open, and offers nothing.',
    (tester) async {
      await _opens(
        tester,
        pullStands(
          const PullStanding(state: PullState.open, may: {PullAct.ask}),
        ),
      );

      await openStateMenu(tester);

      expect(
        (reads: chipReads(tester), menus: pullMenu.evaluate().length),
        (reads: 'Open', menus: 0),
      );
    },
  );

  testWidgets(
    "Given PR #212's review of a server that doesn't say how it stands, "
    'when it is opened, '
    'then no state stands in its bar.',
    (tester) async {
      final backend = PullReview.backend();

      await _opens(tester, backend);

      expect(find.byType(PullStateMark), findsNothing);
    },
  );

  testWidgets(
    "Given PR #212's review, a draft whose title is a line long, in a window 900 wide, "
    'when it opens in the side panel, '
    'then Draft reads whole beside a title cut before it (A513).',
    (tester) async {
      final backend = pullStands(
        const PullStanding(
          state: PullState.draft,
          may: {PullAct.ready, PullAct.close},
        ),
        title: _long,
      );
      await startWithReview(tester, backend, size: const Size(900, 700));

      await openReviewDocked(tester);

      final bar = inReview(find.byType(PageBar));
      expect(
        (
          whole: drawnWhole(tester, 'Draft', within: pullChip),
          inside: tester.getRect(pullChip).right <= tester.getRect(bar).right,
          title: drawnWhole(tester, _long, within: bar),
        ),
        (whole: true, inside: true, title: false),
      );
    },
  );

  testWidgets(
    "Given harbor's PR #5602, a draft, whose review nobody opened before, "
    'when its row is clicked, its page yet to come, '
    'then Draft stands in the bar that opens.',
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
      await startOnHarbor(tester, backend);
      await tester.tap(prFold('1 draft'));
      await letPageSettle(tester);

      await openPullFromRow(tester, HarborPulls.tideTables.number);

      expect(
        descendant(
          of: find.byType(PullOpening),
          matching: find.widgetWithText(PullStateMark, 'Draft'),
        ),
        findsOneWidget,
      );
    },
  );
}
