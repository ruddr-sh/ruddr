import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ReviewScreen;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/review_state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../support/calls.dart' show containerOf;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/tabs.dart' show tabRectOf;
import 'state_today_test.dart' show openTodayOnPhone;

// A team's work's review on the phone (A117; review.md, *Round 3*, a
// team's work): Review on a unit's sheet opens its row over the chat, its
// files in the code; the team's review, from its card in the chat, keyed
// Units first, as the desktop's; and a reviewer's finding's thread in its sheet,
// the reviewer's, with no field, as its card in the desktop's margin.

void main() {
  readsSemantics();

  group(
    "Given Sync v2's state on the phone with Conflict resolution, A1, in review in its third round, and its team's review holding A1's patch,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TeamReview.backend(
          state: StatePage.today.copyWith(units: [StatePage.conflictsUnit]),
          review: TeamReview.reviewOf(
            folders: const [
              ReviewFolder(
                key: '',
                name: 'pebble_sync',
                branch: 'sync-v2',
                base: TeamReview.base,
                head: TeamReview.landed,
                started: true,
              ),
              ReviewFolder(
                key: 'A1',
                name: 'A1',
                branch: 'sync-v2',
                base: TeamReview.landed,
                head: TeamReview.a110,
              ),
            ],
            units: const [
              ReviewUnit(
                key: 'A1',
                name: 'A1',
                title: 'Conflict resolution',
                member: 'implementer',
                reviewer: 'reviewer',
                status: UnitStatus.review,
                round: 3,
              ),
            ],
            files: [
              ReviewFile(
                path: 'A1/lib/sync/merge.dart',
                folderKey: 'A1',
                folderPath: 'lib/sync/merge.dart',
                changes: [
                  FoldersReview.added('m1', [
                    'mergeFields(local, remote);',
                  ], TeamReview.a110),
                ],
              ),
            ],
            commits: [
              ReviewCommit(
                sha: TeamReview.a110,
                key: 'A1@${TeamReview.a110}',
                folderKey: 'A1',
                subject: 'A1, its patch',
                author: 'implementer',
                at: StatePage.at(18, 38),
                files: const ['A1/lib/sync/merge.dart'],
                changes: const ['m1'],
              ),
            ],
          ),
        ),
      );

      testWidgets(
        "when its re-review's bar is tapped and Review on its unit's sheet is tapped, "
        "then the team's review comes over the chat on A1's row, its file in the code, the sheet gone.",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(
            tester,
            barOf('Conflict resolution', TodayWork.review).last,
          );

          await tester.tap(onCard(find.text('Review')));
          await letPageSettle(tester);

          expect(
            (
              screen: find.byType(ReviewScreen).evaluate().length,
              shows: containerOf(
                tester,
              ).read(reviewPlaceProvider(TeamReview.id)).shows,
              line: phoneText('mergeFields(local, remote);').evaluate().length,
              sheet: find.byType(UnitCard).evaluate().length,
            ),
            (screen: 1, shows: const ReviewUnitShows('A1'), line: 1, sheet: 0),
          );
        },
      );

      testWidgets(
        "when its review's card's Open review is tapped in Sync v2's chat, "
        'then its review comes over the chat, its list on Units, A1 to review.',
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tester.tap(find.text('Open review'));
          await letPageSettle(tester);

          expect(
            (
              screen: find.byType(ReviewScreen).evaluate().length,
              listed: reviewListed(tester).join(' / '),
            ),
            (
              screen: 1,
              listed:
                  '1 change to review / +1 −0 / Units 1 / Files 1 / Threads / Commits 1 / '
                  'TO REVIEW / 1 / '
                  'A1 Conflict resolution / '
                  'implementer · in review, round 3 · 1 file',
            ),
          );
        },
      );

      testWidgets(
        "when its review's card's Open review is tapped in Sync v2's chat, "
        "then its four keys, Units, Files, Threads and Commits, share the list's width, each as wide (review-r5 v2).",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tester.tap(find.text('Open review'));
          await letPageSettle(tester);

          final keys = [
            for (final key in ['Units', 'Files', 'Threads', 'Commits'])
              tabRectOf(tester, reviewKey(key)),
          ];
          final list = tester.getRect(reviewList);
          expect(
            [for (final key in keys) key.width, keys.first.left - list.left],
            [
              for (final _ in keys) moreOrLessEquals(keys.first.width),
              moreOrLessEquals(list.right - keys.last.right),
            ],
          );
        },
      );
    },
  );

  group(
    "Given Sync v2's team's review on the phone, A1 fixing round 2's findings, and the reviewer's finding on A1's retry.dart line 1 open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TeamReview.backend(
          review: TeamReview.reviewOf(
            folders: const [
              ReviewFolder(
                key: '',
                name: 'pebble_sync',
                branch: 'sync-v2',
                base: TeamReview.base,
                head: TeamReview.landed,
                started: true,
              ),
              ReviewFolder(
                key: 'A1',
                name: 'A1',
                branch: 'sync-v2',
                base: TeamReview.landed,
                head: TeamReview.a110,
              ),
            ],
            units: const [
              ReviewUnit(
                key: 'A1',
                name: 'A1',
                title: 'Retry uploads',
                member: 'implementer',
                reviewer: 'reviewer',
                status: UnitStatus.fixing,
                round: 2,
              ),
            ],
            files: [
              ReviewFile(
                path: 'A1/lib/retry.dart',
                folderKey: 'A1',
                folderPath: 'lib/retry.dart',
                changes: [
                  FoldersReview.added('r1', ['retry();'], TeamReview.a110),
                ],
              ),
            ],
            commits: [
              ReviewCommit(
                sha: TeamReview.a110,
                key: 'A1@${TeamReview.a110}',
                folderKey: 'A1',
                subject: 'A1, its patch',
                author: 'implementer',
                at: StatePage.at(17, 0),
                files: const ['A1/lib/retry.dart'],
                changes: const ['r1'],
              ),
            ],
          ),
          view: AgentPageView(
            page: TeamReview.id,
            version: 0,
            file: '',
            thread: [
              PageEntry(
                kind: PageEntryKind.finding,
                at: StatePage.at(17, 20),
                id: 'n1',
                words: 'Retry loses the upload.',
                path: 'A1/lib/retry.dart:1',
                text: 'retry();',
                address: TeamReview.a110,
                by: 'reviewer',
                round: 2,
              ),
            ],
          ),
        ),
      );

      testWidgets(
        "when the finding opens in the review's sheet, "
        "then its thread is the reviewer's words alone, with no field to answer in.",
        (tester) async {
          await showStatePageOnPhone(tester, backend, TeamReview.chat.id);

          await openPageIn(
            tester,
            id: TeamReview.id,
            shows: const PageNoteShows('n1'),
          );

          expect(
            (
              thread: inReviewSheet(
                find.bySemanticsLabel(RegExp("^reviewer's finding on ")),
              ).evaluate().length,
              words: inReviewSheet(
                find.text('Retry loses the upload.'),
              ).evaluate().length,
              field: inReviewSheet(find.byType(EditableText)).evaluate().length,
            ),
            (thread: 1, words: 1, field: 0),
          );
        },
      );
    },
  );
}
