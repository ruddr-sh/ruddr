import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageList, PageNoteShows, ThreadList;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';

import '../support/app.dart' show deliver, mouseIn, turnWheel;
import '../support/captures.dart' show desktopDrawing;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/threads.dart' hide lineOf;
import 'chat_threads_test.dart' show headingOf;
import 'page_margin_test.dart'
    show endsBeside, lineOf, n1Card, n4Card, onScreen;
import 'page_one_margin_test.dart'
    show marginBackend, marginWeb, n1At, resolvedBackend, resolvedTab;
import 'thread_fold_test.dart' show longN4Reply, n4Head;

// Beside a page, one controller places the cards (threads.md; patches/c6,
// area 8), and the chat's Threads panel shares its card rules: the card
// the pointer moves onto stays where it stands, and a card that moves
// under a still pointer isn't rested on; a click anywhere on a card opens
// it, and anywhere on it open folds it, but in its box, which takes its
// own; Escape folds it too; a peek shows no box; opening it scrolls the
// page to its element, gliding but under reduced motion, and a rest never
// does; its link to its element shows as it peeks; cards keep their
// elements' order as one opens; the wheel, or a touchpad, over a thread
// taller than its room scrolls it alone, over its head too, and the page
// only where the scroll began with the thread at that end (A694);
// Resolved is a filter at the margin's head, and choosing one that
// doesn't show the thread open folds it; and a reply that comes in grows
// its card whole, as a click opens it, never moving the card the pointer
// rests on, nor the one you clicked (L310).

/// Clicks the mouse at [at], once it's there, and lets what that moves
/// end.
Future<void> clickAt(WidgetTester tester, TestGesture mouse, Offset at) async {
  await mouse.moveTo(at);
  await mouse.down(at);
  await mouse.up();
  await letPageSettle(tester);
}

/// n4's agent's reply as it comes in, after the one it had.
final n4Answer = PageEntry(
  kind: PageEntryKind.reply,
  at: DateTime(2026, 11, 6, 14, 30),
  id: 'n7',
  note: 'n4',
  words: 'And the phone shows it under the sheet.',
);

/// A long answer of Design pages' agent in A context with no window, after
/// the reply it had.
final longAnswer = AgentMessage(
  id: 'thread:1:m3',
  at: Threaded.at(15, 55),
  text: [
    for (var line = 1; line <= 12; line++) 'Line $line of the answer',
  ].join('\n'),
);

/// The margin's filter's All.
Finder get allTab => inMargin(find.text('All'));

/// The chat's Threads panel's filter's [label].
Finder panelTab(String label) =>
    find.descendant(of: find.byType(ChatThreads), matching: find.text(label));

