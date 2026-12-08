import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, onItsWayAfter;

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart'
    show historyDetail, historyDiffOf, openHistoryExpanded;
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/templates.dart';
import 'team_from_role_test.dart' show openNewChatsRoles, pickTeam;

// Captures of the face that stands where what a view reads will come
// (A242; loading.md, *Inside a view that already shows something*), for
// the coordinator to hold to design page 57: a review's file reading its
// code, a review's lens on its way in the code's middle, History's diff
// of a file too long to show, and New team's rows.

/// [text] said by a face on its way in the window.
Finder saidByFace(String text) =>
    find.descendant(of: find.byType(OnItsWayFace), matching: find.text(text));

void main() {
  setUpAll(startCodeThread);

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();" and lib/b.dart adding "b();", in one commit, in the light theme, '
    "when its review opens given the window, the server holding lib/a.dart's lines, All changes shows a while and the window is captured, "
    'then the capture holds its face over "Reading its code…" under lib/a.dart\'s head.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = stagedReview(
        [
          addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
          addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
        ],
        commits: [
          stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1']),
        ],
      );
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      backend.reviewChangesWait.add(held.future);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('All changes')));
      await letPageSettle(tester);
      await tester.pump(onItsWayAfter);
      await tester.pump(motionLimit);

      await captureWindow(tester, 'reading-face-code.light');

      expect(saidByFace('Reading its code…'), findsOneWidget);
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();" and lib/b.dart adding "b();", in one commit, in the dark theme, '
    "when its review opens given the window, the server holding lib/a.dart's lines, All changes shows a while and the window is captured, "
    'then the capture holds its face over "Reading its code…" under lib/a.dart\'s head.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = stagedReview(
        [
          addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
          addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
        ],
        commits: [
          stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1']),
        ],
      );
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      backend.reviewChangesWait.add(held.future);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('All changes')));
      await letPageSettle(tester);
      await tester.pump(onItsWayAfter);
      await tester.pump(motionLimit);

      await captureWindow(tester, 'reading-face-code.dark');

      expect(saidByFace('Reading its code…'), findsOneWidget);
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, lib/a.dart by its first commit and lib/b.dart by its second, both since your review, the server holding their lenses, in the light theme, '
    'when its review opens given the window, Since your review is clicked, waits a while and the window is captured, '
    'then the capture holds its face over "Reading its changes…" in the code\'s middle.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = stagedReview(
        [
          addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.first),
          addedFile('lib/b.dart', 'b1', ['b();'], by: ReviewPage.second),
        ],
        commits: [
          stagesCommit(ReviewPage.first, 'feat: Add a', ['a1']),
          stagesCommit(ReviewPage.second, 'feat: Add b', ['b1']),
        ],
        since: const [ReviewPage.first, ReviewPage.second],
      );
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      backend.reviewLensesWait.add(held.future);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(sinceLens);
      await tester.pump();
      await tester.pump(onItsWayAfter);
      await tester.pump(motionLimit);

      await captureWindow(tester, 'reading-face-lens.light');

      expect(saidByFace('Reading its changes…'), findsOneWidget);
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading the second commit's test as a file too long to show, open in History, the server then holding its read of that file's lines, in the light theme, "
    'when picker_test.dart is clicked in its files, waits a while and the window is captured, '
    "then the capture holds Ruddr's face in its diff over what it reads.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = ReviewPage.backend(
        commitDiffs: [
          const ReviewCommitDiff(
            key: ReviewPage.second,
            sha: ReviewPage.second,
            parent: ReviewPage.first,
            files: [
              ReviewFile(
                path: ReviewPage.pickerTest,
                status: ReviewFileStatus.added,
                changes: [
                  ReviewChange(id: 'c3', newStart: 1, newCount: 3, lines: []),
                ],
              ),
            ],
          ),
        ],
      );
      await openHistoryExpanded(tester, backend);
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      backend.reviewCommitDiffHeld = held.future;
      await tester.tap(
        find.descendant(
          of: historyDetail,
          matching: find.text('picker_test.dart'),
        ),
      );
      await letPageSettle(tester);
      await tester.pump(onItsWayAfter);
      await tester.pump(motionLimit);

      await captureWindow(tester, 'reading-face-diff.light');

      expect(
        find.descendant(
          of: historyDiffOf(ReviewPage.pickerTest),
          matching: find.text('Reading ${ReviewPage.pickerTest}…'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Design pages open in herdr, with page 17's roles and team templates, a new chat's Role open, and the roles New team reads yet to come, in the light theme, "
    'when Small team is picked, the roles have been on their way a while and the window is captured, '
    'then the capture holds Ruddr\'s face over "Reading the roles…" where its rows will come.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = TemplatesPage.backend();
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openNewChatsRoles(tester);
      final roles = Completer<void>();
      addTearDown(() => roles.isCompleted ? null : roles.complete());
      backend.rolesWait.add(roles.future);
      await pickTeam(tester, 'Small team');
      await tester.pump(onItsWayAfter);
      await tester.pump(motionLimit);

      await captureWindow(tester, 'reading-face-team.light');

      expect(inTeamSheet(saidByFace('Reading the roles…')), findsOneWidget);
    },
  );
}
