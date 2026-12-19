import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ReviewScreen;
import 'package:ruddr_flutter/src/phone/page_screen.dart'
    show ReviewOnItsWayScreen;
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;
import 'package:ruddr_flutter/src/widgets/count_pill.dart' show CountPill;

import '../shell/project_code_test.dart'
    show dotsOn, heldOnce, openReviewed, workListed, workRow;
import '../shell/projects_rail_test.dart' show projectView;
import '../support/calls.dart' show containerOf;
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'projects_test.dart' show screenTitle, viewNames;

// A project's Code on the phone (A115; review.md, *Round 3*; round 3 of
// design page 4, `#p-pwork`): among the project's views on Home, a screen
// of its own over it, the same work in its three groups, a row opening its
// review as the phone's review does, Back coming back to Code.

/// What [finder] finds in the review's pane.
Finder inReviewPane(Finder finder) =>
    find.descendant(of: find.byType(ReviewPane), matching: finder);

void main() {
  readsSemantics();

  group(
    "Given kestrel's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, Home in Projects on kestrel on the phone,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CodeWork.backend());

      testWidgets(
        'when it shows, '
        "then kestrel's views are Overview, Decisions, Pages, Notes, Code and Terminals.",
        (tester) async {
          await startOnKestrelPhone(tester, backend);

          expect(viewNames(tester), [
            'Overview',
            'Decisions',
            'Pages',
            'Notes',
            'Code',
            'Terminals',
          ]);
        },
      );

      testWidgets('when you tap Code, '
          'then its screen reads Code over kestrel.', (tester) async {
        await startOnKestrelPhone(tester, backend);

        await tester.tap(projectView('Code'));
        await letPageSettle(tester);

        expect(screenTitle(tester), ('Code', 'kestrel'));
      });

      testWidgets('when you tap Code, '
          'then it lists Optimizer waiting on you, Design pages and Brief to review, and Reviewed folded, each row its name, what it is and its chips.', (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);

        await tester.tap(projectView('Code'));
        await letPageSettle(tester);

        expect(workListed(tester), [
          'WAITING ON YOU 1',
          'Optimizer / asks you to check / kestrel-optimizer · measure-tokens / kestrel · not committed',
          'TO REVIEW 2',
          'Design pages / a team · 4 units / A110 / S125 / S128 / L167 / kestrel · projects',
          'Brief / Claude / kestrel · not committed',
          'REVIEWED 1',
        ]);
      });

      testWidgets("when you tap Code and then Design pages' row, "
          "then its review stands over Code as the phone's review.", (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);
        await tester.tap(projectView('Code'));
        await letPageSettle(tester);

        await tester.tap(workRow('Design pages'));
        await letPageSettle(tester);

        expect(
          (
            stack: phoneStack(tester).join(' / '),
            page: tester.widget<ReviewScreen>(find.byType(ReviewScreen)).review,
            review: theReview.evaluate().length,
          ),
          (
            stack: 'Home / ProjectScreen / ReviewScreen',
            page: CodeWork.teamWork.page,
            review: 1,
          ),
        );
      });

      testWidgets("when you tap Code, Design pages' row and Android's Back, "
          'then Code shows again, its review gone.', (tester) async {
        await startOnKestrelPhone(tester, backend);
        await tester.tap(projectView('Code'));
        await letPageSettle(tester);
        await tester.tap(workRow('Design pages'));
        await letPageSettle(tester);

        await tester.binding.handlePopRoute();
        await letPageSettle(tester);

        expect(
          (
            stack: phoneStack(tester).join(' / '),
            title: screenTitle(tester),
            review: theReview.evaluate().length,
          ),
          (
            stack: 'Home / ProjectScreen',
            title: ('Code', 'kestrel'),
            review: 0,
          ),
        );
      });
    },
  );

  group(
    "Given Brief, renamed Implement project Code and review navigation, with its work to review, and Home in Projects on kestrel on the phone,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = CodeWork.backend(work: [CodeWork.briefWork]);
        backend.chats = [
          for (final chat in backend.chats)
            if (chat.id == CodeWork.brief.id)
              chat.copyWith(
                name: 'Implement project Code and review navigation',
              )
            else
              chat,
        ];
      });

      testWidgets('when you tap Code, '
          "then Brief's row cuts its name short inside the row.", (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);

        await tester.tap(projectView('Code'));
        await letPageSettle(tester);

        final row = workRow('Implement project Code and review navigation');
        final name = tester.getRect(
          find.descendant(
            of: row,
            matching: find.text('Implement project Code and review navigation'),
          ),
        );
        expect(name.right, lessThanOrEqualTo(tester.getRect(row).right));
      });
    },
  );

  group(
    "Given Brief's work to review on branch feature/project-code-review-navigation, and Home in Projects on kestrel on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          work: [
            WorkRow(
              key: 'chat:9',
              kind: WorkKind.chat,
              chat: CodeWork.brief.id,
              faces: [CodeWork.brief.id],
              folders: const [
                WorkFolder(
                  name: 'kestrel',
                  branch: 'feature/project-code-review-navigation',
                ),
              ],
              files: 2,
              group: ReviewGroup.toReview,
            ),
          ],
        ),
      );

      testWidgets('when you tap Code, '
          "then the branch's chip cuts its label short inside Brief's row.", (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);

        await tester.tap(projectView('Code'));
        await letPageSettle(tester);

        final chip = tester.getRect(
          find.descendant(
            of: workRow('Brief'),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Text &&
                  widget.data ==
                      'kestrel · feature/project-code-review-navigation',
            ),
          ),
        );
        expect(
          chip.right,
          lessThanOrEqualTo(tester.getRect(workRow('Brief')).right),
        );
      });
    },
  );

  // The server's answer is held inside the tester's zone, where it can
  // come while the test runs.
  group(
    "Given kestrel's Code open on the phone, a server slow to open Brief's review,",
    () {
      testWidgets("when Brief's row is tapped and 600 ms pass, "
          "then a screen holds Brief's face over \"Reading the review…\".", (
        tester,
      ) async {
        final (:backend, opens: _) = heldOnce();
        await startOnKestrelPhone(tester, backend);
        await tester.tap(projectView('Code'));
        await letPageSettle(tester);

        await tester.tap(workRow('Brief'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        final face = find.descendant(
          of: find.byType(ReviewOnItsWayScreen),
          matching: find.byType(OnItsWayFace),
        );
        expect(
          (
            says: find
                .descendant(
                  of: face,
                  matching: find.text('Reading the review…'),
                )
                .evaluate()
                .length,
            whose: tester
                .widgetList<ChatAvatar>(
                  find.descendant(of: face, matching: find.byType(ChatAvatar)),
                )
                .map((avatar) => avatar.chat.name)
                .join(', '),
          ),
          (says: 1, whose: 'Brief'),
        );
      });

      testWidgets(
        "when Brief's row is tapped, its screen's ← tapped, and the server opens the review, "
        'then no review opens over Code.',
        (tester) async {
          final (:backend, :opens) = heldOnce();
          await startOnKestrelPhone(tester, backend);
          await tester.tap(projectView('Code'));
          await letPageSettle(tester);
          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          await tester.tap(
            find.descendant(
              of: find.byType(ReviewOnItsWayScreen),
              matching: find.bySemanticsLabel('Back'),
            ),
          );
          await letPageSettle(tester);
          opens.complete();
          await letPageSettle(tester);

          expect(
            (
              page: containerOf(tester).read(sidePanelProvider).code.review,
              screens: find.byType(ReviewScreen).evaluate().length,
            ),
            (page: null, screens: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's Code open on the phone, the server holding Design pages' review, "
    "when Design pages' row is tapped and 600 ms pass after its screen opens, "
    "then its review says over Design pages' face that it reads the review.",
    (tester) async {
      final read = Completer<void>();
      addTearDown(() => read.isCompleted ? null : read.complete());
      final backend = CodeWork.backend()..reviewsHeld = read.future;
      await startOnKestrelPhone(tester, backend);
      await tester.tap(projectView('Code'));
      await letPageSettle(tester);

      await tester.tap(workRow('Design pages'));
      await letPageSettle(tester);
      await tester.pump(const Duration(milliseconds: 600));

      final face = find.descendant(
        of: find.byType(ReviewPane),
        matching: find.byType(OnItsWayFace),
      );
      expect(
        (
          says: find
              .descendant(of: face, matching: find.text('Reading the review…'))
              .evaluate()
              .length,
          whose: tester
              .widgetList<ChatAvatar>(
                find.descendant(of: face, matching: find.byType(ChatAvatar)),
              )
              .map((avatar) => avatar.chat.name)
              .join(', '),
        ),
        (says: 1, whose: 'Design pages'),
      );
    },
  );

  group(
    "Given kestrel's Code open on the phone, the server refusing to read Design pages' review while hc is unavailable,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend()
          ..reviewFailure = const Refused('hc is unavailable', passes: true),
      );

      testWidgets("when Design pages' row is tapped, "
          "then its review says it couldn't read it, and why.", (tester) async {
        await startOnKestrelPhone(tester, backend);
        await tester.tap(projectView('Code'));
        await letPageSettle(tester);

        await tester.tap(workRow('Design pages'));
        await letPageSettle(tester);

        expect(
          (
            failed: inReviewPane(
              find.text("Couldn't read the review"),
            ).evaluate().length,
            why: inReviewPane(find.text('hc is unavailable')).evaluate().length,
          ),
          (failed: 1, why: 1),
        );
      });

      testWidgets(
        "when Design pages' row is tapped, the server reads it again, and \"Couldn't read the review\" is tapped, "
        'then its list shows.',
        (tester) async {
          await startOnKestrelPhone(tester, backend);
          await tester.tap(projectView('Code'));
          await letPageSettle(tester);
          await tester.tap(workRow('Design pages'));
          await letPageSettle(tester);

          backend.reviewFailure = null;
          await tester.tap(inReviewPane(find.text("Couldn't read the review")));
          await letPageSettle(tester);

          expect(reviewList, findsOneWidget);
        },
      );
    },
  );

  group(
    "Given kestrel's work: Design pages' review of PR #212, Pick a model from the list, closed as the PR merged, under Reviewed for your note on the picker's lines 42 to 43 in its thread, Home in Projects on kestrel on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          work: [
            CodeWork.pullClosed(ReviewClose.merged, title: PullReview.title),
          ],
          review: PullReview.closedReview(),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            PullReview.closeAs(ReviewClose.merged),
          ]),
        ),
      );

      testWidgets(
        "when you tap Code and then Reviewed's heading, "
        "then the PR's row stands under Reviewed, its title marked merged, with no dot.",
        (tester) async {
          await startOnKestrelPhone(tester, backend);
          await tester.tap(projectView('Code'));
          await letPageSettle(tester);

          await openReviewed(tester);

          // Its title cut short as the phone's room has it, before its
          // mark, which always shows.
          expect(
            [workListed(tester), dotsOn('Design pages')],
            [
              [
                'REVIEWED 1',
                allOf(
                  startsWith('Design pages / Pick'),
                  endsWith(' · merged / rocket-sled · picker'),
                ),
              ],
              0,
            ],
          );
        },
      );

      testWidgets(
        "when you tap Code, then Reviewed's heading, then the PR's row, "
        "then the PR's review stands over Code as the phone's review.",
        (tester) async {
          await startOnKestrelPhone(tester, backend);
          await tester.tap(projectView('Code'));
          await letPageSettle(tester);
          await openReviewed(tester);

          await tester.tap(workRow('Design pages'));
          await letPageSettle(tester);

          expect(
            (
              stack: phoneStack(tester).join(' / '),
              page: tester
                  .widget<ReviewScreen>(find.byType(ReviewScreen))
                  .review,
              review: theReview.evaluate().length,
            ),
            (
              stack: 'Home / ProjectScreen / ReviewScreen',
              page: ReviewPage.id,
              review: 1,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' review of PR #212, Pick a model from the list, closed as the PR closed unmerged, under Reviewed for your note on the picker's lines 42 to 43 in its thread, Home in Projects on kestrel on the phone, "
    "when you tap Code and then Reviewed's heading, "
    "then the PR's row reads its title marked closed.",
    (tester) async {
      final backend = CodeWork.backend(
        work: [
          CodeWork.pullClosed(ReviewClose.closed, title: PullReview.title),
        ],
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          PullReview.closeAs(ReviewClose.closed),
        ]),
      );
      await startOnKestrelPhone(tester, backend);
      await tester.tap(projectView('Code'));
      await letPageSettle(tester);

      await openReviewed(tester);

      // Its title cut short as the phone's room has it, before its mark,
      // which always shows.
      expect(workListed(tester), [
        'REVIEWED 1',
        allOf(
          startsWith('Design pages / Pick'),
          endsWith(' · closed / rocket-sled · picker'),
        ),
      ]);
    },
  );

  testWidgets(
    "Given kestrel's work: Design pages' review of PR #212, Keep review threads available after the pull request closes, closed as the PR merged, under Reviewed for your note on the picker's lines 42 to 43 in its thread, Home in Projects on kestrel on the phone, "
    "when you tap Code and then Reviewed's heading, "
    "then the PR's row cuts its title short, inside the row, and still reads merged after it.",
    (tester) async {
      const title =
          'Keep review threads available after the pull request closes';
      final backend = CodeWork.backend(
        work: [CodeWork.pullClosed(ReviewClose.merged, title: title)],
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          PullReview.closeAs(ReviewClose.merged),
        ]),
      );
      await startOnKestrelPhone(tester, backend);
      await tester.tap(projectView('Code'));
      await letPageSettle(tester);

      await openReviewed(tester);

      final words = workListed(tester)[1].split(' / ')[1];
      final shown = find.descendant(
        of: workRow('Design pages'),
        matching: find.text(words),
      );
      expect(
        (
          cut: words.startsWith('Keep') && words.endsWith('… · merged'),
          inside:
              tester.getRect(shown).right <=
              tester.getRect(workRow('Design pages')).right,
        ),
        (cut: true, inside: true),
      );
    },
  );

  group(
    "Given kestrel's work: Design pages' review of PR #212, Pick a model from the list, closed as the PR merged, under Reviewed for your note on the picker's lines 42 to 43 in its thread, which its agent answered since you last read it, Home in Projects on kestrel on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          work: [
            CodeWork.pullClosed(
              ReviewClose.merged,
              title: PullReview.title,
              waits: WorkWaits.answer,
            ),
          ],
          review: PullReview.closedReview(),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.reply,
            PullReview.closeAs(ReviewClose.merged),
          ]),
        ),
      );

      testWidgets(
        "when you tap Code and then Reviewed's heading, "
        "then the PR's row reads merged, and that its agent answered your note, with the dot.",
        (tester) async {
          await startOnKestrelPhone(tester, backend);
          await tester.tap(projectView('Code'));
          await letPageSettle(tester);

          await openReviewed(tester);

          expect(
            [workListed(tester), dotsOn('Design pages')],
            [
              [
                'REVIEWED 1',
                'Design pages / merged · answered your note / rocket-sled · picker',
              ],
              1,
            ],
          );
        },
      );

      testWidgets('when it shows, '
          "then kestrel's Code counts the PR's review, which waits on you.", (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);

        expect(
          find
              .descendant(
                of: projectView('Code'),
                matching: find.byType(CountPill),
              )
              .evaluate()
              .map((pill) => (pill.widget as CountPill).count)
              .toList(),
          [1],
        );
      });
    },
  );
}
