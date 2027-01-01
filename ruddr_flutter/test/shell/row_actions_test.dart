import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueButton;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/issues.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/unposted.dart';

// What a row's hover holds stands over its title's end, in a project's PRs,
// its issues and what you haven't posted: never over a column with a name
// (L712; github.md, *The row's hover holds Ask an agent*).

/// Where [finders] stand together, each of them drawn once.
Rect together(WidgetTester tester, List<Finder> finders) => [
  for (final finder in finders) tester.getRect(finder),
].reduce((a, b) => a.expandToInclude(b));

/// Where the list [list] draws its column named [name].
Rect column(WidgetTester tester, Finder list, String name) =>
    tester.getRect(find.descendant(of: list, matching: find.text(name)));

/// GitHub's door in [row]'s hover.
Finder doorIn(Finder row) =>
    find.descendant(of: row, matching: findTip('Open on GitHub'));

/// Ask an agent in PR #5602's hover, by its words.
Finder get askWords => find.descendant(
  of: prRow(5602),
  matching: find.widgetWithText(Button, 'Ask an agent'),
);

/// Ask an agent in PR #5602's hover, its icon alone.
Finder get askIcon => find.descendant(
  of: prRow(5602),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'Ask an agent',
  ),
);

void main() {
  group("Given harbor's PRs, PR #5602 in its lane, on the desktop,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborAsk.backend());

    testWidgets(
      "when the pointer rests on PR #5602's row, "
      'then Ask an agent\'s icon, Pin and GitHub\'s door stand in this order, before Whose move.',
      (tester) async {
        await startOnHarbor(tester, backend);

        await restOnPr(tester, 5602);
        await settle(tester);

        final ask = tester.getRect(askIcon);
        final pin = tester.getRect(pinOf(5602));
        final door = tester.getRect(doorIn(prRow(5602)));
        expect(ask.right, lessThan(pin.left));
        expect(pin.right, lessThan(door.left));
        expect(
          door.right,
          lessThan(column(tester, prsLane, 'Whose move').left),
        );
      },
    );

    testWidgets(
      "when the pointer rests on PR #5602's row, "
      "then its actions stand on its title's line, over its issue's badge (github-prs/p2 B).",
      (tester) async {
        await startOnHarbor(tester, backend);

        await restOnPr(tester, 5602);
        await settle(tester);

        final actions = together(tester, [
          askIcon,
          pinOf(5602),
          doorIn(prRow(5602)),
        ]);
        expect(
          actions.bottom,
          moreOrLessEquals(tester.getRect(issueBadge(4007)).top, epsilon: 1),
        );
      },
    );

    testWidgets(
      "when the window is narrowed to 640 wide and the pointer rests on the badge of #4007 in PR #5602's row, "
      "then the badge's card reads #4007's title, the row's actions beside it (github-prs/p2 B).",
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(640, 800));
        await settle(tester);
        await restOnBadge(tester, 4007);

        expect(pinOf(5602), findsOneWidget);
        expect(
          issueCardRead(tester),
          contains('Tide tables read differently in the CLI and the server'),
        );
      },
    );

    testWidgets("when the pointer rests on PR #5602's row, "
        'then its age and all else it says stand where they stood.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);
      final words = find.descendant(
        of: prRow(5602),
        matching: find.byType(RichText),
      );
      final stood = [
        for (final said in words.evaluate())
          tester.getRect(find.byWidget(said.widget)),
      ];

      await restOnPr(tester, 5602);
      await settle(tester);

      final stand = {
        for (final said in words.evaluate())
          tester.getRect(find.byWidget(said.widget)),
      };
      expect(stand, containsAll(stood));
    });

    testWidgets(
      "when the window is widened to 1600 and the pointer rests on PR #5602's row, "
      'then Ask an agent says its words, and the title keeps half its column beside them.',
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(1600, 800));
        await settle(tester);
        await restOnPr(tester, 5602);
        await settle(tester);

        final starts = column(tester, prsLane, 'Pull request').left;
        final ends = column(tester, prsLane, 'Whose move').left;
        expect(tester.getRect(askWords).left, greaterThan((starts + ends) / 2));
      },
    );

    testWidgets(
      "when the window is narrowed to 1000 wide and the pointer rests on PR #5602's row, "
      "then its actions stand between its title's start and Whose move.",
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(1000, 800));
        await settle(tester);
        await restOnPr(tester, 5602);
        await settle(tester);

        final actions = together(tester, [
          askIcon,
          pinOf(5602),
          doorIn(prRow(5602)),
        ]);
        expect(
          actions.left,
          greaterThan(column(tester, prsLane, 'Pull request').left),
        );
        expect(
          actions.right,
          lessThan(column(tester, prsLane, 'Whose move').left),
        );
      },
    );

    testWidgets(
      "when the window is narrowed to 640 wide and the pointer rests on PR #5602's row, "
      "then its actions, Ask an agent its icon, stand between its title's start and Whose move.",
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(640, 800));
        await settle(tester);
        await restOnPr(tester, 5602);
        await settle(tester);

        final actions = together(tester, [
          askIcon,
          pinOf(5602),
          doorIn(prRow(5602)),
        ]);
        expect(
          actions.left,
          greaterThan(column(tester, prsLane, 'Pull request').left),
        );
        expect(
          actions.right,
          lessThan(column(tester, prsLane, 'Whose move').left),
        );
      },
    );

    testWidgets(
      "when the window is narrowed to 640 wide, Ask an agent's icon on PR #5602's row is clicked and the pointer leaves, "
      'then its sheet stands under the icon, which stays.',
      (tester) async {
        await startOnHarbor(tester, backend);

        setWindowSize(tester, const Size(640, 800));
        await settle(tester);
        final mouse = await restOnPr(tester, 5602);
        await settle(tester);
        await tester.tap(askIcon);
        await settle(tester);
        await mouse.moveTo(Offset.zero);
        await settle(tester);

        expect(
          tester.getRect(askSheet).top,
          greaterThanOrEqualTo(tester.getRect(askIcon).bottom),
        );
      },
    );

    testWidgets("when Ask an agent on PR #5602's row is clicked, "
        'then its row keeps Pin while its sheet is open, the pointer gone.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);

      await askFromRow(tester, 5602);

      expect(askSheet, findsOneWidget);
      expect(pinOf(5602), findsOneWidget);
    });
  });

  group("Given harbor's open issues, #6021 of yours with no chat on it,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborIssues.backend());

    testWidgets(
      "when the pointer rests on #6021's row, "
      "then Start and GitHub's door stand in this order, before Pull request (issue-agents/p1 A).",
      (tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);

        await restOnIssue(tester, 6021);

        final start = tester.getRect(
          inIssueRow(6021, find.byType(StartIssueButton)),
        );
        final door = tester.getRect(doorIn(issueRow(6021)));
        expect(start.right, lessThan(door.left));
        expect(
          door.right,
          lessThan(column(tester, issuesList, 'Pull request').left),
        );
      },
    );

    testWidgets(
      "when the window is narrowed to 790 wide and the pointer rests on #6021's row, "
      "then its actions stand between its title's start and Pull request (issue-agents/p1 A).",
      (tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);

        setWindowSize(tester, const Size(790, 800));
        await settle(tester);
        await restOnIssue(tester, 6021);

        final actions = together(tester, [
          inIssueRow(6021, find.byType(StartIssueButton)),
          doorIn(issueRow(6021)),
        ]);
        expect(
          actions.left,
          greaterThan(column(tester, issuesList, 'Issue').left),
        );
        expect(
          actions.right,
          lessThan(column(tester, issuesList, 'Pull request').left),
        );
      },
    );
  });

  group("Given your notes on #5007's lines unposted, under Unposted,", () {
    late FakeBackend backend;

    setUp(
      () => backend = HarborUnposted.backend(waits: [HarborUnposted.review]),
    );

    testWidgets(
      "when the pointer rests on #5007's row, "
      'then Post review… and Delete stand in this order, before What waits.',
      (tester) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Unposted');

        await restOnUnposted(tester, 5007);

        final post = tester.getRect(
          inUnpostedRow(5007, unpostedAct('Post review…')),
        );
        final delete = tester.getRect(
          inUnpostedRow(5007, unpostedAct('Delete')),
        );
        expect(post.right, lessThan(delete.left));
        expect(
          delete.right,
          lessThan(column(tester, unpostedList, 'What waits').left),
        );
      },
    );

    testWidgets(
      "when the window is narrowed to 790 wide and the pointer rests on #5007's row, "
      "then its actions stand between its title's start and What waits.",
      (tester) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Unposted');

        setWindowSize(tester, const Size(790, 800));
        await settle(tester);
        await restOnUnposted(tester, 5007);

        final actions = together(tester, [
          inUnpostedRow(5007, unpostedAct('Post review…')),
          inUnpostedRow(5007, unpostedAct('Delete')),
        ]);
        expect(
          actions.left,
          greaterThan(column(tester, unpostedList, 'Pull request').left),
        );
        expect(
          actions.right,
          lessThan(column(tester, unpostedList, 'What waits').left),
        );
      },
    );
  });
}
