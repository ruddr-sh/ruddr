import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;
import 'package:ruddr_flutter/src/model/review_checks.dart' show PullChecks;
import 'package:ruddr_flutter/src/model/work.dart' show WorkWaits;
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkRowTile;

import '../shell/project_code_test.dart' show openCode, workListed;
import '../support/github_titles.dart' show lineOf, titleIn;
import '../support/phone.dart' show setWindowSize;
import '../support/pull_says.dart';
import '../support/pull_says_fixtures.dart';
import '../support/work_fixtures.dart';
import 'work_pull_titles_test.dart' show openOwnCodeOnPhone;

// A PR's row in Work on the phone says what the desktop's does, but its size
// (A796; test/shell/work_pull_says_test.dart).

/// Whether the row's number and checks are cut short, and whether they go on
/// under the line that says when.
({bool cut, bool second}) checksStand(WidgetTester tester) {
  final row = find.byType(WorkRowTile);
  final checks = titleIn(row, '31 of 148 checks failed, 2 cancelled');
  final when = tester.getRect(
    find.descendant(of: row, matching: find.text('09:12')),
  );
  return (
    cut: lineOf(tester, checks).cut,
    second: tester.getRect(checks).bottom >= when.bottom + when.height / 2,
  );
}

void main() {
  testWidgets(
    "Given a chat's reviews of #479, with changes requested of you, 3 of its 48 checks failed and its agent's answer unread, and of #481, a draft with no reviewer, 31 of its 48 checks done, on the phone, "
    "when the chat's own Code opens, "
    'then each row says its state, its checks, when, whose move it is and why it waits on you, and no size.',
    (tester) async {
      await startOnKestrelPhone(
        tester,
        SaidPull.backend([FourPulls.yours, FourPulls.draft]),
      );

      await openOwnCodeOnPhone(tester, CodeWork.designPages.id);

      expect(workListed(tester), [
        'WAITING ON YOU 1',
        'docs: wasm in Safari / Open / harbor#479 · ✕ 3 of 48 checks failed / 09:12 / Changes requested / answered your note',
        'TO REVIEW 1',
        'feat: A week of tides with no network / Draft / harbor#481 · 31 of 48 checks done / 13:30 / No reviewer',
      ]);
    },
  );

  testWidgets(
    "Given a chat's review of #479, with changes requested of you and its agent's answer unread, on the phone, "
    "when the project's Code opens, "
    "then the chat's name, whose move it is and why it waits on you each stand whole.",
    (tester) async {
      await startOnKestrelPhone(tester, SaidPull.backend([FourPulls.yours]));

      await openCode(tester);

      final row = find.byType(WorkRowTile);
      expect(
        [
          for (final words in [
            'Design pages',
            'Changes requested',
            'answered your note',
          ])
            lineOf(tester, titleIn(row, words)).cut,
        ],
        [false, false, false],
      );
    },
  );

  group(
    "Given a chat's review of #479, 31 of its 148 checks failed and 2 cancelled, on a phone 360 wide,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = SaidPull.backend([
          FourPulls.yours.as(
            pull: const ReviewPull(
              state: PullState.open,
              checks: PullChecks(
                checks: 148,
                failedChecks: 31,
                cancelledChecks: 2,
              ),
              move: 'Changes requested',
              yourMove: true,
            ),
          ),
        ]),
      );

      testWidgets("when the project's Code opens, "
          'then its checks stand whole, on a second line.', (tester) async {
        await startOnKestrelPhone(tester, backend);
        setWindowSize(tester, const Size(360, 800));

        await openCode(tester);

        expect(checksStand(tester), (cut: false, second: true));
      });

      testWidgets("when the chat's own Code opens, "
          'then its checks stand whole, on a second line.', (tester) async {
        await startOnKestrelPhone(tester, backend);
        setWindowSize(tester, const Size(360, 800));

        await openOwnCodeOnPhone(tester, CodeWork.designPages.id);

        expect(checksStand(tester), (cut: false, second: true));
      });
    },
  );

  testWidgets(
    "Given a chat's review of #476, approved by tide-platform-maintainer, whose agent answered your note, on a phone 360 wide, "
    "when the project's Code opens, "
    "then the chat's name, the approval and that its agent answered your note stand whole, on a second line.",
    (tester) async {
      await startOnKestrelPhone(
        tester,
        SaidPull.backend([
          FourPulls.approved.as(
            pull: const ReviewPull(
              state: PullState.open,
              move: 'Approved · tide-platform-maintainer',
              approved: true,
            ),
            group: ReviewGroup.waitingOnYou,
            waits: WorkWaits.answer,
          ),
        ]),
      );
      setWindowSize(tester, const Size(360, 800));

      await openCode(tester);

      final line = find.text(
        'Design pages · Approved · tide-platform-maintainer · answered your note',
      );
      final one = tester.getRect(find.text('Yesterday')).height;
      expect(
        (
          cut: lineOf(tester, line).cut,
          second: lineOf(tester, line).height > one * 3 / 2,
        ),
        (cut: false, second: true),
      );
    },
  );

  testWidgets(
    "Given a chat's review of #481, a draft with no reviewer, 31 of its 48 checks done, on a phone whose text is half as large again, "
    "when the project's Code opens, "
    "then its checks stand whole, and its chat's name and whose move it is take a line each.",
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await startOnKestrelPhone(tester, SaidPull.backend([FourPulls.draft]));

      await openCode(tester);

      final row = find.byType(WorkRowTile);
      expect(
        (
          checks: lineOf(tester, titleIn(row, '31 of 48 checks done')).cut,
          apart:
              tester.getRect(titleIn(row, 'No reviewer')).top >=
              tester.getRect(titleIn(row, 'Design pages')).bottom,
        ),
        (checks: false, apart: true),
      );
    },
  );
}
