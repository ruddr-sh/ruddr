import 'dart:ui' show Rect;

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart' show NameField;
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListSection;
import 'package:ruddr_flutter/src/shell/margin.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_threads_test.dart' show headingOf, longReply;
import 'page_margin_test.dart' show n1Card, n4Card, p9Card;
import 'page_one_margin_test.dart' show marginBackend, marginWeb;
import 'thread_hover_test.dart' show showThreads;

// Folding a card in a margin (threads.md, *A thread opens whole in its
// card* and *Beside a page, one controller places the cards*; patches/c6):
// a click anywhere on an open card, outside its title, its box and its
// icons, folds it to the form it rests in, the cards below closing up to
// it; and a card the pointer leaves folds toward its edge nearest the
// pointer, the cards past its other edge that stood against it following
// it in, so that none is left far away, and one that stood apart staying,
// so that none jumps (L170), the card the pointer moved onto
// anchored where it stands; once the pointer leaves the margin, every card
// goes back to its place (L268).

/// The group head [name]'s card in the Threads panel.
Finder groupCard(String name) =>
    find.ancestor(of: headingOf(name), matching: find.byType(ListSection));

/// A point on [thread]'s card's head, past its title's words, where no
/// title or icon takes the click.
Offset besideTitle(WidgetTester tester, ChatThread thread) {
  final title = tester.getRect(headOfCard(thread));
  return Offset(title.right + 12, title.center.dy);
}

/// Clicks with [mouse] at [at], and lets what that moves end, the mouse
/// staying there.
Future<void> clickAt(WidgetTester tester, TestGesture mouse, Offset at) async {
  await mouse.moveTo(at);
  await mouse.down(at);
  await mouse.up();
  await settle(tester);
}

/// The room between [upper]'s foot and [lower]'s top, as drawn.
double gapBetween(WidgetTester tester, Finder upper, Finder lower) =>
    tester.getTopLeft(lower).dy - tester.getBottomLeft(upper).dy;

/// A page web whose page shows n1's element at [n1], n4's at [n4] and P9's
/// at [p9], at its card's state, as [marginWeb]'s does.
FakePageWeb webAt({required Rect n1, required Rect n4, required Rect p9}) =>
    FakePageWeb()
      ..notePlaces.addAll({'n4': n4, 'n1': n1})
      ..questionPlaces['9'] = p9
      ..stateNames.addAll({'#d-card': 'From the card', '#d-tryit': 'Try it'});

/// v1 given the window as [web] places its elements, its threads beside
/// it, and the pointer resting on n4's card until it peeks: the mouse,
/// staying there.
Future<TestGesture> peekN4(WidgetTester tester, FakePageWeb web) async {
  await startWithPage(tester, marginBackend(), web);
  await openPageExpanded(tester);
  await openThreads(tester);
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(n4Card));
  await tester.pump(Motion.cardRest);
  await settle(tester);
  return mouse;
}

/// Design pages with a reply of yours 40 lines long in Done until Clear
/// all, still Answered, opened whole in its card from its line in the
/// chat, taller than the panel, Pause beside the name's card under it.
Future<void> showDoneWhole(WidgetTester tester) async {
  final backend = Threaded.backend();
  backend.writeToThread(Threaded.done.id, [longReply]);
  await startThreaded(tester, backend);
  await tapThenSettle(tester, lineOf(Threaded.done));
}

/// A reply of n4's agent 40 lines long, which makes n4's thread taller than
/// its card.
final longN4Reply = PageEntry(
  kind: PageEntryKind.reply,
  at: DateTime(2026, 11, 6, 14, 20),
  id: 'n6',
  note: 'n4',
  words: [
    for (var line = 1; line <= 40; line++) 'Line $line of the reply',
  ].join('\n'),
);

/// v1 given the window, its threads beside it, with n4's long reply, and
/// n4's card clicked, whole.
Future<void> showN4Whole(WidgetTester tester) async {
  await startWithPage(tester, marginBackend(also: [longN4Reply]), marginWeb());
  await openPageExpanded(tester);
  await openThreads(tester);
  await tester.tap(n4Card);
  await letPageSettle(tester);
}

/// n4's head in its card: what it's on.
Finder get n4Head => find.descendant(of: n4Card, matching: find.byType(CardOn));

