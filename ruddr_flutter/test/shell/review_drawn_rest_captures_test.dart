import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/captures.dart';
import '../support/code_cursor.dart';
import '../support/files_fixtures.dart';
import '../support/nested_code.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'code_blame_test.dart' show withMembers;
import 'files_cursor_test.dart' show showNestedFile;
import 'project_code_test.dart' show openCode;

// Captures of round 4's review details on S374's data (L364), for the
// coordinator to hold to their drawings: a force push in PR #212's
// Conversation naming the commits it replaced (round 4's `.ev.sm`, `#r-conv`);
// Design pages' team's row in kestrel's Work with its two counts (round 3's
// `.wr`, `#d-code`); and a landed line's blame card in Files, with its
// member's face, its unit's title, by you, and Open in History (round 4's
// `.bcard`, `#f-file`).

/// PR #212's review, fxschwartz's force push replacing two commits.
Future<void> showForcePush(WidgetTester tester) async {
  await startWithReview(
    tester,
    PullReview.backend(
      github: ReviewGitHub(
        talk: [
          PullReview.description,
          PullReview.push,
          PullReview.review,
          PullReview.comment,
          ReviewTalk(
            kind: ReviewTalkKind.forcePush,
            who: 'fxschwartz',
            at: DateTime.utc(2026, 11, 23, 10),
            commits: const [ReviewPage.second],
            replaced: const [
              ReviewPage.first,
              'd4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4d4',
            ],
          ),
        ],
        threads: [PullReview.thread],
      ),
    ),
  );
  await openReviewExpanded(tester);
  await openConversation(tester);
}

/// kestrel's Code, Design pages' team with 4 units in flight and 3 landed
/// today.
Future<void> showTeamCounts(WidgetTester tester) async {
  await startOnKestrel(
    tester,
    CodeWork.backend(
      work: [
        CodeWork.implementer2Work,
        CodeWork.briefWork,
        CodeWork.optimizerWork,
        CodeWork.teamCounting(inFlight: 4, landedToday: 3),
      ],
    ),
  );
  await openCode(tester);
}

/// kestrel's Files with the nested picker open, its line 3's blame card
/// shown: A152, "The picker keeps its scopes", which you landed for Design
/// pages' team, whose app-implementer is chat 32, and whose review holds
/// its commit.
Future<void> showBlameCard(WidgetTester tester) async {
  await showNestedFile(
    tester,
    NestedCode.filesBackend(
      blame: NestedCode.blameAt(
        CodeWork.now,
        by: CodeLanded(
          unit: 'A152',
          member: 'app-implementer',
          round: 3,
          title: 'The picker keeps its scopes',
          byYou: true,
          coordinator: CodeWork.designPages.id,
        ),
        held: true,
      ),
      chats: withMembers(CodeWork.chats, {
        CodeWork.designPages.id: [
          Member(chat: CodeWork.implementer.id, name: 'app-implementer'),
        ],
      }),
      teamReview: NestedCode.review(),
    ),
  );
  await clickWord(tester, filesCode, NestedCode.line(3), 'picked');
  await restClickedMouseOn(tester, blameEndIn(filesCode));
}

void main() {
  testWidgets(
    "Given PR #212's Conversation, fxschwartz's force push replacing two commits, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showForcePush(tester);

      final size = await captureWindow(tester, 'review-force-push.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's Conversation, fxschwartz's force push replacing two commits, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showForcePush(tester);

      final size = await captureWindow(tester, 'review-force-push.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Work, Design pages' team with 4 units in flight and 3 landed today, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showTeamCounts(tester);

      final size = await captureWindow(
        tester,
        'project-work-team-counts.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Work, Design pages' team with 4 units in flight and 3 landed today, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showTeamCounts(tester);

      final size = await captureWindow(tester, 'project-work-team-counts.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Files, the nested picker's line 3 blame card shown for A152, which you landed for Design pages' team, its review holding the commit, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showBlameCard(tester);

      final size = await captureWindow(tester, 'files-blame-landed.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Files, the nested picker's line 3 blame card shown for A152, which you landed for Design pages' team, its review holding the commit, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showBlameCard(tester);

      final size = await captureWindow(tester, 'files-blame-landed.dark');

      expect(size, desktopDrawing);
    },
  );
}
