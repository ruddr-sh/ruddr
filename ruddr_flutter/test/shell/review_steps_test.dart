import 'dart:async';

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/review_arrival.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard, PageBar;
import 'package:ruddr_flutter/src/shell/review_conversation.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart' show PullOpening;
import 'package:ruddr_flutter/src/shell/review_post.dart' show PostReviewSheet;
import 'package:ruddr_flutter/src/shell/review_steps.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/glide_list.dart' show GlideList;
import 'package:ruddr_flutter/src/widgets/share_bar.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart';

import '../support/app.dart' show FakeFrame, closeSidePanel, deliver, mouseIn;
import '../support/check_logs.dart' show CheckLogs, checkLog;
import '../support/motion.dart' show midMotion, motionLimit, moving, opacityOf;
import '../support/pages.dart' show openPageIn;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart';
import '../support/pull_checks.dart' show MadeChecks, checkLine;
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/review_steps.dart';
import '../support/reviews.dart'
    show openWhole, reviewCode, reviewList, startWithReview;
import '../support/sent_notes.dart' show restOn;
import '../support/system.dart' show setReducedMotion;

// A PR shows what it has at once, and says how far the rest is (the owner,
// 2026-12-28: "we need a better status when reading the review", "as lazy as
// possible so we can see something when available"; github.md, *It shows each
// part as it comes*, *Its steps stand in its list*; design page 138; A662):
// beside its list in a wide window, and over its conversation in a narrow one.

/// A window that holds a review's list beside its conversation, in a panel
/// as wide as [_beside]'s.
const _wide = Size(1920, 1000);

/// The panel as design page 138 draws it in that window.
FakeFrame _beside() =>
    FakeFrame(sideWidths: const SideWidths(panel: besidePanel));

/// The same panel, its review's list at its least.
FakeFrame _besideAtLeast() => FakeFrame(
  sideWidths: const SideWidths(
    panel: besidePanel,
    reviewList: SideWidths.railLeast,
  ),
);

/// harbor_cli, which couldn't be prepared, and why.
const _ropeMissing = {'packages/harbor_cli': 'No version of rope fits.'};

/// Where each file's row in the list stands.
Map<String, Rect> _fileRows(WidgetTester tester) => {
  for (final (at, row) in find.byType(ReviewFileRow).evaluate().indexed)
    '$at': tester.getRect(find.byElementPredicate((each) => each == row)),
};

/// The desktop drawing's width, whose panel folds the list away, too low for
/// the whole of its conversation.
const _low = Size(1280, 600);

/// Note, in the review's bar: by its word, or its tip where it has no room.
Finder get _note => inOpened(
  find.byWidgetPredicate(
    (widget) => switch (widget) {
      Text(data: 'Note') || Tip(tip: 'Note') => true,
      _ => false,
    },
  ),
).first;

/// How much of the whole its bar says is done.
double _whole(WidgetTester tester) => tester
    .widget<ShareBar>(
      find.descendant(of: reviewSteps, matching: find.byType(ShareBar)).first,
    )
    .share!;

/// Turns the wheel over the conversation, [by] down.
Future<void> _wheel(WidgetTester tester, {required double by}) async {
  tester.binding.handlePointerEvent(
    PointerScrollEvent(
      position: tester.getCenter(find.byType(ReviewConversation)),
      scrollDelta: Offset(0, by),
    ),
  );
  await waitOutMotion(tester);
}

