import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ReviewScreen;

import '../shell/review_folders_test.dart' show inWorkLine, workLineSays;
import '../support/app.dart' show showChat;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// A chat's review of its work on the phone (A116; review.md, *Round 3*):
// its line in the chat opens it over the chat, its list a group for each
// folder, as the desktop's.

/// Opens Design pages on the phone, on [backend].
Future<void> showDesignPagesOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await startPhoneWithPage(tester, backend, FakePageWeb());
  await showChat(tester, FoldersReview.chat.id);
}

void main() {
  readsSemantics();

  group(
    "Given Design pages' work in two folders on the phone: kestrel, where it started, its line in SAVINGS.md not committed, and kestrel-optimizer, a worktree it made, its measure, the measure's test and the measure's use in two commits,",
    () {
      late Review review;

      setUp(
        () => review = FoldersReview.reviewOf(
          folders: const [
            ReviewFolder(
              key: '',
              name: 'kestrel',
              branch: 'projects',
              base: FoldersReview.base,
              head: FoldersReview.kestrelHead,
              uncommitted: FoldersReview.kestrelNow,
              started: true,
            ),
            ReviewFolder(
              key: FoldersReview.worktree,
              name: 'kestrel-optimizer',
              branch: 'measure-tokens',
              base: FoldersReview.base,
              head: FoldersReview.tested,
            ),
          ],
          files: [
            ReviewFile(
              path: FoldersReview.savings,
              folderPath: FoldersReview.savings,
              uncommitted: true,
              changes: [
                FoldersReview.added('s1', [
                  '- Each turn of a member, in tokens.',
                ], FoldersReview.kestrelNow),
              ],
            ),
            ReviewFile(
              path: FoldersReview.measure,
              folderKey: FoldersReview.worktree,
              folderPath: 'ruddr_server/tool/measure_tokens.dart',
              status: ReviewFileStatus.added,
              changes: [
                FoldersReview.added('m1', [
                  'int measureTokens() => 0;',
                ], FoldersReview.measured),
              ],
            ),
            ReviewFile(
              path: FoldersReview.measureTest,
              folderKey: FoldersReview.worktree,
              folderPath: 'ruddr_server/test/tool/measure_tokens_test.dart',
              status: ReviewFileStatus.added,
              changes: [
                FoldersReview.added('t1', [
                  "void main() => test('measures', () {});",
                ], FoldersReview.tested),
              ],
            ),
            ReviewFile(
              path: FoldersReview.usage,
              folderKey: FoldersReview.worktree,
              folderPath: 'ruddr_server/lib/src/team/usage.dart',
              changes: [
                FoldersReview.added('u1', [
                  'final tokens = measureTokens();',
                ], FoldersReview.measured),
              ],
            ),
          ],
          commits: [
            ReviewCommit(
              sha: FoldersReview.kestrelNow,
              subject: 'Not committed',
              author: '',
              at: DateTime.utc(2026, 11, 6, 17, 10),
              uncommitted: true,
              files: const [FoldersReview.savings],
              changes: const ['s1'],
            ),
            ReviewCommit(
              sha: FoldersReview.measured,
              key: '${FoldersReview.worktree}@${FoldersReview.measured}',
              folderKey: FoldersReview.worktree,
              subject: 'feat: Measure each turn in tokens',
              author: 'app-implementer',
              at: DateTime.utc(2026, 11, 6, 16, 40),
              files: const [FoldersReview.measure, FoldersReview.usage],
              changes: const ['m1', 'u1'],
            ),
            ReviewCommit(
              sha: FoldersReview.tested,
              key: '${FoldersReview.worktree}@${FoldersReview.tested}',
              folderKey: FoldersReview.worktree,
              subject: 'test: The measure',
              author: 'app-implementer',
              at: DateTime.utc(2026, 11, 6, 16, 50),
              files: const [FoldersReview.measureTest],
              changes: const ['t1'],
            ),
          ],
        ),
      );

      group('with its review opened, its line in the chat,', () {
        late FakeBackend backend;

        setUp(() => backend = FoldersReview.backend(review: review));

        testWidgets('when Design pages shows, '
            'then Its work says 2 folders and opened over the chat.', (
          tester,
        ) async {
          await showDesignPagesOnPhone(tester, backend);
          await letPageSettle(tester);

          expect(workLineSays(tester), [
            'Its work',
            '2 folders · opened over the chat',
          ]);
        });

        testWidgets('when the line is tapped, '
            "then the phone's review comes over the chat, its list in kestrel's group and kestrel-optimizer's.", (
          tester,
        ) async {
          await showDesignPagesOnPhone(tester, backend);

          await tester.tap(inWorkLine(find.text('Its work')));
          await letPageSettle(tester);

          expect(
            (
              screen: find.byType(ReviewScreen).evaluate().length,
              listed: reviewListed(tester).join(' / '),
            ),
            (
              screen: 1,
              listed:
                  '4 changes to review / Files / Threads / Commits / In the review / 4 files · +4 −0 / '
                  'kestrel · projects / · where it started · not committed / '
                  'docs / 1 / SAVINGS.md / 1 / '
                  'kestrel-optimizer · measure-tokens / · a worktree it made · 2 commits / '
                  'ruddr_server / 3 / lib/src/team / 1 / usage.dart / 1 / '
                  'test/tool / 1 / measure_tokens_test.dart / 1 / '
                  'tool / 1 / measure_tokens.dart / 1',
            ),
          );
        });

        testWidgets('when the line is tapped, '
            "then the phone's review comes over the chat, on its list.", (
          tester,
        ) async {
          await showDesignPagesOnPhone(tester, backend);

          await tester.tap(inWorkLine(find.text('Its work')));
          await letPageSettle(tester);

          expect(
            (
              screen: find.byType(ReviewScreen).evaluate().length,
              list: reviewList.evaluate().length,
            ),
            (screen: 1, list: 1),
          );
        });
      });
    },
  );
}
