import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/shell/pull_actions.dart';

import '../support/chat_menu.dart' show rightClick;
import '../support/descendant.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk, askSheet;
import '../support/pull_requests.dart';
import '../support/pull_standing.dart';
import '../support/system.dart' show setReducedMotion;

// What you do to a pull request on GitHub from its row in its project's list
// (A787; review.md, *A pull request's own actions stand where each shows*;
// pull-actions/p1 A): in its menu, on a right-click or from its hover's ⋯,
// after what the menu holds already; and a draft's mark after its title. The
// phone's: test/phone/pull_actions_test.dart.

PullPlace _on(int number) => PullOfProject(MadeUp.harbor.id, number);

const _refusal = Refused(
  'GitHub refused this: “Pull request is not in a state to be closed.” Nothing '
  'was closed.',
);

/// #1, open on GitHub, which lets you do anything to it, and #2, a draft, which
/// GitHub lets you make ready and close, in harbor's Collaborators lane; #1's
/// review opens from its row.
FakeBackend _harbor() =>
    HarborAsk.backend(alsoFrom: 1)..tellPullRequests(MadeUp.harbor.id, [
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
    ]);

/// Right-clicks [number]'s row on its face, which opens its menu.
Future<void> _opensMenu(WidgetTester tester, int number) async {
  await rightClick(tester, faceIn(prRow(number)));
  await waitOutMotion(tester);
}

/// Picks [label] in it, and lets what it opens come in its place.
Future<void> _picks(WidgetTester tester, String label) async {
  await tester.tap(descendant(of: pullMenu, matching: find.text(label)));
  await waitOutMotion(tester);
  await waitOutMotion(tester);
}

