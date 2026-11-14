import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import 'page_margin_test.dart'
    show
        endsBeside,
        lineOf,
        n1Card,
        n4Card,
        newNoteCard,
        onScreen,
        p9Card,
        unreadBackend;

// A page's questions among its threads, in one margin (A78; navigation.md,
// *A page's questions are among its threads*; design page 14, v9's step 3
// and v10's rule 3): Threads opens it and puts it away, docked and given
// the window, under its head; every card folds to its line, resting on one
// unfolding it over the cards below; those whose element doesn't show
// stand at its top; resolved threads wait at its foot; and a question
// opens whole under the head, which steps through the page's questions.

/// v1 seen, P9 and P10 open on it, and your two notes, both open: n1,
/// your Add it its last word, and n4, newer, its agent's reply its last.
FakeBackend marginBackend({List<PageEntry> also = const []}) =>
    PagesPage.backend(
      row: PagesPage.page.copyWith(seenVersion: 1),
      view: AgentPageView(
        page: PagesPage.id,
        version: 1,
        file: PagesPage.file,
        thread: [
          PagesPage.note,
          PagesPage.reply,
          PagesPage.addIt,
          PagesPage.n4,
          PagesPage.n4Reply,
          ...also,
        ],
      ),
      questions: [PagesPage.p9, PagesPage.p10],
    );

/// Where n4's element, P9's and n1's are in the page's window: P9's card
/// folded and n1's close enough for P9's options to reach over n1's.
const n4At = Rect.fromLTWH(98, 120, 592, 22);
const p9At = Rect.fromLTWH(98, 300, 592, 22);
const n1At = Rect.fromLTWH(98, 360, 592, 22);

/// A page web whose page shows n4's element, P9's and n1's, and P10's
/// nowhere, at its card's state, called From the card.
FakePageWeb marginWeb() => FakePageWeb()
  ..notePlaces.addAll({'n4': n4At, 'n1': n1At})
  ..questionPlaces['9'] = p9At
  ..stateNames.addAll({'#d-card': 'From the card', '#d-tryit': 'Try it'});

/// P10's card in the page's margin.
Finder get p10Card => inPage(find.bySemanticsLabel(RegExp(r'^P10\b')));

/// The margin's ×, which puts it away, back to the page.
Finder get marginClose => inMargin(find.bySemanticsLabel('Back to the page'));

/// The margin's ‹ Threads, over a question.
Finder get backToCards =>
    inMargin(find.bySemanticsLabel('Back to the threads'));

/// The margin's ‹ and › over a question.
Finder get questionBefore => inPage(find.byTooltip('The question before'));
Finder get questionAfter => inPage(find.byTooltip('The question after'));

/// Brings a mouse to rest on [card] until the test ends.
Future<TestGesture> restOn(WidgetTester tester, Finder card) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(card));
  return mouse;
}

