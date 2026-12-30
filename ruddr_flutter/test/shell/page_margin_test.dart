import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_pane_test.dart' show sendNote;

// A page's notes as threads in a margin beside it, given the window, each
// a card level with its element, and its questions too (design page 9,
// *The window's page*; decisions.md, *A note is its thread*; L47), once
// Threads stands them there (A78).

/// v1 seen, P9 open on it, and your two notes, both open: n1, which its
/// agent replied to once, and n4, newer, with no reply.
FakeBackend twoNotesBackend() => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: PagesPage.v1TwoNotes,
  questions: [PagesPage.p9],
);

/// Where n4's element, P9's and n1's are in the page's window.
const n4Rule = Rect.fromLTWH(98, 100, 592, 22);
const p9Rule = Rect.fromLTWH(98, 300, 592, 22);
const n1Rule = Rect.fromLTWH(98, 420, 592, 22);

/// A page web whose page has n4's element, P9's and n1's where [n4], [p9]
/// and [n1] say.
FakePageWeb webWith({Rect n4 = n4Rule, Rect p9 = p9Rule, Rect n1 = n1Rule}) =>
    FakePageWeb()
      ..notePlaces.addAll({'n4': n4, 'n1': n1})
      ..questionPlaces['9'] = p9;

/// n4's card, n1's and P9's, in the page's margin.
Finder get n4Card => inPage(
  find.bySemanticsLabel(RegExp('^Your note on A decision opens from its')),
);
Finder get n1Card =>
    inPage(find.bySemanticsLabel(RegExp('^Your note on Try it opens')));
Finder get p9Card => inPage(find.bySemanticsLabel(RegExp(r'^P9\b')));

/// A new note's card in the margin.
Finder get newNoteCard => inPage(find.bySemanticsLabel(RegExp('^A new note')));

/// The dot that marks a reply you haven't read, and those in the page's
/// pane.
final unreadDot = find.bySemanticsLabel("A reply you haven't read");
Finder get unreadDots => inPage(unreadDot);

/// v1 seen, P9 open on it, and [thread], your notes on it and their
/// replies, [unread] naming the notes with a reply you haven't read.
FakeBackend unreadBackend({
  required List<PageEntry> thread,
  required Set<String> unread,
}) => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: thread,
    unread: unread,
  ),
  questions: [PagesPage.p9],
);

/// Where [rect] in the page's window is in the app's, as the window draws
/// the page: at the screen's own pixels on a desktop's window, under none
/// of its zoom (L189).
Rect onScreen(WidgetTester tester, Rect rect) {
  final page = tester.renderObject<RenderBox>(thePage);
  return Rect.fromPoints(
    page.localToGlobal(rect.topLeft),
    page.localToGlobal(rect.bottomRight),
  );
}