void main() {
  group(
    "Given harbor's PRs open, #1, which GitHub lets you do anything to, and the draft #2 in its fold,",
    () {
      late FakeBackend backend;

      setUp(() => backend = _harbor());

      testWidgets(
        "when #1's row is right-clicked, "
        'then its menu holds what its hover does, then what you do to it on GitHub, Close last (pull-actions/p1 A).',
        (tester) async {
          await startOnHarbor(tester, backend);

          await _opensMenu(tester, 1);

          expect(menuReads(tester), [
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

      testWidgets("when the pointer rests on #1's row and ⋯ is clicked, "
          'then the same menu opens under it.', (tester) async {
        await startOnHarbor(tester, backend);

        await clickPrAct(tester, 1, 'More');
        await waitOutMotion(tester);

        expect(menuReads(tester), contains('Back to a draft'));
        expect(
          tester.getTopLeft(pullMenu).dy,
          greaterThanOrEqualTo(tester.getCenter(prRow(1)).dy),
        );
      });

      testWidgets(
        "when ⋯ is clicked on #1's row, and Ask an agent in its menu, the pointer off the row, "
        'then its sheet stands once what the row held has gone.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await clickPrAct(tester, 1, 'More');
          await waitOutMotion(tester);

          await _picks(tester, 'Ask an agent');

          expect(
            (
              sheets: askSheet.evaluate().length,
              acts: prActsRead(tester, 1).length,
            ),
            (sheets: 1, acts: 0),
          );
        },
      );

      testWidgets(
        "when ⋯ is clicked on #1's row, and Close… in its menu, with motion reduced, "
        'then its card asks.',
        (tester) async {
          setReducedMotion(tester);
          await startOnHarbor(tester, backend);
          await clickPrAct(tester, 1, 'More');
          await waitOutMotion(tester);

          await _picks(tester, 'Close…');

          expect(inCloseCard(find.text('Close #1?')), findsOneWidget);
        },
      );

      testWidgets(
        "when ⋯ is clicked on #1's row, and Ask for a review in its menu, with motion reduced, "
        'then its card stands.',
        (tester) async {
          setReducedMotion(tester);
          await startOnHarbor(tester, backend);
          await clickPrAct(tester, 1, 'More');
          await waitOutMotion(tester);

          await _picks(tester, PullReviewers.askLabel);

          expect(askCard, findsOneWidget);
        },
      );

      testWidgets('when the fold of drafts is opened, '
          "then Draft stands after #2's title, and nothing after #1's.", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await tester.tap(prFold('1 draft'));
        await waitOutMotion(tester);

        final mark = find.descendant(
          of: prRow(2),
          matching: find.widgetWithText(PullStateMark, 'Draft'),
        );
        expect(
          tester.getTopLeft(mark).dx,
          greaterThanOrEqualTo(
            tester
                .getTopRight(
                  find.descendant(
                    of: prRow(2),
                    matching: find.text('Pull request 2'),
                  ),
                )
                .dx,
          ),
        );
        expect(
          find.descendant(of: prRow(1), matching: find.byType(PullStateMark)),
          findsNothing,
        );
      });

      testWidgets("when Ready for review is picked in #2's menu, "
          'then it leaves the fold for the lane, and GitHub is asked for it.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await tester.tap(prFold('1 draft'));
        await waitOutMotion(tester);
        await _opensMenu(tester, 2);

        await _picks(tester, 'Ready for review');

        expect(laneRead(tester), ['#1', '#2']);
        expect(backend.pullMoves, [(_on(2), PullAct.ready, null)]);
      });

      testWidgets(
        "when Close… is picked in #1's menu, A duplicate of #2. is written, and Close clicked, "
        'then GitHub closes it with your word, and its row leaves the list.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await _opensMenu(tester, 1);
          await _picks(tester, 'Close…');
          await writeWord(tester, 'A duplicate of #2.');

          await pressInCloseCard(tester, 'Close');
          await waitOutMotion(tester);

          expect(backend.pullMoves, [
            (_on(1), PullAct.close, 'A duplicate of #2.'),
          ]);
          expect(laneRead(tester), [
            '1 draft, never your move until marked ready',
          ]);
        },
      );

      testWidgets(
        "when Close… is picked in #1's menu and Close clicked, and GitHub refuses it, "
        "then the card says why in GitHub's words, and #1 is where it was.",
        (tester) async {
          backend.gitHubRefusal = _refusal;
          await startOnHarbor(tester, backend);
          await _opensMenu(tester, 1);
          await _picks(tester, 'Close…');

          await pressInCloseCard(tester, 'Close');

          expect(inCloseCard(find.text(_refusal.reason)), findsOneWidget);
          expect(laneRead(tester).first, '#1');
        },
      );

      testWidgets(
        "when Ask for a review is picked in #1's menu, tove found and ticked, and Ask 1 clicked, "
        'then GitHub is asked for the review of #1.',
        (tester) async {
          backend.peopleFound = const [PullPerson(name: 'tove')];
          await startOnHarbor(tester, backend);
          await _opensMenu(tester, 1);
          await _picks(tester, PullReviewers.askLabel);
          await findPeople(tester, 'tove');
          await tick(tester, 'tove');

          await pressInAskCard(tester, 'Ask 1');

          expect(
            [
              for (final (on, people, _) in backend.reviewAsks)
                (on, people.join(', ')),
            ],
            [(_on(1), 'tove')],
          );
        },
      );
    },
  );

  group(
    "Given harbor's PR #3 on a server that doesn't say how it stands, and #4, which GitHub lets you do nothing to,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(3, days: 7),
          pr(4, days: 6).standingAs(const PullStanding(state: PullState.open)),
        ]),
      );

      testWidgets("when #3's row is right-clicked, "
          'then its menu holds what it did before, and nothing of GitHub.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await _opensMenu(tester, 3);

        expect(menuReads(tester), [
          'Ask an agent',
          'Pin',
          'Ignore',
          'Open on GitHub',
        ]);
      });

      testWidgets("when #4's row is right-clicked, "
          'then nothing GitHub refuses you is offered.', (tester) async {
        await startOnHarbor(tester, backend);

        await _opensMenu(tester, 4);

        expect(menuReads(tester), [
          'Ask an agent',
          'Pin',
          'Ignore',
          'Open on GitHub',
        ]);
      });

      testWidgets("when the pointer rests on #4's row, "
          'then no ⋯ stands in it.', (tester) async {
        await startOnHarbor(tester, backend);

        await restOnPr(tester, 4);
        await waitOutMotion(tester);

        expect(prActsRead(tester, 4), [
          'Ask an agent',
          'Pin',
          'Ignore',
          'Open on GitHub',
        ]);
      });
    },
  );
}
