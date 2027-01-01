import 'package:flutter/widgets.dart' show EditableText, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show ReviewClose, ReviewGroup;
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkFind;

import '../support/github_titles.dart' show lineOf;
import '../support/pages.dart' show letPageSettle;
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor;
import 'project_code_test.dart'
    show openCode, openReviewed, workListed, workRow;

// A row of work with no pull request takes the same lines as one with (A796;
// the owner's note on design page 158: "And one without a PR?"; review.md, *Its
// row in Work says the same*): what it is, its folders with its branch and its
// size, then whose it is, why it waits on you, and a team's units. The phone's
// are in test/phone/work_lines_test.dart, a PR's in work_pull_says_test.dart.

/// Types [words] in the Find of the Work on screen, and lets it settle.
Future<void> findInWork(WidgetTester tester, String words) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(WorkFind),
      matching: find.byType(EditableText),
    ),
    words,
  );
  await letPageSettle(tester);
}

void main() {
  group(
    "Given kestrel's work: Optimizer's in two folders, which it asks you to check; Design pages' own, committed, its team's, and its review of the branch feat/tide-alarms; and Brief's, not committed,",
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
          "then each row says what it is, its folders with its branch and its size, when, and what its last line has for it, the branch's its chat's name.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

        await openCode(tester);

        expect(workListed(tester), [
          'WAITING ON YOU 1',
          'Optimizer / Claude / kestrel-optimizer · measure-tokens / 15:40 / kestrel · not committed · 4 files +219 −1 in all / asks you to check its work',
          'TO REVIEW 4',
          'Design pages / a team · 3 units in flight, 2 landed today / kestrel · projects · 61 files +3.1k −240 / now / A110  Cards / in review / S125  Roles / passed / S128  Clocks / fixing its findings / 1 more unit',
          'Design pages / Claude / kestrel-pages · pages · 3 files +40 −2 / 15:30',
          'Brief / Claude / kestrel · not committed · 2 files +14 −3 / 14:20',
          'feat/tide-alarms / kestrel · 4 files +96 −8 / 13:42 / Design pages',
        ]);
      });

      testWidgets(
        "when Design pages' own Code opens, "
        "then the branch's row says the branch, its folder and its size, and not Design pages.",
        (tester) async {
          await startOnKestrel(tester, backend);

          await openCodeDoor(tester, CodeWork.designPages.id);

          expect(
            workListed(tester).last,
            'feat/tide-alarms / kestrel · 4 files +96 −8 / 13:42',
          );
        },
      );

      testWidgets(
        "when kestrel's Code opens and tide-alarms is typed in its Find, "
        "then its Work holds the branch's row alone.",
        (tester) async {
          await startOnKestrel(tester, backend);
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
          await startOnKestrel(tester, backend);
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

  testWidgets(
    "Given Design pages' review of the branch feat/tide-alarms, with changes not committed yet, "
    'when its own Code opens, '
    "then the branch's row says that they aren't, and the branch once.",
    (tester) async {
      await startOnKestrel(
        tester,
        CodeWork.backend(
          work: [CodeWork.branchReview('feat/tide-alarms', committed: false)],
        ),
      );

      await openCodeDoor(tester, CodeWork.designPages.id);

      expect(workListed(tester), [
        'TO REVIEW 1',
        'feat/tide-alarms / kestrel · not committed · 4 files +96 −8 / 13:42',
      ]);
    },
  );

  testWidgets(
    "Given Design pages' review of the branch feat/tide-alarms, closed, whose size its server lost as it closed, "
    "when kestrel's Code opens and then its Reviewed, "
    "then the branch's row says that it closed, and no count.",
    (tester) async {
      await startOnKestrel(
        tester,
        CodeWork.backend(
          work: [
            CodeWork.branchReview(
              'feat/tide-alarms',
              group: ReviewGroup.reviewed,
              closed: ReviewClose.closed,
            ),
          ],
        ),
      );
      await openCode(tester);

      await openReviewed(tester);

      expect(workListed(tester), [
        'REVIEWED 1',
        'feat/tide-alarms / kestrel / 13:42 / Design pages · closed',
      ]);
    },
  );

  testWidgets(
    "Given Brief's work on a branch named longer than its row has room for, "
    "when Brief's own Code opens, "
    'then the branch is cut short, and its size stands whole after it.',
    (tester) async {
      await startOnKestrel(
        tester,
        CodeWork.backend(
          work: [
            CodeWork.briefOn(
              'feat/say-what-each-berth-holds-and-until-when-as-the-harbor-reads-it-tonight',
            ),
          ],
        ),
      );

      await openCodeDoor(tester, CodeWork.brief.id);

      final line = find.descendant(
        of: workRow('Brief'),
        matching: find.textContaining('kestrel · '),
      );
      expect(
        tester.widget<Text>(line).textSpan!.toPlainText(),
        allOf(
          startsWith('kestrel · feat/say-what-each-berth'),
          endsWith('… · 2 files +14 −3'),
        ),
      );
      expect(lineOf(tester, line).cut, isFalse);
    },
  );
}
