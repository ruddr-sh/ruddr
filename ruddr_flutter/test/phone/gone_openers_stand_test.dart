import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/goals.dart' show loopIntervals;
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/issues.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/phone_decision.dart' show showPhoneDecision;
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/repository_door.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/review_marks.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'menus_test.dart' show chooseInSheet, openDecisionMenu;
import 'project_issues_test.dart' show pressIssueLong;

// Each of the phone's menus whose opener can go while it's open (A570;
// loading.md, *Out of reach*), as a row leaves its list or a head loses what
// it was of: it stands, and what it says is still what it does.

/// The items of the sheet that shows, top to bottom.
List<String> _items(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
    item.label,
];

void main() {
  readsSemantics();

  group("Given the menu of #6158 open from its row in harbor's Issues,", () {
    late FakeBackend backend;
    late OpenedLinks links;

    setUp(() {
      backend = HarborIssues.backend();
      links = OpenedLinks();
    });

    /// Opens it, and has #6158 closed on GitHub, its row leaving the list.
    Future<void> openThenClosed(WidgetTester tester) async {
      await startOnIssuesPhone(tester, backend, overrides: [links.override]);
      await showIssueTab(tester, IssueTab.community);
      await pressIssueLong(tester, 6158);
      backend.tellIssues(MadeUp.harbor.id, [
        for (final row in HarborIssues.all)
          if (row.number != 6158) row,
      ]);
      await deliver(tester);
      await waitOutMotion(tester);
    }

    testWidgets(
      'when #6158 is closed on GitHub and Open on GitHub is tapped, '
      'then the menu had stood without its row, and its page opens in the browser.',
      (tester) async {
        await openThenClosed(tester);
        final rows = issueRow(6158).evaluate().length;

        await tapInRowMenu(tester, 'Open on GitHub');

        expect(
          {
            'rows': rows,
            'opened': [for (final (link, _) in links.opened) link.path],
          },
          {
            'rows': 0,
            'opened': ['/harbor-dev/harbor/issues/6158'],
          },
        );
      },
    );

    testWidgets('when #6158 is closed on GitHub and Start is tapped, '
        "then Start's sheet opens for it.", (tester) async {
      await openThenClosed(tester);

      await tapInRowMenu(tester, 'Start');

      expect(find.byType(StartIssueSheet), findsOneWidget);
    });
  });

  group("Given the picker's review open on the phone's list,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    /// A new head takes picker.dart, and its folder, out of the review.
    Future<void> takeOut(WidgetTester tester) async {
      backend.tellReview(
        ReviewPage.reviewOf(
          files: [
            for (final file in ReviewPage.reviewOf().files)
              if (file.path != ReviewPage.picker) file,
          ],
        ),
      );
      await deliver(tester);
      await letPageSettle(tester);
    }

    testWidgets("when picker.dart's row is held and a push takes the file out, "
        'then its row goes, and its sheet stands, with Mark file reviewed.', (
      tester,
    ) async {
      await openReviewOnPhone(tester, backend);
      await holdRow(tester, 'picker.dart');

      await takeOut(tester);

      expect(
        (
          rows: listedRow('picker.dart').evaluate().length,
          sheet: _items(tester).join(', '),
        ),
        (rows: 0, sheet: 'Mark file reviewed'),
      );
    });

    testWidgets(
      "when lib/src/shell's row is held, a push takes its file out, and Mark folder reviewed is picked, "
      'then the 2 changes it held are marked.',
      (tester) async {
        await openReviewOnPhone(tester, backend);
        await holdRow(tester, 'lib/src/shell');
        await takeOut(tester);

        await pickInRowMenu(tester, 'Mark folder reviewed');

        expect(wholesAsked(backend), ['c1 c2, 2']);
      },
    );
  });

  testWidgets("Given P8's ⋮ open on its own screen on the phone, "
      'when its agent withdraws P8 and Copy its id is chosen, '
      'then the clipboard holds shell/p8.', (tester) async {
    final backend = DecisionsPage.backend();
    final copied = clipboardOf(tester);
    await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
    await openDecisionMenu(tester);

    backend.decisions = [
      for (final decision in DecisionsPage.decisions)
        if (decision.id != DecisionsPage.p8.id) decision,
    ];
    await deliver(tester);
    await settle(tester);
    await chooseInSheet(tester, 'Copy its id');

    expect(copied, ['shell/p8']);
  });

  testWidgets(
    "Given harbor's two repositories open from the door in its PRs' app bar on the phone, "
    'when its folder keeps harbor-dev/harbor alone, '
    'then the door goes, and the sheet still lists the two.',
    (tester) async {
      const source = 'harbor-dev/harbor';
      const fork = 'harbor-owner/harbor';
      final backend = forkedBackend(
        harborForked(
          source: source,
          fork: fork,
          ghDefault: fork,
          reads: source,
        ),
        rows: HarborPulls.all,
        others: {fork: const []},
      );
      await startOnHarborPhone(tester, backend);
      await openRepositories(tester);

      tellHarbor(backend, MadeUp.harborOnGitHub);
      await deliver(tester);
      await waitOutMotion(tester);

      expect(
        (
          doors: repositoryDoor.evaluate().length,
          source: repositoryRow(source).evaluate().length,
          fork: repositoryRow(fork).evaluate().length,
        ),
        (doors: 0, source: 1, fork: 1),
      );
    },
  );

  testWidgets(
    "Given the box's ◎ open in Search on the phone, "
    'when Search is archived on another device and Run on a loop is tapped, '
    'then the ◎ has gone with the box, and its menu turns to the intervals.',
    (tester) async {
      final backend = searchWith(const []);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await deliver(tester);
      await showChat(tester, ChatState.search.id);
      await tester.tap(goalButton);
      await settle(tester);

      backend.chats = [
        for (final chat in ChatState.atRest)
          chat.id == ChatState.search.id
              ? chat.copyWith(archivedAt: DateTime(2026, 11, 6, 14, 31))
              : chat,
      ];
      await deliver(tester);
      await settle(tester);
      final button = goalButton.evaluate().length;
      await tester.tap(find.text('Run on a loop'));
      await settle(tester);

      expect(
        (button: button, intervals: _items(tester).length),
        (button: 0, intervals: loopIntervals.length),
      );
    },
  );
}
