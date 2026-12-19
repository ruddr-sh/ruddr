import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'page_margin_test.dart' show n1Card, n4Card;
import 'page_one_margin_test.dart'
    show
        marginBackend,
        marginWeb,
        openTab,
        resolvedBackend,
        resolvedTab,
        restOn;
import 'page_pane_test.dart' show sendNote;
import '../support/keys.dart' show findTip;
import '../support/semantics.dart';

// You resolve a page's thread from its card's head (L117; decisions.md,
// *The agent resolves a note with the version that answers it*): Resolve,
// an icon with its tip, as an item's actions are (shell.md, *An item's
// actions are icons*), on a card clicked or rested on; the card folds into
// Resolved and what waits on you goes down; writing in it opens it again.

/// [card]'s Resolve, by its tip.
Finder resolveOf(Finder card) =>
    find.descendant(of: card, matching: findTip('Resolve'));

void main() {
  readsSemantics();

  group(
    "Given v1 given the window, its threads beside it, P9 and P10 open on it, and your two open notes, n4 its agent's reply its last word,",
    () {
      late FakeBackend backend;

      setUp(() => backend = marginBackend());

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, backend, marginWeb());
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      /// Clicks n4's card and its Resolve, and waits out what that moves.
      Future<void> resolveN4(WidgetTester tester) async {
        await tester.tap(n4Card);
        await letPageSettle(tester);
        await tester.tap(resolveOf(n4Card));
        await letPageSettle(tester);
      }

      testWidgets("when n4's card is clicked and its Resolve pressed, "
          'then the server is asked to resolve n4, as you.', (tester) async {
        await show(tester);

        await resolveN4(tester);

        expect(backend.pageNotesResolved, [(PagesPage.id, 'n4')]);
      });

      testWidgets("when n4's card is clicked and its Resolve pressed, "
          "then n4's card leaves the margin's open threads.", (tester) async {
        await show(tester);

        await resolveN4(tester);

        expect(n4Card, findsNothing);
      });

      testWidgets(
        "when n4's card is clicked and its Resolve pressed, "
        "then the bar's Threads counts the two that still wait on you, P9 and P10.",
        (tester) async {
          await show(tester);

          await resolveN4(tester);

          expect(
            [
              inPageBar(find.text('3')),
              inPageBar(find.text('2')),
            ].map((each) => each.evaluate().length),
            [1, 1],
          );
        },
      );

      testWidgets(
        "when the pointer rests on n4's card and its Resolve is pressed, "
        'then the server is asked to resolve n4, as you.',
        (tester) async {
          await show(tester);
          await restOn(tester, n4Card);
          await letPageSettle(tester);

          await tester.tap(resolveOf(n4Card));
          await letPageSettle(tester);

          expect(backend.pageNotesResolved, [(PagesPage.id, 'n4')]);
        },
      );

      testWidgets(
        "when n4 is resolved from its card, opened from the margin's Resolved, written in, Escape pressed and Open chosen, "
        "then n4's card stands among the open ones again.",
        (tester) async {
          await show(tester);
          await resolveN4(tester);
          await tester.tap(resolvedTab);
          await letPageSettle(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);

          await sendNote(tester, 'And who closed it?');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          await tester.tap(openTab);
          await letPageSettle(tester);

          expect(n4Card, findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'Given v1 given the window, its threads beside it, n4 open on it and n1 resolved, '
    "when n1's card is opened from the margin's Resolved, "
    'then its head holds no Resolve, its field saying writing opens it again.',
    (tester) async {
      await startWithPage(tester, resolvedBackend(), marginWeb());
      await openPageExpanded(tester);
      await openThreads(tester);
      await tester.tap(resolvedTab);
      await letPageSettle(tester);

      await tester.tap(n1Card);
      await letPageSettle(tester);

      expect(
        [
          find.descendant(
            of: n1Card,
            matching: find.text('Write here and the note opens again'),
          ),
          resolveOf(n1Card),
        ].map((each) => each.evaluate().length),
        [1, 0],
      );
    },
  );
}
