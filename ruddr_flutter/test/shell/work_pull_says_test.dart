import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPill;
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkRowTile;
import 'package:ruddr_flutter/src/shell/pull_actions.dart' show PullStateSaid;

import '../support/pull_says.dart';
import '../support/pull_says_fixtures.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor;
import 'project_code_test.dart' show openCode, openReviewed, workListed;

// A PR's row in Work says what its card in the chat does (A796; review.md, *Its
// row in Work says the same*; design page 158): its state at its title's end,
// its number, its checks and its size, then whose move it is and why it waits on
// you. From a server that tells none of it, its row takes the same lines with no
// state (work_pull_titles_test.dart). The phone's are in
// test/phone/work_pull_says_test.dart.

/// The row of harbor's PR [number] in the Work on screen.
Finder rowOfPull(int number) => find.ancestor(
  of: find.textContaining('harbor#$number', findRichText: true),
  matching: find.byType(WorkRowTile),
);

void main() {
  readsSemantics();

  group(
    "Given a chat's reviews of three open PRs: #476 approved by tvaldez, its 48 checks passed, still to read; #479 with changes requested of you, 3 of its 48 checks failed and its agent's answer unread; and #481, a draft with no reviewer, 31 of its 48 checks done; beside another chat's work,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = SaidPull.backend(
          [
            FourPulls.approved.as(group: ReviewGroup.toReview),
            FourPulls.yours,
            FourPulls.draft,
          ],
          others: [CodeWork.optimizerWork],
        ),
      );

      testWidgets("when the chat's own Code opens, "
          'then each row says its title and its state, its number, its checks and its size, when, whose move it is and why it waits on you.', (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

        await openCodeDoor(tester, CodeWork.designPages.id);

        expect(workListed(tester), [
          'WAITING ON YOU 1',
          'docs: wasm in Safari / Open / harbor#479 · ✕ 3 of 48 checks failed · 1 file +12 −3 / 09:12 / Changes requested / answered your note',
          'TO REVIEW 2',
          'feat: A week of tides with no network / Draft / harbor#481 · 31 of 48 checks done · 14 files +530 −71 / 13:30 / No reviewer',
          'feat: Depths beside each chart / Open / harbor#476 · ✓ 48 checks passed · 9 files +412 −96 / Yesterday / Approved · tvaldez',
        ]);
      });

      testWidgets("when the project's Code opens, "
          "then each PR's last line leads with its chat's name.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

        await openCode(tester);

        expect(workListed(tester).where((row) => row.contains('harbor#')), [
          endsWith(
            ' / 09:12 / Design pages / Changes requested / answered your note',
          ),
          endsWith(' / 13:30 / Design pages · No reviewer'),
          endsWith(' / Yesterday / Design pages · Approved · tvaldez'),
        ]);
      });

      testWidgets(
        "when the chat's own Code opens, "
        'then whose move it is stands in a pill on the one that is yours alone.',
        (tester) async {
          await startOnKestrel(tester, backend);

          await openCodeDoor(tester, CodeWork.designPages.id);

          int pillsOn(int number) => find
              .descendant(
                of: rowOfPull(number),
                matching: find.byType(DecisionPill),
              )
              .evaluate()
              .length;
          expect(
            (yours: pillsOn(479), draft: pillsOn(481), approved: pillsOn(476)),
            (yours: 1, draft: 0, approved: 0),
          );
        },
      );

      testWidgets("when the chat's own Code opens, "
          "then each row's state and time end on one edge.", (tester) async {
        await startOnKestrel(tester, backend);

        await openCodeDoor(tester, CodeWork.designPages.id);

        double endOf(Finder finder) => tester.getRect(finder).right;
        expect([
          for (final (number, time) in [
            (479, '09:12'),
            (481, '13:30'),
            (476, 'Yesterday'),
          ])
            endOf(
                  find.descendant(
                    of: rowOfPull(number),
                    matching: find.byType(PullStateSaid),
                  ),
                ) -
                endOf(
                  find.descendant(
                    of: rowOfPull(number),
                    matching: find.text(time),
                  ),
                ),
        ], everyElement(moreOrLessEquals(0, epsilon: 1)));
      });

      testWidgets("when the project's Code opens and its rows are read aloud, "
          "then each PR's is heard by its title, then its state.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

        await openCode(tester);

        expect(
          screenReaderLabels().where((label) => label.contains('harbor#')),
          [
            startsWith('docs: wasm in Safari\nIts state on GitHub: Open\n'),
            startsWith(
              'feat: A week of tides with no network\n'
              'Its state on GitHub: Draft\n',
            ),
            startsWith(
              'feat: Depths beside each chart\nIts state on GitHub: Open\n',
            ),
          ],
        );
      });
    },
  );

  testWidgets(
    "Given a chat's review of #470, merged with 6 files, your threads on it read, "
    "when the chat's own Code opens and then its Reviewed, "
    'then its row says its title, that it merged, its number, its size and when.',
    (tester) async {
      await startOnKestrel(tester, SaidPull.backend([FourPulls.merged]));
      await openCodeDoor(tester, CodeWork.designPages.id);

      await openReviewed(tester);

      expect(workListed(tester), [
        'REVIEWED 1',
        'fix: Read a tide table with an hour missing / Merged / harbor#470 · 6 files +218 −48 / Nov 16',
      ]);
    },
  );

  testWidgets(
    "Given a chat's review of #470, merged, whose size the server lost as it closed, "
    "when the project's Code opens and then its Reviewed, "
    'then its row says its number with no size.',
    (tester) async {
      final emptied = SaidPull(
        number: 470,
        title: 'fix: Read a tide table with an hour missing',
        head: 'dd5deef5e4d3c2b1a09f8e7d6c5b4a3928170650',
        commits: 0,
        size: null,
        pull: const ReviewPull(state: PullState.merged),
        group: ReviewGroup.reviewed,
        at: DateTime(2026, 11, 16, 11),
      );
      await startOnKestrel(tester, SaidPull.backend([emptied]));
      await openCode(tester);

      await openReviewed(tester);

      expect(workListed(tester), [
        'REVIEWED 1',
        'fix: Read a tide table with an hour missing / Merged / harbor#470 / Nov 16 / Design pages',
      ]);
    },
  );

  testWidgets(
    "Given a chat's review of #476, open and approved by tvaldez, its 48 checks passed, whose page the window hasn't read yet, "
    "when the project's Code opens, "
    'then its row says its checks and its size, after its repository alone.',
    (tester) async {
      await startOnKestrel(
        tester,
        CodeWork.backend(work: [FourPulls.approved.row]),
      );

      await openCode(tester);

      expect(workListed(tester), [
        'OPEN PULL REQUESTS 1',
        'feat: Depths beside each chart / Open / harbor · ✓ 48 checks passed · 9 files +412 −96 / Yesterday / Design pages · Approved · tvaldez',
      ]);
    },
  );
}
