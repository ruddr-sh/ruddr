import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueClosedBy, IssueHeadline;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageBar;
import 'package:ruddr_flutter/src/shell/project_issues.dart' show IssueTile;
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkRowTile;

import '../support/focus.dart' show restOnRow;
import '../support/github_titles.dart';
import '../support/issues.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/unposted.dart';
import '../support/work_fixtures.dart';
import 'project_code_test.dart' show openCode, openReviewed;
import 'review_waits_test.dart' show startOnChats;

// A pull request's title draws its code as code wherever it stands, as an
// issue's does (L587): in the PRs' rows, on an issue's card, at an issue's
// glance, on a review's bar and its card, in the project's work and in what
// waits on you. What reads it aloud has its words alone. The phone's are in
// test/phone/github_titles_test.dart.

/// The review of PR #212, titled [title], its own row naming it so.
FakeBackend reviewTitled(String title) => ReviewPage.backend(
  row: ReviewPage.row.copyWith(title: title),
  review: ReviewPage.reviewOf(
    source: ReviewSource.pr,
    url: PullReview.url,
    title: title,
  ),
);

void main() {
  readsSemantics();

  group(
    "Given harbor's open PRs, #5602 titled \"fix: Accept `BerthUri` in every __reader__\" and closing #4007, titled \"`tide` reads differently\", and #5603 titled \"Drop the dock id\",",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HarborPulls.backend(
          [
            pullTitled(
              5602,
              'fix: Accept `BerthUri` in every __reader__',
              closes: [
                PullRequestIssue(
                  number: 4007,
                  title: '`tide` reads differently',
                  comments: 1,
                  labels: const [],
                  openedAt: HarborPulls.daysAgo(140),
                ),
              ],
            ),
            pullTitled(5603, 'Drop the dock id'),
          ],
          issues: [
            IssueGlance(
              number: 4007,
              title: '`tide` reads differently',
              url: 'https://github.com/harbor-dev/harbor/issues/4007',
              post: HarborPulls.glances[4007]!.post,
              comments: const [],
              login: 'harbor-owner',
            ),
          ],
        );
      });

      testWidgets(
        'when the lane is read, '
        "then #5602's row draws BerthUri as code, and every other mark as typed.",
        (tester) async {
          await startOnHarbor(tester, backend);

          expect(runsDrawn(tester, titleIn(prRow(5602), 'BerthUri')), [
            ('fix: Accept ', code: false),
            ('BerthUri', code: true),
            (' in every __reader__', code: false),
          ]);
        },
      );

      testWidgets('when the lane is read, '
          "then #5602's title stands as tall as #5603's.", (tester) async {
        await startOnHarbor(tester, backend);

        expect(
          lineOf(tester, titleIn(prRow(5602), 'BerthUri')).height,
          lineOf(tester, titleIn(prRow(5603), 'Drop the dock id')).height,
        );
      });

      testWidgets('when the lane is read aloud, '
          "then #5602's row is named as a pull request's, with no backticks.", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        expect(
          find.descendant(
            of: prRow(5602),
            matching: find.bySemanticsLabel(
              RegExp(
                '^Pull request #5602, fix: Accept BerthUri in every __reader__',
              ),
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when the mouse rests on #5602's badge of #4007, "
          "then the issue's card draws tide as code.", (tester) async {
        await startOnHarbor(tester, backend);

        await restOnBadge(tester, 4007);

        expect(runsDrawn(tester, titleIn(issueCard, 'reads differently')), [
          ('tide', code: true),
          (' reads differently', code: false),
        ]);
      });

      testWidgets("when #5602's badge of #4007 is clicked, "
          "then the issue's glance draws tide as code in its title.", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await clickBadge(tester, 4007);

        expect(
          runsDrawn(
            tester,
            titleIn(inGlance(find.byType(IssueHeadline)), 'reads differently'),
          ),
          [('tide', code: true), (' reads differently', code: false)],
        );
      });

      testWidgets("when #5602's badge of #4007 is clicked, "
          'then the PR that closes it draws BerthUri as code.', (tester) async {
        await startOnHarbor(tester, backend);

        await clickBadge(tester, 4007);

        expect(
          runsDrawn(
            tester,
            titleIn(inGlance(find.byType(IssueClosedBy)), 'mira-k'),
          ),
          [
            ('fix: Accept ', code: false),
            ('BerthUri', code: true),
            (' in every __reader__', code: false),
            (' · mira-k', code: false),
          ],
        );
      });
    },
  );

  testWidgets(
    "Given harbor's open PRs, #5602 titled \"fix: Accept `HarborBerthUriWithItsTideTable` in every reader of the harbor and of its docks\" and #5603 titled \"Drop the dock id\", "
    'when the lane is read in a window 720 wide, '
    "then #5602's title ends in … on one line as tall as #5603's, its code still drawn as code.",
    (tester) async {
      final backend = HarborPulls.backend([
        pullTitled(
          5602,
          'fix: Accept `HarborBerthUriWithItsTideTable` in every reader of '
          'the harbor and of its docks',
        ),
        pullTitled(5603, 'Drop the dock id'),
      ]);

      await startOnHarbor(tester, backend, window: const Size(720, 800));

      final title = titleIn(prRow(5602), 'HarborBerthUriWithItsTideTable');
      final plain = lineOf(
        tester,
        titleIn(prRow(5603), 'Drop the dock id'),
      ).height;
      expect(
        (line: lineOf(tester, title), code: runsDrawn(tester, title)[1]),
        (
          line: (cut: true, height: plain),
          code: ('HarborBerthUriWithItsTideTable', code: true),
        ),
      );
    },
  );

  group(
    'Given the review of PR #212, titled "Pick a `Model` from the list", in Design pages\' chat,',
    () {
      late FakeBackend backend;

      setUp(() => backend = reviewTitled('Pick a `Model` from the list'));

      testWidgets('when its chat opens, '
          "then its card draws Model as code in the PR's title.", (
        tester,
      ) async {
        await startWithReview(tester, backend);

        expect(runsDrawn(tester, find.textContaining('from the list')), [
          ('Pick a ', code: false),
          ('Model', code: true),
          (' from the list', code: false),
        ]);
      });

      testWidgets('when it opens given the window, '
          "then its bar draws Model as code in the PR's title.", (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          runsDrawn(
            tester,
            titleIn(inReview(find.byType(PageBar)), 'from the list'),
          ),
          [
            ('Pick a ', code: false),
            ('Model', code: true),
            (' from the list', code: false),
          ],
        );
      });
    },
  );

  testWidgets(
    "Given the review of PR #212, titled \"Pick a `ModelFromTheListOfModels` as the picker's box opens, and keep it\", "
    'when it opens docked beside its chat, '
    "then its bar's title ends in … on one line, its code still drawn as code.",
    (tester) async {
      await startWithReview(
        tester,
        reviewTitled(
          "Pick a `ModelFromTheListOfModels` as the picker's box opens, "
          'and keep it',
        ),
      );

      await openReviewDocked(tester);

      final title = titleIn(
        inReview(find.byType(PageBar)),
        'ModelFromTheListOfModels',
      );
      expect(
        (cut: lineOf(tester, title).cut, code: runsDrawn(tester, title)[1]),
        (cut: true, code: ('ModelFromTheListOfModels', code: true)),
      );
    },
  );

  group(
    'Given kestrel\'s work: Design pages\' review of PR #212, titled "Pick a `Model` from the list", closed as the PR merged,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          work: [
            CodeWork.pullClosed(
              ReviewClose.merged,
              title: 'Pick a `Model` from the list',
            ),
          ],
          review: PullReview.closedReview(),
        ),
      );

      testWidgets(
        "when Code is clicked in its views and then Reviewed's heading, "
        "then its row leads with the PR's title, Model drawn as code in it.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCode(tester);

          await openReviewed(tester);

          expect(
            runsDrawn(
              tester,
              find
                  .descendant(
                    of: find.byType(WorkRowTile),
                    matching: find.byType(Text),
                  )
                  .first,
            ),
            [
              ('Pick a ', code: false),
              ('Model', code: true),
              (' from the list', code: false),
            ],
          );
        },
      );
    },
  );

  testWidgets(
    'Given kestrel\'s work: Design pages\' review of PR #212, titled "Pick a `Model` from the list of every model the agents have, kept from one chat to the next and from one window to the next, whatever each of them runs on and wherever it was picked", closed as the PR merged, '
    "when Code is clicked in its views and then Reviewed's heading, "
    "then its row draws Model as code and the title ends in … over Design pages and merged.",
    (tester) async {
      await startOnKestrel(
        tester,
        CodeWork.backend(
          work: [
            CodeWork.pullClosed(
              ReviewClose.merged,
              title:
                  'Pick a `Model` from the list of every model the agents '
                  'have, kept from one chat to the next and from one window '
                  'to the next, whatever each of them runs on and wherever '
                  'it was picked',
            ),
          ],
          review: PullReview.closedReview(),
        ),
      );
      await openCode(tester);

      await openReviewed(tester);

      final title = titleIn(find.byType(WorkRowTile), 'Pick a Model');
      expect(
        (
          code: runsDrawn(tester, title)[1],
          cut: lineOf(tester, title).cut,
          after: titleIn(
            find.byType(WorkRowTile),
            'Design pages · merged',
          ).evaluate().length,
        ),
        (code: ('Model', code: true), cut: true, after: 1),
      );
    },
  );

  testWidgets(
    'Given Brief\'s review of a PR titled "Pick a `Model` from the list", which waits on you for its agent\'s answer, '
    "when the mouse rests on Brief's row, "
    'then its card draws Model as code in the title.',
    (tester) async {
      await startOnChats(
        tester,
        CodeWork.backend(
          work: [CodeWork.briefAnswered],
          pages: [
            CodeWork.briefRow.copyWith(
              title: 'Pick a `Model` from the list',
              waitsOnYou: () => WorkWaits.answer,
              waitsOnYouSince: () => DateTime(2026, 11, 19, 15, 41),
            ),
          ],
        ),
      );

      await restOnRow(tester, 'Brief');

      expect(runsDrawn(tester, find.textContaining('from the list')), [
        ('Review · ', code: false),
        ('Pick a ', code: false),
        ('Model', code: true),
        (' from the list', code: false),
      ]);
    },
  );

  testWidgets(
    "Given harbor's open issues, #5921 titled \"Fix __init__ when `--berth` is unset\", "
    'when the list is read aloud, '
    'then its row is named with no backticks.',
    (tester) async {
      await startOnIssues(
        tester,
        HarborIssues.backend(
          issues: [
            for (final row in HarborIssues.all)
              row.number == 5921
                  ? row.copyWith(title: 'Fix __init__ when `--berth` is unset')
                  : row,
          ],
        ),
      );

      expect(
        find.descendant(
          of: find.byType(IssueTile),
          matching: find.bySemanticsLabel(
            RegExp('^Issue #5921, Fix __init__ when --berth is unset'),
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given your reply to #5921, "Embedded test berths keep running after `dart test` exits and hold port 9090", listed under Unposted, '
    'when the list is read aloud, '
    'then its row is named with no backticks.',
    (tester) async {
      await startOnIssues(
        tester,
        HarborUnposted.backend(waits: [HarborUnposted.yours]),
      );
      await chooseTab(tester, 'Unposted');

      expect(
        inUnpostedRow(
          5921,
          find.bySemanticsLabel(
            RegExp(
              '^Issue #5921, Embedded test berths keep running after dart '
              'test exits and hold port 9090',
            ),
          ),
        ),
        findsOneWidget,
      );
    },
  );
}
