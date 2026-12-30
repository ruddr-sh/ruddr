import 'dart:async';

import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/project_prs.dart'
    show pullRequestsToldProvider;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/widgets/toast.dart' show toastStays;

import '../support/app.dart' show deliver, showProject;
import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart' show inMenuToast, menuToast;
import '../support/decision_panel.dart' show foldShown;
import '../support/fixtures.dart' show MadeUp;
import '../support/motion.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/repository_door.dart';
import '../support/way_back.dart' show desktopShows, escapeToTheEnd;

// Ignore on a pull request's row (A663; github.md, *Ignore puts aside a PR
// you don't follow*; design page 138): the row goes at once to a fold at its
// lane's foot, and the tab's count with it; the toast, and the fold, bring it
// back; and the server does as your review is asked for again.

/// What the toast reads: its head, the line under it, its button.
List<String> _toastRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inMenuToast(find.byType(Text))))
    text.data ?? '',
];

/// Clicks Bring back in Ignore's toast.
Future<void> _bringBackInToast(WidgetTester tester) async {
  await tester.tap(inMenuToast(find.text('Bring back')));
  await waitOutMotion(tester);
}

void main() {
  group(
    "Given harbor's Collaborators lane of #1 pinned, #2, Review requested of you, #3, the draft #4 and dependabot's #5,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 9, pin: 0),
          pr(2, days: 8, move: 'Review requested', onYou: true),
          pr(3, days: 7),
          pr(4, days: 6, draft: true),
          pr(5, days: 5, dependabot: true),
        ]),
      );

      testWidgets(
        "when the pointer rests on #2's row, "
        "then it holds Ask an agent, Pin, Ignore and GitHub's door, in this order.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await restOnPr(tester, 2);
          await waitOutMotion(tester);

          expect(prActsRead(tester, 2), [
            'Ask an agent',
            'Pin',
            'Ignore',
            'Open on GitHub',
          ]);
        },
      );

      testWidgets(
        'when you click Ignore on #2, the server yet to answer, '
        'then it left for a fold at the foot, after the drafts (prs-open/p2 A).',
        (tester) async {
          final answers = Completer<void>();
          addTearDown(answers.complete);
          backend.ignoresWait.add(answers.future);
          await startOnHarbor(tester, backend);

          await clickPrAct(tester, 2, 'Ignore');
          await waitOutMotion(tester);

          expect(laneRead(tester), [
            '#1',
            '#3',
            '1 upgrade, by dependabot · none failing CI',
            '1 draft, never your move until marked ready',
            '1 ignored, until your review is asked again',
          ]);
        },
      );

      testWidgets('when you click Ignore on #2, the server yet to answer, '
          "then the tab's count leaves it out (prs-open/p2 A).", (
        tester,
      ) async {
        final answers = Completer<void>();
        addTearDown(answers.complete);
        backend.ignoresWait.add(answers.future);
        await startOnHarbor(tester, backend);

        await clickPrAct(tester, 2, 'Ignore');
        await waitOutMotion(tester);

        expect(lanesRead(tester).first, 'Collaborators 4');
      });

      testWidgets('when you click Ignore on #2, '
          'then the server is asked to put it aside.', (tester) async {
        await startOnHarbor(tester, backend);

        await clickPrAct(tester, 2, 'Ignore');
        await waitOutMotion(tester);

        expect(backend.ignoresAsked, [(MadeUp.harbor.id, 2, true)]);
      });

      testWidgets(
        'when you click Ignore on #2, '
        'then a toast says so and where it is, with Bring back (prs-open/p2 A).',
        (tester) async {
          await startOnHarbor(tester, backend);

          await clickPrAct(tester, 2, 'Ignore');
          await waitOutMotion(tester);

          expect(_toastRead(tester), [
            'Ignored #2',
            "It's at the foot of the list.",
            'Bring back',
          ]);
        },
      );

      testWidgets(
        'when you click Ignore on #2, '
        "then its row folds away, partly midway and gone by motion.md's limit.",
        (tester) async {
          await startOnHarbor(tester, backend);
          final under = tester.getTopLeft(prRow(3)).dy;
          final place = tester.getTopLeft(prRow(2)).dy;

          await clickPrAct(tester, 2, 'Ignore');
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(prRow(3)).dy;
          await tester.pump(motionLimit - midMotion);
          await tester.pump();

          expect(midway, inExclusiveRange(place, under));
          expect(prRow(2), findsNothing);
        },
      );

      testWidgets('when you click Ignore on #2, then Bring back in the toast, '
          'then it stands in its place again, with no fold and no toast.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await clickPrAct(tester, 2, 'Ignore');
        await waitOutMotion(tester);

        await _bringBackInToast(tester);

        expect(laneRead(tester), [
          '#1',
          '#2',
          '#3',
          '1 upgrade, by dependabot · none failing CI',
          '1 draft, never your move until marked ready',
        ]);
        expect(menuToast, findsNothing);
      });

      testWidgets(
        'when you click Ignore on #2, then Bring back in the toast, and the server then answers the first, '
        'then it was asked for each in turn, and #2 stands in its place.',
        (tester) async {
          final answers = Completer<void>();
          backend.ignoresWait.add(answers.future);
          await startOnHarbor(tester, backend);
          await clickPrAct(tester, 2, 'Ignore');
          await waitOutMotion(tester);

          await _bringBackInToast(tester);
          answers.complete();
          await deliver(tester);
          await waitOutMotion(tester);

          expect(backend.ignoresAsked, [
            (MadeUp.harbor.id, 2, true),
            (MadeUp.harbor.id, 2, false),
          ]);
          expect(laneRead(tester).take(3), ['#1', '#2', '#3']);
        },
      );

      testWidgets('when you click Ignore on #1, pinned, and bring it back, '
          'then it stands with no pin.', (tester) async {
        await startOnHarbor(tester, backend);
        await clickPrAct(tester, 1, 'Ignore');
        await waitOutMotion(tester);

        await _bringBackInToast(tester);

        expect(rowRead(tester, 1)[1], '#1 · tolsen');
      });

      testWidgets("when you open the drafts' fold and click Ignore on #4, "
          "then the drafts' fold goes, and #4 is in the fold at the foot.", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await tester.tap(prFold('1 draft'));
        await waitOutMotion(tester);

        await clickPrAct(tester, 4, 'Ignore');
        await waitOutMotion(tester);

        expect(laneRead(tester), [
          '#1',
          '#2',
          '#3',
          '1 upgrade, by dependabot · none failing CI',
          '1 ignored, until your review is asked again',
        ]);
      });

      testWidgets(
        'when you click Ignore on #2 and the server refuses it, as closed meanwhile, '
        'then #2 is back in its place, and the toast says what you pressed and why.',
        (tester) async {
          backend.ignoreRefusal = const Refused(
            '#2 is no longer an open pull request.',
          );
          await startOnHarbor(tester, backend);

          await clickPrAct(tester, 2, 'Ignore');
          await waitOutMotion(tester);
          final reported = tester.takeException();

          expect(laneRead(tester).take(3), ['#1', '#2', '#3']);
          expect(_toastRead(tester), [
            'Ignore #2',
            '#2 is no longer an open pull request.',
          ]);
          expect('$reported', 'Refused: #2 is no longer an open pull request.');
        },
      );

      testWidgets(
        'when you click Ignore on #2 and leave its PRs before the server answers, and it comes back on your phone, '
        "then it stands in its place as harbor's PRs open again.",
        (tester) async {
          final answers = Completer<void>();
          backend.ignoresWait.add(answers.future);
          await startOnHarbor(tester, backend);
          await clickPrAct(tester, 2, 'Ignore');
          await waitOutMotion(tester);
          await showProject(
            tester,
            MadeUp.harbor.id,
            page: ProjectPage.overview,
          );
          await waitOutMotion(tester);
          answers.complete();
          await deliver(tester);
          await backend.ignorePullRequest(MadeUp.harbor.id, 2, ignored: false);

          await showProject(
            tester,
            MadeUp.harbor.id,
            page: ProjectPage.pullRequests,
          );
          await waitOutMotion(tester);

          expect(laneRead(tester).take(3), ['#1', '#2', '#3']);
        },
      );

      testWidgets(
        "when you click Ignore on #2, the server's answer in and its watch dropped before it told it, and the watch is heard again with your review of #2 asked for again, "
        'then #2 stands first in the lane, with the words it has for that (prs-open/p2 A).',
        (tester) async {
          await startOnHarbor(tester, backend);
          backend.dropPullRequests(MadeUp.harbor.id);
          await clickPrAct(tester, 2, 'Ignore');
          await waitOutMotion(tester);

          backend.tellPullRequests(MadeUp.harbor.id, [
            pr(1, days: 9),
            pr(
              2,
              days: 8,
              move: 'Review requested again',
              onYou: true,
              requestedAgain: true,
            ),
          ]);
          await deliver(tester);
          backend.pullRequestsHeardAgain(MadeUp.harbor.id);
          await deliver(tester);
          await waitOutMotion(tester);

          expect(laneRead(tester), ['#2', '#1']);
          expect(rowRead(tester, 2)[2], 'Review requested again');
        },
      );

      testWidgets(
        'when you click Ignore on #2, its watch drops and is heard again before the server answers, and the answer then comes before the watch tells it, '
        "then #2 stays in the fold, out of the tab's count.",
        (tester) async {
          final answers = Completer<void>();
          backend.ignoresWait.add(answers.future);
          await startOnHarbor(tester, backend);
          await clickPrAct(tester, 2, 'Ignore');
          await waitOutMotion(tester);

          backend.pullRequestsHeardAgain(MadeUp.harbor.id);
          await deliver(tester);
          // The answer comes first: its telling is yet to reach the watch.
          backend.dropPullRequests(MadeUp.harbor.id);
          answers.complete();
          await deliver(tester);
          await waitOutMotion(tester);

          expect(laneRead(tester), [
            '#1',
            '#3',
            '1 upgrade, by dependabot · none failing CI',
            '1 draft, never your move until marked ready',
            '1 ignored, until your review is asked again',
          ]);
          expect(lanesRead(tester).first, 'Collaborators 4');
        },
      );

      testWidgets(
        "when you click Ignore on #2, tide's PRs are read, and the server then answers before harbor's watch tells it, "
        'then #2 stays in the fold.',
        (tester) async {
          final answers = Completer<void>();
          backend.ignoresWait.add(answers.future);
          await startOnHarbor(tester, backend);
          backend.dropPullRequests(MadeUp.harbor.id);
          await clickPrAct(tester, 2, 'Ignore');
          await waitOutMotion(tester);

          final tide = containerOf(
            tester,
          ).listen(pullRequestsToldProvider(MadeUp.tide.id), (_, _) {});
          addTearDown(tide.close);
          await deliver(tester);
          answers.complete();
          await deliver(tester);
          await waitOutMotion(tester);

          expect(laneRead(tester), [
            '#1',
            '#3',
            '1 upgrade, by dependabot · none failing CI',
            '1 draft, never your move until marked ready',
            '1 ignored, until your review is asked again',
          ]);
        },
      );
    },
  );

  group(
    "Given harbor's Collaborators lane of #1, and of #2, not your move, and #3, Review requested of you, both ignored,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pr(1, days: 9),
          pr(2, days: 8, ignored: true),
          pr(3, days: 7, move: 'Review requested', onYou: true, ignored: true),
        ]),
      );

      testWidgets(
        'when its PRs show, '
        'then the lane holds #1, and the two in a closed fold (prs-open/p2 A).',
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(laneRead(tester), [
            '#1',
            '2 ignored, until your review is asked again',
          ]);
        },
      );

      testWidgets('when its PRs show, '
          'then its tab counts #1 alone.', (tester) async {
        await startOnHarbor(tester, backend);

        expect(lanesRead(tester).first, 'Collaborators 1');
      });

      testWidgets('when you click the fold, '
          "then they open under it in the lane's order, your move first.", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await tester.tap(prFold('2 ignored'));
        await waitOutMotion(tester);

        expect(laneRead(tester), [
          '#1',
          '2 ignored, until your review is asked again',
          '#3',
          '#2',
        ]);
      });

      testWidgets(
        'when you click the fold, '
        "then #3's row opens in under it, partly midway and whole by motion.md's limit.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await tester.tap(prFold('2 ignored'));
          await tester.pump();
          await tester.pump(midMotion);
          final opening = foldShown(tester, prRow(3));
          await tester.pump(motionLimit - midMotion);
          final atLimit = foldShown(tester, prRow(3));
          await settle(tester);

          expect(opening, inExclusiveRange(0, atLimit));
          expect(foldShown(tester, prRow(3)), atLimit);
        },
      );

      testWidgets('when you click the fold, '
          "then #3's tag keeps its words, Review requested, and isn't amber.", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await tester.tap(prFold('2 ignored'));
        await waitOutMotion(tester);

        expect(
          (rowRead(tester, 3)[2], tagIsAmber(tester, 3)),
          ('Review requested', false),
        );
      });

      testWidgets(
        "when you open the fold and the pointer rests on #3's row, "
        "then it holds Ask an agent, Bring back and GitHub's door, and no Pin (prs-open/p2 A).",
        (tester) async {
          await startOnHarbor(tester, backend);
          await tester.tap(prFold('2 ignored'));
          await waitOutMotion(tester);

          await restOnPr(tester, 3);
          await waitOutMotion(tester);

          expect(prActsRead(tester, 3), [
            'Ask an agent',
            'Bring back',
            'Open on GitHub',
          ]);
        },
      );

      testWidgets(
        'when you open the fold and click Bring back on #3, '
        "then it stands first, as your move, and the fold stays open on #2.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await tester.tap(prFold('2 ignored'));
          await waitOutMotion(tester);

          await clickPrAct(tester, 3, 'Bring back');
          await waitOutMotion(tester);

          expect(laneRead(tester), [
            '#3',
            '#1',
            '1 ignored, until your review is asked again',
            '#2',
          ]);
        },
      );

      testWidgets(
        'when you open the fold and click Bring back on #3, and the server refuses it, '
        'then #3 stays in the fold, and the toast says what you pressed and why.',
        (tester) async {
          backend.ignoreRefusal = const Refused(
            '#3 is no longer an open pull request.',
          );
          await startOnHarbor(tester, backend);
          await tester.tap(prFold('2 ignored'));
          await waitOutMotion(tester);

          await clickPrAct(tester, 3, 'Bring back');
          await waitOutMotion(tester);
          final reported = tester.takeException();

          expect(laneRead(tester), [
            '#1',
            '2 ignored, until your review is asked again',
            '#3',
            '#2',
          ]);
          expect(_toastRead(tester), [
            'Bring back #3',
            '#3 is no longer an open pull request.',
          ]);
          expect('$reported', 'Refused: #3 is no longer an open pull request.');
        },
      );

      testWidgets('when you open the fold, then Community, then Collaborators, '
          'then the fold is closed.', (tester) async {
        await startOnHarbor(tester, backend);
        await tester.tap(prFold('2 ignored'));
        await waitOutMotion(tester);

        await showLane(tester, PullRequestLane.community);
        await waitOutMotion(tester);
        await showLane(tester, PullRequestLane.collaborators);
        await waitOutMotion(tester);

        expect(laneRead(tester), [
          '#1',
          '2 ignored, until your review is asked again',
        ]);
      });

      testWidgets(
        'when the server brings #2 back, your review asked for again, '
        'then it stands first in the lane, with the words it has for that (prs-open/p2 A).',
        (tester) async {
          await startOnHarbor(tester, backend);

          backend.tellPullRequests(MadeUp.harbor.id, [
            pr(1, days: 9),
            pr(
              2,
              days: 8,
              move: 'Review requested again',
              onYou: true,
              requestedAgain: true,
              ignored: false,
            ),
            pr(
              3,
              days: 7,
              move: 'Review requested',
              onYou: true,
              ignored: true,
            ),
          ]);
          await deliver(tester);
          await waitOutMotion(tester);

          expect(laneRead(tester), [
            '#2',
            '#1',
            '1 ignored, until your review is asked again',
          ]);
          expect(
            (rowRead(tester, 2)[2], tagIsAmber(tester, 2)),
            ('Review requested again', true),
          );
        },
      );
    },
  );

  testWidgets("Given harbor's Collaborators lane of #1 and #2, "
      'when you click Ignore on #1, then on #2, and bring #2 back from the toast, '
      'then #1 stays ignored.', (tester) async {
    await startOnHarbor(
      tester,
      HarborPulls.backend([pr(1, days: 9), pr(2, days: 8)]),
    );
    await clickPrAct(tester, 1, 'Ignore');
    await waitOutMotion(tester);
    await clickPrAct(tester, 2, 'Ignore');
    await waitOutMotion(tester);

    await _bringBackInToast(tester);

    expect(laneRead(tester), [
      '#2',
      '1 ignored, until your review is asked again',
    ]);
  });

  testWidgets(
    "Given harbor reading your fork, whose #12 you just ignored, the server yet to answer, and its source with a #12 and a #13 of its own, "
    'when you pick the source, '
    "then the source's #12 and #13 stand in the lane, neither ignored.",
    (tester) async {
      const fork = 'harbor-owner/harbor';
      const source = 'harbor-dev/harbor';
      final answers = Completer<void>();
      addTearDown(answers.complete);
      final backend = forkedBackend(
        harborForked(
          source: source,
          fork: fork,
          ghDefault: source,
          reads: fork,
        ),
        rows: [pr(12, days: 9)],
        others: {
          source: [pr(12, days: 8), pr(13, days: 7)],
        },
      )..ignoresWait.add(answers.future);
      await startOnHarbor(tester, backend);
      await clickPrAct(tester, 12, 'Ignore');
      await waitOutMotion(tester);

      await openRepositories(tester);
      await tester.tap(repositoryRow(source));
      await waitOutMotion(tester);
      await waitOutMotion(tester);

      expect(laneRead(tester), ['#12', '#13']);
    },
  );

  testWidgets("Given harbor's Collaborators lane of #1 and #2, both ignored, "
      'when its PRs show, '
      "then the lane reads their fold, and no words that it has none.", (
    tester,
  ) async {
    await startOnHarbor(
      tester,
      HarborPulls.backend([
        pr(1, days: 9, ignored: true),
        pr(2, days: 8, ignored: true),
      ]),
    );

    expect(laneRead(tester), ['2 ignored, until your review is asked again']);
    expect(noPrs, findsNothing);
  });

  testWidgets(
    "Given harbor's Community lane of #1 and #2, "
    'when you click Community, then Ignore on #1, '
    "then #1 is in the fold at Community's foot, and its tab counts #2 alone.",
    (tester) async {
      await startOnHarbor(
        tester,
        HarborPulls.backend([
          pr(1, days: 9, lane: PullRequestLane.community),
          pr(2, days: 8, lane: PullRequestLane.community),
        ]),
      );
      await showLane(tester, PullRequestLane.community);
      await waitOutMotion(tester);

      await clickPrAct(tester, 1, 'Ignore');
      await waitOutMotion(tester);

      expect(laneRead(tester), [
        '#2',
        '1 ignored, until your review is asked again',
      ]);
      expect(lanesRead(tester).last, 'Community 1');
    },
  );

  testWidgets("Given harbor's #1 on a server from before Ignore, "
      "when the pointer rests on #1's row, "
      "then it holds Ask an agent, Pin and GitHub's door alone.", (
    tester,
  ) async {
    final backend = HarborPulls.backend([pr(1, days: 9)])
      ..lacks.add('pullRequests.ignore');
    await startOnHarbor(tester, backend);

    await restOnPr(tester, 1);
    await waitOutMotion(tester);

    expect(prActsRead(tester, 1), ['Ask an agent', 'Pin', 'Open on GitHub']);
  });

  group("Given #5602's review beside harbor's PRs,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborAsk.backend());

    testWidgets("when you click Ignore on #5602's row, "
        'then its row goes, and its review stays beside the lane.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);
      await openPullFromRow(tester, 5602);

      await clickPrAct(tester, 5602, 'Ignore');
      await settle(tester);

      expect(
        (
          row: prRow(5602).evaluate().length,
          shows: desktopShows(tester),
          review: pullReview.hitTestable().evaluate().length,
        ),
        (row: 0, shows: "a review beside harbor's PRs", review: 1),
      );
    });

    testWidgets(
      "when you click Ignore on #5602's row and press Escape to the end, "
      'then the keyboard still takes you back to the lane.',
      (tester) async {
        await startOnHarbor(tester, backend);
        await openPullFromRow(tester, 5602);
        await clickPrAct(tester, 5602, 'Ignore');
        await settle(tester);

        final way = await escapeToTheEnd(tester);

        expect(way, ["a review beside harbor's PRs", "harbor's PRs"]);
      },
    );
  });

  group("Given harbor's PRs, #5602 ignored,", () {
    late FakeBackend backend;

    setUp(() async {
      backend = HarborAsk.backend();
      await backend.ignorePullRequest(MadeUp.harbor.id, 5602, ignored: true);
    });

    testWidgets("when you open the fold and click #5602's row, "
        'then its review opens beside the lane.', (tester) async {
      await startOnHarbor(tester, backend, window: tallWindow);
      await tester.tap(prFold('1 ignored'));
      await waitOutMotion(tester);

      await openPullFromRow(tester, 5602);

      expect(desktopShows(tester), "a review beside harbor's PRs");
    });

    testWidgets("when you open the fold and click Ask an agent on #5602's row, "
        'then its sheet opens on it.', (tester) async {
      await startOnHarbor(tester, backend, window: tallWindow);
      await tester.tap(prFold('1 ignored'));
      await waitOutMotion(tester);

      await askFromRow(tester, 5602);

      expect(askSheet, findsOneWidget);
    });
  });

  testWidgets("Given #2 just ignored in harbor's lane of #1 and #2, "
      "when the toast's time passes, "
      'then it goes, and #2 stays in the fold.', (tester) async {
    await startOnHarbor(
      tester,
      HarborPulls.backend([pr(1, days: 9), pr(2, days: 8)]),
    );
    await clickPrAct(tester, 2, 'Ignore');
    await waitOutMotion(tester);

    await tester.pump(toastStays);
    await waitOutMotion(tester);

    expect(menuToast, findsNothing);
    expect(laneRead(tester), [
      '#1',
      '1 ignored, until your review is asked again',
    ]);
  });
}