void main() {
  readsSemantics();

  group(
    'Given v1 given the window, its threads beside it, P9 and P10 open on it, P10 at the Try it state, and your two open notes, n1 pushed down under P9,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = marginBackend();
        web = marginWeb();
      });

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      testWidgets(
        "when n1's card is clicked and the page scrolls as it's asked, "
        "then n1's element stands level with its card, which stayed where it opened.",
        (tester) async {
          await show(tester);
          final mouse = await mouseIn(tester);
          await clickAt(tester, mouse, tester.getCenter(n1Card));
          final opened = tester.getTopLeft(n1Card).dy;

          web.shown.scrollBy(web.shown.scrolledDown.single.by);
          await letPageSettle(tester);

          expect(
            (
              card: tester.getTopLeft(n1Card).dy,
              element: onScreen(tester, web.shown.notePlaces['n1']!).top,
            ),
            (card: opened, element: opened),
          );
        },
      );

      testWidgets("when the pointer rests on n1's card, "
          'then the page is asked to scroll nowhere.', (tester) async {
        await show(tester);

        await restOn(tester, n1Card);
        await letPageSettle(tester);

        expect(web.shown.scrolledDown, isEmpty);
      });

      testWidgets("when the pointer rests on n1's card, "
          'then a line goes from it to its element.', (tester) async {
        await show(tester);

        await restOn(tester, n1Card);
        await letPageSettle(tester);

        expect(lineOf(tester)?.end, endsBeside(onScreen(tester, n1At)));
      });

      testWidgets(
        "when the pointer stands still under n1's card and the page scrolls it there, twice a rest's time, "
        "then n1's card stays at its line.",
        (tester) async {
          await show(tester);
          final mouse = await mouseIn(tester);
          final below = tester.getBottomLeft(n1Card) + const Offset(40, 40);
          await mouse.moveTo(below);
          await tester.pump();
          final line = tester.getSize(n1Card).height;

          web.shown.scrollBy(-60);
          await tester.pump();
          await tester.pump(Motion.cardRest * 2);
          await settle(tester);

          expect(
            (
              under: tester.getRect(n1Card).contains(below),
              tall: tester.getSize(n1Card).height,
            ),
            (under: true, tall: line),
          );
        },
      );

      testWidgets(
        "when the page scrolls n1's card under the still pointer and the pointer then moves on it, "
        "then n1's card opens.",
        (tester) async {
          await show(tester);
          final mouse = await mouseIn(tester);
          final below = tester.getBottomLeft(n1Card) + const Offset(40, 40);
          await mouse.moveTo(below);
          await tester.pump();
          final line = tester.getSize(n1Card).height;
          web.shown.scrollBy(-60);
          await tester.pump();
          await tester.pump(Motion.cardRest * 2);
          await settle(tester);

          await mouse.moveTo(below + const Offset(4, 0));
          await tester.pump(Motion.cardRest);
          await settle(tester);

          expect(tester.getSize(n1Card).height, greaterThan(line));
        },
      );

      testWidgets(
        "when n4's card is clicked and then its reply's words, a double click's time later, "
        'then it folds to its line, the margin at its threads.',
        (tester) async {
          await show(tester);
          final mouse = await mouseIn(tester);
          await clickAt(tester, mouse, tester.getCenter(n4Card));
          final line = tester.getSize(n4Card).height;
          await tester.pump(kDoubleTapTimeout);
          final words = find
              .descendant(
                of: n4Card,
                matching: find.textContaining(
                  'who opened it',
                  findRichText: true,
                ),
              )
              .first;

          await clickAt(tester, mouse, tester.getCenter(words));
          await tester.pump(kDoubleTapTimeout);
          await letPageSettle(tester);

          expect(
            (
              shows: panelOf(tester).pageShows,
              tall: tester.getSize(n4Card).height < line,
            ),
            (shows: const PageList(), tall: true),
          );
        },
      );

      testWidgets("when n4's card is clicked and then its field, "
          'then it stays open, its thread showing.', (tester) async {
        await show(tester);
        final mouse = await mouseIn(tester);
        await clickAt(tester, mouse, tester.getCenter(n4Card));
        await tester.pump(kDoubleTapTimeout);

        await clickAt(
          tester,
          mouse,
          tester.getCenter(
            find.descendant(of: n4Card, matching: find.byType(EditableText)),
          ),
        );
        await tester.pump(kDoubleTapTimeout);
        await letPageSettle(tester);

        expect(panelOf(tester).pageShows, PageNoteShows('n4'));
      });

      testWidgets("when n4's card is clicked and then n1's, "
          "then n1's opens as n4's folds, one thread open at the most.", (
        tester,
      ) async {
        await show(tester);
        final mouse = await mouseIn(tester);
        await clickAt(tester, mouse, tester.getCenter(n4Card));
        await tester.pump(kDoubleTapTimeout);

        await clickAt(tester, mouse, tester.getCenter(n1Card));

        expect(panelOf(tester).pageShows, PageNoteShows('n1'));
      });

      testWidgets(
        "when n4's card is clicked and the margin's Resolved is then chosen, "
        "then n4's card leaves the margin, no thread open.",
        (tester) async {
          await show(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);

          await tester.tap(resolvedTab);
          await letPageSettle(tester);

          expect(
            (cards: n4Card.evaluate().length, shows: panelOf(tester).pageShows),
            (cards: 0, shows: const PageList()),
          );
        },
      );

      testWidgets(
        "when n4's card is clicked, a reply typed in its box, and the page scrolled past both notes' elements, "
        "then n1's card piles under n4's, in their elements' order.",
        (tester) async {
          await show(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);
          await tester.enterText(
            find.descendant(of: n4Card, matching: find.byType(EditableText)),
            'I will check this.',
          );
          await letPageSettle(tester);

          web.shown.scrollBy(web.shown.notePlaces['n1']!.bottom);
          await letPageSettle(tester);

          expect(
            tester.getTopLeft(n1Card).dy,
            greaterThanOrEqualTo(tester.getBottomLeft(n4Card).dy),
          );
        },
      );

      testWidgets(
        "when n4's card is clicked, a draft of 16 lines typed in its box, and the wheel turned over its head, "
        'then the page is asked to scroll once more.',
        (tester) async {
          await show(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);
          await tester.enterText(
            find.descendant(of: n4Card, matching: find.byType(EditableText)),
            [
              for (var line = 1; line <= 16; line++) 'Draft line $line',
            ].join('\n'),
          );
          await letPageSettle(tester);
          final asked = web.shown.wheels.length;

          await turnWheel(tester, tester.getCenter(n4Head), -120);
          await letPageSettle(tester);

          expect(web.shown.wheels.length - asked, 1);
        },
      );

      testWidgets("when the margin's Resolved is chosen, "
          'then it says it has no resolved threads.', (tester) async {
        await show(tester);

        await tester.tap(resolvedTab);
        await letPageSettle(tester);

        expect(inMargin(find.text('No resolved threads')), findsOneWidget);
      });

      // The owner, 2026-12-02: "When the answer comes, we want the card to
      // expand as expected, so it is readable" (L310).
      testWidgets(
        "when n4's card is clicked whole and its agent's answer comes in, "
        'then its card holds its whole thread, the answer uncut in it.',
        (tester) async {
          await show(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);

          tellN4(backend, [n4Answer]);
          await deliver(tester);
          await settle(tester);

          expect(shownWhole(tester), (scrolls: false, answerUncut: true));
        },
      );

      testWidgets(
        "when n4's card is clicked whole and its agent's answer comes in, resolving n4, "
        'then its card holds its whole thread, the answer uncut in it.',
        (tester) async {
          await show(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);

          tellN4(backend, [
            n4Answer,
            PageEntry(
              kind: PageEntryKind.resolve,
              at: DateTime(2026, 11, 6, 14, 31),
              note: 'n4',
              upTo: 4,
            ),
          ]);
          await deliver(tester);
          await settle(tester);

          expect(shownWhole(tester), (scrolls: false, answerUncut: true));
        },
      );

      testWidgets(
        "when n4's card is clicked whole, its agent's answer comes in, and its card is clicked folded and whole again, "
        'then it stands as tall as the answer left it, its thread where it was.',
        (tester) async {
          await show(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);
          tellN4(backend, [n4Answer]);
          await deliver(tester);
          await settle(tester);
          final answered = (
            tall: tester.getSize(n4Card).height,
            at: n4Thread(tester).position.pixels,
          );

          await tester.tap(n4Head);
          await tester.pump(kDoubleTapTimeout);
          await letPageSettle(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);

          expect((
            tall: tester.getSize(n4Card).height,
            at: n4Thread(tester).position.pixels,
          ), answered);
        },
      );

      // "What we don't want is it pushing off of the screen a card that my
      // mouse is on or I have clicked" (the owner, 2026-12-02).
      testWidgets(
        "when n4's card is clicked whole, the pointer rests on n1's card under it, and n4's agent's answer comes in, "
        "then n1's card stays where it stood in every frame.",
        (tester) async {
          await show(tester);
          await tester.tap(n4Card);
          await letPageSettle(tester);
          await restOn(tester, n1Card);
          await settle(tester);
          final stood = tester.getTopLeft(n1Card);

          tellN4(backend, [n4Answer]);
          await deliver(tester);
          final drawn = await eachFrame(
            tester,
            motionLimit,
            () => tester.getTopLeft(n1Card),
          );

          expect(drawn.toSet(), {stood});
        },
      );

      testWidgets(
        "when n4's card is clicked whole, the pointer staying on it, and its agent's answer comes in, "
        'then its top stays where it stood in every frame.',
        (tester) async {
          await show(tester);
          final mouse = await mouseIn(tester);
          await clickAt(tester, mouse, tester.getCenter(n4Card));
          await tester.pump(kDoubleTapTimeout);
          await settle(tester);
          final stood = tester.getTopLeft(n4Card);

          tellN4(backend, [n4Answer]);
          await deliver(tester);
          final drawn = await eachFrame(
            tester,
            motionLimit,
            () => tester.getTopLeft(n4Card),
          );

          expect(drawn.toSet(), {stood});
        },
      );
    },
  );

  group(
    "Given v1 given the window, its threads beside it, and n4's card clicked whole, its thread taller than its card, at its foot,",
    () {
      late FakePageWeb web;

      setUp(() => web = marginWeb());

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, marginBackend(also: [longN4Reply]), web);
        await openPageExpanded(tester);
        await openThreads(tester);
        await tester.tap(n4Card);
        await letPageSettle(tester);
      }

      testWidgets(
        'when the wheel turns its thread back up past its start, '
        'then its thread stands at its start, and the page is asked to scroll no more.',
        (tester) async {
          await show(tester);
          final asked = web.shown.wheels.length;

          for (var notch = 0; notch < 12; notch++) {
            await turnWheel(tester, tester.getCenter(n4Card), -200);
          }
          await settle(tester);

          final thread = n4Thread(tester).position;
          expect(
            (
              atStart: thread.pixels == thread.minScrollExtent,
              pageScrolls: web.shown.wheels.length - asked,
            ),
            (atStart: true, pageScrolls: 0),
          );
        },
      );

      testWidgets(
        'when the wheel turns its thread back up to its start, and turns a notch more a second after, '
        'then the page is asked to scroll that notch (A694).',
        (tester) async {
          await show(tester);
          final asked = web.shown.wheels.length;

          for (var notch = 0; notch < 12; notch++) {
            await turnWheel(tester, tester.getCenter(n4Card), -200);
          }
          await tester.pump(const Duration(seconds: 1));
          await turnWheel(tester, tester.getCenter(n4Card), -120);
          await settle(tester);

          expect(
            [for (final turn in web.shown.wheels.skip(asked)) turn.scrollDelta],
            [const Offset(0, -120)],
          );
        },
      );

      testWidgets(
        'when two fingers on a touchpad move 40 px up over its thread, at its foot, '
        'then the page follows them, and its thread stays at its foot (A694).',
        (tester) async {
          await show(tester);
          final asked = web.shown.scrolledDown.length;
          final thread = n4Thread(tester).position;
          final fingers = await tester.createGesture(
            kind: PointerDeviceKind.trackpad,
          );
          final at = tester.getCenter(n4Card);

          await fingers.panZoomStart(at);
          await fingers.panZoomUpdate(at, pan: const Offset(0, -40));
          await fingers.panZoomEnd();
          await settle(tester);

          expect(
            (
              pageDown: web.shown.scrolledDown
                  .skip(asked)
                  .every((turn) => turn.by > 0),
              pageMoved: web.shown.scrolledDown.length > asked,
              atFoot: thread.pixels == thread.maxScrollExtent,
            ),
            (pageDown: true, pageMoved: true, atFoot: true),
          );
        },
      );

      testWidgets('when a finger flicks up over its thread, at its foot, '
          'then the page flies on down (A694).', (tester) async {
        await show(tester);

        await tester.flingFrom(
          tester.getCenter(n4Card),
          const Offset(0, -120),
          1500,
        );

        expect(web.shown.flying, greaterThan(0));
      });

      testWidgets(
        'when a finger flicks up over its thread, at its foot, and comes down on it again, '
        'then the page is told to stand (A694).',
        (tester) async {
          await show(tester);
          final at = tester.getCenter(n4Card);

          await tester.flingFrom(at, const Offset(0, -120), 1500);
          final flew = web.shown.flying;
          final finger = await tester.startGesture(at);
          final flies = web.shown.flying;
          await finger.up();

          expect((flew: flew != null, flies: flies), (flew: true, flies: null));
        },
      );

      testWidgets('when the wheel turns back up over its head, '
          'then its thread scrolls up from its foot.', (tester) async {
        await show(tester);
        final thread = n4Thread(tester).position;
        final atFoot = thread.pixels;

        await turnWheel(tester, tester.getCenter(n4Head), -200);
        await settle(tester);

        expect(thread.pixels, lessThan(atFoot));
      });

      testWidgets('when two fingers pan down a touchpad over its head, '
          'then its thread scrolls up from its foot.', (tester) async {
        await show(tester);
        final thread = n4Thread(tester).position;
        final atFoot = thread.pixels;
        final fingers = await tester.createGesture(
          kind: PointerDeviceKind.trackpad,
        );
        final head = tester.getCenter(n4Head);

        await fingers.panZoomStart(head);
        await fingers.panZoomUpdate(head, pan: const Offset(0, 120));
        await fingers.panZoomEnd();
        await settle(tester);

        expect(thread.pixels, lessThan(atFoot));
      });
    },
  );

  group(
    "Given v1 given the window, its threads beside it, n4's thread longer than its card, and n4's element by the margin's foot, under n1's,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = marginBackend(also: [longN4Reply]);
        web = marginWeb()
          ..notePlaces['n1'] = const Rect.fromLTWH(98, 215, 592, 22)
          ..notePlaces['n4'] = const Rect.fromLTWH(98, 500, 592, 22);
      });

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      testWidgets("when n4's card is clicked, "
          "then n1's card stands above n4's, in their elements' order.", (
        tester,
      ) async {
        await show(tester);

        await tester.tap(n4Card);
        await letPageSettle(tester);

        expect(
          tester.getBottomLeft(n1Card).dy,
          lessThan(tester.getTopLeft(n4Card).dy),
        );
      });

      testWidgets(
        "when n4's card is clicked as the pointer comes on it, before it peeks, and the page scrolls as it's asked, "
        "then n4's element stands level with its card, grown whole.",
        (tester) async {
          await show(tester);
          final mouse = await mouseIn(tester);
          await clickAt(tester, mouse, tester.getCenter(n4Card));

          for (final (:by, glides: _) in [...web.shown.scrolledDown]) {
            web.shown.scrollBy(by);
          }
          await letPageSettle(tester);

          expect(
            tester.getTopLeft(n4Card).dy,
            onScreen(tester, web.shown.notePlaces['n4']!).top,
          );
        },
      );

      testWidgets(
        "when n4's card is clicked as the pointer comes on it, the page scrolls as it's asked, and n4's agent's answer comes in, "
        "then n4's card stays level with its element, as tall as it stood (A337).",
        (tester) async {
          await show(tester);
          final mouse = await mouseIn(tester);
          await clickAt(tester, mouse, tester.getCenter(n4Card));
          for (final (:by, glides: _) in [...web.shown.scrolledDown]) {
            web.shown.scrollBy(by);
          }
          await letPageSettle(tester);
          final stood = tester.getSize(n4Card).height;

          tellN4(backend, [longN4Reply, n4Answer]);
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            (
              top: tester.getTopLeft(n4Card).dy,
              asTall: tester.getSize(n4Card).height >= stood,
            ),
            (
              top: onScreen(tester, web.shown.notePlaces['n4']!).top,
              asTall: true,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given v1 given the window, its threads beside it, your two open notes, n1 pushed down under P9, and the system's animations off, "
    "when n1's card is clicked, "
    'then the page is asked to scroll to n1 at once, with no glide.',
    (tester) async {
      setReducedMotion(tester);
      final web = marginWeb();
      await startWithPage(tester, marginBackend(), web);
      await openPageExpanded(tester);
      await openThreads(tester);
      final mouse = await mouseIn(tester);

      await clickAt(tester, mouse, tester.getCenter(n1Card));

      expect(
        [
          for (final (:by, :glides) in web.shown.scrolledDown)
            (down: by != 0, glides: glides),
        ],
        [(down: true, glides: false)],
      );
    },
  );

  testWidgets(
    "Given v1 given the window, its threads beside it, n4 open on it, its element 200 points down the page's window, and n1 resolved, "
    "when the margin's All is chosen, "
    "then n4's card stands level with its element, and n1's, resolved, under it in page order.",
    (tester) async {
      const n4Lower = Rect.fromLTWH(98, 200, 592, 22);
      await startWithPage(
        tester,
        resolvedBackend(),
        marginWeb()..notePlaces['n4'] = n4Lower,
      );
      await openPageExpanded(tester);
      await openThreads(tester);

      await tester.tap(allTab);
      await letPageSettle(tester);

      expect(
        (
          n4: tester.getTopLeft(n4Card).dy,
          n1Under:
              tester.getTopLeft(n1Card).dy > tester.getBottomLeft(n4Card).dy,
        ),
        (n4: onScreen(tester, n4Lower).top, n1Under: true),
      );
    },
  );

  group("Given Design pages' threads in the panel, on the desktop,", () {
    testWidgets(
      "when Done until Clear all's card is clicked whole and a long answer of its agent's comes in A context with no window, above it, "
      "then Done until Clear all's card stays where it stood in every frame.",
      (tester) async {
        final backend = Threaded.backend();
        await showThreads(tester, backend);
        await tester.tap(cardOf(Threaded.done));
        await settle(tester);
        final stood = tester.getTopLeft(cardOf(Threaded.done));

        backend
          ..tellThread(Threaded.contextReplied)
          ..writeToThread(Threaded.context.id, [longAnswer]);
        await deliver(tester);
        final drawn = await eachFrame(
          tester,
          motionLimit,
          () => tester.getTopLeft(cardOf(Threaded.done)),
        );

        expect(drawn.toSet(), {stood});
      },
    );

    // Nothing under the card you clicked or rest on moves as a card above it
    // grows, and no gap opens under it (L310, round 1).
    testWidgets(
      "when Done until Clear all's card is clicked whole and a long answer of its agent's comes in A context with no window, above it, "
      "then it and Pause beside the name's card, under it, stay where they stood in every frame.",
      (tester) async {
        final backend = Threaded.backend();
        await showThreads(tester, backend);
        await tester.tap(cardOf(Threaded.done));
        await settle(tester);
        final stood = (
          done: tester.getTopLeft(cardOf(Threaded.done)).dy,
          pause: tester.getTopLeft(cardOf(Threaded.pause)).dy,
        );

        backend
          ..tellThread(Threaded.contextReplied)
          ..writeToThread(Threaded.context.id, [longAnswer]);
        await deliver(tester);
        final drawn = await eachFrame(
          tester,
          motionLimit,
          () => (
            done: tester.getTopLeft(cardOf(Threaded.done)).dy,
            pause: tester.getTopLeft(cardOf(Threaded.pause)).dy,
          ),
        );

        expect(drawn.toSet(), {stood});
      },
    );

    testWidgets(
      'when its Resolved is chosen, '
      'then its four resolved threads stand under no head, the latest first.',
      (tester) async {
        await showThreads(tester, Threaded.backend());

        await tester.tap(panelTab('Resolved'));
        await settle(tester);

        final tops = [
          for (final thread in Threaded.resolved.reversed)
            tester.getTopLeft(cardOf(thread)).dy,
        ];
        expect(tops, orderedEquals([...tops]..sort()));
        expect(headingOf('Answered'), findsNothing);
      },
    );

    testWidgets(
      'when its All is chosen, '
      'then its resolved threads stand under Answered, by their time, after Pause beside the name.',
      (tester) async {
        // Tall enough for all of them to be in sight at once.
        await showThreads(
          tester,
          Threaded.backend(),
          size: Size(desktopDrawing.width, 2 * desktopDrawing.height),
        );

        await tester.tap(panelTab('All'));
        await settle(tester);

        final tops = [
          tester.getTopLeft(headingOf('Answered')).dy,
          tester.getTopLeft(cardOf(Threaded.pause)).dy,
          for (final thread in Threaded.resolved.reversed)
            tester.getTopLeft(cardOf(thread)).dy,
        ];
        expect(tops, orderedEquals([...tops]..sort()));
      },
    );

    testWidgets(
      "when A context with no window's card is clicked and then its first message's words, a double click's time later, "
      'then it folds, unfocused.',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await clickAt(
          tester,
          mouse,
          tester.getCenter(cardOf(Threaded.context)),
        );
        await tester.pump(kDoubleTapTimeout);
        final words = find
            .descendant(
              of: cardOf(Threaded.context),
              matching: find.text('Good. And the phone?', findRichText: true),
            )
            .first;

        await clickAt(tester, mouse, tester.getCenter(words));
        await tester.pump(kDoubleTapTimeout);
        await settle(tester);

        expect(
          (
            shows: panelOf(tester).threadShows,
            look: lookOf(tester, Threaded.context),
          ),
          (shows: const ThreadList(), look: ThreadCardLook.open),
        );
      },
    );

    testWidgets(
      "when A context with no window's card is clicked and then its box, "
      'then it stays whole, focused.',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await clickAt(
          tester,
          mouse,
          tester.getCenter(cardOf(Threaded.context)),
        );
        await tester.pump(kDoubleTapTimeout);

        await clickAt(
          tester,
          mouse,
          tester.getCenter(
            find.descendant(
              of: cardOf(Threaded.context),
              matching: find.byType(ThreadBox),
            ),
          ),
        );
        await tester.pump(kDoubleTapTimeout);
        await settle(tester);

        expect(lookOf(tester, Threaded.context), ThreadCardLook.whole);
      },
    );

    testWidgets("when A context with no window's box is tapped, "
        'then its card stays open at its first and last messages, not whole.', (
      tester,
    ) async {
      await showThreads(tester, Threaded.backend());

      await tester.tap(
        find.descendant(
          of: cardOf(Threaded.context),
          matching: find.byType(EditableText),
        ),
      );
      await settle(tester);

      expect(lookOf(tester, Threaded.context), ThreadCardLook.open);
    });

    testWidgets(
      "when A context with no window's box is clicked, a reply typed there, and the pointer rests on it, "
      'then its box stays, the keyboard in it with the reply.',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final box = find.descendant(
          of: cardOf(Threaded.context),
          matching: find.byType(EditableText),
        );
        final mouse = await mouseIn(tester);
        await clickAt(tester, mouse, tester.getCenter(box));

        tester.testTextInput.enterText('I can check this next.');
        await tester.pump(Motion.cardRest);
        await settle(tester);

        final editor = tester.widget<EditableText>(box);
        expect(
          (focus: editor.focusNode.hasFocus, reply: editor.controller.text),
          (focus: true, reply: 'I can check this next.'),
        );
      },
    );

    testWidgets(
      "when Done until Clear all's card is clicked and Escape is then pressed, "
      'then it folds to its line.',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        await tapThenSettle(tester, cardOf(Threaded.done));

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(lookOf(tester, Threaded.done), ThreadCardLook.line);
      },
    );

    testWidgets(
      "when A context with no window's card is clicked and the panel's Resolved is then chosen, "
      'then its card leaves the panel, no thread open.',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        await tapThenSettle(tester, cardOf(Threaded.context));

        await tester.tap(panelTab('Resolved'));
        await settle(tester);

        expect(
          (
            cards: cardOf(Threaded.context).evaluate().length,
            shows: panelOf(tester).threadShows,
          ),
          (cards: 0, shows: const ThreadList()),
        );
      },
    );

    testWidgets(
      "when Pause beside the name's card is clicked and its agent's reply comes in, its latest of all, "
      'then its card stays where it opened.',
      (tester) async {
        final backend = Threaded.backend();
        await showThreads(tester, backend);
        final card = cardOf(Threaded.pause);
        await tapThenSettle(tester, card);
        final opened = tester.getTopLeft(card);
        final replyAt = Threaded.at(15, 55);
        final pause = Threaded.pause;

        backend
          ..writeToThread(pause.id, [
            AgentMessage(id: 'pause-ready', at: replyAt, text: 'It is ready.'),
          ])
          ..tellThread(
            ChatThread(
              id: pause.id,
              chat: pause.chat,
              number: pause.number,
              topic: pause.topic,
              openedAt: pause.openedAt,
              fromItem: pause.fromItem,
              fromAt: pause.fromAt,
              replies: pause.replies + 1,
              lastAt: replyAt,
              yoursIn: true,
              lastByAgent: true,
              agentAt: replyAt,
              readAt: pause.readAt,
            ),
          );
        await deliver(tester);
        await settle(tester);

        expect(tester.getTopLeft(card), opened);
      },
    );
  });
}