void main() {
  group(
    'Given v1 given the window, P9 and P10 open on it, P10 at the Try it state, and your two open notes,',
    () {
      Future<FakePageWeb> show(WidgetTester tester) async {
        final web = marginWeb();
        await startWithPage(tester, marginBackend(), web);
        await openPageExpanded(tester);
        return web;
      }

      testWidgets('when it shows, '
          'then no card stands beside the page.', (tester) async {
        await show(tester);

        expect([n4Card, p9Card, n1Card].map((card) => card.evaluate().length), [
          0,
          0,
          0,
        ]);
      });

      testWidgets(
        'when it shows, '
        "then the bar's Threads counts the three that wait on you, P9, P10 and n4, its agent's reply its last word.",
        (tester) async {
          await show(tester);

          expect(inPage(find.text('3')), findsOneWidget);
        },
      );

      testWidgets(
        'when Threads is clicked, '
        'then the margin stands beside the page under its head, which says Threads and the four there are.',
        (tester) async {
          await show(tester);

          await openThreads(tester);

          expect(marginClose, findsOneWidget);
          expect(inPage(find.text('4')), findsOneWidget);
          expect(
            tester.getTopLeft(p9Card).dx,
            greaterThan(tester.getTopRight(thePage).dx),
          );
        },
      );

      testWidgets('when Threads is clicked, '
          'then no list lies over the page.', (tester) async {
        await show(tester);

        await openThreads(tester);

        expect(inPage(find.text('THREADS')), findsNothing);
      });

      testWidgets("when Threads is clicked and then the margin's ×, "
          'then the margin goes, and the page takes the window again.', (
        tester,
      ) async {
        await show(tester);
        final whole = tester.getSize(thePage).width;
        await openThreads(tester);

        await tester.tap(marginClose);
        await letPageSettle(tester);

        expect(p9Card, findsNothing);
        expect(tester.getSize(thePage).width, whole);
      });

      testWidgets('when Threads is clicked twice, '
          'then the margin goes.', (tester) async {
        await show(tester);
        await openThreads(tester);

        await openThreads(tester);

        expect(p9Card, findsNothing);
      });

      testWidgets(
        'when Threads is clicked, '
        "then the margin comes in from the panel's end, on its way midway and in place by motion.md's limit.",
        (tester) async {
          await show(tester);
          final end = tester.getTopRight(find.byType(PagePane)).dx;

          await tester.tap(threadsButton);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(p9Card).dx;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(p9Card).dx;
          await letPageSettle(tester);
          final rest = tester.getTopLeft(p9Card).dx;

          expect(midway, inExclusiveRange(rest, end));
          expect(atLimit, rest);
        },
      );

      testWidgets(
        "when Threads is clicked and then the margin's ×, "
        "then the margin goes back to the panel's end, on its way midway and gone by motion.md's limit.",
        (tester) async {
          await show(tester);
          final end = tester.getTopRight(find.byType(PagePane)).dx;
          await openThreads(tester);
          final rest = tester.getTopLeft(p9Card).dx;

          await tester.tap(marginClose);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(p9Card).dx;
          await tester.pump(motionLimit - midMotion);
          final atLimit = p9Card.evaluate().length;

          expect(midway, inExclusiveRange(rest, end));
          expect(atLimit, 0);
        },
      );
    },
  );

  testWidgets(
    'Given reduced motion and v1 given the window, its threads beside it, '
    "when the margin's × is clicked, "
    'then one frame takes the margin away.',
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, marginBackend(), marginWeb());
      await openPageExpanded(tester);
      await openThreads(tester);

      await tester.tap(marginClose);
      await tester.pump();

      expect(p9Card, findsNothing);
    },
  );

  testWidgets(
    'Given reduced motion and v1 given the window, its threads beside it, n4 open on it and n1 resolved, '
    "when the margin's Resolved is clicked, "
    "then one frame opens n1's card under it.",
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, resolvedBackend(), marginWeb());
      await openPageExpanded(tester);
      await openThreads(tester);

      await tester.tap(resolvedFoot);
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
      expect(n1Card, findsOneWidget);
    },
  );

  group(
    'Given v1 given the window, its threads beside it, P9 and P10 open on it, P10 at the Try it state, and your two open notes,',
    () {
      Future<FakePageWeb> show(WidgetTester tester) async {
        final web = marginWeb();
        await startWithPage(tester, marginBackend(), web);
        await openPageExpanded(tester);
        await openThreads(tester);
        return web;
      }

      testWidgets('when it shows, '
          'then every card shows its line alone, n4, the newest, too.', (
        tester,
      ) async {
        await show(tester);

        expect(inPage(find.text('Reply…')), findsNothing);
      });

      testWidgets(
        'when it shows, '
        "then P10's card, whose element doesn't show, stands at the margin's top under its head, above n4's.",
        (tester) async {
          await show(tester);

          final head = tester.getBottomLeft(marginClose).dy;
          expect(tester.getTopLeft(p10Card).dy, greaterThan(head));
          expect(
            tester.getBottomLeft(p10Card).dy,
            lessThan(tester.getTopLeft(n4Card).dy),
          );
        },
      );

      testWidgets('when it shows, '
          "then P10's card beside the page says it is at the Try it state.", (
        tester,
      ) async {
        await show(tester);

        expect(
          tester.getTopLeft(p10Card).dx,
          greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
        );
        expect(
          find.descendant(of: p10Card, matching: find.text('Try it')),
          findsOneWidget,
        );
      });

      testWidgets("when P10's card is clicked, "
          'then the margin shows P10 whole, the page gone to its state.', (
        tester,
      ) async {
        final web = await show(tester);

        await tester.tap(p10Card);
        await letPageSettle(tester);

        expect(inPage(find.text('2 of 2')), findsOneWidget);
        expect(web.shown.wentTo.last.address, '#d-tryit');
      });

      testWidgets("when the pointer rests on P9's card, "
          'then it unfolds to its options, the recommended one saying so.', (
        tester,
      ) async {
        await show(tester);

        await restOn(tester, p9Card);
        await settle(tester);

        expect(
          [
            find.descendant(
              of: p9Card,
              matching: find.text(
                'A · An overlay with its own instance · recommended',
                findRichText: true,
              ),
            ),
            find.descendant(
              of: p9Card,
              matching: find.text('B · In the App tab', findRichText: true),
            ),
          ].map((text) => text.evaluate().length),
          [1, 1],
        );
      });

      testWidgets("when the pointer rests on P9's card, "
          "then n1's card glides down below it as it unfolds.", (tester) async {
        await show(tester);
        final n1Top = tester.getTopLeft(n1Card).dy;

        await restOn(tester, p9Card);
        await settle(tester);

        expect(
          tester.getTopLeft(n1Card).dy,
          allOf(
            greaterThan(n1Top),
            greaterThan(tester.getBottomLeft(p9Card).dy),
          ),
        );
      });

      testWidgets("when the pointer rests on P9's card, "
          'then it is raised, its shadow under it.', (tester) async {
        await show(tester);

        await restOn(tester, p9Card);
        await settle(tester);

        expect(
          groundOf(tester, p9Card).boxShadow,
          Palette.of(tester.element(p9Card)).shadow2,
        );
      });

      testWidgets("when the pointer rests on P9's card, "
          "then it unfolds on its way midway and whole by motion.md's limit.", (
        tester,
      ) async {
        await show(tester);
        final folded = tester.getSize(p9Card).height;

        await restOn(tester, p9Card);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getSize(p9Card).height;
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getSize(p9Card).height;
        await settle(tester);
        final rest = tester.getSize(p9Card).height;

        expect(midway, inExclusiveRange(folded, rest));
        expect(atLimit, rest);
      });

      testWidgets("when the pointer rests on P9's card and then leaves it, "
          'then it folds back to its line.', (tester) async {
        await show(tester);
        final folded = tester.getSize(p9Card).height;
        final mouse = await restOn(tester, p9Card);
        await settle(tester);

        await mouse.moveTo(Offset.zero);
        await settle(tester);

        expect(tester.getSize(p9Card).height, folded);
      });

      testWidgets("when n1's card is clicked and the pointer rests on n4's, "
          "then n4's unfolds to its agent's reply.", (tester) async {
        await show(tester);

        await tester.tap(n1Card);
        await letPageSettle(tester);
        await restOn(tester, n4Card);
        await settle(tester);

        expect(
          find.descendant(
            of: n4Card,
            matching: find.text(PagesPage.n4Reply.words!, findRichText: true),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when n1's card is clicked, "
          'then n1 shows whole, with its field, and n4 stays folded.', (
        tester,
      ) async {
        await show(tester);

        await tester.tap(n1Card);
        await letPageSettle(tester);

        expect(
          find.descendant(of: n1Card, matching: find.text('Reply…')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: n4Card, matching: find.text('Reply…')),
          findsNothing,
        );
      });

      // L116: a card you rest on shows as the focused one does.

      testWidgets(
        "when the pointer rests on n4's card, "
        "then it shows its thread as a clicked card does: what it's on, your words, its reply with its agent's face, and its Reply box.",
        (tester) async {
          await show(tester);

          await restOn(tester, n4Card);
          await settle(tester);

          expect(
            [
              find.byType(CardOn),
              find.text(PagesPage.n4.words!, findRichText: true),
              find.text(PagesPage.n4Reply.words!, findRichText: true),
              find.byType(Avatar),
              find.text('Reply…'),
            ].map(
              (part) =>
                  find.descendant(of: n4Card, matching: part).evaluate().length,
            ),
            [1, 1, 1, 1, 1],
          );
        },
      );

      testWidgets(
        "when the pointer rests on n4's card and then clicks its reply, "
        'then nothing in it moves, its reply and its Reply box where they stood.',
        (tester) async {
          await show(tester);
          await restOn(tester, n4Card);
          await settle(tester);
          Rect at(Finder part) =>
              tester.getRect(find.descendant(of: n4Card, matching: part));
          final reply = find.text(PagesPage.n4Reply.words!, findRichText: true);
          final box = find.text('Reply…');
          final rested = (reply: at(reply), box: at(box));

          await tester.tap(find.descendant(of: n4Card, matching: reply));
          await letPageSettle(tester);

          expect((reply: at(reply), box: at(box)), rested);
        },
      );

      testWidgets("when the pointer rests on n4's card, "
          "then its ground keeps the page's line, with no ring.", (
        tester,
      ) async {
        await show(tester);

        await restOn(tester, n4Card);
        await settle(tester);

        expect(
          (groundOf(tester, n4Card).border! as Border).top.color,
          Palette.of(tester.element(n4Card)).line,
        );
      });

      testWidgets("when the pointer rests on n4's card, "
          'then no light line goes from it to its element.', (tester) async {
        await show(tester);

        await restOn(tester, n4Card);
        await settle(tester);

        expect(lineOf(tester), isNull);
      });

      testWidgets("when the pointer rests on n4's card, "
          'then its Reply box takes no focus.', (tester) async {
        await show(tester);

        await restOn(tester, n4Card);
        await settle(tester);

        expect(
          tester
              .widget<EditableText>(
                find.descendant(
                  of: n4Card,
                  matching: find.byType(EditableText),
                ),
              )
              .focusNode
              .hasFocus,
          isFalse,
        );
      });

      testWidgets("when the pointer rests on n4's card, "
          "then it opens on its way midway and whole by motion.md's limit.", (
        tester,
      ) async {
        await show(tester);
        final folded = tester.getSize(n4Card).height;

        await restOn(tester, n4Card);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getSize(n4Card).height;
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getSize(n4Card).height;
        await settle(tester);
        final rest = tester.getSize(n4Card).height;

        expect(midway, inExclusiveRange(folded, rest));
        expect(atLimit, rest);
      });

      testWidgets("when the pointer rests on n4's card and then leaves it, "
          'then it folds back to its line.', (tester) async {
        await show(tester);
        final folded = tester.getSize(n4Card).height;
        final mouse = await restOn(tester, n4Card);
        await settle(tester);

        await mouse.moveTo(Offset.zero);
        await settle(tester);

        expect(tester.getSize(n4Card).height, folded);
      });
    },
  );

  testWidgets(
    'Given v1 given the window, its threads beside it, P9 open on it, and your two open notes, n4\'s reply one you haven\'t read, '
    "when the pointer rests on n4's card, "
    "then the window reads n4's replies, as it does once n4 shows whole.",
    (tester) async {
      final backend = unreadBackend(
        thread: [
          PagesPage.note,
          PagesPage.reply,
          PagesPage.addIt,
          PagesPage.n4,
          PagesPage.n4Reply,
        ],
        unread: {'n4'},
      );
      await startWithPage(tester, backend, marginWeb());
      await openPageExpanded(tester);
      await openThreads(tester);

      await restOn(tester, n4Card);
      await settle(tester);

      expect(backend.pageReads, [(PagesPage.id, 'n4')]);
    },
  );

  testWidgets(
    'Given reduced motion, v1 given the window, its threads beside it, P9 and P10 open on it, and your two open notes, '
    "when the pointer rests on n4's card, "
    'then one frame opens it whole, its Reply box in it.',
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, marginBackend(), marginWeb());
      await openPageExpanded(tester);
      await openThreads(tester);

      await restOn(tester, n4Card);
      await tester.pump();
      final oneFrame = tester.getSize(n4Card).height;
      await settle(tester);

      expect(
        find.descendant(of: n4Card, matching: find.text('Reply…')),
        findsOneWidget,
      );
      expect(oneFrame, tester.getSize(n4Card).height);
    },
  );

  testWidgets(
    'Given v1 given the window, its threads beside it, n4 open on it and n1 resolved, '
    'when it shows, '
    "then the margin's foot, beside the page under n4's card, says Resolved · 1, n1's card folded away under it.",
    (tester) async {
      await startWithPage(tester, resolvedBackend(), marginWeb());
      await openPageExpanded(tester);
      await openThreads(tester);

      final resolved = tester.getTopLeft(inPage(find.text('Resolved · 1')));
      expect(resolved.dx, greaterThanOrEqualTo(tester.getTopRight(thePage).dx));
      expect(resolved.dy, greaterThan(tester.getBottomLeft(n4Card).dy));
      expect(n1Card, findsNothing);
    },
  );

  group(
    'Given v1 given the window, its threads beside it, n4 open on it and n1 resolved,',
    () {
      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, resolvedBackend(), marginWeb());
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      testWidgets("when the margin's Resolved is clicked, "
          "then n1's card opens under it, folded.", (tester) async {
        await show(tester);

        await tester.tap(inPage(find.text('Resolved · 1')));
        await letPageSettle(tester);

        expect(n1Card, findsOneWidget);
        expect(
          tester.getTopLeft(n1Card).dy,
          greaterThan(tester.getTopLeft(inPage(find.text('Resolved · 1'))).dy),
        );
      });

      testWidgets(
        "when the margin's Resolved is clicked, "
        "then it rises as n1's card opens under it, on its way midway and risen by motion.md's limit.",
        (tester) async {
          await show(tester);
          final folded = tester.getTopLeft(resolvedFoot).dy;

          await tester.tap(resolvedFoot);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(resolvedFoot).dy;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(resolvedFoot).dy;
          await letPageSettle(tester);
          final risen = tester.getTopLeft(resolvedFoot).dy;

          expect(midway, inExclusiveRange(risen, folded));
          expect(atLimit, risen);
        },
      );

      testWidgets(
        "when the margin's Resolved is clicked twice, "
        "then it falls back as n1's card folds into it, on its way midway and down by motion.md's limit.",
        (tester) async {
          await show(tester);
          final folded = tester.getTopLeft(resolvedFoot).dy;
          await tester.tap(resolvedFoot);
          await letPageSettle(tester);
          final risen = tester.getTopLeft(resolvedFoot).dy;

          await tester.tap(resolvedFoot);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(resolvedFoot).dy;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(resolvedFoot).dy;

          expect(midway, inExclusiveRange(risen, folded));
          expect(atLimit, folded);
        },
      );

      testWidgets("when the margin's Resolved is clicked and then n1's card, "
          'then n1 shows whole, its field opening it again.', (tester) async {
        await show(tester);
        await tester.tap(inPage(find.text('Resolved · 1')));
        await letPageSettle(tester);

        await tester.tap(n1Card);
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: n1Card,
            matching: find.text('Write here and the note opens again'),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    'Given v1 given the window, P9 and P10 open on it, and P9 opened in the margin,',
    () {
      Future<FakePageWeb> show(WidgetTester tester) async {
        final web = marginWeb();
        await startWithPage(tester, marginBackend(), web);
        await openPageExpanded(
          tester,
          shows: PageQuestionShows(PagesPage.p9.id),
        );
        return web;
      }

      testWidgets('when it shows, '
          "then the margin's head says ‹ Threads, and that P9 is 1 of 2.", (
        tester,
      ) async {
        await show(tester);

        expect(backToCards, findsOneWidget);
        expect(inPage(find.text('1 of 2')), findsOneWidget);
      });

      testWidgets('when it shows, '
          "then P9's own header has no ‹.", (tester) async {
        await show(tester);

        expect(
          inPage(find.byTooltip("The page's questions and notes")),
          findsNothing,
        );
      });

      testWidgets("when the head's › is clicked, "
          'then the margin shows P10, 2 of 2.', (tester) async {
        await show(tester);

        await tester.tap(questionAfter);
        await letPageSettle(tester);

        expect(inPage(find.text('2 of 2')), findsOneWidget);
        expect(inPage(find.text(PagesPage.p10Question)), findsOneWidget);
      });

      testWidgets("when the head's › is clicked twice, "
          'then the margin shows P9 again, round from the last.', (
        tester,
      ) async {
        await show(tester);

        await tester.tap(questionAfter);
        await letPageSettle(tester);
        await tester.tap(questionAfter);
        await letPageSettle(tester);

        expect(inPage(find.text('1 of 2')), findsOneWidget);
      });

      testWidgets("when the head's ‹ is clicked, "
          'then the margin shows P10, round from the first.', (tester) async {
        await show(tester);

        await tester.tap(questionBefore);
        await letPageSettle(tester);

        expect(inPage(find.text('2 of 2')), findsOneWidget);
      });

      testWidgets("when the head's ‹ Threads is clicked, "
          "then the margin shows its cards, P9's among them.", (tester) async {
        await show(tester);

        await tester.tap(backToCards);
        await letPageSettle(tester);

        expect(p9Card, findsOneWidget);
      });

      testWidgets('when it shows, '
          'then a line goes from P9 to its element.', (tester) async {
        await show(tester);

        expect(lineOf(tester)?.end, endsBeside(onScreen(tester, p9At)));
      });

      testWidgets('when the page tells a Ctrl+click to note the rule, '
          'then the margin turns to its cards, the new note among them.', (
        tester,
      ) async {
        final web = await show(tester);

        web.shown.tell(
          PageNoteClick(
            path: PagesPage.rulePath,
            tag: 'li',
            text: PagesPage.ruleText,
            rect: const Rect.fromLTWH(98, 200, 592, 22),
            viewport: web.shown.sizes.last,
            address: '#d-card',
            name: 'From the card',
          ),
        );
        await letPageSettle(tester);

        expect(newNoteCard, findsOneWidget);
        expect(p9Card, findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given v1 docked beside the chat in a full-HD window, P9 and P10 open on it, '
    'when Threads is clicked, '
    'then no list lies over the page, and the margin stands beside it.',
    (tester) async {
      await startWithPage(
        tester,
        marginBackend(),
        marginWeb(),
        size: wideWindow,
      );
      await openPageIn(tester);

      await openThreads(tester);

      expect(inPage(find.text('THREADS')), findsNothing);
      expect(marginClose, findsOneWidget);
    },
  );

  testWidgets(
    'Given v1 docked beside the chat in a full-HD window, its threads beside it, '
    "when the margin's × is clicked, "
    'then the margin goes, and the panel gives its width back.',
    (tester) async {
      await startWithPage(
        tester,
        marginBackend(),
        marginWeb(),
        size: wideWindow,
      );
      await openPageIn(tester);
      final docked = tester.getSize(thePage).width;
      await openThreads(tester);

      await tester.tap(marginClose);
      await letPageSettle(tester);

      expect(marginClose, findsNothing);
      expect(tester.getSize(thePage).width, docked);
    },
  );

  testWidgets('Given v1 given the window, its threads beside it, '
      'when Escape is pressed, '
      'then the margin goes.', (tester) async {
    await startWithPage(tester, marginBackend(), marginWeb());
    await openPageExpanded(tester);
    await openThreads(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await letPageSettle(tester);

    expect(p9Card, findsNothing);
  });

  group(
    'Given v1 given the window, its threads beside it, and fourteen open notes of yours on its Try it state, which the page doesn\'t show,',
    () {
      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, fourteenBackend(), FakePageWeb());
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      testWidgets(
        'when it shows, '
        "then the pile at the top shows whole cards only, from Note 14's, the nearest, in a third of the margin's height at the most.",
        (tester) async {
          await show(tester);

          final shown = [
            for (var at = 1; at <= 14; at++)
              if (uncutOf(
                    tester,
                    cardNumbered(at),
                  ).intersect(tester.getRect(cardNumbered(at)))
                  case final uncut when uncut.height > 0)
                (at, uncut, tester.getRect(cardNumbered(at))),
          ];
          expect(
            (
              whole: shown.every((card) => card.$2 == card.$3),
              nearest: shown.last.$1,
              tall:
                  shown.last.$3.bottom - shown.first.$3.top <=
                  tester.getSize(theMargin).height / 3,
            ),
            (whole: true, nearest: 14, tall: true),
          );
        },
      );

      testWidgets(
        'when the wheel turns a notch up over them, '
        "then they glide down a card, Note 13's to where Note 14's stood, on their way midway and there by motion.md's limit.",
        (tester) async {
          await show(tester);
          final from = tester.getRect(cardNumbered(13)).bottom;
          final to = tester.getRect(cardNumbered(14)).bottom;

          await turnWheelOver(tester, cardNumbered(14), -40);
          await tester.pump(midMotion);
          final midway = tester.getRect(cardNumbered(13)).bottom;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getRect(cardNumbered(13)).bottom;

          expect(midway, inExclusiveRange(from, to));
          expect(atLimit, to);
        },
      );

      testWidgets('when the wheel turns up over them thirteen notches, '
          "then Note 1's card can be clicked.", (tester) async {
        await show(tester);
        // At the pile's top, where a card stands at every step.
        final at = tester.getRect(theMargin).topCenter + const Offset(0, 60);

        for (var notch = 0; notch < 13; notch++) {
          await tester.sendEventToBinding(
            PointerScrollEvent(position: at, scrollDelta: const Offset(0, -40)),
          );
          await letPageSettle(tester);
        }

        expect(noteNumbered(1).hitTestable(), findsOneWidget);
      });

      testWidgets("when Note 14's card is clicked, "
          'then it shows whole, its field in reach.', (tester) async {
        await show(tester);

        await tester.tap(noteNumbered(14));
        await letPageSettle(tester);

        expect(inPage(find.byType(EditableText)).hitTestable(), findsOneWidget);
      });

      testWidgets('when the wheel turns down over them at their nearest, '
          'then they stay where they are.', (tester) async {
        await show(tester);
        final before = tester.getTopLeft(cardNumbered(14)).dy;

        await turnWheelOver(tester, cardNumbered(14), 40);
        await letPageSettle(tester);

        expect(tester.getTopLeft(cardNumbered(14)).dy, before);
      });

      testWidgets('when the pointer rests on Note 14, '
          'then its reply unfolds whole in the pile.', (tester) async {
        await show(tester);

        await restOn(tester, noteNumbered(14));
        await settle(tester);

        final reply = inPage(find.text('Reply 14', findRichText: true));
        final at = tester.getRect(reply);
        expect(uncutOf(tester, reply).intersect(at), at);
      });

      testWidgets('when the pointer rests on Note 14, '
          'then its card opens down from where it stood, under the pointer.', (
        tester,
      ) async {
        await show(tester);
        final stood = tester.getRect(cardNumbered(14));

        await restOn(tester, noteNumbered(14));
        await settle(tester);

        final opened = tester.getRect(cardNumbered(14));
        expect(
          (top: opened.top, taller: opened.height > stood.height),
          (top: stood.top, taller: true),
        );
      });
    },
  );

  testWidgets(
    'Given reduced motion and v1 given the window, its threads beside it, and fourteen open notes of yours on its Try it state, which the page doesn\'t show, '
    'when the wheel turns a notch up over them, '
    "then one frame takes Note 13's card to where Note 14's stood.",
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, fourteenBackend(), FakePageWeb());
      await openPageExpanded(tester);
      await openThreads(tester);
      final to = tester.getRect(cardNumbered(14)).bottom;

      await turnWheelOver(tester, cardNumbered(14), -40);
      await tester.pump();

      expect(tester.getRect(cardNumbered(13)).bottom, to);
    },
  );
}

/// The card of [fourteenBackend]'s note [at] in the margin.
Finder cardNumbered(int at) =>
    inPage(find.bySemanticsLabel(RegExp('^Your note on Target $at(?!\\d)')));

/// v1 seen, and fourteen open notes of yours, Note 1 to Note 14, on rules
/// of its Try it state, Note 14 with its agent's reply, Reply 14.
FakeBackend fourteenBackend() => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [
      for (var at = 1; at <= 14; at++)
        PageEntry(
          kind: PageEntryKind.note,
          at: DateTime(2026, 11, 6, 14, at),
          id: 'n$at',
          note: 'n$at',
          words: 'Note $at',
          version: 1,
          path: '#rule-$at',
          text: 'Target $at',
          address: '#d-tryit',
        ),
      PageEntry(
        kind: PageEntryKind.reply,
        at: DateTime(2026, 11, 6, 14, 15),
        id: 'n15',
        note: 'n14',
        words: 'Reply 14',
      ),
    ],
  ),
);

/// The words of [fourteenBackend]'s note [at], on its card in the margin.
Finder noteNumbered(int at) => inPage(find.text('Note $at'));

/// Turns a mouse's wheel [by] points down over what [finder] finds, and
/// lets the frame it asks for come.
Future<void> turnWheelOver(
  WidgetTester tester,
  Finder finder,
  double by,
) async {
  await tester.sendEventToBinding(
    PointerScrollEvent(
      position: tester.getCenter(finder),
      scrollDelta: Offset(0, by),
    ),
  );
  await tester.pump();
}

/// v1 seen, and your two notes: n4 open, and n1, which you resolved.
FakeBackend resolvedBackend() => marginBackend(
  also: [
    PageEntry(
      kind: PageEntryKind.resolve,
      at: DateTime(2026, 11, 6, 14, 16),
      note: 'n1',
      upTo: 3,
    ),
  ],
);

/// The margin's foot, Resolved and [resolvedBackend]'s one, which opens and
/// folds its cards.
Finder get resolvedFoot => inPage(find.text('Resolved · 1'));

/// The ground [card] stands on in the margin.
BoxDecoration groundOf(WidgetTester tester, Finder card) =>
    tester
            .widget<Container>(
              find.descendant(of: card, matching: find.byType(Container)).first,
            )
            .decoration!
        as BoxDecoration;
