import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/shell/project_issues.dart' show IssuesFind;
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkFind;

import '../support/issues.dart';
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/work_fixtures.dart';
import 'project_code_test.dart' show openCode, workListed;

// A Find reads an issue's or a pull request's title as it's drawn, its code
// without the backticks, and still as it was typed, with them (L591): in a
// project's Work and in its Issues.

/// Types [words] in Code's Work's Find.
Future<void> findWork(WidgetTester tester, String words) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(WorkFind),
      matching: find.byType(EditableText),
    ),
    words,
  );
  await letPageSettle(tester);
}

/// Types [words] in the Issues view's Find.
Future<void> findIssue(WidgetTester tester, String words) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(IssuesFind),
      matching: find.byType(EditableText),
    ),
    words,
  );
  await settle(tester);
}

void main() {
  group(
    'Given kestrel\'s work to review: Optimizer\'s, Brief\'s, and Design pages\' review of a PR titled "Pick a `Model` from the list",',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          work: [
            CodeWork.optimizerToReview,
            CodeWork.briefWork,
            CodeWork.pullToReview(title: 'Pick a `Model` from the list'),
          ],
        ),
      );

      testWidgets('when "a model from" is typed in its Find, '
          "then its Work holds the PR's review alone.", (tester) async {
        await startOnKestrel(tester, backend);
        await openCode(tester);

        await findWork(tester, 'a model from');

        expect(workListed(tester), [
          'TO REVIEW 1',
          startsWith('Design pages / Pick a Model from the list'),
        ]);
      });

      testWidgets('when "mode" is typed in its Find, '
          "then its Work holds the PR's review alone.", (tester) async {
        await startOnKestrel(tester, backend);
        await openCode(tester);

        await findWork(tester, 'mode');

        expect(workListed(tester), [
          'TO REVIEW 1',
          startsWith('Design pages / Pick a Model from the list'),
        ]);
      });

      testWidgets('when "a `model`" is typed in its Find, '
          "then its Work holds the PR's review alone.", (tester) async {
        await startOnKestrel(tester, backend);
        await openCode(tester);

        await findWork(tester, 'a `model`');

        expect(workListed(tester), [
          'TO REVIEW 1',
          startsWith('Design pages / Pick a Model from the list'),
        ]);
      });
    },
  );

  group(
    'Given harbor\'s Issues at Yours: #6021 titled "The CLI forgets `--berth` on restart", and #5940 titled "Tide tables drift after a migration",',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborIssues.backend(
          issues: [HarborIssues.cliFlag, HarborIssues.tideDrift],
        ),
      );

      testWidgets('when "forgets --berth on" is typed in its Find, '
          'then the tab holds #6021 alone.', (tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);

        await findIssue(tester, 'forgets --berth on');

        expect(listedIssues(tester), [6021]);
      });

      testWidgets('when "--ber" is typed in its Find, '
          'then the tab holds #6021 alone.', (tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);

        await findIssue(tester, '--ber');

        expect(listedIssues(tester), [6021]);
      });

      testWidgets('when "forgets `--berth" is typed in its Find, '
          'then the tab holds #6021 alone.', (tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);

        await findIssue(tester, 'forgets `--berth');

        expect(listedIssues(tester), [6021]);
      });
    },
  );
}