/// The scroll of n4's thread in its card.
ScrollableState n4Thread(WidgetTester tester) => tester.state(
  find.descendant(
    of: find.descendant(of: n4Card, matching: find.byType(FollowsFoot)),
    matching: find.byType(Scrollable),
  ),
);

/// Tells the page's view with n4's thread grown by [after], past its reply,
/// as the server tells it once n4's agent answers.
void tellN4(FakeBackend backend, List<PageEntry> after) => backend.tellPage(
  PagesPage.id,
  AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [
      PagesPage.note,
      PagesPage.reply,
      PagesPage.addIt,
      PagesPage.n4,
      PagesPage.n4Reply,
      ...after,
    ],
  ),
);

/// Whether n4's card's thread scrolls, rather than standing whole in it,
/// and whether [n4Answer]'s words show uncut in its card.
({bool scrolls, bool answerUncut}) shownWhole(WidgetTester tester) {
  final thread = n4Thread(tester).position;
  final answer = find
      .descendant(
        of: n4Card,
        matching: find.textContaining(n4Answer.words!, findRichText: true),
      )
      .last;
  final drawn = tester.getRect(answer);
  return (
    scrolls: thread.maxScrollExtent > thread.minScrollExtent,
    answerUncut: uncutOf(tester, answer).intersect(drawn) == drawn,
  );
}