/// The light line from the focused card, as it paints now: where it ends,
/// on the page, and how much of its ink shows, 1 for all of it; null while
/// it paints none.
({Offset end, double shown})? lineOf(WidgetTester tester) {
  final line = find.byType(PageThreadLine);
  final ink = Palette.of(tester.element(line)).line2;
  ({Offset end, double shown})? painted;
  final ends = paints
    ..something((method, arguments) {
      if (method != #drawCircle) return false;
      final paint = arguments[2] as Paint;
      painted = (
        end: tester
            .renderObject<RenderBox>(line)
            .localToGlobal(arguments[0] as Offset),
        shown: paint.color.a / ink.a,
      );
      return true;
    });
  return (ends as Matcher).matches(line, {}) ? painted : null;
}

/// Ends on its element's line, just past its right edge, as the ring does.
Matcher endsBeside(Rect element) => predicate<Offset>(
  (end) =>
      end.dx > element.right &&
      end.dx < element.right + 20 &&
      end.dy > element.top &&
      end.dy < element.bottom,
  'ends just past the right of $element, on its line',
);

void main() {
  readsSemantics();

  group(
    "Given v1 given the window, its threads beside it, P9 and your two open notes, n4 the newer, their elements 100, 300 and 420 points down the page's window,",
    () {
      late FakePageWeb web;

      setUp(() => web = webWith());

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, twoNotesBackend(), web);
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      testWidgets('when it shows, '
          'then each card stands level with its element.', (tester) async {
        await show(tester);

        expect(
          [
            tester.getTopLeft(n4Card).dy,
            tester.getTopLeft(p9Card).dy,
            tester.getTopLeft(n1Card).dy,
          ],
          [
            onScreen(tester, n4Rule).top,
            onScreen(tester, p9Rule).top,
            onScreen(tester, n1Rule).top,
          ],
        );
      });

      testWidgets('when it shows, '
          'then each card stands in the margin, beside the page.', (
        tester,
      ) async {
        await show(tester);

        final pageEnd = tester.getTopRight(thePage).dx;
        expect([
          for (final card in [n4Card, p9Card, n1Card])
            tester.getTopLeft(card).dx,
        ], everyElement(greaterThan(pageEnd)));
      });

      testWidgets(
        'when the page scrolls 120 points down, '
        "then P9's and n1's cards move up with their elements, level with them, and n4's, its element above the view, stands whole in the pile at the margin's top, above P9's.",
        (tester) async {
          await show(tester);

          web.shown.scrollBy(120);
          await tester.pump();
          await tester.pump();

          expect(
            [tester.getTopLeft(p9Card).dy, tester.getTopLeft(n1Card).dy],
            [
              onScreen(tester, p9Rule).top - 120,
              onScreen(tester, n1Rule).top - 120,
            ],
          );
          final n4 = tester.getRect(n4Card);
          expect(
            (
              whole: uncutOf(tester, n4Card).intersect(n4) == n4,
              above: n4.bottom < tester.getTopLeft(p9Card).dy,
            ),
            (whole: true, above: true),
          );
        },
      );

      testWidgets(
        'when the page goes where none of their elements shows, '
        "then each card stands at the margin's top under its head, P9's first and n1's and n4's after it in page order.",
        (tester) async {
          await show(tester);

          web.shown
            ..notePlaces.clear()
            ..questionPlaces.clear()
            ..tellPlaces();
          await letPageSettle(tester);

          final head = tester
              .getBottomLeft(
                inMargin(find.bySemanticsLabel('Back to the page')),
              )
              .dy;
          final tops = [
            for (final card in [p9Card, n1Card, n4Card])
              tester.getTopLeft(card).dy,
          ];
          expect(tops.first, greaterThan(head));
          expect(tops, orderedEquals([...tops]..sort()));
          expect(tops.toSet(), hasLength(3));
        },
      );

      testWidgets('when it shows, '
          'then n1 shows only the first line of your note and its reply.', (
        tester,
      ) async {
        await show(tester);

        expect(
          find.descendant(of: n1Card, matching: find.text(PagesPage.noteWords)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: n1Card, matching: find.text('1 reply')),
          findsOneWidget,
        );
        expect(
          inPage(find.text(PagesPage.reply.words!, findRichText: true)),
          findsNothing,
        );
      });

      testWidgets('when it shows, '
          "then P9's card names it and its question, and where it stands.", (
        tester,
      ) async {
        await show(tester);

        expect(
          [
            find.descendant(
              of: p9Card,
              matching: find.text('P9 · ${PagesPage.p9Question}'),
            ),
            find.descendant(of: p9Card, matching: find.text('Waits on you')),
          ].map((text) => text.evaluate().length),
          [1, 1],
        );
      });

      testWidgets(
        'when it shows, '
        "then the bar's Threads counts P9 alone, the one that waits on you.",
        (tester) async {
          await show(tester);

          expect(
            tester.getBottomLeft(inPageBar(find.text('1'))).dy,
            lessThanOrEqualTo(tester.getTopLeft(thePage).dy),
          );
        },
      );

      testWidgets(
        "when n1's card is clicked, "
        "then n1 shows whole, its agent's reply in it, and n4 stays folded to its first line.",
        (tester) async {
          await show(tester);

          await tester.tap(n1Card);
          await letPageSettle(tester);

          expect(
            find.descendant(
              of: n1Card,
              matching: find.text(PagesPage.reply.words!, findRichText: true),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: n4Card, matching: find.text('Reply…')),
            findsNothing,
          );
          expect(
            find.descendant(
              of: n4Card,
              matching: find.text(PagesPage.n4.words!),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets("when n1's card is clicked, "
          'then it opens within the motion limit.', (tester) async {
        await show(tester);
        final folded = tester.getSize(n1Card).height;

        await tester.tap(n1Card);
        await tester.pump();
        await tester.pump(midMotion);
        final opening = tester.getSize(n1Card).height;
        await tester.pump(motionLimit - midMotion);
        final open = tester.getSize(n1Card).height;

        expect(opening, inExclusiveRange(folded, open));
      });

      testWidgets("when n1's card is clicked, "
          'then the page rings its element.', (tester) async {
        await show(tester);

        await tester.tap(n1Card);
        await letPageSettle(tester);

        expect(web.shown.layers.last.ring, (
          path: PagesPage.rulePath,
          text: PagesPage.ruleText,
        ));
      });

      testWidgets('when it shows, '
          'then no line goes from a card to the page.', (tester) async {
        await show(tester);

        expect(find.byType(PageThreadLine), paintsNothing);
      });

      testWidgets(
        "when n4's card is clicked, "
        'then a line fades in from it to its element within the motion limit.',
        (tester) async {
          await show(tester);

          await tester.tap(n4Card);
          await tester.pump();
          await tester.pump(midMotion);
          final coming = lineOf(tester);
          await tester.pump(motionLimit);
          final come = lineOf(tester);

          expect(coming?.shown, inExclusiveRange(0, 1));
          expect(come?.shown, closeTo(1, 1e-6));
          expect(come?.end, endsBeside(onScreen(tester, n4Rule)));
        },
      );

      testWidgets(
        "when n4's card is clicked and then n1's, "
        "then the line glides from n4's element to n1's within the motion limit, whole all the way.",
        (tester) async {
          await show(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);

          await tester.tap(n1Card);
          await tester.pump();
          await tester.pump(midMotion);
          final gliding = lineOf(tester);
          await tester.pump(motionLimit - midMotion);
          final glided = lineOf(tester);

          expect(gliding?.shown, closeTo(1, 1e-6));
          expect(
            gliding?.end.dy,
            inExclusiveRange(
              onScreen(tester, n4Rule).bottom,
              onScreen(tester, n1Rule).top,
            ),
          );
          expect(glided?.end, endsBeside(onScreen(tester, n1Rule)));
        },
      );

      testWidgets("when n4's card is clicked and Escape is pressed, "
          'then the line goes.', (tester) async {
        await show(tester);
        await tester.tap(n4Card);
        await letPageSettle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(find.byType(PageThreadLine), paintsNothing);
      });

      testWidgets("when n4's card is clicked and then the page, "
          'then the line goes.', (tester) async {
        await show(tester);
        await tester.tap(n4Card);
        await letPageSettle(tester);

        await tester.tapAt(
          tester.getBottomLeft(thePage) + const Offset(40, -40),
        );
        await letPageSettle(tester);

        expect(find.byType(PageThreadLine), paintsNothing);
      });

      testWidgets("when n1's card is clicked and then the margin around it, "
          'then n1 folds to its line, no card whole.', (tester) async {
        await show(tester);
        await tester.tap(n1Card);
        await letPageSettle(tester);

        await tester.tapAt(tester.getTopLeft(n1Card) + const Offset(0, -20));
        await letPageSettle(tester);

        expect(inPage(find.text('Reply…')), findsNothing);
      });

      testWidgets("when P9's card is clicked, "
          "then the margin shows P9, ‹ Threads at the margin's head.", (
        tester,
      ) async {
        await show(tester);

        await tester.tap(p9Card);
        await letPageSettle(tester);

        final pane = tester.widget<DecisionPane>(find.byType(DecisionPane));
        expect((pane.id, pane.onPage), (PagesPage.p9.id, true));
        expect(
          inMargin(find.bySemanticsLabel('Back to Threads')),
          findsOneWidget,
        );
      });

      group('when the page tells a click to note the rule 200 points down,', () {
        Future<void> click(WidgetTester tester) async {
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
        }

        testWidgets(
          'then a new note opens as a card in the margin, level with the rule.',
          (tester) async {
            await show(tester);

            await click(tester);

            expect(
              tester.getTopLeft(newNoteCard),
              Offset(
                tester.getTopLeft(p9Card).dx,
                onScreen(tester, const Rect.fromLTWH(98, 200, 592, 22)).top,
              ),
            );
          },
        );

        testWidgets('then a line goes from the new note to the rule.', (
          tester,
        ) async {
          await show(tester);

          await click(tester);

          expect(
            lineOf(tester)?.end,
            endsBeside(onScreen(tester, const Rect.fromLTWH(98, 200, 592, 22))),
          );
        });

        testWidgets('then the page rings the rule.', (tester) async {
          await show(tester);

          await click(tester);

          expect(web.shown.layers.last.ring, (
            path: PagesPage.rulePath,
            text: PagesPage.ruleText,
          ));
        });

        testWidgets('then no other card shows whole.', (tester) async {
          await show(tester);

          await click(tester);

          expect(inPage(find.text('Reply…')), findsNothing);
        });
      });

      testWidgets(
        'when the page tells a click to note the rule 200 points down and words are sent, '
        'then the page stays where it was.',
        (tester) async {
          await show(tester);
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

          await sendNote(tester, 'Could it say who wrote it?');

          expect(web.shown.wentTo, isEmpty);
          expect(web.shown.scrolledTo, isEmpty);
        },
      );
    },
  );

  testWidgets(
    "Given v1 given the window, its threads beside it, n1's element 420 points down the page's window and P9's 440, "
    "when n1's card is clicked, "
    "then P9's card is pushed down past it, not under it.",
    (tester) async {
      await startWithPage(
        tester,
        twoNotesBackend(),
        webWith(p9: const Rect.fromLTWH(98, 440, 592, 22)),
      );
      await openPageExpanded(tester);
      await openThreads(tester);

      await tester.tap(n1Card);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(p9Card).dy,
        greaterThan(tester.getBottomLeft(n1Card).dy),
      );
    },
  );

  testWidgets(
    'Given v1 given the window, its threads beside it, and reduced motion, '
    "when n4's card is clicked, "
    'then one frame shows the line whole.',
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, twoNotesBackend(), webWith());
      await openPageExpanded(tester);
      await openThreads(tester);

      await tester.tap(n4Card);
      await tester.pump();

      expect(lineOf(tester)?.shown, closeTo(1, 1e-6));
    },
  );

  testWidgets(
    'Given v1 given the window, P9 open on it, its element showing, which the page finds as its Try it rule, '
    'when its threads stand beside it, '
    "then P9's card says it is on that rule, at its state.",
    (tester) async {
      final web = webWith()..questionsOn['9'] = PagesPage.ruleText;
      await startWithPage(tester, twoNotesBackend(), web);
      await openPageExpanded(tester);

      await openThreads(tester);

      expect(
        find.descendant(
          of: p9Card,
          matching: find.text('On “${PagesPage.ruleText}” · From the card'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given v1 given the window, P9 open on it, its element showing, which the page finds nothing for, '
    'when its threads stand beside it, '
    "then P9's card says its state alone.",
    (tester) async {
      await startWithPage(tester, twoNotesBackend(), webWith());
      await openPageExpanded(tester);

      await openThreads(tester);

      expect(
        find.descendant(of: p9Card, matching: find.text('From the card')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given v1 docked beside the chat, P9 and your two open notes, '
    'when it shows, '
    "then the bar's Threads shows its icon and how many wait on you, P9 alone, but not its word.",
    (tester) async {
      await startWithPage(tester, twoNotesBackend(), webWith());

      await openPageIn(tester);

      expect(inPageBar(find.text('Threads')), findsNothing);
      expect(inPageBar(find.text('1')), findsOneWidget);
    },
  );

  testWidgets('Given v1 docked beside the chat, P9 and your two open notes, '
      'when it shows, then no card stands beside the page.', (tester) async {
    await startWithPage(tester, twoNotesBackend(), webWith());

    await openPageIn(tester);

    expect([n4Card, p9Card, n1Card].map((card) => card.evaluate().length), [
      0,
      0,
      0,
    ]);
  });

  group(
    "Given v1 given the window, its threads beside it, P9 and your two open notes, n1's reply one you haven't read, n4 the newer with none,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = unreadBackend(
          thread: [PagesPage.note, PagesPage.reply, PagesPage.n4],
          unread: {'n1'},
        );
        web = webWith();
      });

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      testWidgets('when it shows, '
          "then the dot marks n1's folded card alone.", (tester) async {
        await show(tester);

        expect(
          find.descendant(of: n1Card, matching: unreadDot),
          findsOneWidget,
        );
        expect(unreadDots, findsOneWidget);
      });

      testWidgets('when it shows, '
          "then the window doesn't read n1's replies.", (tester) async {
        await show(tester);

        expect(backend.pageReads, isEmpty);
      });

      testWidgets("when n1's card is clicked, "
          "then the window reads n1's replies.", (tester) async {
        await show(tester);

        await tester.tap(n1Card);
        await letPageSettle(tester);

        expect(backend.pageReads, [(PagesPage.id, 'n1')]);
      });

      testWidgets("when n1's card is clicked, "
          'then the dot marks its reply in its whole card.', (tester) async {
        await show(tester);

        await tester.tap(n1Card);
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: n1Card,
            matching: find.text(PagesPage.reply.words!, findRichText: true),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: n1Card, matching: unreadDot),
          findsOneWidget,
        );
      });

      testWidgets("when n1's card is clicked and then the margin around it, "
          'then n1 folds with no dot.', (tester) async {
        await show(tester);
        await tester.tap(n1Card);
        await letPageSettle(tester);

        await tester.tapAt(tester.getTopLeft(n1Card) + const Offset(0, -20));
        await letPageSettle(tester);

        expect(
          find.descendant(of: n1Card, matching: find.text('1 reply')),
          findsOneWidget,
        );
        expect(unreadDots, findsNothing);
      });

      testWidgets("when another device reads n1's replies, "
          "then n1's card carries no dot.", (tester) async {
        await show(tester);

        await backend.readPageNote(PagesPage.id, 'n1');
        await letPageSettle(tester);

        expect(unreadDots, findsNothing);
      });
    },
  );

  testWidgets(
    'Given v1 given the window, its threads beside it, P9 and your two open notes, every reply in them read, '
    "when n1's agent replies in it again, "
    "then the dot marks n1's folded card.",
    (tester) async {
      final backend = unreadBackend(
        thread: PagesPage.v1TwoNotes.thread,
        unread: const {},
      );
      await startWithPage(tester, backend, webWith());
      await openPageExpanded(tester);
      await openThreads(tester);

      backend.replyInPageNote(PagesPage.id, 'n1', 'And on the phone, a sheet.');
      await letPageSettle(tester);

      expect(find.descendant(of: n1Card, matching: unreadDot), findsOneWidget);
    },
  );

  group(
    "Given v1 given the window, P9 and your two open notes, n4 the newer with a reply you haven't read, focused in the margin,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = unreadBackend(
          thread: [...PagesPage.v1TwoNotes.thread, PagesPage.n4Reply],
          unread: {'n4'},
        );
      });

      testWidgets('when it shows, '
          "then the window reads n4's replies.", (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPageExpanded(tester, shows: const PageNoteShows('n4'));

        expect(backend.pageReads, [(PagesPage.id, 'n4')]);
      });

      testWidgets('when it shows, '
          "then the dot marks n4's reply in its whole card.", (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPageExpanded(tester, shows: const PageNoteShows('n4'));

        expect(
          find.descendant(
            of: n4Card,
            matching: find.text(PagesPage.n4Reply.words!, findRichText: true),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: n4Card, matching: unreadDot),
          findsOneWidget,
        );
      });
    },
  );

  group('Given v1 docked beside the chat, P9 and your two open notes, '
      "n1's reply one you haven't read,", () {
    late FakeBackend backend;

    setUp(() {
      backend = unreadBackend(
        thread: [PagesPage.note, PagesPage.reply, PagesPage.n4],
        unread: {'n1'},
      );
    });

    testWidgets('when Threads is opened, '
        "then in the margin the dot marks n1's folded card alone.", (
      tester,
    ) async {
      await startWithPage(tester, backend, webWith());
      await openPageIn(tester);

      await openThreads(tester);

      expect(find.descendant(of: n1Card, matching: unreadDot), findsOneWidget);
      expect(n4Card, findsOneWidget);
      expect(find.descendant(of: n4Card, matching: unreadDot), findsNothing);
    });

    testWidgets("when Threads is opened and n1's card is clicked, "
        "then the window reads n1's replies.", (tester) async {
      await startWithPage(tester, backend, webWith());
      await openPageIn(tester);
      await openThreads(tester);

      await tester.tap(n1Card);
      await letPageSettle(tester);

      expect(backend.pageReads, [(PagesPage.id, 'n1')]);
    });

    testWidgets("when Threads is opened and n1's card is clicked, "
        'then the dot marks its reply in its thread.', (tester) async {
      await startWithPage(tester, backend, webWith());
      await openPageIn(tester);
      await openThreads(tester);

      await tester.tap(n1Card);
      await letPageSettle(tester);

      final dot = tester.getCenter(unreadDots);
      final reply = tester.getRect(
        inPage(find.text(PagesPage.reply.words!, findRichText: true)),
      );
      expect(dot.dx, lessThan(reply.left));
      expect(dot.dy, inInclusiveRange(reply.top, reply.bottom));
    });
  });

  /// Your note n1 on the page's rule, at [address], none as a version before
  /// A734 kept for a page's own start.
  PageEntry n1At(String? address) => PageEntry(
    kind: PageEntryKind.note,
    at: PagesPage.note.at,
    id: 'n1',
    note: 'n1',
    words: PagesPage.noteWords,
    version: 1,
    path: PagesPage.rulePath,
    text: PagesPage.ruleText,
    address: address,
  );

  /// Shows [web]'s page, made from the kit, given the window, [note] the only
  /// one on it, its threads beside it.
  Future<void> showDrawings(
    WidgetTester tester,
    FakePageWeb web, {
    required PageEntry note,
  }) async {
    await startWithPage(
      tester,
      unreadBackend(thread: [note], unread: const {}),
      web,
    );
    await openPageExpanded(tester);
    await openThreads(tester);
  }

  testWidgets(
    "Given a page made from the kit, its threads beside it, n1 on the rule in its drawing The code at Today, and The code at Reading a change since, then The path at its own Today, "
    "when n1's card is clicked, "
    'then The code is at Today again, the page not loaded anew.',
    (tester) async {
      final web = webWith()..drawsTwo();
      await showDrawings(tester, web, note: n1At('#code-a'));
      web.shown
        ..picks('#code-b', name: 'Reading a change')
        ..picks('#path-a', name: 'Today');
      await letPageSettle(tester);

      await tester.tap(n1Card);
      await letPageSettle(tester);

      expect(
        (
          state: web.shown.stateOf(PagesPage.rulePath),
          loads: web.shown.loads.length,
        ),
        (state: '#code-a', loads: 1),
      );
    },
  );

  group(
    'Given a page made from the kit, its threads beside it, n1 on the rule in its drawing The code at Today, and The path at Folded since,',
    () {
      late FakePageWeb web;

      setUp(() => web = webWith()..drawsTwo());

      Future<void> show(WidgetTester tester) async {
        await showDrawings(tester, web, note: n1At('#code-a'));
        web.shown.picks('#path-b', name: 'Folded');
        await letPageSettle(tester);
      }

      testWidgets("when n1's card is clicked, "
          'then the page rings the rule where it stands, and goes nowhere.', (
        tester,
      ) async {
        await show(tester);

        await tester.tap(n1Card);
        await letPageSettle(tester);

        expect(
          (
            rings: web.shown.layers.last.ring?.path,
            went: web.shown.wentTo.length,
          ),
          (rings: PagesPage.rulePath, went: 0),
        );
      });

      testWidgets('when n1 is opened from its chat, '
          'then the page goes to the rule, and to no other state.', (
        tester,
      ) async {
        await show(tester);

        await openPageExpanded(tester, shows: const PageNoteShows('n1'));

        final went = web.shown.wentTo.lastOrNull;
        expect(
          (state: went?.address, on: went?.path),
          (state: null, on: PagesPage.rulePath),
        );
      });
    },
  );

  testWidgets(
    'Given a page made from the kit, its threads beside it, n1 on the rule in its drawing The code since before a note kept its state, and no state picked since, '
    "when n1's card is clicked, "
    'then the page rings the rule where it stands, and goes nowhere.',
    (tester) async {
      final web = webWith()..drawsTwo();
      await showDrawings(tester, web, note: n1At(null));

      await tester.tap(n1Card);
      await letPageSettle(tester);

      expect(
        (
          rings: web.shown.layers.last.ring?.path,
          went: web.shown.wentTo.length,
          loads: web.shown.loads.length,
        ),
        (rings: PagesPage.rulePath, went: 0, loads: 1),
      );
    },
  );

  testWidgets(
    'Given a page made from the kit, its threads beside it, P9 on its heading, in neither of its drawings, and The code at Reading a change, '
    "when P9's card is clicked, "
    'then The code stays at Reading a change.',
    (tester) async {
      final web = webWith()..drawsTwo();
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          questions: [
            Decision(
              id: PagesPage.p9.id,
              project: PagesPage.p9.project,
              topic: PagesPage.p9.topic,
              code: PagesPage.p9.code,
              chat: PagesPage.p9.chat,
              state: DecisionState.waiting,
              kind: PagesPage.p9.kind,
              latestVersion: 1,
              openedAt: PagesPage.p9.openedAt,
              pageOn: 'h1',
            ),
          ],
        ),
        web,
      );
      await openPageExpanded(tester);
      await openThreads(tester);
      web.shown.picks('#code-b', name: 'Reading a change');
      await letPageSettle(tester);

      await tester.tap(p9Card);
      await letPageSettle(tester);

      expect(web.shown.stateOf(PagesPage.rulePath), '#code-b');
    },
  );

  group(
    'Given a page made from the kit, its threads beside it, n1 on the rule in its drawing The code since before a note kept its state, and The code at Reading a change,',
    () {
      late FakePageWeb web;

      setUp(() => web = webWith()..drawsTwo());

      Future<void> show(WidgetTester tester) async {
        await showDrawings(tester, web, note: n1At(null));
        web.shown.picks('#code-b', name: 'Reading a change');
        await letPageSettle(tester);
      }

      testWidgets(
        "when n1's card is clicked, "
        'then the page is loaded anew, The code at Today, and goes to the rule.',
        (tester) async {
          await show(tester);

          await tester.tap(n1Card);
          await letPageSettle(tester);

          expect(
            (
              state: web.shown.stateOf(PagesPage.rulePath),
              on: web.shown.wentTo.lastOrNull?.path,
            ),
            (state: '#code-a', on: PagesPage.rulePath),
          );
        },
      );

      testWidgets(
        "when a new note is begun on another rule there, and n1's card is clicked, "
        "then the page, loaded anew, still follows the new note's rule.",
        (tester) async {
          await show(tester);
          web.shown.tell(
            PageNoteClick(
              path: PagesPage.n4.path!,
              tag: 'li',
              text: PagesPage.n4.text!,
              rect: n4Rule,
              viewport: web.shown.sizes.last,
              address: '#code-b',
              name: 'Reading a change',
            ),
          );
          await letPageSettle(tester);

          await tester.tap(n1Card);
          await letPageSettle(tester);

          expect(
            (
              loads: web.shown.loads.length,
              follows: web.shown.anchors.lastOrNull,
            ),
            (loads: 2, follows: PagesPage.n4.path),
          );
        },
      );
    },
  );
}
