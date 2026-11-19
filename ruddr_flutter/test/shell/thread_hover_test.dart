import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/margin.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_threads_test.dart' show headingOf, longReply;

// Resting on a chat's threads in the panel (threads.md, *Answered is its
// line*; threads/p9 B; A110): while the pointer is in the panel, the card
// under it never moves. A card rested on for Motion.cardRest opens whole
// where it stands, down, and up only from the margin's foot; the one the
// pointer leaves folds, its room left as a gap, until the pointer leaves
// the panel and the cards glide into their order; passing over cards opens
// none; and nothing is drawn over a card, whose box always shows.

/// Starts on Design pages, on [backend], with its Threads open in the
/// panel, in a window [size] big, and waits out what that moves.
Future<void> showThreads(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = desktopDrawing,
}) async {
  await startThreaded(tester, backend, size: size);
  await goThrough(tester, PanelKind.threads);
  await settle(tester);
}

/// Somewhere outside the panel, over the chat.
Offset outsideThePanel(WidgetTester tester) =>
    tester.getRect(find.byType(ChatThreads)).centerLeft - const Offset(40, 0);

/// What the three open threads' cards show of themselves, as a frame draws
/// them.
typedef Looks = ({
  ThreadCardLook context,
  ThreadCardLook done,
  ThreadCardLook pause,
});

Looks looksOf(WidgetTester tester) => (
  context: lookOf(tester, Threaded.context),
  done: lookOf(tester, Threaded.done),
  pause: lookOf(tester, Threaded.pause),
);

/// The looks one card went through, in turn, from each frame's [looks].
List<ThreadCardLook> turnsOf(Iterable<ThreadCardLook> looks) {
  final turns = <ThreadCardLook>[];
  for (final look in looks) {
    if (turns.isEmpty || turns.last != look) turns.add(look);
  }
  return turns;
}

