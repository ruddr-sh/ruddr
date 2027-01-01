import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/margin.dart'
    show CardGround, ResolveButton;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/sizes.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/unread_dot.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/fixtures.dart' show Projects;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/side_lines.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_threads_test.dart' show fieldIn, longReply;
import 'margin_rules_test.dart' show panelTab;

// A chat's threads in the panel as a list (design page 108, `threads`;
// small-r3/p1 A): nothing opens as the pointer passes and nothing moves by
// itself. A click opens a card downward, those already open staying so
// (small-r3/p2 A), its head staying where it was and its box coming into
// sight; what comes in changes a card where it stands; and each card at rest
// says its thread's last words.

/// How far down the window [thread]'s card's head stands.
double topOf(WidgetTester tester, ChatThread thread) =>
    tester.getTopLeft(cardOf(thread)).dy;

/// The colour of the line around [thread]'s card.
Color lineColourOf(WidgetTester tester, ChatThread thread) {
  final ground = tester.widget<Container>(
    find
        .descendant(
          of: find.descendant(
            of: cardOf(thread),
            matching: find.byType(CardGround),
          ),
          matching: find.byType(Container),
        )
        .first,
  );
  return (ground.decoration! as BoxDecoration).border!.top.color;
}

/// [thread] as its agent replied in it at [at], which you haven't read.
ChatThread repliedIn(ChatThread thread, DateTime at) => ChatThread(
  id: thread.id,
  chat: thread.chat,
  number: thread.number,
  topic: thread.topic,
  openedAt: thread.openedAt,
  fromItem: thread.fromItem,
  fromAt: thread.fromAt,
  byAgent: thread.byAgent,
  replies: thread.replies + 1,
  lastAt: at,
  lastByAgent: true,
  yoursIn: true,
  agentAt: at,
  readAt: thread.readAt,
  waitsOnYou: true,
  unread: true,
);

/// The agent's reply [text] comes in [thread] at 15:55.
Future<void> replyIn(
  WidgetTester tester,
  FakeBackend backend,
  ChatThread thread,
  String text,
) async {
  final at = Threaded.at(15, 55);
  backend
    ..tellThread(repliedIn(thread, at))
    ..writeToThread(thread.id, [
      AgentMessage(id: 'reply:${thread.id.value}', at: at, text: text),
    ]);
  await deliver(tester);
}

/// A thread you started at 15:30, whose one message, [askedWords], is its
/// title too.
final asked = ChatThread(
  id: const ChatThreadId(60),
  chat: Threaded.chat.id,
  number: 60,
  topic: 'And the tip on the phone?',
  openedAt: Threaded.at(15, 30),
  yoursIn: true,
);
final askedWords = YourMessage(
  id: 'asked:1',
  at: asked.openedAt,
  text: asked.topic,
);

/// What [thread]'s card shows of itself, and whether you're in it.
({ThreadCardLook look, bool within}) standOf(
  WidgetTester tester,
  ChatThread thread,
) => (
  look: lookOf(tester, thread),
  within: tester.widget<ThreadCard>(cardOf(thread)).focused,
);

/// A card whole with you in it, and one whole you left for another.
const youreIn = (look: ThreadCardLook.whole, within: true);
const leftOpen = (look: ThreadCardLook.whole, within: false);
const folded = (look: ThreadCardLook.line, within: false);

/// How many of [finder] stand in [thread]'s card.
int countIn(ChatThread thread, Finder finder) =>
    find.descendant(of: cardOf(thread), matching: finder).evaluate().length;

/// Your last words in Pause beside the name.
const _yourLast = 'Good, take it as it is.';

/// How [words] stand on the second line of [thread]'s card: whether they start
/// where its title does, how many faces the card has, and their ink.
({bool fromTitle, int faces, Color? ink}) aloneUnderTitle(
  WidgetTester tester,
  ChatThread thread,
  String words,
) {
  Finder inIt(String text) => find.descendant(
    of: cardOf(thread),
    matching: find.text(text, findRichText: true),
  );
  final said = tester.renderObject<RenderParagraph>(inIt(words).first);
  return (
    fromTitle:
        (tester.getTopLeft(inIt(words).first).dx -
                tester.getTopLeft(inIt(thread.topic).first).dx)
            .abs() <
        .5,
    faces: countIn(thread, find.byType(Avatar)),
    ink: said.text.style?.color,
  );
}

/// The box of [thread]'s card.
Finder boxIn(ChatThread thread) =>
    find.descendant(of: cardOf(thread), matching: find.byType(ThreadBox));

/// How far down [manyThreads] stands with both Part 1's card open and Part 2's
/// under it whole in sight, so that Part 2's, as it opens, has no foot to bring
/// there.
const roomUnderPart2 = 400.0;

