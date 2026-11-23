import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/menu_toast.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';

import '../support/app.dart' show showChat;
import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';

// A review stands in its chat's Pages as a page does (A101; review.md,
// *Round 2: Ruddr's own*): opened by Review its work in the chat's ⋮,
// beside the chat (A116), once its branch has a commit beyond its base, the
// server's words in a toast before that; opened by its agent, its card in
// the chat; and
// the chat's lines of a commit landing and of your notes sent, each
// opening the review there.

/// The toast of a Review the server refused, and what [finder] finds in it.
Finder get reviewToast => find.descendant(
  of: find.byType(MenuToastLayer),
  matching: find.byType(ToastBody),
);
Finder inReviewToast(Finder finder) =>
    find.descendant(of: reviewToast, matching: finder);

void main() {
  group(
    'Given Design pages, whose branch has a commit beyond main, and no review yet,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(listed: false));

      testWidgets('when its ⋮ opens, '
          'then Review its work stands after Start fresh.', (tester) async {
        await startWithReview(tester, backend);

        await tester.tap(headerMenu);
        await letItEnd(tester);

        expect(menuOf(tester), contains('Start fresh, Review its work'));
      });

      testWidgets(
        'when Review its work is chosen in its ⋮, '
        'then the review stands beside the chat, docked under Pages, its list alone.',
        (tester) async {
          await startWithReview(tester, backend);

          await chooseInChatMenu(tester, 'Review its work');
          await letPageSettle(tester);

          expect(
            (
              expanded: containerOf(tester).read(sidePanelProvider).expanded,
              pages: panelNamed('Pages').evaluate().length,
              list: reviewList.evaluate().length,
              code: reviewCode.evaluate().length,
            ),
            (expanded: false, pages: 1, list: 1, code: 0),
          );
        },
      );

      testWidgets('when Review its work is chosen in its ⋮, '
          "then the chat's Pages lists the review.", (tester) async {
        await startWithReview(tester, backend);

        await chooseInChatMenu(tester, 'Review its work');
        await letPageSettle(tester);
        containerOf(tester).read(sidePanelProvider.notifier).leave();
        await letPageSettle(tester);

        expect(pagesListed(tester), contains('Review picker · Review'));
      });
    },
  );

  group('Given Design pages, whose branch has no commit beyond main,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend(listed: false, opens: false));

    testWidgets('when Review its work is chosen in its ⋮, '
        "then a toast says why, in the server's words.", (tester) async {
      await startWithReview(tester, backend);

      await chooseInChatMenu(tester, 'Review its work');

      expect(
        (
          head: inReviewToast(
            find.text('No review of Design pages yet'),
          ).evaluate().length,
          why: inReviewToast(
            find.text(
              'its branch has no commit beyond main yet: a review opens once '
              'it has one',
            ),
          ).evaluate().length,
          review: theReview.evaluate().length,
        ),
        (head: 1, why: 1, review: 0),
      );
    });
  });

  group(
    "Given the review its agent opened, and its card in Design pages' chat,",
    () {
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
              open: find
                  .widgetWithText(Button, 'Open review')
                  .evaluate()
                  .length,
            ),
            (tag: 1, what: 1, head: 1, open: 1),
          );
        },
      );

      testWidgets('when Open review is clicked, '
          'then the review stands docked under Pages, its list alone.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await tester.tap(find.widgetWithText(Button, 'Open review'));
        await letPageSettle(tester);

        expect(
          (
            pages: panelNamed('Pages').evaluate().length,
            list: reviewList.evaluate().length,
            code: reviewCode.evaluate().length,
          ),
          (pages: 1, list: 1, code: 0),
        );
      });

      testWidgets("when the chat's Pages is opened, "
          'then the review is listed as a review, with no version.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openPages(tester);

        expect(pagesListed(tester), contains('Review picker · Review'));
      });
    },
  );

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
        "when the chat's Pages is opened and the review's row is clicked, "
        'then the review opens as a review, its list showing, and no page in its place.',
        (tester) async {
          await startWithReview(tester, backend);
          await openPages(tester);

          await tester.tap(
            find.descendant(
              of: pagesList,
              matching: find.text('Review picker · Review'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              list: reviewList.evaluate().length,
              page: find.byType(PagePane).evaluate().length,
            ),
            (list: 1, page: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' Pages open, the server's list of the pages' rows read once, then dropped and held from listing them again, "
    'when its agent opens the review, and its row is clicked in Pages before the list comes again, '
    'then the review opens as a review, its list showing, and no page in its place.',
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
      await tester.tap(
        find.descendant(
          of: pagesList,
          matching: find.text('Review picker · Review'),
        ),
      );
      await letPageSettle(tester);

      expect(
        (
          watches: backend.rowWatches,
          list: reviewList.evaluate().length,
          page: find.byType(PagePane).evaluate().length,
        ),
        (watches: 2, list: 1, page: 0),
      );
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
        'then its list shows.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);

          backend.reviewFailure = null;
          await tester.tap(inReview(find.text("Couldn't read the review")));
          await letPageSettle(tester);

          expect(reviewList, findsOneWidget);
        },
      );
    },
  );

  // A chat's review lands in its own panel, its chat shown or not (A132,
  // round 4's rule 1). The server's answer is held inside the tester's
  // zone, where it can come while the test runs.
  group(
    'Given Design pages, whose branch has a commit beyond main, no review yet, and a server slow to open one,',
    () {
      testWidgets(
        'when Review its work is chosen in its ⋮, Search shown as the review is on its way, and the server opens it, '
        "then Search's panel stays closed.",
        (tester) async {
          final opens = Completer<void>();
          addTearDown(() => opens.isCompleted ? null : opens.complete());
          final backend = ReviewPage.backend(listed: false)
            ..reviewOpensWait.add(opens.future);
          await startWithReview(tester, backend);
          await chooseInChatMenu(tester, 'Review its work');

          await showChat(tester, ChatState.search.id);
          opens.complete();
          await letPageSettle(tester);

          expect(containerOf(tester).read(sidePanelProvider).open, isFalse);
        },
      );

      testWidgets(
        'when Review its work is chosen in its ⋮, Search shown as the review is on its way, the server opens it, and Design pages shown again, '
        'then the review stands beside it.',
        (tester) async {
          final opens = Completer<void>();
          addTearDown(() => opens.isCompleted ? null : opens.complete());
          final backend = ReviewPage.backend(listed: false)
            ..reviewOpensWait.add(opens.future);
          await startWithReview(tester, backend);
          await chooseInChatMenu(tester, 'Review its work');

          await showChat(tester, ChatState.search.id);
          opens.complete();
          await letPageSettle(tester);
          await showChat(tester, ReviewPage.chat.id);
          await letPageSettle(tester);

          expect(reviewList, findsOneWidget);
        },
      );
    },
  );
}