void main() {
  group("Given Design pages' threads in the panel, on the desktop,", () {
    testWidgets("when the pointer rests on Done until Clear all's card, "
        'then it opens whole.', (tester) async {
      await showThreads(tester, Threaded.backend());
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(cardOf(Threaded.done)));
      await tester.pump(Motion.cardRest);
      await settle(tester);

      expect(lookOf(tester, Threaded.done), ThreadCardLook.whole);
    });

    testWidgets(
      "when the pointer rests on Done until Clear all's card, "
      'then it opens where it stands, its offset to the pointer the same in every frame.',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        final card = cardOf(Threaded.done);
        final line = tester.getSize(card).height;
        final pointer = tester.getCenter(card);

        await mouse.moveTo(pointer);
        final offsets = await eachFrame(
          tester,
          Motion.cardRest + motionLimit,
          () => tester.getTopLeft(card) - pointer,
        );

        expect(
          (
            offsets: offsets.toSet().length,
            opened: tester.getSize(card).height > line,
          ),
          (offsets: 1, opened: true),
        );
      },
    );

    testWidgets(
      "when the pointer rests on Pause beside the name's card and moves on to Done until Clear all's, "
      "then Done until Clear all's opens where it stands as the other folds, its offset to the pointer the same in every frame.",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.pause)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        final card = cardOf(Threaded.done);
        final line = tester.getSize(card).height;
        final pointer = tester.getCenter(card);

        await mouse.moveTo(pointer);
        final offsets = await eachFrame(
          tester,
          Motion.cardRest + motionLimit,
          () => tester.getTopLeft(card) - pointer,
        );

        expect(
          (
            offsets: offsets.toSet().length,
            opened: tester.getSize(card).height > line,
          ),
          (offsets: 1, opened: true),
        );
      },
    );

    testWidgets(
      "when the pointer rests on Pause beside the name's card and moves on to Done until Clear all's, "
      'then no card opens or folds but those two, each as the pointer rests on it and leaves it.',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(cardOf(Threaded.pause)));
        final resting = await eachFrame(
          tester,
          Motion.cardRest + motionLimit,
          () => looksOf(tester),
        );
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.done)));
        final movedOn = await eachFrame(
          tester,
          Motion.cardRest + motionLimit,
          () => looksOf(tester),
        );

        final looks = [...resting, ...movedOn];
        expect(
          {
            'context': turnsOf(looks.map((each) => each.context)),
            'pause': turnsOf(looks.map((each) => each.pause)),
            'done': turnsOf(looks.map((each) => each.done)),
          },
          {
            'context': [ThreadCardLook.open],
            'pause': [
              ThreadCardLook.line,
              ThreadCardLook.whole,
              ThreadCardLook.line,
            ],
            'done': [ThreadCardLook.line, ThreadCardLook.whole],
          },
        );
      },
    );

    testWidgets(
      "when the pointer rests on Done until Clear all's card and moves on to the Answered head, "
      "then Pause beside the name's card stays where the open card pushed it, its room left as a gap.",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.done)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        final pushed = tester.getTopLeft(cardOf(Threaded.pause)).dy;

        await mouse.moveTo(tester.getCenter(headingOf('Answered')));
        await settle(tester);

        expect(
          (
            done: lookOf(tester, Threaded.done),
            pause: tester.getTopLeft(cardOf(Threaded.pause)).dy,
          ),
          (done: ThreadCardLook.line, pause: pushed),
        );
      },
    );

    testWidgets(
      "when the pointer rests on Done until Clear all's card, moves on to the Answered head and leaves the panel, "
      "then Pause beside the name's card glides back under Done until Clear all's line, on its way midway and there by motion.md's limit.",
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final under = tester.getTopLeft(cardOf(Threaded.pause)).dy;
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.done)));
        await tester.pump(Motion.cardRest);
        await settle(tester);
        await mouse.moveTo(tester.getCenter(headingOf('Answered')));
        await settle(tester);
        final pushed = tester.getTopLeft(cardOf(Threaded.pause)).dy;

        await mouse.moveTo(outsideThePanel(tester));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getTopLeft(cardOf(Threaded.pause)).dy;
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getTopLeft(cardOf(Threaded.pause)).dy;

        expect(midway, inExclusiveRange(under, pushed));
        expect(atLimit, under);
      },
    );

    testWidgets(
      'when the pointer passes over the cards of A context with no window, Done until Clear all and Pause beside the name, under its rest on each, and leaves the panel, '
      'then none of them opens or folds.',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        final passing = Motion.cardRest ~/ 2;

        final looks = <Looks>[];
        for (final thread in [
          Threaded.context,
          Threaded.done,
          Threaded.pause,
        ]) {
          await mouse.moveTo(tester.getCenter(cardOf(thread)));
          looks.addAll(await eachFrame(tester, passing, () => looksOf(tester)));
        }
        await mouse.moveTo(outsideThePanel(tester));
        looks.addAll(
          await eachFrame(tester, Motion.cardRest, () => looksOf(tester)),
        );

        expect(
          {
            'context': turnsOf(looks.map((each) => each.context)),
            'done': turnsOf(looks.map((each) => each.done)),
            'pause': turnsOf(looks.map((each) => each.pause)),
          },
          {
            'context': [ThreadCardLook.open],
            'done': [ThreadCardLook.line],
            'pause': [ThreadCardLook.line],
          },
        );
      },
    );
  });

  testWidgets(
    "Given the system turns animations off, and Design pages' threads in the panel, "
    "when the pointer rests on Done until Clear all's card, moves on to the Answered head and leaves the panel, "
    "then one frame takes Pause beside the name's card back under Done until Clear all's line.",
    (tester) async {
      setReducedMotion(tester);
      await showThreads(tester, Threaded.backend());
      final under = tester.getTopLeft(cardOf(Threaded.pause)).dy;
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(cardOf(Threaded.done)));
      await tester.pump(Motion.cardRest);
      await settle(tester);
      await mouse.moveTo(tester.getCenter(headingOf('Answered')));
      await settle(tester);

      await mouse.moveTo(outsideThePanel(tester));
      await tester.pump();

      expect(tester.getTopLeft(cardOf(Threaded.pause)).dy, under);
    },
  );

  testWidgets(
    "Given Design pages' threads in the panel, in a window 620 points tall, Pause beside the name's card at the margin's foot, "
    'when the pointer rests on it, '
    'then it opens upward, inside the margin and under the pointer in every frame.',
    (tester) async {
      await showThreads(
        tester,
        Threaded.backend(),
        size: const Size(1280, 620),
      );
      final mouse = await mouseIn(tester);
      final card = cardOf(Threaded.pause);
      final line = tester.getRect(card);
      final pointer = line.center;
      final margin = tester.getRect(find.byType(MarginCards));

      await mouse.moveTo(pointer);
      final rects = await eachFrame(
        tester,
        Motion.cardRest + motionLimit,
        () => tester.getRect(card),
      );

      expect(
        (
          under: rects.every((rect) => rect.contains(pointer)),
          inside: rects.every((rect) => rect.bottom <= margin.bottom),
          upward: rects.last.top < line.top,
        ),
        (under: true, inside: true, upward: true),
      );
    },
  );

  testWidgets(
    "Given Design pages' threads in the panel, in a window 620 points tall, a long reply of yours in Pause beside the name, its card at the margin's foot, "
    'when the pointer rests on it and the wheel turns its messages up to their start, '
    "then its box shows whole, above the panel's own.",
    (tester) async {
      final backend = Threaded.backend();
      backend.writeToThread(Threaded.pause.id, [longReply]);
      await showThreads(tester, backend, size: const Size(1280, 620));
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(cardOf(Threaded.pause)));
      await tester.pump(Motion.cardRest);
      await settle(tester);

      for (var notch = 0; notch < 10; notch++) {
        await turnWheel(tester, tester.getCenter(cardOf(Threaded.pause)), -200);
      }
      await settle(tester);

      final box = find.descendant(
        of: cardOf(Threaded.pause),
        matching: find.byType(ThreadBox),
      );
      final shown = tester.getRect(box);
      expect(
        (
          whole: uncutOf(tester, box).intersect(shown) == shown,
          above: shown.bottom <= tester.getTopLeft(newThreadBox).dy,
        ),
        (whole: true, above: true),
      );
    },
  );

  testWidgets(
    'Given Design pages opened again from Sync v2, A context with no window whole in its card, read, in Answered, '
    'when a long reply of yours comes in it, '
    "then the Settled head stands under the card's foot in every frame.",
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend);
      await tapThenSettle(tester, lineOf(Threaded.context));
      await showChat(tester, Threaded.syncV2Id);
      await settle(tester);
      await showChat(tester, Threaded.chat.id);
      await settle(tester);

      backend.writeToThread(Threaded.context.id, [longReply]);
      await deliver(tester);
      final under = await eachFrame(
        tester,
        motionLimit,
        () =>
            tester.getTopLeft(headingOf('Settled')).dy >=
            tester.getBottomLeft(cardOf(Threaded.context)).dy,
      );
      expect(under.toSet(), {true});
    },
  );

  testWidgets(
    'Given Design pages with A context with no window whole in its card, a long reply of yours in it, and the pointer resting on its head, '
    'when the wheel turns its messages to their end, '
    "then its box shows whole, above the panel's own.",
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend);
      await tapThenSettle(tester, lineOf(Threaded.context));
      backend.writeToThread(Threaded.context.id, [longReply]);
      await deliver(tester);
      await settle(tester);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(headOfCard(Threaded.context)));
      await tester.pump(Motion.cardRest);
      await settle(tester);

      for (var notch = 0; notch < 10; notch++) {
        await turnWheel(
          tester,
          tester.getCenter(cardOf(Threaded.context)),
          200,
        );
      }
      await settle(tester);

      final box = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.byType(ThreadBox),
      );
      final shown = tester.getRect(box);
      expect(
        (
          whole: uncutOf(tester, box).intersect(shown) == shown,
          above: shown.bottom <= tester.getTopLeft(newThreadBox).dy,
        ),
        (whole: true, above: true),
      );
    },
  );

  testWidgets(
    'Given Design pages with A context with no window resolved while whole in its card, in a window 600 points tall, '
    "when the pointer stays on its card's head for 2 seconds, "
    'then nothing in the panel moves.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend, size: const Size(1280, 600));
      await tapThenSettle(tester, lineOf(Threaded.context));
      backend.tellThread(Threaded.contextResolved);
      await deliver(tester);
      await settle(tester);
      final mouse = await mouseIn(tester);
      final drawn = <({Rect card, Rect settled, ThreadCardLook look})>[];

      await mouse.moveTo(tester.getCenter(headOfCard(Threaded.context)));
      drawn.addAll(
        await eachFrame(
          tester,
          const Duration(seconds: 2),
          () => (
            card: tester.getRect(cardOf(Threaded.context)),
            settled: tester.getRect(headingOf('Settled')),
            look: lookOf(tester, Threaded.context),
          ),
        ),
      );

      expect(drawn.toSet(), {drawn.first});
    },
  );
}