void main() {
  readsSemantics();

  group("Given Design pages' threads in the panel, on the desktop,", () {
    testWidgets(
      'when the pointer passes over every card, resting on each as long as a page margin waits to open one, '
      'then no card opens, folds or moves (small-r3/p1 A).',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final mouse = await mouseIn(tester);
        final cards = [Threaded.context, Threaded.done, Threaded.pause];
        List<(Rect, ThreadCardLook)> stand() => [
          for (final card in cards)
            (tester.getRect(cardOf(card)), lookOf(tester, card)),
        ];
        final before = stand();

        final seen = <List<(Rect, ThreadCardLook)>>[];
        for (final card in [...cards, ...cards.reversed]) {
          await mouse.moveTo(tester.getCenter(cardOf(card)));
          seen.addAll(
            await eachFrame(tester, Motion.cardRest + motionLimit, stand),
          );
        }

        expect(seen, everyElement(before));
      },
    );

    testWidgets("when the pointer comes over Done until Clear all's card, "
        'then its line alone darkens (small-r3/p1 A).', (tester) async {
      await showThreads(tester, Threaded.backend());
      final mouse = await mouseIn(tester);
      final before = (
        done: lineColourOf(tester, Threaded.done),
        pause: lineColourOf(tester, Threaded.pause),
      );

      await mouse.moveTo(tester.getCenter(cardOf(Threaded.done)));
      await settle(tester);

      expect(
        [
          lineColourOf(tester, Threaded.done).a,
          lineColourOf(tester, Threaded.pause),
        ],
        [greaterThan(before.done.a), before.pause],
      );
    });

    testWidgets(
      "when Done until Clear all's card is clicked, "
      'then it opens downward, its head staying where it was in every frame (small-r3/p1 A).',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        final before = tester.getRect(cardOf(Threaded.done));

        await tester.tap(cardOf(Threaded.done));
        final seen = await eachFrame(
          tester,
          motionLimit,
          () => tester.getRect(cardOf(Threaded.done)),
        );

        expect(
          [
            {for (final rect in seen) rect.top},
            seen.last.bottom,
          ],
          [
            {before.top},
            greaterThan(before.bottom),
          ],
        );
      },
    );

    testWidgets(
      "when A context with no window's card, which waits on you, is clicked and Escape then pressed, "
      'then it opens whole, and closes to the form it rests in, its box in it (small-r3/p1 A).',
      (tester) async {
        await showThreads(tester, Threaded.backend());
        ({ThreadCardLook look, int box}) shown() => (
          look: lookOf(tester, Threaded.context),
          box: boxIn(Threaded.context).evaluate().length,
        );

        await tapThenSettle(tester, headOfCard(Threaded.context));
        final clicked = shown();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          [clicked, shown()],
          [
            (look: ThreadCardLook.whole, box: 1),
            (look: ThreadCardLook.open, box: 1),
          ],
        );
      },
    );

    testWidgets(
      "when Pause beside the name's title is clicked, its card at rest, "
      'then the card opens whole and its title stays a title (small-r3/p1 A).',
      (tester) async {
        await showThreads(tester, Threaded.backend());

        await tapThenSettle(tester, headOfCard(Threaded.pause));

        expect(
          (
            look: lookOf(tester, Threaded.pause),
            fields: find
                .descendant(
                  of: headOfCard(Threaded.pause),
                  matching: find.byType(EditableText),
                )
                .evaluate()
                .length,
          ),
          (look: ThreadCardLook.whole, fields: 0),
        );
      },
    );

    testWidgets(
      "when Pause beside the name's card is clicked and then the ground under the cards, "
      'then it folds to its line.',
      (tester) async {
        await showThreads(
          tester,
          Threaded.backend(),
          size: const Size(1280, 1400),
        );

        await tapThenSettle(tester, cardOf(Threaded.pause));
        await tester.tapAt(
          tester.getRect(threadsList).bottomCenter - const Offset(0, 20),
        );
        await settle(tester);

        expect(lookOf(tester, Threaded.pause), ThreadCardLook.line);
      },
    );

    testWidgets(
      "when Done until Clear all's card is clicked, its Resolve pressed and Escape then pressed, "
      'then its card has left the list, no thread open.',
      (tester) async {
        final backend = Threaded.backend();
        await showThreads(tester, backend);
        await tapThenSettle(tester, cardOf(Threaded.done));

        await tapThenSettle(
          tester,
          find.descendant(
            of: cardOf(Threaded.done),
            matching: find.byType(ResolveButton),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          [
            backend.threadsResolved,
            cardOf(Threaded.done).evaluate().length,
            panelOf(tester).threadShows,
          ],
          [
            [Threaded.done.id],
            0,
            const ThreadList(),
          ],
        );
      },
    );
  });

  group(
    "Given Design pages' threads in the panel, all in sight, with you in Done until Clear all's card, over Pause beside the name's,",
    () {
      late ThreadedBackend backend;

      setUp(() => backend = Threaded.backend());

      Future<void> show(WidgetTester tester) async {
        await showThreads(tester, backend, size: const Size(1280, 1400));
        await tapThenSettle(tester, cardOf(Threaded.done));
      }

      testWidgets(
        "when Pause beside the name's card is clicked, "
        'then its head stays where it was in every frame, and so does the whole of the card over it (small-r3/p2 A).',
        (tester) async {
          await show(tester);
          (Rect, double) stand() => (
            tester.getRect(cardOf(Threaded.done)),
            topOf(tester, Threaded.pause),
          );
          final before = stand();

          await tester.tap(headOfCard(Threaded.pause));
          final seen = await eachFrame(tester, motionLimit, stand);

          expect(
            [
              seen,
              standOf(tester, Threaded.done),
              standOf(tester, Threaded.pause),
            ],
            [everyElement(before), leftOpen, youreIn],
          );
        },
      );

      testWidgets(
        "when Pause beside the name's card is clicked and Escape then pressed, "
        "then Pause beside the name's alone folds (small-r3/p2 A).",
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          final clicked = standOf(tester, Threaded.pause);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);

          expect(
            [
              clicked,
              standOf(tester, Threaded.pause),
              standOf(tester, Threaded.done),
            ],
            [youreIn, folded, leftOpen],
          );
        },
      );

      testWidgets(
        "when Pause beside the name's card is clicked and then the head of Done until Clear all's, "
        "then Done until Clear all's alone folds, its head staying in every frame, and you're still in the other (small-r3/p2 A).",
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          final before = (
            done: topOf(tester, Threaded.done),
            pause: topOf(tester, Threaded.pause),
          );
          // By its corner, off its title, which renames it.
          await tester.tapAt(
            tester.getTopLeft(cardOf(Threaded.done)) + const Offset(5, 5),
          );
          final heads = await eachFrame(
            tester,
            motionLimit,
            () => topOf(tester, Threaded.done),
          );

          expect(
            [
              heads,
              standOf(tester, Threaded.done),
              standOf(tester, Threaded.pause),
              topOf(tester, Threaded.pause),
            ],
            [
              everyElement(before.done),
              folded,
              youreIn,
              lessThan(before.pause),
            ],
          );
        },
      );

      testWidgets(
        "when Pause beside the name's card is clicked, the panel closed and its Threads clicked again, "
        'then the one that waits on you alone stands open (small-r3/p2 A).',
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          await tapThenSettle(tester, iconNamed('Close the panel'));
          await goThrough(tester, PanelKind.threads);
          await settle(tester);

          expect(
            [
              lookOf(tester, Threaded.context),
              standOf(tester, Threaded.done),
              standOf(tester, Threaded.pause),
            ],
            [ThreadCardLook.open, folded, folded],
          );
        },
      );

      testWidgets(
        "when Pause beside the name's card is clicked, Sync v2 opened and then Design pages again, "
        'then the one that waits on you alone stands open (small-r3/p2 A).',
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          final clicked = standOf(tester, Threaded.pause);
          await showChat(tester, Threaded.syncV2Id);
          await settle(tester);
          await showChat(tester, Threaded.chat.id);
          await settle(tester);

          expect(
            [
              clicked,
              lookOf(tester, Threaded.context),
              standOf(tester, Threaded.done),
              standOf(tester, Threaded.pause),
            ],
            [youreIn, ThreadCardLook.open, folded, folded],
          );
        },
      );

      testWidgets(
        "when Pause beside the name's card is clicked, Sync v2 opened, two seconds pass and Design pages opens again, "
        'then the one that waits on you alone stands open from the first frame on (A811).',
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          await showChat(tester, Threaded.syncV2Id);
          await eachFrame(tester, const Duration(seconds: 2), () {});
          openChat(tester, Threaded.chat.id);
          await tester.pump();
          List<double> heads() => [
            topOf(tester, Threaded.context),
            topOf(tester, Threaded.done),
            topOf(tester, Threaded.pause),
          ];
          final first = heads();
          final stands = [
            lookOf(tester, Threaded.context),
            standOf(tester, Threaded.done),
            standOf(tester, Threaded.pause),
          ];
          await settle(tester);

          expect(stands, [ThreadCardLook.open, folded, folded]);
          expect(heads(), first);
        },
      );

      testWidgets(
        "when Pause beside the name's is given the whole panel, Sync v2 opened and then Design pages again, "
        'then it still has the whole panel.',
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          await tapThenSettle(
            tester,
            find.descendant(
              of: cardOf(Threaded.pause),
              matching: iconNamed('Open in the panel'),
            ),
          );
          await showChat(tester, Threaded.syncV2Id);
          await settle(tester);
          await showChat(tester, Threaded.chat.id);
          await settle(tester);

          expect(find.byType(ThreadWhole), findsOneWidget);
        },
      );

      testWidgets(
        "when Pause beside the name's card is clicked, then its Open in the panel, and Escape pressed, "
        "then Done until Clear all's stands open as you left it.",
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          await tapThenSettle(
            tester,
            find.descendant(
              of: cardOf(Threaded.pause),
              matching: iconNamed('Open in the panel'),
            ),
          );
          final given = find.byType(ThreadWhole).evaluate().length;
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);

          expect(
            [
              given,
              standOf(tester, Threaded.done),
              standOf(tester, Threaded.pause),
            ],
            [1, leftOpen, youreIn],
          );
        },
      );

      testWidgets(
        "when Pause beside the name's card is clicked, Done until Clear all's Resolve pressed and Resolved then chosen, "
        "then Done until Clear all's stands open there, and Pause beside the name's has left the list.",
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          await tapThenSettle(
            tester,
            find.descendant(
              of: cardOf(Threaded.done),
              matching: find.byType(ResolveButton),
            ),
          );
          final resolved = standOf(tester, Threaded.done);
          await tapThenSettle(tester, panelTab('Resolved'));

          expect(
            [
              resolved,
              standOf(tester, Threaded.done),
              cardOf(Threaded.pause).evaluate().length,
              panelOf(tester).threadShows,
            ],
            [leftOpen, leftOpen, 0, const ThreadList()],
          );
        },
      );

      testWidgets(
        "when Pause beside the name's card is clicked, Resolved chosen and then Open again, "
        'then both stand folded.',
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          final clicked = [
            standOf(tester, Threaded.done),
            standOf(tester, Threaded.pause),
          ];
          await tapThenSettle(tester, panelTab('Resolved'));
          await tapThenSettle(tester, panelTab('Open'));

          expect(
            [
              clicked,
              [standOf(tester, Threaded.done), standOf(tester, Threaded.pause)],
            ],
            [
              [leftOpen, youreIn],
              [folded, folded],
            ],
          );
        },
      );

      testWidgets(
        "when Pause beside the name's card is clicked and the agent then replies in Done until Clear all, "
        "then the reply shows in its card, which waits on you until you're in it, and the one you're in keeps its head where it was in every frame.",
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          final before = topOf(tester, Threaded.pause);
          final tall = tester.getSize(cardOf(Threaded.done)).height;
          await replyIn(
            tester,
            backend,
            Threaded.done,
            'Then it stays as built.',
          );
          final heads = await eachFrame(
            tester,
            motionLimit,
            () => topOf(tester, Threaded.pause),
          );

          expect(
            [
              heads.where((at) => (at - before).abs() > .5),
              tester.getSize(cardOf(Threaded.done)).height,
              countIn(
                Threaded.done,
                find.text('Then it stays as built.', findRichText: true),
              ),
              tester.widget<ChatDoor>(doorTo(PanelKind.threads)).waiting,
            ],
            [isEmpty, greaterThan(tall), 1, 2],
          );
        },
      );

      testWidgets(
        "when Pause beside the name's card is clicked, the agent replies in Done until Clear all and its line in the chat is then clicked, "
        "then you're in it, its reply read.",
        (tester) async {
          await show(tester);

          await tapThenSettle(tester, headOfCard(Threaded.pause));
          await replyIn(
            tester,
            backend,
            Threaded.done,
            'Then it stays as built.',
          );
          await settle(tester);
          final waited = tester
              .widget<ChatDoor>(doorTo(PanelKind.threads))
              .waiting;
          await tapThenSettle(tester, lineOf(Threaded.done));

          expect(
            [
              waited,
              tester.widget<ChatDoor>(doorTo(PanelKind.threads)).waiting,
              standOf(tester, Threaded.done),
              standOf(tester, Threaded.pause),
            ],
            [2, 1, youreIn, leftOpen],
          );
        },
      );
    },
  );

  group(
    "Given fifteen of Design pages' threads in the panel, scrolled to their middle,",
    () {
      const middle = 340.0;

      testWidgets(
        "when Part 2's card is clicked, Part 1's open above it, "
        'then its head stays where it was in every frame, the other still open (small-r3/p1 A).',
        (tester) async {
          await showManyThreads(tester, to: roomUnderPart2);
          await tapThenSettle(tester, cardOf(part(1)));
          final before = topOf(tester, part(2));

          await tester.tap(headOfCard(part(2)));
          final heads = await eachFrame(
            tester,
            motionLimit,
            () => topOf(tester, part(2)),
          );

          expect(
            [
              heads.where((at) => (at - before).abs() > .5),
              standOf(tester, part(1)),
              standOf(tester, part(2)),
            ],
            [isEmpty, leftOpen, youreIn],
          );
        },
      );

      testWidgets(
        "when Part 1's card is clicked, Part 2's open under it, "
        'then its head stays where it was in every frame as it opens (small-r3/p1 A).',
        (tester) async {
          await showManyThreads(tester, to: middle);
          await tapThenSettle(tester, cardOf(part(2)));
          final before = topOf(tester, part(1));

          await tester.tap(headOfCard(part(1)));
          final heads = await eachFrame(
            tester,
            motionLimit,
            () => topOf(tester, part(1)),
          );

          expect(heads.where((at) => (at - before).abs() > .5), isEmpty);
        },
      );

      testWidgets(
        "when the last card in sight is clicked, cut by the panel's box, "
        'then its box comes into sight as it opens, and its head stays in sight (small-r3/p1 A).',
        (tester) async {
          await showManyThreads(tester, to: middle);
          final view = tester.getRect(threadsList);
          final last = [
            for (var n = 1; n <= 12; n++)
              if (cardOf(part(n)).evaluate().isNotEmpty)
                if (topOf(tester, part(n)) < view.bottom - 20) part(n),
          ].last;

          await tester.tap(headOfCard(last));
          final seen = await eachFrame(
            tester,
            motionLimit,
            () => tester.getRect(cardOf(last)),
          );

          final box = tester.getRect(boxIn(last));
          expect(
            [
              box.bottom,
              seen.last.top,
              [
                for (var at = 1; at < seen.length; at++)
                  if (seen[at].top > seen[at - 1].top + .5) at,
              ],
            ],
            [lessThan(view.bottom), greaterThanOrEqualTo(view.top), isEmpty],
          );
        },
      );

      testWidgets(
        "when Part 3's card is clicked and the wheel turned down a notch as it opens, "
        'then the list scrolls that notch on.',
        (tester) async {
          await showManyThreads(tester, to: middle);
          await tester.tap(cardOf(part(3)));
          await tester.pump();
          await tester.pump(midMotion);
          final before = threadsScroll(tester).pixels;

          await turnWheel(tester, tester.getCenter(cardOf(part(2))), 40);
          await settle(tester);

          expect(
            threadsScroll(tester).pixels,
            moreOrLessEquals(before + 40, epsilon: 1),
          );
        },
      );

      testWidgets(
        'when the list is left scrolled, the panel closed and its Threads clicked again, '
        'then it stands where it was left.',
        (tester) async {
          await showManyThreads(tester, to: middle);

          await tapThenSettle(tester, iconNamed('Close the panel'));
          await goThrough(tester, PanelKind.threads);
          await settle(tester);

          expect(threadsScroll(tester).pixels, middle);
        },
      );

      testWidgets('when its Resolved is chosen, '
          'then the four resolved threads stand in sight from the top.', (
        tester,
      ) async {
        await showManyThreads(tester, to: middle);

        await tapThenSettle(tester, panelTab('Resolved'));

        final view = tester.getRect(threadsList);
        expect([
          for (final thread in Threaded.resolved)
            tester.getRect(cardOf(thread)).top >= view.top &&
                tester.getRect(cardOf(thread)).bottom <= view.bottom,
        ], everyElement(isTrue));
      });
    },
  );

  group(
    "Given fifteen of Design pages' threads in the panel, scrolled to their foot,",
    () {
      Future<void> show(WidgetTester tester) async {
        await showManyThreads(tester, to: 0);
        final scroll = threadsScroll(tester);
        scroll.jumpTo(scroll.maxScrollExtent);
        await tester.pump();
      }

      testWidgets("when Done until Clear all's line in the chat is clicked, "
          'then its card opens whole in sight (small-r3/p1 A).', (
        tester,
      ) async {
        await show(tester);

        await tapThenSettle(tester, lineOf(Threaded.done));

        final view = tester.getRect(threadsList);
        final card = tester.getRect(cardOf(Threaded.done));
        expect(
          (
            look: lookOf(tester, Threaded.done),
            inside: card.top >= view.top && card.bottom <= view.bottom,
          ),
          (look: ThreadCardLook.whole, inside: true),
        );
      });

      testWidgets("when Part 12's card, the last, is clicked, "
          'then it opens whole with its box in sight (small-r3/p1 A).', (
        tester,
      ) async {
        await show(tester);

        await tapThenSettle(tester, cardOf(part(12)));

        final view = tester.getRect(threadsList);
        expect(
          (
            look: lookOf(tester, part(12)),
            head: topOf(tester, part(12)) >= view.top,
            box: tester.getRect(boxIn(part(12))).bottom < view.bottom,
          ),
          (look: ThreadCardLook.whole, head: true, box: true),
        );
      });

      testWidgets(
        "when Part 12's card, the last, is clicked and then folded with Escape, "
        'then its head stays where it stood open in every frame (small-r3/p1 A).',
        (tester) async {
          await show(tester);
          await tapThenSettle(tester, cardOf(part(12)));
          final before = topOf(tester, part(12));

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          final heads = await eachFrame(
            tester,
            motionLimit,
            () => topOf(tester, part(12)),
          );

          expect(
            [
              heads.where((at) => (at - before).abs() > .5),
              lookOf(tester, part(12)),
            ],
            [isEmpty, ThreadCardLook.line],
          );
        },
      );
    },
  );

  group("Given Design pages' threads in the panel, as something comes in,", () {
    late FakeBackend backend;

    setUp(() => backend = Threaded.backend());

    testWidgets(
      "when the agent replies in Pause beside the name, at rest under Answered, "
      'then its card keeps its place there, with a dot and the new words, and the door counts it (small-r3/p1 A).',
      (tester) async {
        await showThreads(tester, backend);
        final before = topOf(tester, Threaded.pause);

        await replyIn(tester, backend, Threaded.pause, 'It is ready.');
        await settle(tester);

        expect(
          (
            top: topOf(tester, Threaded.pause),
            group: groupOf(tester, Threaded.pause),
            dots: countIn(Threaded.pause, find.byType(UnreadDot)),
            words: countIn(
              Threaded.pause,
              find.text('It is ready.', findRichText: true),
            ),
            door: tester.widget<ChatDoor>(doorTo(PanelKind.threads)).waiting,
          ),
          (top: before, group: 'Answered', dots: 1, words: 1, door: 2),
        );
      },
    );

    testWidgets(
      'when the agent replies in Pause beside the name, the panel is closed and its Threads clicked again, '
      'then its card stands first under Waiting on you.',
      (tester) async {
        await showThreads(tester, backend);
        await replyIn(tester, backend, Threaded.pause, 'It is ready.');
        await settle(tester);

        await tapThenSettle(tester, iconNamed('Close the panel'));
        await goThrough(tester, PanelKind.threads);
        await settle(tester);

        expect(
          (
            group: groupOf(tester, Threaded.pause),
            first:
                topOf(tester, Threaded.pause) < topOf(tester, Threaded.context),
          ),
          (group: 'Waiting on you', first: true),
        );
      },
    );

    testWidgets(
      'when the agent replies in A context with no window, which waits on you, '
      'then its card says the new words as its last, no card changing its order.',
      (tester) async {
        await showThreads(tester, backend);

        backend
          ..tellThread(Threaded.contextReplied)
          ..writeToThread(Threaded.context.id, [Threaded.laterReply]);
        await deliver(tester);
        await settle(tester);

        expect(
          (
            words: countIn(
              Threaded.context,
              find.text(Threaded.laterReply.text, findRichText: true),
            ),
            group: groupOf(tester, Threaded.context),
            order:
                topOf(tester, Threaded.context) <
                    topOf(tester, Threaded.done) &&
                topOf(tester, Threaded.done) < topOf(tester, Threaded.pause),
          ),
          (words: 1, group: 'Waiting on you', order: true),
        );
      },
    );

    testWidgets(
      "when you answer A context with no window in its box, "
      'then its card stays under Waiting on you, its box where it stood (L748).',
      (tester) async {
        await showThreads(tester, backend);
        final box = boxIn(Threaded.context);
        final before = tester.getRect(box);
        final field = find.descendant(
          of: box,
          matching: find.byType(EditableText),
        );

        await tester.enterText(field, 'Good, take it.');
        await ctrlEnter(tester);
        await settle(tester);

        expect(
          (box: tester.getRect(box), group: groupOf(tester, Threaded.context)),
          (box: before, group: 'Waiting on you'),
        );
      },
    );

    testWidgets(
      "when Done until Clear all's card is open and the agent replies in it, "
      'then it grows down from its head by the reply, its box in sight (small-r3/p1 A).',
      (tester) async {
        await showThreads(tester, backend);
        await tapThenSettle(tester, cardOf(Threaded.done));
        final before = tester.getRect(cardOf(Threaded.done));

        await replyIn(
          tester,
          backend,
          Threaded.done,
          'Then it stays as built.',
        );
        await settle(tester);

        final now = tester.getRect(cardOf(Threaded.done));
        expect(
          (
            top: now.top,
            grown: now.height > before.height,
            box:
                tester.getRect(boxIn(Threaded.done)).bottom <
                tester.getRect(threadsList).bottom,
          ),
          (top: before.top, grown: true, box: true),
        );
      },
    );
  });

  testWidgets(
    "Given fifteen of Design pages' threads in the panel, the last, Part 12, open at its foot, "
    'when your reply of 40 lines comes in it, '
    "then it comes up to show in half the list's view at least, its head in sight.",
    (tester) async {
      final backend = await showManyThreads(tester, to: 0);
      final scroll = threadsScroll(tester);
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pump();
      await tapThenSettle(tester, cardOf(part(12)));

      backend.writeToThread(part(12).id, [longReply]);
      await deliver(tester);
      await settle(tester);

      final view = tester.getRect(threadsList);
      expect(
        topOf(tester, part(12)),
        inInclusiveRange(view.top, view.center.dy),
      );
    },
  );

  testWidgets(
    'Given Design pages opened again from Sync v2, A context with no window read, in Answered, and clicked, whole in its card, '
    'when a long reply of yours comes in it, '
    'then its card keeps its top in every frame, grown to hold it.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend);
      await tapThenSettle(tester, lineOf(Threaded.context));
      await showChat(tester, Threaded.syncV2Id);
      await settle(tester);
      await showChat(tester, Threaded.chat.id);
      await settle(tester);
      await tapThenSettle(tester, headOfCard(Threaded.context));
      final stood = tester.getRect(cardOf(Threaded.context));

      backend.writeToThread(Threaded.context.id, [longReply]);
      await deliver(tester);
      final drawn = await eachFrame(
        tester,
        motionLimit,
        () => tester.getRect(cardOf(Threaded.context)),
      );

      expect(
        (
          moved: drawn.where((rect) => rect.top != stood.top).length,
          grown: drawn.last.height > stood.height,
        ),
        (moved: 0, grown: true),
      );
    },
  );

  testWidgets(
    'Given Design pages with A context with no window whole in its card, a long reply of yours in it, and the pointer resting on its head, '
    'when the wheel turns until its box comes into sight, '
    "then the box shows whole, above the panel's own.",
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

      final box = boxIn(Threaded.context);
      final foot = tester.getRect(threadsList).bottom;
      for (
        var notch = 0;
        notch < 20 && tester.getRect(box).bottom > foot;
        notch++
      ) {
        await turnWheel(tester, tester.getCenter(threadsList), 100);
        await settle(tester);
      }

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
      final drawn = <({Rect card, Rect done, ThreadCardLook look})>[];

      await mouse.moveTo(tester.getCenter(headOfCard(Threaded.context)));
      drawn.addAll(
        await eachFrame(
          tester,
          const Duration(seconds: 2),
          () => (
            card: tester.getRect(cardOf(Threaded.context)),
            done: tester.getRect(cardOf(Threaded.done, inSight: false)),
            look: lookOf(tester, Threaded.context),
          ),
        ),
      );

      expect(drawn.toSet(), {drawn.first});
    },
  );

  testWidgets(
    "Given Design pages with one thread, A context with no window, its card open in the panel as it waits on you, "
    "when you start another by your ask's Reply in thread, "
    "then the new thread's card stands whole in sight, its box too.",
    (tester) async {
      final backend = FakeBackend(
        chats: [Threaded.chat],
        projects: Projects.all,
        threads: {
          Threaded.chat.id: [
            Threaded.askContext,
            Threaded.lineOf(Threaded.context),
            Threaded.answerContext,
            Threaded.askThreads,
            Threaded.onIt,
          ],
        },
        chatThreads: {
          Threaded.chat.id: [Threaded.context],
        },
        threadItems: Threaded.threadItems,
      );
      await showThreads(tester, backend);
      final ask = Threaded.askThreads.text;

      await restOn(tester, find.text(ask, findRichText: true));
      await tapThenSettle(tester, replyInThreadOn(ask));
      await tester.enterText(fieldIn(replyCard), 'Start with the levels.');
      await ctrlEnter(tester);
      await settle(tester);

      final begun = backend.threadsOf(Threaded.chat.id).last;
      final view = tester.getRect(threadsList);
      final card = tester.getRect(cardOf(begun));
      expect(
        (
          look: lookOf(tester, begun),
          inside: card.top >= view.top && card.bottom <= view.bottom,
        ),
        (look: ThreadCardLook.whole, inside: true),
      );
    },
  );

  group("Given Design pages' threads at rest in the panel,", () {
    testWidgets(
      "when Done until Clear all's last words are its agent's, "
      "then its second line says them after the agent's face (small-r3/p1 A).",
      (tester) async {
        await showThreads(tester, Threaded.backend());

        expect(
          (
            words: countIn(
              Threaded.done,
              find.text(
                "Today's panel keeps Done until you Clear all, as L63 built it.",
                findRichText: true,
              ),
            ),
            faces: countIn(Threaded.done, find.byType(Avatar)),
          ),
          (words: 1, faces: 1),
        );
      },
    );

    testWidgets(
      "when Pause beside the name's last words are yours, "
      'then its second line says them alone, in your ink, from where its title starts (L742).',
      (tester) async {
        await showThreads(tester, Threaded.backend());

        expect(aloneUnderTitle(tester, Threaded.pause, _yourLast), (
          fromTitle: true,
          faces: 0,
          ink: Palette.light.ink,
        ));
      },
    );

    testWidgets("when Pause beside the name's last words are yours, "
        'then a screen reader hears that they are (L742).', (tester) async {
      await showThreads(tester, Threaded.backend());

      expect(
        tester
            .getSemantics(
              find.descendant(
                of: cardOf(Threaded.pause),
                matching: find.text(_yourLast, findRichText: true),
              ),
            )
            .label,
        contains('You\n$_yourLast'),
      );
    });

    testWidgets(
      'when All is chosen, '
      "then a resolved thread's second line says who resolved it and when, with no face, from where its title starts (small-r3/p1 A; L742).",
      (tester) async {
        // Tall enough for all of them to be in sight at once.
        await showThreads(
          tester,
          Threaded.backend(),
          size: Size(desktopDrawing.width, 2 * desktopDrawing.height),
        );

        await tapThenSettle(tester, panelTab('All'));

        expect(
          aloneUnderTitle(
            tester,
            Threaded.resolved.first,
            'Resolved by Design pages at 09:05',
          ),
          (fromTitle: true, faces: 0, ink: Palette.light.ink3),
        );
      },
    );
  });

  group(
    'Given a thread you started, its one message its title too, first in the panel over Done until Clear all and Pause beside the name, none waiting on you,',
    () {
      late ThreadedBackend backend;

      setUp(
        () => backend = Threaded.backend()
          ..tellThread(Threaded.contextResolved)
          ..tellThread(asked)
          ..writeToThread(asked.id, [askedWords]),
      );

      testWidgets(
        "when the threads' messages come in, the panel open before them, "
        'then no card moves, and its second line says No answer yet, with no face, its title said once (small-r3/p1 A).',
        (tester) async {
          backend.holdPages();
          await showThreads(tester, backend);
          final cards = [asked, Threaded.done, Threaded.pause];
          List<Rect> stand() => [
            for (final card in cards) tester.getRect(cardOf(card)),
          ];
          final before = stand();
          final said = countIn(asked, find.text('No answer yet'));

          backend.letPagesCome();
          final seen = await eachFrame(tester, motionLimit, stand);

          expect(
            [
              said,
              seen.where((each) => !listEquals(each, before)),
              countIn(asked, find.text('No answer yet')),
              countIn(asked, find.byType(Avatar)),
              countIn(asked, find.text(asked.topic, findRichText: true)),
            ],
            [0, isEmpty, 1, 0, 1],
          );
        },
      );

      testWidgets('when its agent answers it, '
          'then its second line says the answer, its card as tall.', (
        tester,
      ) async {
        await showThreads(tester, backend);
        final before = tester.getSize(cardOf(asked)).height;

        await replyIn(tester, backend, asked, 'It says the same.');
        await settle(tester);

        expect(
          [
            countIn(asked, find.text('It says the same.', findRichText: true)),
            countIn(asked, find.text('No answer yet')),
            tester.getSize(cardOf(asked)).height,
          ],
          [1, 0, before],
        );
      });

      testWidgets('when you give it another title, '
          'then its second line says its words, with no face (L742).', (
        tester,
      ) async {
        await showThreads(tester, backend);

        await backend.retitleThread(asked.id, 'The tip on the phone');
        await deliver(tester);
        await settle(tester);

        expect(
          (
            said: countIn(
              asked,
              find.text(askedWords.text, findRichText: true),
            ),
            faces: countIn(asked, find.byType(Avatar)),
            unanswered: countIn(asked, find.text('No answer yet')),
          ),
          (said: 1, faces: 0, unanswered: 0),
        );
      });

      testWidgets(
        'when its agent answers it with the words of its title, '
        "then its second line says them after the agent's face (small-r3/p1 A).",
        (tester) async {
          await showThreads(tester, backend);

          await replyIn(tester, backend, asked, asked.topic);
          await settle(tester);

          expect(
            (
              said: countIn(asked, find.text(asked.topic, findRichText: true)),
              faces: countIn(asked, find.byType(Avatar)),
            ),
            (said: 2, faces: 1),
          );
        },
      );
    },
  );

  testWidgets(
    'Given a thread you started on words you selected, its one message its title too, '
    'when it stands at rest in the panel, '
    'then its head quotes the words you selected and its second line says yours.',
    (tester) async {
      const selected = QuotedWords(text: 'the count alone', start: 5);
      final onWords = ChatThread(
        id: const ChatThreadId(61),
        chat: Threaded.chat.id,
        number: 61,
        topic: 'And on the phone?',
        openedAt: Threaded.at(15, 30),
        fromItem: Threaded.answerContext.id,
        fromAt: Threaded.answerContext.at,
        words: selected,
        replies: 1,
        lastAt: Threaded.at(15, 30),
        yoursIn: true,
      );
      final backend = Threaded.backend()
        ..tellThread(onWords)
        ..writeToThread(onWords.id, [
          Threaded.answerContext,
          YourMessage(
            id: 'words:1',
            at: Threaded.at(15, 30),
            text: onWords.topic,
          ),
        ]);

      await showThreads(tester, backend);

      expect(
        (
          quoted: countIn(onWords, find.text(onWordsLabel(selected))),
          said: countIn(onWords, find.text(onWords.topic, findRichText: true)),
        ),
        (quoted: 1, said: 1),
      );
    },
  );

  group("Given Pause beside the name's card at rest in the panel,", () {
    late ThreadedBackend backend;

    setUp(() => backend = Threaded.backend());

    /// Sync v2 goes by [name] from now on.
    Future<void> renameSyncV2(WidgetTester tester, String name) async {
      backend.chats = [
        for (final chat in backend.chats)
          chat.id == Threaded.syncV2Id ? chat.copyWith(name: name) : chat,
      ];
      await deliver(tester);
      await settle(tester);
    }

    testWidgets(
      'when Sync v2, which its last words name nowhere, takes another name, '
      'then its card builds 0 times.',
      (tester) async {
        await showThreads(tester, backend);

        final work = await workUnder(
          cardOf(Threaded.pause),
          () => renameSyncV2(tester, 'Sync v3'),
        );

        expect(work.built, 0);
      },
    );

    testWidgets(
      'when Sync v2, which its last words name by its number, takes another name, '
      'then its second line says the new one.',
      (tester) async {
        await showThreads(tester, backend);
        await replyIn(tester, backend, Threaded.pause, 'As chat 41 has it.');
        await settle(tester);
        final before = countIn(
          Threaded.pause,
          find.textContaining('Sync v2', findRichText: true),
        );

        await renameSyncV2(tester, 'Sync v3');

        expect(
          [
            before,
            countIn(
              Threaded.pause,
              find.textContaining('Sync v3', findRichText: true),
            ),
          ],
          [1, 1],
        );
      },
    );
  });

  testWidgets(
    "Given Design pages' threads in the panel, in a window wider than a reading width, "
    'when they are given the whole window, '
    'then Find, the filter, the cards and the box keep a reading width, in the middle (small-r3/p1 A).',
    (tester) async {
      await showThreads(
        tester,
        Threaded.backend(),
        size: const Size(1600, 900),
      );

      await tapThenSettle(tester, iconNamed('Expand'));

      final threads = tester.getRect(find.byType(ChatThreads));
      final column = Rect.fromCenter(
        center: threads.center,
        width: Sizes.desktop.threadColumn!,
        height: threads.height,
      );
      (double, double) sidesOf(Finder finder) =>
          (tester.getRect(finder).left, tester.getRect(finder).right);
      expect(
        [
          sidesOf(find.byType(FindField)),
          sidesOf(cardOf(Threaded.done)),
          sidesOf(newThreadBox),
          tester.getRect(panelTab('Open')).left,
        ],
        [
          (column.left, column.right),
          (column.left, column.right),
          (column.left, column.right),
          inInclusiveRange(column.left, column.left + 24),
        ],
      );
    },
  );

  testWidgets(
    "Given Design pages' threads in the panel, dragged to its narrowest, "
    "when Pause beside the name's card is clicked, "
    'then it opens whole inside the panel, nothing overflowing.',
    (tester) async {
      await showThreads(tester, Threaded.backend(), frame: FakeFrame());
      await dragMouse(tester, panelLineOf(tester), 200);
      await settle(tester);

      await tapThenSettle(tester, cardOf(Threaded.pause));

      final panel = tester.getRect(find.byType(ChatThreads));
      final card = tester.getRect(cardOf(Threaded.pause));
      expect(
        tester.getSize(find.byType(SidePanelView)).width,
        moreOrLessEquals(SideWidths.panelLeast),
      );
      expect(
        (
          look: lookOf(tester, Threaded.pause),
          inside: card.left > panel.left && card.right < panel.right,
          overflow: tester.takeException(),
        ),
        (look: ThreadCardLook.whole, inside: true, overflow: null),
      );
    },
  );

  testWidgets(
    "Given Design pages' threads in the panel, in the chat's place in a window that leaves it 376 beside the rail, "
    "when Pause beside the name's card is clicked, "
    'then it opens whole inside the panel, its head and its box in sight, nothing overflowing.',
    (tester) async {
      const wide = 376.0;
      await showThreads(
        tester,
        Threaded.backend(),
        size: const Size(SideWidths.drawnRail + wide, 800),
      );

      await tapThenSettle(tester, cardOf(Threaded.pause));

      final panel = tester.getRect(find.byType(ChatThreads));
      final view = tester.getRect(threadsList);
      final card = tester.getRect(cardOf(Threaded.pause));
      expect(
        (
          wide: tester.getSize(find.byType(SidePanelView)).width,
          look: lookOf(tester, Threaded.pause),
          inside: card.left > panel.left && card.right < panel.right,
          head: card.top >= view.top,
          box: tester.getRect(boxIn(Threaded.pause)).bottom < view.bottom,
          overflow: tester.takeException(),
        ),
        (
          wide: wide,
          look: ThreadCardLook.whole,
          inside: true,
          head: true,
          box: true,
          overflow: null,
        ),
      );
    },
  );

  testWidgets(
    "Given the system turns animations off, and fifteen of Design pages' threads in the panel, Part 1's open and scrolled to their middle, "
    "when Part 2's card is clicked, "
    'then one frame shows it whole where it stays, its head where it was (small-r3/p1 A).',
    (tester) async {
      setReducedMotion(tester);
      await showManyThreads(tester, to: roomUnderPart2);
      await tapThenSettle(tester, cardOf(part(1)));
      final before = topOf(tester, part(2));

      await tester.tap(headOfCard(part(2)));
      await tester.pump();
      final first = tester.getRect(cardOf(part(2)));
      await tester.pump(motionLimit);

      expect(
        [first, first.top],
        [tester.getRect(cardOf(part(2))), moreOrLessEquals(before)],
      );
    },
  );
}