void main() {
  readsSemantics();

  group(
    "Given Design pages with Done until Clear all whole in its card, taller than the panel,",
    () {
      testWidgets('when its head is clicked past its title, '
          'then it folds to its line.', (tester) async {
        await showDoneWhole(tester);
        final mouse = await mouseIn(tester);

        await clickAt(tester, mouse, besideTitle(tester, Threaded.done));

        expect(lookOf(tester, Threaded.done), ThreadCardLook.line);
      });

      testWidgets(
        'when its head is clicked past its title, '
        "then Pause beside the name's card, the next, stands one gap under its line, inside the margin.",
        (tester) async {
          await showDoneWhole(tester);
          final mouse = await mouseIn(tester);

          await clickAt(tester, mouse, besideTitle(tester, Threaded.done));

          expect(
            (
              gap: gapBetween(
                tester,
                cardOf(Threaded.done),
                cardOf(Threaded.pause),
              ),
              inside:
                  tester.getBottomLeft(cardOf(Threaded.pause)).dy <=
                  tester.getBottomLeft(find.byType(MarginCards)).dy,
            ),
            (gap: marginGap, inside: true),
          );
        },
      );

      testWidgets(
        'when its head is clicked past its title, '
        'then it keeps its top, under the pointer, in every frame as it folds.',
        (tester) async {
          await showDoneWhole(tester);
          final top = tester.getTopLeft(cardOf(Threaded.done)).dy;
          final mouse = await mouseIn(tester);
          final at = besideTitle(tester, Threaded.done);
          await mouse.moveTo(at);
          await settle(tester);

          await mouse.down(at);
          await mouse.up();
          final tops = await eachFrame(
            tester,
            motionLimit,
            () => tester.getTopLeft(cardOf(Threaded.done)).dy,
          );

          expect(tops.toSet(), {top});
        },
      );

      testWidgets(
        'when its head is clicked past its title and the pointer rests there twice as long as a card takes to open, '
        'then it stays at its line.',
        (tester) async {
          await showDoneWhole(tester);
          final mouse = await mouseIn(tester);
          await clickAt(tester, mouse, besideTitle(tester, Threaded.done));

          await tester.pump(Motion.cardRest * 2);
          await settle(tester);

          expect(lookOf(tester, Threaded.done), ThreadCardLook.line);
        },
      );

      testWidgets(
        "when its head is clicked past its title, and then its line again past a double click's time, "
        'then it opens whole again.',
        (tester) async {
          await showDoneWhole(tester);
          final mouse = await mouseIn(tester);
          await clickAt(tester, mouse, besideTitle(tester, Threaded.done));

          await tester.pump(kDoubleTapTimeout);
          await clickAt(tester, mouse, besideTitle(tester, Threaded.done));

          expect(lookOf(tester, Threaded.done), ThreadCardLook.whole);
        },
      );

      testWidgets(
        'when its title is clicked, '
        'then a field to rename it opens in its head, the card still whole.',
        (tester) async {
          await showDoneWhole(tester);
          final mouse = await mouseIn(tester);

          await clickAt(
            tester,
            mouse,
            tester.getCenter(headOfCard(Threaded.done)),
          );

          expect(
            (
              field: find
                  .descendant(
                    of: cardOf(Threaded.done),
                    matching: find.byType(NameField),
                  )
                  .evaluate()
                  .length,
              look: lookOf(tester, Threaded.done),
            ),
            (field: 1, look: ThreadCardLook.whole),
          );
        },
      );
    },
  );

  group("Given Design pages' threads in the panel, on the desktop,", () {
    testWidgets(
      "when the pointer rests on Done until Clear all's card and its head is clicked past its title twice, a double click's time apart, "
      "then it folds to its line, unfocused, and Pause beside the name's card stands one gap under it.",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.done)));
        await tester.pump(Motion.cardRest);
        await settle(tester);

        await clickAt(tester, mouse, besideTitle(tester, Threaded.done));
        await tester.pump(kDoubleTapTimeout);
        await clickAt(tester, mouse, besideTitle(tester, Threaded.done));

        expect(
          (
            look: lookOf(tester, Threaded.done),
            shows: panelOf(tester).threadShows,
            gap: gapBetween(
              tester,
              cardOf(Threaded.done),
              cardOf(Threaded.pause),
            ),
          ),
          (
            look: ThreadCardLook.line,
            shows: const ThreadList(),
            gap: marginGap,
          ),
        );
      },
    );

    // The owner's case upward: Pause beside the name open, the pointer
    // moves up onto Done until Clear all's card and rests there.

    testWidgets(
      "when the pointer rests on Pause beside the name's card, moves up to Done until Clear all's and rests there, "
      "then Done until Clear all's card stays under the pointer in every frame.",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.pause)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        final pointer = tester.getCenter(cardOf(Threaded.done));

        await mouse.moveTo(pointer);
        final under = await eachFrame(
          tester,
          Motion.cardRest + motionLimit,
          () => tester.getRect(cardOf(Threaded.done)).contains(pointer),
        );

        expect(under.toSet(), {true});
      },
    );

    testWidgets(
      "when the pointer rests on Pause beside the name's card and moves up to the Answered head, "
      "then the Answered head, under the pointer, holds its place in every frame as Pause beside the name's card folds.",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.pause)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        final head = tester.getTopLeft(groupCard('Answered')).dy;

        await mouse.moveTo(tester.getCenter(groupCard('Answered')));
        final tops = await eachFrame(
          tester,
          motionLimit,
          () => tester.getTopLeft(groupCard('Answered')).dy,
        );

        expect(tops.toSet(), {head});
      },
    );

    testWidgets(
      "when the pointer rests on Pause beside the name's card and moves up to the Answered head, "
      "then Pause beside the name's card keeps its top in every frame as it folds.",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.pause)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        final top = tester.getTopLeft(cardOf(Threaded.pause)).dy;

        await mouse.moveTo(tester.getCenter(groupCard('Answered')));
        final tops = await eachFrame(
          tester,
          motionLimit,
          () => tester.getTopLeft(cardOf(Threaded.pause)).dy,
        );

        expect(tops.toSet(), {top});
      },
    );

    testWidgets(
      "when the pointer rests on Pause beside the name's card, moves up to Done until Clear all's and rests there, "
      "then in every frame until Done until Clear all's card peeks no more than a margin's gap stands between it and Pause beside the name's, and once it has, Pause beside the name's stands where it stood before the first rest (L170; threads.md, *Beside a page*: the next rest's peek takes back what the fold left).",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final place = tester.getTopLeft(cardOf(Threaded.pause)).dy;
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.pause)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        final stood = tester.getSize(cardOf(Threaded.done)).height;
        final came = tester.binding.clock.now();

        await mouse.moveTo(tester.getCenter(cardOf(Threaded.done)));
        final frames = await eachFrame(
          tester,
          Motion.cardRest + motionLimit,
          () => (
            at: tester.binding.clock.now().difference(came),
            gap: gapBetween(
              tester,
              cardOf(Threaded.done),
              cardOf(Threaded.pause),
            ),
            tall: tester.getSize(cardOf(Threaded.done)).height,
          ),
        );
        await settle(tester);
        final settled = tester.getTopLeft(cardOf(Threaded.pause)).dy;

        final unpeeked = frames.where((frame) => frame.at < Motion.cardRest);
        expect(
          (
            noneWider:
                unpeeked.isNotEmpty &&
                unpeeked.every((frame) => frame.gap <= marginGap + .01),
            peeked: frames.last.tall > stood,
            back: settled,
          ),
          (noneWider: true, peeked: true, back: place),
        );
      },
    );

    // The owner's case downward: A context with no window open, the
    // pointer moves down onto Done until Clear all's card and rests there.

    testWidgets(
      "when the pointer rests on A context with no window's card, moves down to Done until Clear all's and rests there, "
      "then Done until Clear all's card stays under the pointer in every frame.",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.context)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        final pointer = tester.getCenter(cardOf(Threaded.done));

        await mouse.moveTo(pointer);
        final under = await eachFrame(
          tester,
          Motion.cardRest + motionLimit,
          () => tester.getRect(cardOf(Threaded.done)).contains(pointer),
        );

        expect(under.toSet(), {true});
      },
    );

    testWidgets(
      "when the pointer rests on A context with no window's card and moves down to the Answered head, "
      "then the Answered head, under the pointer, holds its place in every frame as the card above it folds.",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.context)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        final head = tester.getTopLeft(groupCard('Answered')).dy;

        await mouse.moveTo(tester.getCenter(groupCard('Answered')));
        final tops = await eachFrame(
          tester,
          motionLimit,
          () => tester.getTopLeft(groupCard('Answered')).dy,
        );

        expect(tops.toSet(), {head});
      },
    );

    testWidgets(
      "when the pointer rests on A context with no window's card and moves down to the Answered head, "
      'then its card keeps its foot in every frame as it folds.',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.context)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        final foot = tester.getBottomLeft(cardOf(Threaded.context)).dy;

        await mouse.moveTo(tester.getCenter(groupCard('Answered')));
        final feet = await eachFrame(
          tester,
          motionLimit,
          () => tester.getBottomLeft(cardOf(Threaded.context)).dy,
        );

        expect(feet.toSet(), {foot});
      },
    );

    testWidgets(
      "when the pointer rests on A context with no window's card, moves down to Done until Clear all's and rests there, "
      "then in every frame until Done until Clear all's card peeks no more than a margin's gap stands between the Waiting on you head, its card and the Answered head, and one gap once they settle (L170; threads.md, *Beside a page*: the next rest's peek takes back what the fold left).",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.context)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        final stood = tester.getSize(cardOf(Threaded.done)).height;
        final came = tester.binding.clock.now();

        await mouse.moveTo(tester.getCenter(cardOf(Threaded.done)));
        final frames = await eachFrame(
          tester,
          Motion.cardRest + motionLimit,
          () => (
            at: tester.binding.clock.now().difference(came),
            gaps: [
              gapBetween(
                tester,
                groupCard('Waiting on you'),
                cardOf(Threaded.context),
              ),
              gapBetween(
                tester,
                cardOf(Threaded.context),
                groupCard('Answered'),
              ),
            ],
            tall: tester.getSize(cardOf(Threaded.done)).height,
          ),
        );

        final unpeeked = frames.where((frame) => frame.at < Motion.cardRest);
        expect(
          (
            noneWider:
                unpeeked.isNotEmpty &&
                unpeeked
                    .expand((frame) => frame.gaps)
                    .every((gap) => gap <= marginGap + .01),
            peeked: frames.last.tall > stood,
            above: frames.last.gaps.first,
            below: frames.last.gaps.last,
          ),
          (noneWider: true, peeked: true, above: marginGap, below: marginGap),
        );
      },
    );

    testWidgets(
      "when the pointer rests on A context with no window's card, moves down to Done until Clear all's, rests there and leaves the panel, "
      "then the Waiting on you head, its card and the Answered head go back to their places once they settle.",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final places = [
          tester.getTopLeft(groupCard('Waiting on you')).dy,
          tester.getTopLeft(cardOf(Threaded.context)).dy,
          tester.getTopLeft(groupCard('Answered')).dy,
        ];
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.context)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.done)));
        await tester.pump(Motion.cardRest);
        await settle(tester);

        await mouse.moveTo(Offset.zero);
        await settle(tester);

        expect([
          tester.getTopLeft(groupCard('Waiting on you')).dy,
          tester.getTopLeft(cardOf(Threaded.context)).dy,
          tester.getTopLeft(groupCard('Answered')).dy,
        ], places);
      },
    );
  });

  group(
    "Given v1 given the window, its threads beside it, and the pointer resting on n4's card until it peeks, P9's the next card under it,",
    () {
      late TestGesture mouse;
      late List<double> places;

      setUp(() {
        places = [];
      });

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, marginBackend(), marginWeb());
        await openPageExpanded(tester);
        await openThreads(tester);
        places.addAll([
          for (final card in [n4Card, p9Card, n1Card])
            tester.getTopLeft(card).dy,
        ]);
        mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(n4Card));
        await tester.pump(Motion.cardRest);
        await settle(tester);
      }

      testWidgets(
        "when the pointer moves down onto P9's card, "
        "then in every frame until P9's card peeks no more room stands between n4's card and P9's than as the pointer came onto P9's, n4's keeping its foot as it folds (L170; threads.md, *Beside a page*: the next rest's peek takes back what the fold left).",
        (tester) async {
          await show(tester);
          final gap = gapBetween(tester, n4Card, p9Card);
          final foot = tester.getBottomLeft(n4Card).dy;
          final peeked = tester.getSize(n4Card).height;
          final came = tester.binding.clock.now();

          await mouse.moveTo(tester.getCenter(p9Card));
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => (
              at: tester.binding.clock.now().difference(came),
              gap: gapBetween(tester, n4Card, p9Card),
              foot: tester.getBottomLeft(n4Card).dy,
              n4: tester.getSize(n4Card).height,
            ),
          );

          final unpeeked = frames.where((frame) => frame.at < Motion.cardRest);
          expect(
            (
              folds: unpeeked.isNotEmpty && unpeeked.last.n4 < peeked,
              noneWider: unpeeked.every((frame) => frame.gap <= gap + .01),
              footKept: unpeeked.every((frame) => frame.foot == foot),
            ),
            (folds: true, noneWider: true, footKept: true),
          );
        },
      );

      testWidgets(
        "when the pointer moves down onto P9's card and then leaves the margin, "
        "then n4's, P9's and n1's cards stand level with their elements again, where they stood before it peeked.",
        (tester) async {
          await show(tester);
          await mouse.moveTo(tester.getCenter(p9Card));
          await settle(tester);

          await mouse.moveTo(Offset.zero);
          await settle(tester);

          expect([
            for (final card in [n4Card, p9Card, n1Card])
              tester.getTopLeft(card).dy,
          ], places);
        },
      );
    },
  );

  testWidgets(
    "Given v1 given the window, n1's element 360 points over n4's and P9's 160 under it, its threads beside it, and the pointer resting on n4's card until it peeks, n1's card standing apart from it, "
    "when the pointer moves down onto P9's card, "
    "then n1's card stands where it stood in every frame.",
    (tester) async {
      final mouse = await peekN4(
        tester,
        webAt(
          n1: const Rect.fromLTWH(98, 40, 592, 22),
          n4: const Rect.fromLTWH(98, 400, 592, 22),
          p9: const Rect.fromLTWH(98, 560, 592, 22),
        ),
      );
      final stood = tester.getTopLeft(n1Card).dy;

      await mouse.moveTo(tester.getCenter(p9Card));
      final frames = await eachFrame(
        tester,
        motionLimit,
        () => tester.getTopLeft(n1Card).dy,
      );

      expect(frames.every((top) => top == stood), isTrue);
    },
  );

  testWidgets(
    "Given v1 given the window, n1's element 40 points over n4's and P9's 140 under it, its threads beside it, and the pointer resting on n4's card until it peeks, its peek pushing n1's card up, "
    "when the pointer moves down onto P9's card, "
    "then in every frame n1's card stands one gap over n4's, following it in.",
    (tester) async {
      final mouse = await peekN4(
        tester,
        webAt(
          n1: const Rect.fromLTWH(98, 380, 592, 22),
          n4: const Rect.fromLTWH(98, 420, 592, 22),
          p9: const Rect.fromLTWH(98, 560, 592, 22),
        ),
      );

      await mouse.moveTo(tester.getCenter(p9Card));
      final frames = await eachFrame(
        tester,
        motionLimit,
        () => gapBetween(tester, n1Card, n4Card),
      );

      expect(frames.every((gap) => (gap - marginGap).abs() < .01), isTrue);
    },
  );

  group(
    "Given v1 given the window, its threads beside it, and n4's card clicked whole, its thread taller than its card,",
    () {
      testWidgets('when the wheel turns its thread to its end, '
          'then its head stays whole at its top.', (tester) async {
        await showN4Whole(tester);
        final top = tester.getTopLeft(n4Card).dy;

        for (var notch = 0; notch < 10; notch++) {
          await turnWheel(tester, tester.getCenter(n4Card), 200);
        }
        await settle(tester);

        final head = tester.getRect(n4Head);
        expect(
          (
            shown: uncutOf(tester, n4Head).intersect(head) == head,
            atTop: head.top - top < 20,
          ),
          (shown: true, atTop: true),
        );
      });

      testWidgets(
        'when its head is clicked, '
        "then it folds to its line, the page's threads showing, and P9's card, the next, stands one gap under it.",
        (tester) async {
          await showN4Whole(tester);
          final mouse = await mouseIn(tester);

          await clickAt(tester, mouse, tester.getCenter(n4Head));

          expect(
            (
              head: find
                  .descendant(of: n4Card, matching: find.byType(CardOn))
                  .evaluate()
                  .length,
              shows: panelOf(tester).pageShows,
              gap: gapBetween(tester, n4Card, p9Card),
            ),
            (head: 0, shows: const PageList(), gap: marginGap),
          );
        },
      );

      testWidgets(
        'when its head is clicked and the pointer rests there twice as long as a card takes to open, '
        'then it stays folded.',
        (tester) async {
          await showN4Whole(tester);
          final mouse = await mouseIn(tester);
          await clickAt(tester, mouse, tester.getCenter(n4Head));

          await tester.pump(Motion.cardRest * 2);
          await settle(tester);

          expect(
            find.descendant(of: n4Card, matching: find.byType(CardOn)),
            findsNothing,
          );
        },
      );
    },
  );
}
