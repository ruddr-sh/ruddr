import 'package:flutter/widgets.dart' show Size, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/issue_view.dart'
    show issueOpenedProvider;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BarBadges;
import 'package:ruddr_flutter/src/shell/project_prs.dart' show IssueBadge;

import '../support/calls.dart' show containerOf;
import '../support/motion.dart' show settle;
import '../support/phone_issues.dart' show goBack;
import '../support/pull_asks.dart' show openPullFromRow;
import '../support/pull_closes.dart';
import '../support/pull_requests.dart';
import '../support/semantics.dart';
import '../support/way_back.dart' show phoneShows;
import '../shell/page_bar_test.dart' show menuItems;

// On the phone, a pull request's review names the issue it closes in its head, whose tap
// opens the issue's screen, Back coming back to the review (A770).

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

          expect(
            [
              for (final badge in tester.widgetList<IssueBadge>(
                find
                    .descendant(
                      of: find.byType(BarBadges),
                      matching: find.byType(IssueBadge),
                    )
                    .hitTestable(),
              ))
                '#${badge.issue.number}',
              for (final words in tester.widgetList<Text>(
                find.descendant(of: moreIssues, matching: find.byType(Text)),
              ))
                words.data,
            ],
            ['#4007', '+4'],
          );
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
}
