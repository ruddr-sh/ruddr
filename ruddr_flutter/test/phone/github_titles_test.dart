import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;

import '../support/github_titles.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// A pull request's title draws its code as code on the phone too (L587): in
// the lane's rows, in a row's sheet and on a review's bar. What reads it aloud
// has its words alone.

void main() {
  readsSemantics();

  group(
    "Given harbor's open PRs on the phone, #5602 titled \"Accept `BerthUri` in readers\",",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pullTitled(5602, 'Accept `BerthUri` in readers'),
        ]),
      );

      testWidgets('when the lane is read, '
          "then #5602's row draws BerthUri as code.", (tester) async {
        await startOnHarborPhone(tester, backend);

        expect(runsDrawn(tester, titleIn(prRow(5602), 'BerthUri')), [
          ('Accept ', code: false),
          ('BerthUri', code: true),
          (' in readers', code: false),
        ]);
      });

      testWidgets('when the lane is read aloud, '
          "then #5602's row is named as a pull request's, with no backticks.", (
        tester,
      ) async {
        await startOnHarborPhone(tester, backend);

        expect(
          find.descendant(
            of: prRow(5602),
            matching: find.bySemanticsLabel(
              RegExp('^Pull request #5602, Accept BerthUri in readers'),
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when #5602's row is pressed long, "
          'then its sheet draws BerthUri as code under its number.', (
        tester,
      ) async {
        await startOnHarborPhone(tester, backend);

        await pressRowLong(tester, 5602);

        expect(runsDrawn(tester, titleIn(rowMenu, 'BerthUri')), [
          ('Accept ', code: false),
          ('BerthUri', code: true),
          (' in readers', code: false),
        ]);
      });
    },
  );

  group(
    "Given harbor's open PRs on the phone, #5602 titled \"Accept `HarborBerthUriWithItsTideTable` in every reader of the harbor\" and #5603 titled \"Drop the dock id\",",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend([
          pullTitled(
            5602,
            'Accept `HarborBerthUriWithItsTideTable` in every reader of the '
            'harbor',
          ),
          pullTitled(5603, 'Drop the dock id'),
        ]),
      );

      testWidgets(
        'when the lane is read, '
        "then #5602's title ends in … on one line as tall as #5603's, its code still drawn as code.",
        (tester) async {
          await startOnHarborPhone(tester, backend);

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

      testWidgets(
        "when #5602's row is pressed long, "
        'then the title in its sheet ends in …, its code still drawn as code.',
        (tester) async {
          await startOnHarborPhone(tester, backend);

          await pressRowLong(tester, 5602);

          final title = titleIn(rowMenu, 'HarborBerthUriWithItsTideTable');
          expect(
            (cut: lineOf(tester, title).cut, code: runsDrawn(tester, title)[1]),
            (cut: true, code: ('HarborBerthUriWithItsTideTable', code: true)),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the review of PR #212, titled "Pick a `Model`", on the phone, '
    'when it opens, '
    "then its bar draws Model as code in the PR's title.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            source: ReviewSource.pr,
            url: PullReview.url,
            title: 'Pick a `Model`',
          ),
        ),
      );

      expect(
        runsDrawn(
          tester,
          titleIn(inReview(find.byType(PagePhoneBar)), 'Pick a'),
        ),
        [('Pick a ', code: false), ('Model', code: true)],
      );
    },
  );
}
