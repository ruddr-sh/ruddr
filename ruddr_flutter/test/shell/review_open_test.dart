import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart'
    show PageEntry, PageEntryKind;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewClose;
import 'package:ruddr_flutter/src/model/thread.dart' show PageLine;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/calls.dart' show containerOf;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// A review stands behind its chat's Code door, never in its Pages (A156;
// review.md, *Round 4*, Where a review opens): opened by its agent, its
// card in the chat; and the chat's lines of a commit landing, of your notes
// sent and of its close (S291), each opening the review there. Its Code
// door's row opens it too (code_door_test).

void main() {
  readsSemantics();

  group("Given the review its agent opened, and its card in Design pages' chat,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      'when Design pages shows, '
      "then the card says it's a review of picker against main, at its head with its two commits.",
      (tester) async {
        await startWithReview(tester, backend);

        expect(
          (
            tag: find.text('REVIEW').evaluate().length,
            what: find.text('picker against main').evaluate().length,
            head: find.text('c2c2c2c · 2 commits').evaluate().length,
            open: find.widgetWithText(Button, 'Open review').evaluate().length,
          ),
          (tag: 1, what: 1, head: 1, open: 1),
        );
      },
    );

    testWidgets(
      'when Open review is clicked, '
      'then the review stands docked under Code, its code showing, its list folded.',
      (tester) async {
        await startWithReview(tester, backend);

        await tester.tap(find.widgetWithText(Button, 'Open review'));
        await letPageSettle(tester);

        expect(
          (
            door: panelNamed('Code').evaluate().length,
            list: reviewList.evaluate().length,
            code: reviewCode.evaluate().length,
          ),
          (door: 1, list: 0, code: 1),
        );
      },
    );

    testWidgets(
      'when Design pages shows, '
      'then it has no Pages door, its one page a review, which is never a page.',
      (tester) async {
        await startWithReview(tester, backend);

        expect(pagesButton, findsNothing);
      },
    );
  });

  group(
    "Given the review its agent opened, its card in Design pages' chat, and a server slow to list the pages' rows,",
    () {
      late FakeBackend backend;

      setUp(() {
        final rows = Completer<void>();
        addTearDown(() => rows.isCompleted ? null : rows.complete());
        backend = ReviewPage.backend()..pagesHeld = rows.future;
      });

      testWidgets(
        'when Design pages shows, '
        'then it has no Pages door, its chat saying its one page is a review before the server lists the rows.',
        (tester) async {
          await startWithReview(tester, backend);

          expect(pagesButton, findsNothing);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' Pages open, the server's list of the pages' rows read once, then dropped and held from listing them again, "
    'when its agent opens the review before the list comes again, '
    'then Pages lists no review, a review never being a page.',
    (tester) async {
      final drop = Completer<void>();
      final recovered = Completer<void>();
      addTearDown(() {
        if (!drop.isCompleted) drop.complete();
        if (!recovered.isCompleted) recovered.complete();
      });
      final backend = RecoveringPages(
        drop: drop.future,
        recovered: recovered.future,
      );
      await startWithReview(tester, backend);
      await openPages(tester);
      drop.complete();
      await letPageSettle(tester);
      await tester.pump(const Duration(seconds: 1));

      await backend.openReview(ReviewPage.chat.id);
      await letPageSettle(tester);

      expect(pagesListed(tester), isNot(contains('Review picker · Review')));
    },
  );

  group(
    "Given the review, and the line of its second commit landing in Design pages' chat,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(lines: [ReviewPage.commitLine]));

      testWidgets('when Design pages shows, '
          'then the line says the commit, and its subject.', (tester) async {
        await startWithReview(tester, backend);

        expect(
          (
            commit: find.text('Commit c2c2c2c').evaluate().length,
            subject: find
                .text('fix: Keep the picked model once')
                .evaluate()
                .length,
          ),
          (commit: 1, subject: 1),
        );
      });

      testWidgets(
        'when the line is clicked, '
        "then the review opens on the commit's lens: its changes in both files.",
        (tester) async {
          await startWithReview(tester, backend);

          await tester.tap(find.text('Commit c2c2c2c'));
          await letPageSettle(tester);

          expect(
            codeShown(tester).where((row) => row.startsWith('ruddr_flutter/')),
            [
              '${ReviewPage.picker} 2 changes',
              '${ReviewPage.pickerTest} 1 change',
            ],
          );
        },
      );
    },
  );

  group(
    "Given the review of PR #212, and the line in Design pages' chat of its close at 16:30 as the PR merged,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: PullReview.closedReview(),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            PullReview.closeAs(ReviewClose.merged),
          ]),
          lines: [
            PageLine(
              id: 'page:7:close',
              at: DateTime(2026, 11, 6, 16, 30),
              page: ReviewPage.id,
              entry: PageEntry(
                kind: PageEntryKind.close,
                at: DateTime(2026, 11, 6, 16, 30),
                words: 'merged',
                url: PullReview.url,
              ),
            ),
          ],
        ),
      );

      testWidgets('when Design pages shows, '
          'then the line says #212 merged, and its review closed.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        expect(find.text('#212 merged: its review closed'), findsOneWidget);
      });

      testWidgets('when the line is clicked, '
          'then the review opens beside the chat.', (tester) async {
        await startWithReview(tester, backend);

        await tester.tap(find.text('#212 merged: its review closed'));
        await letPageSettle(tester);

        expect(
          (
            page: containerOf(tester).read(sidePanelProvider).reviewPageShown,
            review: theReview.evaluate().length,
          ),
          (page: ReviewPage.id, review: 1),
        );
      });
    },
  );

  testWidgets(
    "Given the review of PR #212, and the line in Design pages' chat of its close at 16:30 as the PR closed unmerged, "
    'when Design pages shows, '
    'then the line says #212 closed, and its review closed.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          PullReview.closeAs(ReviewClose.closed),
        ]),
        lines: [
          PageLine(
            id: 'page:7:close',
            at: DateTime(2026, 11, 6, 16, 30),
            page: ReviewPage.id,
            entry: PageEntry(
              kind: PageEntryKind.close,
              at: DateTime(2026, 11, 6, 16, 30),
              words: 'closed',
              url: PullReview.url,
            ),
          ),
        ],
      );

      await startWithReview(tester, backend);

      expect(find.text('#212 closed: its review closed'), findsOneWidget);
    },
  );

  group(
    "Given the review, closed by its agent at 16:30, keeping your note on the picker's lines 42 to 43 and none of its code, and the line of its close in Design pages' chat,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(files: const [], commits: const []),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            PageEntry(
              kind: PageEntryKind.close,
              at: DateTime(2026, 11, 6, 16, 30),
              words: 'closed',
            ),
          ]),
          lines: [
            PageLine(
              id: 'page:7:close',
              at: DateTime(2026, 11, 6, 16, 30),
              page: ReviewPage.id,
              entry: PageEntry(
                kind: PageEntryKind.close,
                at: DateTime(2026, 11, 6, 16, 30),
                words: 'closed',
              ),
            ),
          ],
        ),
      );

      testWidgets('when Design pages shows, '
          'then the line says Review picker closed.', (tester) async {
        await startWithReview(tester, backend);

        expect(find.text('Review picker closed'), findsOneWidget);
      });

      testWidgets('when the line is clicked, '
          'then the review opens beside the chat.', (tester) async {
        await startWithReview(tester, backend);

        await tester.tap(find.text('Review picker closed'));
        await letPageSettle(tester);

        expect(
          (
            page: containerOf(tester).read(sidePanelProvider).reviewPageShown,
            review: theReview.evaluate().length,
          ),
          (page: ReviewPage.id, review: 1),
        );
      });
    },
  );

  group(
    "Given the review, your note on the picker's lines 42 to 43, and its line in Design pages' chat as Send notes gave it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
          lines: [ReviewPage.noteLine],
        ),
      );

      testWidgets('when Design pages shows, '
          "then the line names the note's file and lines.", (tester) async {
        await startWithReview(tester, backend);

        expect(find.text('Your note on picker.dart 42–43'), findsOneWidget);
      });

      testWidgets('when the line is clicked, '
          'then the review opens with the picker beside your note.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await tester.tap(find.text('Your note on picker.dart 42–43'));
        await letPageSettle(tester);

        expect(
          (
            line: codeLine('    state = model;').evaluate().length,
            card: inReview(
              find.bySemanticsLabel('Your note on picker.dart 42–43'),
            ).evaluate().length,
          ),
          (line: 1, card: 1),
        );
      });
    },
  );

  group(
    "Given the review's code on its way from the server, your note on the picker's lines 42 to 43, and its line in Design pages' chat as Send notes gave it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
          lines: [ReviewPage.noteLine],
        ),
      );

      testWidgets('when the line is clicked, and the code comes, '
          'then the review opens with the picker beside your note.', (
        tester,
      ) async {
        // Held in the test's own zone, where its frames run.
        final comes = Completer<void>();
        backend.reviewsHeld = comes.future;
        await startWithReview(tester, backend);

        await tester.tap(find.text('Your note on picker.dart 42–43'));
        await letPageSettle(tester);
        comes.complete();
        // The code comes, then its file opens.
        await letPageSettle(tester);
        await letPageSettle(tester);

        expect(
          (
            line: codeLine('    state = model;').evaluate().length,
            card: inReview(
              find.bySemanticsLabel(RegExp('^Your note on picker.dart 42–43')),
            ).evaluate().length,
          ),
          (line: 1, card: 1),
        );
      });
    },
  );

  group(
    'Given the review of Design pages\' work in its Pages, the server refusing to read it while hc is unavailable,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend()
          ..reviewFailure = const Refused('hc is unavailable', passes: true),
      );

      testWidgets('when it opens, '
          "then it says it couldn't read the review, and why.", (tester) async {
        await startWithReview(tester, backend);

        await openReviewDocked(tester);

        expect(
          (
            failed: inReview(
              find.text("Couldn't read the review"),
            ).evaluate().length,
            why: inReview(find.text('hc is unavailable')).evaluate().length,
          ),
          (failed: 1, why: 1),
        );
      });

      testWidgets(
        'when it opens, the server reads it again, and "Couldn\'t read the review" is clicked, '
        'then its code shows.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);

          backend.reviewFailure = null;
          await tester.tap(inReview(find.text("Couldn't read the review")));
          await letPageSettle(tester);

          expect(reviewCode, findsOneWidget);
        },
      );
    },
  );
}