void main() {
  group(
    "Given harbor's PRs in a window that holds a review's list beside its conversation,",
    () {
      testWidgets(
        "when PR #5602's row is clicked, its server yet to say which page it's on, "
        'then the review stands already, with its title, its checks as the row has them, and its steps (A662).',
        (tester) async {
          final review = ComingReview();
          review.backend.pullOpensAfter = Completer<void>().future;
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );

          await openComing(tester);

          expect(
            (
              title: inOpened(
                find.text(HarborAsk.pull.title),
              ).evaluate().length,
              keys: openedKeys(tester).join(' / '),
            ),
            (title: 1, keys: 'Files / Threads / Commits / Checks ✓'),
          );
          expect(stepsSay(tester), [
            'Conversation and checks, going',
            'Code, going',
            'Files, to come',
            'Packages, to come',
          ]);
        },
      );

      testWidgets(
        "when PR #5602's row is clicked, and Files before its server says which page it's on, "
        'then its list goes to Files, its steps alone in it (review-list/p1 A).',
        (tester) async {
          final review = ComingReview();
          review.backend.pullOpensAfter = Completer<void>().future;
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);

          await pressOpenedKey(tester, 'Files');

          expect(openedList(tester), (
            key: 'Files',
            conversation: false,
            steps: true,
            find: false,
          ));
        },
      );

      testWidgets(
        "when PR #5602's row is clicked, and Commits before its server says which page it's on, "
        'then its list goes to Commits, its steps alone in it (review-list/p1 A).',
        (tester) async {
          final review = ComingReview();
          review.backend.pullOpensAfter = Completer<void>().future;
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);

          await pressOpenedKey(tester, 'Commits');

          expect(openedList(tester), (
            key: 'Commits',
            conversation: false,
            steps: true,
            find: false,
          ));
        },
      );

      testWidgets(
        "when PR #5602's row is clicked, and Checks before its server says which page it's on, "
        'then its list goes to its 480 checks, Find a check over them (review-list/p1 A).',
        (tester) async {
          final review = ComingReview();
          review.backend.pullOpensAfter = Completer<void>().future;
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);

          await pressOpenedKey(tester, 'Checks');

          expect(openedList(tester), (
            key: 'Checks',
            conversation: false,
            steps: false,
            find: true,
          ));
        },
      );

      testWidgets(
        "when PR #5602's row is clicked, and Files before its server says which page it's on, which it then does, "
        'then its list is on Files still, its steps where they stood (review-list/p1 A).',
        (tester) async {
          final review = ComingReview();
          final page = Completer<void>();
          review.backend.pullOpensAfter = page.future;
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          await pressOpenedKey(tester, 'Files');
          final stood = tester.getTopLeft(reviewSteps);

          page.complete();
          await letCome(tester);

          expect(find.byType(PullOpening), findsNothing);
          expect(openedList(tester), (
            key: 'Files',
            conversation: false,
            steps: true,
            find: false,
          ));
          expect(tester.getTopLeft(reviewSteps), stood);
        },
      );

      testWidgets(
        "when PR #5602's row is clicked, and Files before its server says which page it's on, "
        'then midway its steps are fading in under it.',
        (tester) async {
          final review = ComingReview();
          review.backend.pullOpensAfter = Completer<void>().future;
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);

          await tester.tap(openedKey('Files'));
          await tester.pump();
          await tester.pump(midMotion);

          expect(opacityOf(tester, reviewSteps), inExclusiveRange(0, 1));
        },
      );

      testWidgets(
        "when PR #5602's row is clicked, its server yet to say which page it's on, "
        "then the panel's head says it comes from harbor's PRs already (A662).",
        (tester) async {
          final review = ComingReview();
          review.backend.pullOpensAfter = Completer<void>().future;
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );

          await openComing(tester);

          expect(find.text('harbor · PRs').hitTestable(), findsOneWidget);
        },
      );

      testWidgets(
        "when PR #5602's row is clicked, and its server then says which page it's on, "
        'then its title is as wide as it was, Ask an agent and Note in their places from the click (A662).',
        (tester) async {
          final review = ComingReview();
          final page = Completer<void>();
          review.backend.pullOpensAfter = page.future;
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          double titled() => tester
              .getSize(
                find.descendant(
                  of: find.byType(PageBar),
                  matching: find.text(HarborAsk.pull.title),
                ),
              )
              .width;
          final atClick = (
            title: titled(),
            note: tester.getRect(_note),
            opening: find.byType(PullOpening).evaluate().length,
          );

          page.complete();
          await letCome(tester);

          expect(atClick.opening, 1, reason: 'its page was not known');
          expect(find.byType(PullOpening), findsNothing);
          expect(
            (title: titled(), note: tester.getRect(_note)),
            (title: atClick.title, note: atClick.note),
          );
        },
      );

      testWidgets(
        "when PR #5602's row is clicked, and Note is clicked before its server says which page it's on, "
        'then no box opens (A662).',
        (tester) async {
          final review = ComingReview();
          review.backend.pullOpensAfter = Completer<void>().future;
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);

          await tester.tap(_note);
          await waitOutMotion(tester);

          expect(find.text('Add note'), findsNothing);
        },
      );

      testWidgets(
        'when its conversation comes while its code is fetched, a comment of yours on its lines drafted before, '
        'then your review stands at its foot, Post review taking no click yet (A662).',
        (tester) async {
          final review = ComingReview(
            backend: HarborAsk.backend(
              review: HarborAsk.review.withChecks(ComingReview.checks),
              thread: [ReviewPage.note, PullReview.lineDrafted],
            ),
          );
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);

          review
            ..tells(coming: fetched(1240))
            ..talks();
          await waitOutMotion(tester);

          final post = tester.widget<Button>(
            find.descendant(
              of: find.byType(YourReviewCard),
              matching: find.widgetWithText(Button, PostReviewSheet.title),
            ),
          );
          expect(post.onPressed, isNull);
        },
      );

      testWidgets(
        "when PR #5602's row is clicked, and GitHub gives its conversation and its checks while git fetches its code, "
        'then its conversation is read already, and its steps say so (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);

          review
            ..tells(coming: const ReviewComing(ReviewComingStep.fetch))
            ..talks();
          await waitOutMotion(tester);

          expect(
            find.byType(ReviewTalkItem).hitTestable().evaluate(),
            isNotEmpty,
          );
          expect(stepsSay(tester), [
            'Conversation and checks, done',
            'Code, going',
            'Files, to come',
            'Packages, to come',
          ]);
        },
      );

      testWidgets(
        'when git has counted 200 of 2,918 objects of its code, and 1,240 three seconds on, '
        "then Code says its count, and about how long is left at that pace (A662).",
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);

          review.tells(coming: fetched(200));
          await deliver(tester);
          await tester.pump(const Duration(seconds: 3));
          review.tells(coming: fetched(1240));
          await deliver(tester);

          expect(
            stepsSay(tester)[1],
            'Code, going, 1,240 of 2,918 objects, about 5 s left',
          );
        },
      );

      testWidgets(
        'when git has counted 200 of 2,918 objects of its code, and 280 three seconds on, '
        'then Code says its count alone, its pace not known yet (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);

          review.tells(coming: fetched(200));
          await deliver(tester);
          await tester.pump(const Duration(seconds: 3));
          review.tells(coming: fetched(280));
          await deliver(tester);

          expect(stepsSay(tester)[1], 'Code, going, 280 of 2,918 objects');
        },
      );

      testWidgets(
        'when Note is clicked while its code comes, and words are typed and added, '
        "then they're your note on the review (A662).",
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..tells(coming: fetched(1240))
            ..talks();
          await waitOutMotion(tester);

          await tester.tap(_note);
          await waitOutMotion(tester);
          await tester.enterText(
            find.descendant(
              // The note's, in the talk; the box at its foot is another.
              of: find.descendant(
                of: find.byType(ReviewConversation),
                matching: find.byType(GlideList),
              ),
              matching: find.byType(EditableText),
            ),
            'Which reader still skips the header?',
          );
          await tester.pump();
          await tester.tap(find.text('Add note'));
          await waitOutMotion(tester);

          expect(review.backend.pageNotes.map((each) => each.$2.words), [
            'Which reader still skips the header?',
          ]);
        },
      );

      testWidgets(
        'when a push while its code comes has git fetch it anew, '
        "then the whole's bar stays where it was, and its conversation stands (A662).",
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..tells(coming: const ReviewComing(ReviewComingStep.files))
            ..talks();
          await waitOutMotion(tester);
          final before = _whole(tester);

          review.tells(coming: fetched(200));
          await waitOutMotion(tester);

          expect(
            (
              code: stepsSay(tester)[1],
              back: _whole(tester) < before,
              talk: find
                  .byType(ReviewTalkItem)
                  .hitTestable()
                  .evaluate()
                  .isEmpty,
            ),
            (
              code: 'Code, going, 200 of 2,918 objects',
              back: false,
              talk: false,
            ),
          );
        },
      );

      testWidgets('and the system asking for less motion, '
          'when its code comes, '
          'then nothing moves (A662).', (tester) async {
        setReducedMotion(tester);
        final review = ComingReview();
        await startOnHarbor(
          tester,
          review.backend,
          window: _wide,
          frame: _beside(),
        );
        await openComing(tester);

        review.tells(coming: fetched(1240));
        await waitOutMotion(tester);

        expect(
          (steps: stepsStand(tester), moves: moving(tester)),
          (steps: true, moves: false),
        );
      });

      testWidgets(
        'when its files come with three of its seven packages prepared, and then the rest are, '
        "then the line at its list's foot that said so has gone (A662).",
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..tells(coming: packagesAt(3))
            ..comes();
          await letCome(tester);
          final said = packagesSay(tester);

          review.tells(
            coming: const ReviewComing(
              ReviewComingStep.ready,
              prepared: 7,
              packages: 7,
            ),
          );
          await waitOutMotion(tester);

          expect(
            (while3: said, after7: packagesSay(tester)),
            (while3: 'Packages, 3 of 7', after7: null),
          );
        },
      );

      testWidgets(
        "when its files are in, and one of its packages couldn't be prepared, "
        "then the line at its list's foot says that code navigation is partial (L768).",
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review.comes();
          await letCome(tester);

          review.tells(
            coming: const ReviewComing(
              ReviewComingStep.ready,
              prepared: 7,
              packages: 7,
              failed: ['packages/harbor_cli'],
            ),
          );
          await waitOutMotion(tester);

          expect(packagesSay(tester), 'Code navigation is partial');
        },
      );

      testWidgets(
        "when its files are in, one of its packages couldn't be prepared, and the pointer rests on its line, "
        'then its tip says which names open, and why (L768).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(
              coming: packagesFailed({
                'packages/harbor_cli':
                    "harbor_cli depends on rope 4.2.0, which doesn't match any versions on this PC.",
              }),
            );
          await waitOutMotion(tester);

          await restOn(tester, find.text('Code navigation is partial'));

          expect(tipSays(tester), [
            "Names of the same package open. Those of other packages don't.",
            "harbor_cli depends on rope 4.2.0, which doesn't match any versions on this PC.",
          ]);
        },
      );

      testWidgets(
        "when its files are in, its list stands at its least and one of its packages couldn't be prepared, "
        "then the line at the list's foot reads whole, and Try again after it (L768).",
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _besideAtLeast(),
          );
          await openComing(tester);

          review
            ..comes()
            ..tells(coming: packagesFailed(_ropeMissing));
          await waitOutMotion(tester);

          expect(packagesSay(tester), 'Code navigation is partial');
          expect(packagesCut(tester), isEmpty);
        },
      );

      testWidgets(
        "when its files are in, its packages are on their way, and they end with one that couldn't be prepared, "
        'then a screen reader is told that code navigation is partial (L768).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(coming: packagesAt(3));
          await after(tester, const Duration(seconds: 1));

          review.tells(coming: packagesFailed(_ropeMissing));
          await letCome(tester);

          expect(
            stepsSaid(tester),
            'Packages done. Code navigation is partial',
          );
        },
      );

      testWidgets(
        "when its files are in, its one package couldn't be prepared, and the pointer rests on its line, "
        'then its tip says which names open, and why alone (L768).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(
              coming: const ReviewComing(
                ReviewComingStep.ready,
                prepared: 1,
                packages: 1,
                failed: [''],
                whyFailed: {'': 'No version of rope fits.'},
              ),
            );
          await waitOutMotion(tester);

          await restOn(tester, find.text('Code navigation is partial'));

          expect(tipSays(tester), [
            "Names of the same package open. Those of other packages don't.",
            'No version of rope fits.',
          ]);
        },
      );

      testWidgets(
        "when its files are in, seven of its packages couldn't be prepared, and the pointer rests on their line, "
        'then its tip says which names open, why of five, a line each, and that there are two more (L768).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(
              coming: packagesFailed({
                'packages/anchor': 'It took longer than 2 minutes.',
                'packages/bow':
                    'bow asks for Dart ^9.0.0, and Ruddr uses 3.12.2.',
                'packages/cleat': 'No version of rope fits.',
                'packages/dock': 'No version of rope fits.',
                'packages/eddy': 'No version of rope fits.',
                'packages/fender': 'No version of rope fits.',
                'packages/gale': 'No version of rope fits.',
              }),
            );
          await waitOutMotion(tester);

          await restOn(tester, find.text('Code navigation is partial'));

          expect(tipSays(tester), [
            "Names of the same package open. Those of other packages don't.",
            'anchor: It took longer than 2 minutes.',
            'bow: bow asks for Dart ^9.0.0, and Ruddr uses 3.12.2.',
            'cleat: No version of rope fits.',
            'dock: No version of rope fits.',
            'eddy: No version of rope fits.',
            'and 2 more',
          ]);
        },
      );

      testWidgets(
        "when its files are in, one of its packages couldn't be prepared, and Try again is clicked, "
        'then its server is asked once, and the line stays until it answers (L725).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(coming: packagesFailed(_ropeMissing));
          await waitOutMotion(tester);

          await tester.tap(packagesAgain);
          await waitOutMotion(tester);

          expect(review.backend.packagesAskedAgain, [HarborAsk.page]);
          expect(packagesSay(tester), 'Code navigation is partial');
        },
      );

      testWidgets(
        'when one of its packages is prepared again after Try again, '
        'then the line counts it at once, in its place, and the files stay where they were (L725).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          await pressOpenedKey(tester, 'Files');
          review
            ..comes()
            ..tells(coming: packagesFailed(_ropeMissing));
          await waitOutMotion(tester);
          final files = _fileRows(tester);
          final line = tester.getRect(find.byType(ReviewPackagesLine));
          await tester.tap(packagesAgain);

          review.tells(coming: packagesAt(6));
          await deliver(tester);

          expect(
            (
              said: find.text('Packages, 6 of 7').evaluate().length,
              line: tester.getRect(find.byType(ReviewPackagesLine)),
            ),
            (said: 1, line: line),
          );
          expect(_fileRows(tester), files);
          await waitOutMotion(tester);
        },
      );

      testWidgets(
        "when one of its packages couldn't be prepared, and passes after Try again, "
        'then its line has gone (L725).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(coming: packagesFailed(_ropeMissing));
          await waitOutMotion(tester);
          await tester.tap(packagesAgain);
          review.tells(coming: packagesAt(6));
          await waitOutMotion(tester);

          review.tells(coming: packagesFailed({}));
          await deliver(tester);
          await waitOutMotion(tester);

          expect(packagesSay(tester), isNull);
        },
      );

      testWidgets(
        "when one of its packages couldn't be prepared, and fails again after Try again, "
        'then its line says so, with Try again (L725).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(coming: packagesFailed(_ropeMissing));
          await waitOutMotion(tester);
          await tester.tap(packagesAgain);
          review.tells(coming: packagesAt(6));
          await waitOutMotion(tester);

          review.tells(coming: packagesFailed(_ropeMissing));
          await deliver(tester);
          await waitOutMotion(tester);

          expect(
            (
              says: packagesSay(tester),
              again: packagesAgain.hitTestable().evaluate().length,
            ),
            (says: 'Code navigation is partial', again: 1),
          );
        },
      );

      testWidgets(
        "when an older server names one of its packages that couldn't be prepared, and the pointer rests on its line, "
        'then its tip says which names open, with no Try again (L768).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(
              coming: const ReviewComing(
                ReviewComingStep.ready,
                prepared: 7,
                packages: 7,
                failed: ['packages/harbor_cli'],
              ),
            );
          await waitOutMotion(tester);

          await restOn(tester, find.text('Code navigation is partial'));

          expect(tipSays(tester), [
            "Names of the same package open. Those of other packages don't.",
          ]);
          expect(packagesAgain, findsNothing);
        },
      );

      testWidgets(
        "when its files are in, their folder couldn't be made, and the pointer rests on its line, "
        'then its tip says why (S933).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(
              coming: folderFailed("There's no room left for it on this PC."),
            );
          await waitOutMotion(tester);

          await restOn(tester, find.text("Its folder couldn't be made"));

          expect(tipSays(tester), ["There's no room left for it on this PC."]);
        },
      );

      testWidgets(
        "when its files are in, their folder couldn't be made, and Try again is clicked, "
        'then its server is asked once, and the line stays until it answers (S933).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(
              coming: folderFailed("There's no room left for it on this PC."),
            );
          await waitOutMotion(tester);

          await tester.tap(packagesAgain);
          await waitOutMotion(tester);

          expect(review.backend.packagesAskedAgain, [HarborAsk.page]);
          expect(packagesSay(tester), "Its folder couldn't be made");
        },
      );

      testWidgets(
        'when their folder is made again after Try again, '
        'then the line goes on at once, in its place, and the files stay where they were (S933).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          await pressOpenedKey(tester, 'Files');
          review
            ..comes()
            ..tells(
              coming: folderFailed("There's no room left for it on this PC."),
            );
          await waitOutMotion(tester);
          final files = _fileRows(tester);
          final line = tester.getRect(find.byType(ReviewPackagesLine));
          await tester.tap(packagesAgain);

          review.tells(coming: const ReviewComing(ReviewComingStep.packages));
          await deliver(tester);

          expect(
            (
              goes: find
                  .descendant(
                    of: find.byType(ReviewPackagesLine),
                    matching: find.text('Packages'),
                  )
                  .evaluate()
                  .length,
              line: tester.getRect(find.byType(ReviewPackagesLine)),
            ),
            (goes: 1, line: line),
          );
          expect(_fileRows(tester), files);
          await waitOutMotion(tester);
        },
      );

      testWidgets(
        "when their folder couldn't be made, and it is after Try again, with its packages, "
        'then its line has gone (S933).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(
              coming: folderFailed("There's no room left for it on this PC."),
            );
          await waitOutMotion(tester);
          await tester.tap(packagesAgain);
          review.tells(coming: packagesAt(6));
          await waitOutMotion(tester);

          review.tells(coming: packagesFailed({}));
          await deliver(tester);
          await waitOutMotion(tester);

          expect(packagesSay(tester), isNull);
        },
      );

      testWidgets(
        'when its files come and its packages wait for your word, '
        "then the line at its list's foot says that code navigation is off, with Turn on.",
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);

          review
            ..comes()
            ..tells(coming: packagesWait);
          await waitOutMotion(tester);

          expect(
            (
              says: packagesSay(tester),
              turnOn: packagesTurnOn.hitTestable().evaluate().length,
            ),
            (says: 'Code navigation is off', turnOn: 1),
          );
        },
      );

      testWidgets(
        'when its list stands at its least and its packages wait for your word, '
        "then the line at the list's foot reads whole, and Turn on after it (L768).",
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _besideAtLeast(),
          );
          await openComing(tester);

          review
            ..comes()
            ..tells(coming: packagesWait);
          await waitOutMotion(tester);

          expect(packagesSay(tester), 'Code navigation is off');
          expect(packagesCut(tester), isEmpty);
        },
      );

      testWidgets(
        'when its packages wait for your word, and the pointer rests on their line, '
        'then its tip says what turning it on gives, and what it runs.',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(coming: packagesWait);
          await waitOutMotion(tester);

          await restOn(tester, find.text('Code navigation is off'));

          expect(tipSays(tester), [
            "Turn it on to see a name's card and open its definition. It needs this pull request's packages, and getting them can run its code on your PC.",
          ]);
        },
      );

      testWidgets(
        'when its packages wait for your word, and Turn on is clicked, '
        'then its server is told once, and the line stays until it answers.',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(coming: packagesWait);
          await waitOutMotion(tester);

          await tester.tap(packagesTurnOn);
          await waitOutMotion(tester);

          expect(review.backend.packagesPrepared, [HarborAsk.page]);
          expect(packagesSay(tester), 'Code navigation is off');
        },
      );

      testWidgets(
        'when its server prepares the packages that waited for your word, '
        'then their line counts them in the next frame, where it stood.',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(coming: packagesWait);
          await waitOutMotion(tester);
          final stood = tester.getRect(find.byType(ReviewPackagesLine));

          review.tells(coming: packagesAt(1));
          await deliver(tester);
          final line = tester.getRect(find.byType(ReviewPackagesLine));
          await waitOutMotion(tester);

          expect(
            (says: packagesSay(tester), line: line),
            (says: 'Packages, 1 of 7', line: stood),
          );
        },
      );

      testWidgets(
        'when its packages were prepared, and it waits for your word again, as its author left your collaborators, '
        "then the line at its list's foot says so again.",
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..comes()
            ..tells(
              coming: const ReviewComing(
                ReviewComingStep.ready,
                prepared: 7,
                packages: 7,
              ),
            );
          await waitOutMotion(tester);
          final prepared = packagesSay(tester);

          review.tells(coming: packagesWait);
          await waitOutMotion(tester);

          expect(
            (prepared: prepared, since: packagesSay(tester)),
            (prepared: null, since: 'Code navigation is off'),
          );
        },
      );

      testWidgets('when its files come and its packages wait for your word, '
          'then a screen reader is told so.', (tester) async {
        final review = ComingReview();
        await startOnHarbor(
          tester,
          review.backend,
          window: _wide,
          frame: _beside(),
        );
        await openComing(tester);

        review
          ..comes()
          ..tells(coming: packagesWait);
        await waitOutMotion(tester);

        expect(stepsSaid(tester), endsWith('Code navigation is off'));
      });

      testWidgets(
        'when its files are in, and then its packages come to wait for your word, '
        'then a screen reader is told so after its files (A744).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..talks()
            ..tells(coming: const ReviewComing(ReviewComingStep.files));
          await after(tester, const Duration(seconds: 1));

          review.comes();
          await letCome(tester);
          final files = stepsSaid(tester);
          review.tells(coming: packagesWait);
          await letCome(tester);

          expect(
            (files, stepsSaid(tester)),
            ('Files done', 'Code navigation is off'),
          );
        },
      );

      testWidgets(
        'when its packages come to wait for your word, and then its files are in, '
        'then a screen reader is told so with its files, and not before (A744).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..talks()
            ..tells(coming: fetched(200));
          await after(tester, const Duration(seconds: 1));

          review.tells(coming: packagesWait);
          await after(tester, const Duration(seconds: 1));
          final waits = stepsSaid(tester);
          review.comes();
          await letCome(tester);

          expect(
            (waits, stepsSaid(tester)),
            ('Code done', 'Files done. Code navigation is off'),
          );
        },
      );

      testWidgets(
        'when its files are in, its packages waiting for your word, and a push brings an eighth package, '
        'then a screen reader is not told so again (A744).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..talks()
            ..tells(coming: packagesWait);
          await after(tester, const Duration(seconds: 1));
          review.comes();
          await letCome(tester);
          final told = stepsSaid(tester);

          review.tells(
            coming: const ReviewComing(
              ReviewComingStep.ready,
              packages: 8,
              waitsFor: 'pallas-o',
            ),
          );
          await letCome(tester);

          expect(
            (told, stepsSaid(tester)),
            (
              'Files done. Code navigation is off',
              'Files done. Code navigation is off',
            ),
          );
        },
      );

      testWidgets(
        'when its files are in, and a push has its server prepare its packages again, '
        'then its files stay, with that line alone (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          await pressOpenedKey(tester, 'Files');
          review
            ..tells(coming: const ReviewComing(ReviewComingStep.ready))
            ..comes();
          await letCome(tester);

          review.tells(coming: packagesAt(0));
          await waitOutMotion(tester);

          expect(
            (
              files: find
                  .byType(ReviewFileRow)
                  .hitTestable()
                  .evaluate()
                  .isNotEmpty,
              steps: reviewSteps.evaluate().length,
              line: packagesSay(tester),
            ),
            (files: true, steps: 0, line: 'Packages, 0 of 7'),
          );
        },
      );

      testWidgets(
        "when its server can't bring its code in after its conversation came, "
        'then Code says why, with Try again, and the conversation stays (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..tells(coming: fetched(1240))
            ..talks();
          await waitOutMotion(tester);

          review.fails(
            const Refused("GitHub didn't send its code.", passes: true),
          );
          await waitOutMotion(tester);

          expect(
            (
              code: stepsSay(tester)[1],
              why: find.text("GitHub didn't send its code.").evaluate().length,
              again: find.text('Try again').hitTestable().evaluate().length,
              talk: find
                  .byType(ReviewTalkItem)
                  .hitTestable()
                  .evaluate()
                  .isEmpty,
            ),
            (code: 'Code, failed', why: 1, again: 1, talk: false),
          );
        },
      );

      testWidgets(
        "when its server can't bring its code in, and Try again is clicked, "
        'then Code goes again, and the conversation stays done (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..tells(coming: fetched(1240))
            ..talks();
          await waitOutMotion(tester);
          review.fails(
            const Refused("GitHub didn't send its code.", passes: true),
          );
          await waitOutMotion(tester);

          await tester.tap(find.text('Try again'));
          await waitOutMotion(tester);

          expect(stepsSay(tester).take(2), [
            'Conversation and checks, done',
            startsWith('Code, going'),
          ]);
        },
      );

      testWidgets(
        "when its server can't bring its code in, Try again is clicked, and its files come, "
        'then they stand in the list (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          await pressOpenedKey(tester, 'Files');
          review
            ..tells(coming: fetched(1240))
            ..talks();
          await waitOutMotion(tester);
          review.fails(
            const Refused("GitHub didn't send its code.", passes: true),
          );
          await waitOutMotion(tester);

          await tester.tap(find.text('Try again'));
          await waitOutMotion(tester);
          review.comes();
          await letCome(tester);

          expect(
            find.byType(ReviewFileRow).hitTestable().evaluate(),
            isNotEmpty,
          );
        },
      );

      testWidgets(
        "when its server can't bring its code in, and Try again is clicked, "
        'then its steps stay in sight all along (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..tells(coming: fetched(1240))
            ..talks();
          await waitOutMotion(tester);
          review.fails(
            const Refused("GitHub didn't send its code.", passes: true),
          );
          await waitOutMotion(tester);

          await tester.tap(find.text('Try again'));
          final seen = <double>[];
          for (
            var passed = Duration.zero;
            passed < reviewStepsAfter + motionLimit;
            passed += midMotion
          ) {
            await tester.pump(midMotion);
            seen.add(stepsSeen(tester));
          }

          expect(seen, everyElement(1));
        },
      );

      testWidgets(
        'when your note on it is opened in its conversation while its code comes, a check of its is clicked, and its files come, '
        "then the check's log stays on show (A662).",
        (tester) async {
          final checks = MadeChecks.of([CheckLogs.failed]);
          final review = ComingReview(
            backend:
                HarborAsk.backend(
                  thread: [ReviewPage.itselfNote],
                  review: HarborAsk.review.withChecks(checks),
                )..setCheck(
                  CheckLogs.readOf(CheckLogs.failed),
                  lines: CheckLogs.lines,
                ),
          );
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review.tells(
            coming: fetched(1240),
            github: HarborAsk.review.github,
            checks: checks,
          );
          await waitOutMotion(tester);

          await openWhole(
            tester,
            find.descendant(
              of: find.byType(ReviewConversation),
              matching: find.byType(NoteCard),
            ),
          );
          await pressOpenedKey(tester, 'Checks');
          await tester.tap(checkLine(CheckLogs.failed.name));
          await waitOutMotion(tester);
          review.comes();
          await letCome(tester);

          expect(
            (
              log: checkLog.evaluate().length,
              conversation: find.byType(ReviewConversation).evaluate().length,
            ),
            (log: 1, conversation: 0),
          );
        },
      );

      testWidgets(
        'when its server goes out of reach while its code comes, and three seconds pass, '
        'then its steps stand still, Code waiting for the server, with nothing to try again (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..tells(coming: fetched(1240))
            ..talks();
          await waitOutMotion(tester);

          await loseReach(tester, review);
          final lost = stepsRead(tester);
          await after(tester, const Duration(seconds: 3));

          expect(stepsRead(tester), lost);
          expect(
            (
              code: stepsSay(tester)[1],
              turns: stepsTurn(tester),
              again: find.text('Try again').evaluate().length,
            ),
            (
              code: 'Code, going, Waiting for the server',
              turns: false,
              again: 0,
            ),
          );
        },
      );

      testWidgets(
        'when its server goes out of reach while its code comes, and answers again a minute later, '
        'then Code goes on, its time without that minute (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review
            ..tells(coming: fetched(1240))
            ..talks();
          await waitOutMotion(tester);

          await loseReach(tester, review);
          await after(tester, const Duration(minutes: 1));
          await regainReach(tester, review);

          expect(
            (
              code: stepsSay(tester)[1],
              turns: stepsTurn(tester),
              minutes: stepsRead(tester).any((each) => each.contains('min')),
            ),
            (
              code: 'Code, going, 1,240 of 2,918 objects',
              turns: true,
              minutes: false,
            ),
          );
        },
      );

      testWidgets(
        "when its server can't bring its code in while it's out of reach, answers again, and its files come, "
        'then they stand in the list, with no press of yours (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          await pressOpenedKey(tester, 'Files');
          review
            ..tells(coming: fetched(1240))
            ..talks();
          await waitOutMotion(tester);

          await loseReach(tester, review);
          review.fails(
            const Refused("GitHub didn't send its code.", passes: true),
          );
          await waitOutMotion(tester);
          await regainReach(tester, review);
          review.comes();
          await letCome(tester);

          expect(
            find.byType(ReviewFileRow).hitTestable().evaluate(),
            isNotEmpty,
          );
        },
      );

      testWidgets('when its files come sooner than its steps show, '
          'then none of its steps was ever in sight (A662).', (tester) async {
        final review = ComingReview();
        await startOnHarbor(
          tester,
          review.backend,
          window: _wide,
          frame: _beside(),
        );
        await tester.tap(faceIn(prRow(5602)));
        await tester.pump();
        await tester.pump(reviewStepsAfter ~/ 2);
        final stood = stepsStand(tester);

        review.comes();
        await letCome(tester);

        expect(
          (stood: stood, steps: reviewSteps.evaluate().length),
          (stood: false, steps: 0),
        );
      });

      testWidgets(
        "when its conversation comes after a second, and then its files, "
        'then a screen reader was told each step as it ended (A662).',
        (tester) async {
          final review = ComingReview();
          await startOnHarbor(
            tester,
            review.backend,
            window: _wide,
            frame: _beside(),
          );
          await openComing(tester);
          review.tells(coming: fetched(200));
          await after(tester, const Duration(seconds: 1));

          review.talks();
          await deliver(tester);
          final talked = stepsSaid(tester);
          review.tells(coming: const ReviewComing(ReviewComingStep.files));
          await after(tester, const Duration(seconds: 1));
          final coded = stepsSaid(tester);
          review.comes();
          await letCome(tester);

          expect(
            (talked, coded, stepsSaid(tester)),
            ('Conversation and checks done', 'Code done', 'Files done'),
          );
        },
      );
    },
  );

  group("Given harbor's PRs in a window whose panel folds a review's list away,", () {
    testWidgets("when PR #5602's row is clicked, and its conversation comes, "
        'then its steps stand over the conversation, on its card (A662).', (
      tester,
    ) async {
      final review = ComingReview();
      await startOnHarbor(tester, review.backend);
      await openComing(tester);

      review
        ..tells(coming: fetched(1240))
        ..talks();
      await waitOutMotion(tester);

      expect(
        (
          over:
              tester.getBottomLeft(reviewSteps).dy <=
              tester.getTopLeft(find.byType(ReviewTalkItem).first).dy,
          list: find.byType(ReviewList).hitTestable().evaluate().length,
        ),
        (over: true, list: 0),
      );
    });

    testWidgets(
      "when its conversation is in, and git first counts its code's objects, "
      'then its card shows whole as the count opens in it (A662).',
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend);
        await openComing(tester);
        review.talks();
        await waitOutMotion(tester);
        final before = tester.getSize(reviewSteps).height;

        review.tells(coming: fetched(200));
        final cut = <double>[];
        for (
          var passed = Duration.zero;
          passed < motionLimit;
          passed += midMotion
        ) {
          await tester.pump(midMotion);
          cut.add(
            tester.getBottomLeft(reviewSteps).dy -
                tester.getBottomLeft(find.byType(ReviewOverTalk)).dy,
          );
        }

        expect(
          tester.getSize(reviewSteps).height,
          greaterThan(before),
          reason: 'the count opened',
        );
        expect(cut, everyElement(lessThanOrEqualTo(0)));
      },
    );

    testWidgets(
      'when its conversation is scrolled a little while its code comes, its card in sight still, and its files come, '
      'then what you read stays where it stood on screen (A662).',
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend, window: _low);
        await openComing(tester);
        review
          ..tells(coming: fetched(1240))
          ..talks();
        await waitOutMotion(tester);
        await _wheel(tester, by: tester.getSize(reviewSteps).height * .9);
        final card = tester.getBottomLeft(reviewSteps).dy;
        final head = tester.getTopLeft(find.byType(ReviewConversation)).dy;
        final read = find.byType(ReviewTalkItem).first;
        final before = tester.getTopLeft(read).dy;

        review.comes();
        await letCome(tester);

        expect(card, greaterThan(head), reason: 'the card was in sight');
        expect(tester.getTopLeft(read).dy, moreOrLessEquals(before));
      },
    );

    testWidgets(
      'when its files come while the pointer rests on its card, '
      'then its steps stand until the pointer leaves, and fold then (A662).',
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend);
        await openComing(tester);
        review.talks();
        await waitOutMotion(tester);
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(reviewSteps));
        await waitOutMotion(tester);

        review.comes();
        await letCome(tester);
        final resting = stepsSay(tester);
        await mouse.moveTo(Offset.zero);
        await waitOutMotion(tester);

        expect(resting[2], 'Files, done');
        expect(
          (
            steps: reviewSteps.evaluate().length,
            line: find.byType(ReviewListDoor).hitTestable().evaluate().length,
          ),
          (steps: 0, line: 1),
        );
      },
    );

    testWidgets(
      "when its server can't bring its code in after its conversation came, "
      'then its card says why, with Try again, over the conversation (A662).',
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend);
        await openComing(tester);
        review
          ..tells(coming: fetched(1240))
          ..talks();
        await waitOutMotion(tester);

        review.fails(
          const Refused("GitHub didn't send its code.", passes: true),
        );
        await waitOutMotion(tester);

        expect(
          (
            code: stepsSay(tester)[1],
            why: find.text("GitHub didn't send its code.").evaluate().length,
            again: find.text('Try again').hitTestable().evaluate().length,
            talk: find.byType(ReviewTalkItem).evaluate().isEmpty,
          ),
          (code: 'Code, failed', why: 1, again: 1, talk: false),
        );
      },
    );

    testWidgets(
      "when its server can't bring its code in, Try again is clicked, and its files come, "
      'then the line that opens its list stands over the conversation (A662).',
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend);
        await openComing(tester);
        review
          ..tells(coming: fetched(1240))
          ..talks();
        await waitOutMotion(tester);
        review.fails(
          const Refused("GitHub didn't send its code.", passes: true),
        );
        await waitOutMotion(tester);

        await tester.tap(find.text('Try again'));
        await waitOutMotion(tester);
        review.comes();
        await letCome(tester);

        expect(
          find.byType(ReviewListDoor).hitTestable().evaluate(),
          hasLength(1),
        );
      },
    );

    testWidgets('when a push while its code comes has git fetch it anew, '
        'then its card counts it anew, the conversation under it (A662).', (
      tester,
    ) async {
      final review = ComingReview();
      await startOnHarbor(tester, review.backend);
      await openComing(tester);
      review
        ..tells(coming: const ReviewComing(ReviewComingStep.files))
        ..talks();
      await waitOutMotion(tester);

      review.tells(coming: fetched(200));
      await waitOutMotion(tester);

      expect(
        (
          code: stepsSay(tester)[1],
          talk: find.byType(ReviewTalkItem).evaluate().isEmpty,
        ),
        (code: 'Code, going, 200 of 2,918 objects', talk: false),
      );
    });

    testWidgets(
      "when its files are in, one of its packages couldn't be prepared, and its list is opened, "
      "then the line at the list's foot says so, with Try again (L725).",
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend);
        await openComing(tester);
        review
          ..comes()
          ..tells(coming: packagesFailed(_ropeMissing));
        await waitOutMotion(tester);

        await tester.tap(find.byType(ReviewListDoor));
        await waitOutMotion(tester);

        expect(
          (
            says: packagesSay(tester),
            again: packagesAgain.hitTestable().evaluate().length,
          ),
          (says: 'Code navigation is partial', again: 1),
        );
      },
    );

    testWidgets(
      "when its files are in, their folder couldn't be made, its list is opened, and the pointer rests on the line at the list's foot, "
      'then its tip says why (S933).',
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend);
        await openComing(tester);
        review
          ..comes()
          ..tells(
            coming: folderFailed("There's no room left for it on this PC."),
          );
        await waitOutMotion(tester);
        await tester.tap(find.byType(ReviewListDoor));
        await waitOutMotion(tester);

        await restOn(tester, find.text("Its folder couldn't be made"));

        expect(tipSays(tester), ["There's no room left for it on this PC."]);
      },
    );

    testWidgets(
      "when its files are in, their folder couldn't be made, its list is opened, and Try again is clicked, "
      'then its server is asked for it once (S933).',
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend);
        await openComing(tester);
        review
          ..comes()
          ..tells(
            coming: folderFailed("There's no room left for it on this PC."),
          );
        await waitOutMotion(tester);
        await tester.tap(find.byType(ReviewListDoor));
        await waitOutMotion(tester);

        await tester.tap(packagesAgain);
        await waitOutMotion(tester);

        expect(review.backend.packagesAskedAgain, [HarborAsk.page]);
      },
    );

    testWidgets(
      'when it was left on a file, and it opens again while its code comes, '
      "then its steps stand in the code's place (A662).",
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend);
        await openComing(tester);
        review.comes();
        await letCome(tester);
        await tester.tap(find.byType(ReviewListDoor));
        await waitOutMotion(tester);
        await pressOpenedKey(tester, 'Files');
        await tester.tap(find.byType(ReviewFileRow).first);
        await waitOutMotion(tester);
        await closeSidePanel(tester);

        review
          ..comesAgain()
          ..tells(coming: fetched(1240));
        await openComing(tester);

        expect(
          (
            steps: reviewSteps.hitTestable().evaluate().length,
            conversation: find.byType(ReviewConversation).evaluate().length,
            code: stepsSay(tester)[1],
          ),
          (
            steps: 1,
            conversation: 0,
            code: 'Code, going, 1,240 of 2,918 objects',
          ),
        );
      },
    );

    testWidgets(
      'when its files come, '
      'then its steps fold into one line, the changes left to review, over the conversation (A662).',
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend);
        await openComing(tester);
        review.talks();
        await waitOutMotion(tester);

        review.comes();
        await letCome(tester);

        expect(
          (
            steps: reviewSteps.evaluate().length,
            line: find
                .descendant(
                  of: find.byType(ReviewListDoor),
                  matching: find.textContaining('to review'),
                )
                .hitTestable()
                .evaluate()
                .length,
          ),
          (steps: 0, line: 1),
        );
      },
    );

    testWidgets(
      'when its files are in, and the line over the conversation is clicked, '
      'then its list stands in the panel (A662).',
      (tester) async {
        final review = ComingReview();
        await startOnHarbor(tester, review.backend);
        await openComing(tester);
        review
          ..talks()
          ..comes();
        await letCome(tester);

        await tester.tap(find.byType(ReviewListDoor));
        await waitOutMotion(tester);

        expect(reviewList.hitTestable(), findsOneWidget);
      },
    );
  });

  testWidgets("Given harbor's PRs on a server from before it told steps, "
      "when PR #5602's row is clicked, its files on their way, "
      "then the one line says it's read, with no steps (A662).", (
    tester,
  ) async {
    final review = ComingReview()..backend.tellsReviewSteps = false;
    await startOnHarbor(tester, review.backend, window: _wide);

    await openComing(tester);
    await after(tester, const Duration(seconds: 1));

    expect(
      (
        line: find.text('Reading the review…').evaluate().length,
        steps: reviewSteps.evaluate().length,
      ),
      (line: 1, steps: 0),
    );
  });

  testWidgets(
    "Given harbor's PRs on a server that hasn't said whether it tells steps, "
    "when PR #5602's row is clicked, and its review's stream tells none, "
    "then the one line takes the steps' place (A662).",
    (tester) async {
      final review = ComingReview()..backend.tellsReviewSteps = null;
      await startOnHarbor(tester, review.backend, window: _wide);

      await openComing(tester);
      await tester.pump(reviewStepsAfter ~/ 2);
      final first = stepsStand(tester);
      await after(tester, const Duration(seconds: 1));
      await waitOutMotion(tester);

      expect(
        (
          first: first,
          line: find.text('Reading the review…').evaluate().length,
          steps: reviewSteps.evaluate().length,
        ),
        (first: true, line: 1, steps: 0),
      );
    },
  );

  group("Given a chat's own review, on a server that tells steps,", () {
    testWidgets(
      'when it opens, its server at its files, '
      'then its steps stand in its list, its files and its packages alone (A662).',
      (tester) async {
        final review = ComingReview(
          backend: ReviewPage.backend(),
          page: ReviewPage.id,
        );
        await startWithReview(tester, review.backend);

        await openPageIn(tester, id: ReviewPage.id);
        review.tells(coming: const ReviewComing(ReviewComingStep.files));
        await waitOutMotion(tester);

        expect(
          find.descendant(of: find.byType(ReviewList), matching: reviewSteps),
          findsOneWidget,
        );
        expect(stepsSay(tester), ['Files, going', 'Packages, to come']);
      },
    );

    testWidgets('when it opens, its server at its files, and its files come, '
        "then they take the steps' place (A662).", (tester) async {
      final review = ComingReview(
        backend: ReviewPage.backend(),
        page: ReviewPage.id,
      );
      await startWithReview(tester, review.backend);
      await openPageIn(tester, id: ReviewPage.id);
      review.tells(coming: const ReviewComing(ReviewComingStep.files));
      await waitOutMotion(tester);
      final stood = stepsStand(tester);

      review.comes();
      await letCome(tester);
      await waitOutMotion(tester);

      expect(
        (
          stood: stood,
          steps: reviewSteps.evaluate().length,
          line: find.text('Reading the review…').evaluate().length,
          files: reviewCode.evaluate().length,
        ),
        (stood: true, steps: 0, line: 0, files: 1),
      );
    });

    testWidgets("when it opens, and its server can't read its files, "
        'then Files says why, with Try again (A662).', (tester) async {
      final review = ComingReview(
        backend: ReviewPage.backend(),
        page: ReviewPage.id,
      );
      await startWithReview(tester, review.backend);
      await openPageIn(tester, id: ReviewPage.id);
      review.tells(coming: const ReviewComing(ReviewComingStep.files));
      await waitOutMotion(tester);

      review.fails(
        const Refused("Its branch isn't in this repository.", passes: true),
      );
      await waitOutMotion(tester);

      expect(
        stepsRead(tester),
        contains("Its branch isn't in this repository."),
      );
      expect(inOpened(find.text('Try again')), findsOneWidget);
    });

    testWidgets('when it opens, its server telling no step of it, '
        "then the one line says it's read, with no steps (A662).", (
      tester,
    ) async {
      final review = ComingReview(
        backend: ReviewPage.backend(),
        page: ReviewPage.id,
      );
      await startWithReview(tester, review.backend);

      await openPageIn(tester, id: ReviewPage.id);
      await after(tester, const Duration(seconds: 1));

      expect(
        (
          line: find.text('Reading the review…').evaluate().length,
          steps: reviewSteps.evaluate().length,
        ),
        (line: 1, steps: 0),
      );
    });
  });
}
