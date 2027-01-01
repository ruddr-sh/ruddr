import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/project_code_test.dart' show openCode, workListed;
import '../shell/work_lines_test.dart' show findInWork;
import '../support/work_fixtures.dart';
import 'work_pull_titles_test.dart' show openOwnCodeOnPhone;

// A row of work with no pull request says on the phone what the desktop's does,
// but its size (A796; test/shell/work_lines_test.dart).

void main() {
  group(
    "Given kestrel's work on the phone: Optimizer's in two folders, which it asks you to check; Design pages' own, committed, its team's, and its review of the branch feat/tide-alarms; and Brief's, not committed,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          work: [
            CodeWork.optimizerWork,
            CodeWork.designPagesWork,
            CodeWork.teamCounting(inFlight: 3, landedToday: 2),
            CodeWork.branchReview('feat/tide-alarms'),
            CodeWork.briefWork,
          ],
        ),
      );

      testWidgets("when kestrel's Code opens, "
          'then each row says what it is, its folders with its branch, when, and what its last line has for it, and no size.', (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);

        await openCode(tester);

        expect(workListed(tester), [
          'WAITING ON YOU 1',
          'Optimizer / Claude / kestrel-optimizer · measure-tokens / 15:40 / kestrel · not committed / asks you to check its work',
          'TO REVIEW 4',
          'Design pages / a team · 3 units in flight, 2 landed today / kestrel · projects / now / A110  Cards / in review / S125  Roles / passed / S128  Clocks / fixing its findings / 1 more unit',
          'Design pages / Claude / kestrel-pages · pages / 15:30',
          'Brief / Claude / kestrel · not committed / 14:20',
          'feat/tide-alarms / kestrel / 13:42 / Design pages',
        ]);
      });

      testWidgets(
        "when Design pages' own Code opens, "
        "then the branch's row says the branch and its folder, and not Design pages.",
        (tester) async {
          await startOnKestrelPhone(tester, backend);

          await openOwnCodeOnPhone(tester, CodeWork.designPages.id);

          expect(workListed(tester).last, 'feat/tide-alarms / kestrel / 13:42');
        },
      );

      testWidgets(
        "when kestrel's Code opens and tide-alarms is typed in its Find, "
        "then its Work holds the branch's row alone.",
        (tester) async {
          await startOnKestrelPhone(tester, backend);
          await openCode(tester);

          await findInWork(tester, 'tide-alarms');

          expect(workListed(tester), [
            'TO REVIEW 1',
            startsWith('feat/tide-alarms / '),
          ]);
        },
      );

      testWidgets(
        "when kestrel's Code opens and kestrel-pages, the folder of Design pages' own work, is typed in its Find, "
        'then its Work holds that row alone.',
        (tester) async {
          await startOnKestrelPhone(tester, backend);
          await openCode(tester);

          await findInWork(tester, 'kestrel-pages');

          expect(workListed(tester), [
            'TO REVIEW 1',
            startsWith('Design pages / Claude / kestrel-pages · '),
          ]);
        },
      );
    },
  );
}
