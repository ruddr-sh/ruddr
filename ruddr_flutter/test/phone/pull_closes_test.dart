import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/issue_view.dart'
    show issueOpenedProvider;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BarBadges, PagePhoneBar;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/project_prs.dart' show IssueBadge;

import '../support/calls.dart' show containerOf;
import '../support/keys.dart' show findTip;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show siteWeb;
import '../support/phone_issues.dart' show goBack;
import '../support/phone.dart' show largestText, setTextScale;
import '../support/pull_asks.dart' show HarborAsk, openPullFromRow;
import '../support/pull_closes.dart';
import '../support/pull_requests.dart';
import '../support/pull_standing.dart' show drawnWhole, pullChip;
import '../support/semantics.dart';
import '../support/way_back.dart' show phoneShows;
import '../shell/page_bar_test.dart' show menuItems;

// On the phone, a pull request's review names the issue it closes in its head, whose tap
// opens the issue's screen, Back coming back to the review (A770).

/// What [finder] finds in the review's head, and where its words' room ends, at its
/// first button, Note.
Finder inHead(Finder finder) =>
    find.descendant(of: find.byType(PagePhoneBar), matching: finder);
double headEnd(WidgetTester tester) =>
    tester.getRect(inHead(findTip('Note'))).left;

void main() {
  readsSemantics();

  group("Given harbor's PRs on the phone, PR #5602 closing #4007,", () {
    late FakeBackend backend;

    setUp(() => backend = closingBackend(closes: [HarborPulls.issues[4007]!]));

    Future<void> openReview(WidgetTester tester) async {
      await startOnHarborPhone(tester, backend);
      await openPullFromRow(tester, 5602);
    }

    testWidgets("when #5602's review opens, "
        'then its head names #4007 (A770).', (tester) async {
      await openReview(tester);

      expect(
        [
          for (final badge in tester.widgetList<IssueBadge>(
            badgeInBar(4007).hitTestable(),
          ))
            badge.issue.number,
        ],
        [4007],
      );
    });

    testWidgets('when #4007 is tapped there, '
        "then the issue's own screen shows (A770).", (tester) async {
      await openReview(tester);

      await clickBarBadge(tester, 4007);

      expect(phoneShows(tester), '#4007');
    });

    testWidgets('when #4007 is tapped there and Back pressed, '
        'then the review shows again (A770).', (tester) async {
      await openReview(tester);
      await clickBarBadge(tester, 4007);

      await goBack(tester);
      await settle(tester);

      expect(phoneShows(tester), 'a review');
    });
  });

  testWidgets(
    "Given #4007's screen on the phone, opened from #5602's review, its post naming #3410, "
    'when #3410 is tapped and Back pressed, '
    'then #4007 shows, over the review it came from (A770).',
    (tester) async {
      await startOnHarborPhone(
        tester,
        closingBackend(
          closes: [HarborPulls.issues[4007]!],
          posted: 'As in #3410.',
        ),
      );
      await openPullFromRow(tester, 5602);
      await clickBarBadge(tester, 4007);

      await clickNumber(tester, '#3410');
      final opened = phoneShows(tester);
      await goBack(tester);
      await settle(tester);
      final back = phoneShows(tester);
      await goBack(tester);
      await settle(tester);

      expect(
        (opened: opened, back: back, under: phoneShows(tester)),
        (opened: '#3410', back: '#4007', under: 'a review'),
      );
    },
  );

  testWidgets(
    "Given #4007's screen on the phone, opened from #5602's review, its post naming tide-dev/tide#7, "
    'when that is tapped and Back pressed, '
    "then #4007 shows, nothing left in tide's Issues (A770).",
    (tester) async {
      await startOnHarborPhone(
        tester,
        closingBackend(
          closes: [HarborPulls.issues[4007]!],
          posted: 'As in tide-dev/tide#7.',
        ),
      );
      await openPullFromRow(tester, 5602);
      await clickBarBadge(tester, 4007);

      await clickNumber(tester, 'tide-dev/tide#7');
      final opened = phoneShows(tester);
      await goBack(tester);
      await settle(tester);

      expect(
        (
          opened: opened,
          back: phoneShows(tester),
          tides: containerOf(tester).read(issueOpenedProvider(tideOnGitHub.id)),
        ),
        (opened: '#7', back: '#4007', tides: null),
      );
    },
  );

  group(
    "Given harbor's PRs on a phone 320 points wide, PR #5602 closing five issues, none of which its description names,",
    () {
      Future<void> openReview(WidgetTester tester) async {
        await startOnHarborPhone(
          tester,
          closingBackend(closes: fiveIssues, says: 'Reads the tide once.'),
          size: const Size(320, 640),
        );
        await openPullFromRow(tester, 5602);
      }

      testWidgets(
        "when #5602's review opens, "
        'then its head names the first, and how many more there are (A770).',
        (tester) async {
          await openReview(tester);

          expect(issuesInHead(tester), ['#4007', '+4']);
        },
      );

      testWidgets('when +4 is tapped, '
          'then the sheet lists the four others, by number and title (A770).', (
        tester,
      ) async {
        await openReview(tester);

        await tapMoreIssues(tester);

        expect(menuItems(tester), [
          for (final issue in fiveIssues.skip(1))
            '#${issue.number} ${issue.title}',
        ]);
      });

      testWidgets(
        'when +4 is tapped, then #4862 in the sheet, and Back pressed, '
        "then the issue's own screen showed, and the review shows again (A770).",
        (tester) async {
          await openReview(tester);

          await tapMoreIssues(tester);
          await tester.tap(find.textContaining('#4862 '));
          await settle(tester);
          final opened = phoneShows(tester);
          await goBack(tester);
          await settle(tester);

          expect(
            (opened: opened, back: phoneShows(tester)),
            (opened: '#4862', back: 'a review'),
          );
        },
      );
    },
  );

  group(
    "Given harbor's PRs on the phone, PR #5602 closing #7 of tide, a project of yours, and #12 of pier_docs, a repository of none of your projects,",
    () {
      Future<void> openReview(WidgetTester tester) async {
        await startOnHarborPhone(
          tester,
          closingBackend(
            closes: [tidesClosed, docsClosed],
            says: 'Reads the tide once.',
          ),
          overrides: [pageWebProvider.overrideWithValue(siteWeb())],
        );
        await openPullFromRow(tester, 5602);
      }

      testWidgets("when #5602's review opens, "
          'then its head names each with its repository (A807).', (
        tester,
      ) async {
        await openReview(tester);

        expect(issuesInHead(tester), ['tide#7', 'pier_docs#12']);
      });

      testWidgets("when tide#7 is tapped there and Back pressed, "
          "then tide's issue showed, and the review shows again (A807).", (
        tester,
      ) async {
        await openReview(tester);

        await clickBarBadge(tester, 7);
        final opened = phoneShows(tester);
        await goBack(tester);
        await settle(tester);

        expect(
          (opened: opened, back: phoneShows(tester)),
          (opened: '#7', back: 'a review'),
        );
      });

      testWidgets(
        "when pier_docs#12 is tapped there and Back pressed, "
        'then its page on GitHub showed, and the review shows again (A807).',
        (tester) async {
          await openReview(tester);

          await clickBarBadge(tester, 12);
          final opened = phoneShows(tester);
          await goBack(tester);
          await settle(tester);

          expect(
            (opened: opened, back: phoneShows(tester)),
            (
              opened: 'https://github.com/pier-dev/pier_docs/issues/12',
              back: 'a review',
            ),
          );
        },
      );
    },
  );

  group(
    "Given harbor's PRs on a phone 320 points wide, PR #5602 closing harbor's #4007, #7 of tide, a project of yours, and #12 of pier_docs, a repository of none of your projects,",
    () {
      Future<void> openMore(WidgetTester tester) async {
        await startOnHarborPhone(
          tester,
          closingBackend(
            closes: [HarborPulls.issues[4007]!, tidesClosed, docsClosed],
            says: 'Reads the tide once.',
          ),
          size: const Size(320, 640),
          overrides: [pageWebProvider.overrideWithValue(siteWeb())],
        );
        await openPullFromRow(tester, 5602);
        await tapMoreIssues(tester);
      }

      testWidgets(
        "when its review's head's count of those it has no room for is tapped, "
        'then the sheet lists each named with its repository (A807).',
        (tester) async {
          await openMore(tester);

          expect(menuItems(tester), [
            'tide#7 The moon is a day late in March',
            'pier_docs#12 How a berth is booked in winter',
          ]);
        },
      );

      testWidgets(
        'when that count is tapped, then tide#7 in the sheet, and Back pressed, '
        "then tide's issue showed, and the review shows again (A807).",
        (tester) async {
          await openMore(tester);

          await tester.tap(find.textContaining('tide#7 '));
          await settle(tester);
          final opened = phoneShows(tester);
          await goBack(tester);
          await settle(tester);

          expect(
            (opened: opened, back: phoneShows(tester)),
            (opened: '#7', back: 'a review'),
          );
        },
      );
    },
  );

  group(
    "Given harbor's PRs on the phone, PR #1 closing harbor's #4007, #7 of tide, a project of yours, and #12 of pier_docs, a repository of none of your projects,",
    () {
      Future<void> showRow(WidgetTester tester) => startOnHarborPhone(
        tester,
        closingBackend(
          closes: null,
          pulls: [
            pr(
              1,
              days: 2,
              closes: [HarborPulls.issues[4007]!, tidesClosed, docsClosed],
            ),
          ],
        ),
        overrides: [pageWebProvider.overrideWithValue(siteWeb())],
      );

      testWidgets(
        'when its row shows, '
        'then its second line names each, those of another repository with its name (A807).',
        (tester) async {
          await showRow(tester);

          expect(
            rowRead(tester, 1)[1],
            '#1 · tolsen · [#4007][tide#7][pier_docs#12]',
          );
        },
      );

      testWidgets("when tide#7 is tapped in the row and Back pressed, "
          "then tide's issue showed, and harbor's PRs show again (A807).", (
        tester,
      ) async {
        await showRow(tester);

        await tester.tap(issueBadge(7));
        await settle(tester);
        final opened = phoneShows(tester);
        await goBack(tester);
        await settle(tester);

        expect(
          (opened: opened, back: phoneShows(tester)),
          (opened: '#7', back: "harbor's PRs"),
        );
      });

      testWidgets(
        "when pier_docs#12 is tapped in the row and Back pressed, "
        "then its page on GitHub showed, and harbor's PRs show again (A807).",
        (tester) async {
          await showRow(tester);

          await tester.tap(issueBadge(12));
          await settle(tester);
          final opened = phoneShows(tester);
          await goBack(tester);
          await settle(tester);

          expect(
            (opened: opened, back: phoneShows(tester)),
            (
              opened: 'https://github.com/pier-dev/pier_docs/issues/12',
              back: "harbor's PRs",
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, PR #5602 closing #7 of tide, which has a #5602 of its own, "
    'when tide#7 is tapped in the row, then Closed by harbor#5602, and Back pressed, '
    "then harbor's review showed, and tide's issue shows again (A807).",
    (tester) async {
      await startOnHarborPhone(
        tester,
        closingBackend(
          closes: [tidesClosed],
          pulls: [
            pr(5602, days: 127, closes: [tidesClosed]),
          ],
        ),
      );

      await tester.tap(issueBadge(7));
      await settle(tester);
      await tester.tap(find.textContaining('Closed by harbor#5602'));
      await settle(tester);
      final opened = containerOf(tester).read(sidePanelProvider).code.review;
      await goBack(tester);
      await settle(tester);

      expect(
        (opened: opened, back: phoneShows(tester)),
        (opened: HarborAsk.page, back: '#7'),
      );
    },
  );

  group(
    "Given harbor's PRs on the phone, PR #5602, harbor#5602 by its name, open on GitHub, where you can close it, closing harbor's #4007, #7 of tide, a project of yours, and #12 of pier_docs, a repository of none of your projects,",
    () {
      Future<void> openReview(WidgetTester tester) async {
        await startOnHarborPhone(
          tester,
          closingBackend(
            closes: [HarborPulls.issues[4007]!, tidesClosed, docsClosed],
            row: namedRow,
            standing: const PullStanding(
              state: PullState.open,
              may: {PullAct.draft, PullAct.close},
              login: 'you-there',
            ),
          ),
        );
        await openPullFromRow(tester, 5602);
      }

      testWidgets(
        "when #5602's review opens, "
        "then its title has the head's first line to itself, and under it stand its name, whole, its state, and how many issues it closes (A807).",
        (tester) async {
          await openReview(tester);

          final title = tester.getRect(
            inHead(find.textContaining(HarborAsk.pull.title)),
          );
          final name = tester.getRect(inHead(find.text('harbor#5602')));
          final state = tester.getRect(pullChip);
          final issues = tester.getRect(find.byType(BarBadges));
          expect(issuesInHead(tester), ['3']);
          expect(
            (
              nameWhole: drawnWhole(
                tester,
                'harbor#5602',
                within: find.byType(PagePhoneBar),
              ),
              under: issues.center.dy > title.bottom,
              afterName: state.left > name.right,
              afterState: issues.left > state.right,
              inHead: issues.right <= headEnd(tester),
            ),
            (
              nameWhole: true,
              under: true,
              afterName: true,
              afterState: true,
              inHead: true,
            ),
          );
        },
      );

      testWidgets(
        'when the count of its issues is tapped, '
        'then the sheet lists the three, each by what names it and its title (A807).',
        (tester) async {
          await openReview(tester);

          await tapMoreIssues(tester);

          expect(menuItems(tester), [
            '#4007 Tide tables read differently in the CLI and the server',
            'tide#7 The moon is a day late in March',
            'pier_docs#12 How a berth is booked in winter',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given the phone's text at its largest and harbor's PR #5602, harbor#5602 by its name, open on GitHub, closing three issues, "
    "when #5602's review opens, "
    'then the count of its issues stands whole in the head (A807).',
    (tester) async {
      setTextScale(tester, largestText);
      await startOnHarborPhone(
        tester,
        closingBackend(
          closes: [HarborPulls.issues[4007]!, tidesClosed, docsClosed],
          row: namedRow,
          standing: const PullStanding(
            state: PullState.open,
            may: {},
            login: 'you-there',
          ),
        ),
      );

      await openPullFromRow(tester, 5602);

      expect(issuesInHead(tester), ['3']);
      expect(
        tester.getRect(find.byType(BarBadges)).right,
        lessThanOrEqualTo(headEnd(tester)),
      );
    },
  );

  group(
    "Given harbor's PRs on the phone, PR #5602, harbor#5602 by its name, open on GitHub, where you can close it, closing #4007 alone,",
    () {
      Future<void> openReview(WidgetTester tester) async {
        await startOnHarborPhone(
          tester,
          closingBackend(
            closes: [HarborPulls.issues[4007]!],
            row: namedRow,
            standing: const PullStanding(
              state: PullState.open,
              may: {PullAct.draft, PullAct.close},
              login: 'you-there',
            ),
          ),
        );
        await openPullFromRow(tester, 5602);
      }

      testWidgets(
        "when #5602's review opens, "
        "then its head counts one issue, inside its room, with none named (A807).",
        (tester) async {
          await openReview(tester);

          expect(issuesInHead(tester), ['1']);
          expect(
            tester.getRect(find.byType(BarBadges)).right,
            lessThanOrEqualTo(headEnd(tester)),
          );
        },
      );

      testWidgets(
        'when that count is tapped and Back pressed, '
        "then #4007's own screen showed, with no sheet between, and the review shows again (A807).",
        (tester) async {
          await openReview(tester);

          await tapMoreIssues(tester);
          final opened = (
            shows: phoneShows(tester),
            sheets: menuItems(tester).length,
          );
          await goBack(tester);
          await settle(tester);

          expect(
            (opened: opened, back: phoneShows(tester)),
            (opened: (shows: '#4007', sheets: 0), back: 'a review'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, PR #5602, harbor#5602 by its name, whose state no server said yet, closing #4007 and tide's #7, "
    "when #5602's review opens, "
    'then its head names both, in the room its state would have (A807).',
    (tester) async {
      await startOnHarborPhone(
        tester,
        closingBackend(
          closes: [HarborPulls.issues[4007]!, tidesClosed],
          row: namedRow,
        ),
      );

      await openPullFromRow(tester, 5602);

      expect(issuesInHead(tester), ['#4007', 'tide#7']);
    },
  );
}
