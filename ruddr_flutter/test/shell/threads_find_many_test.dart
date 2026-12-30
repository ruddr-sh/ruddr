import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart' show ModelPart;
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../phone/threads_test.dart' show pressBack;
import '../support/app.dart';
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/find_letters.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A chat's Threads with hundreds of them (A719): its list builds the cards in
// sight and a few past them, as Find looks and at rest, and what holds the
// card you're in still goes by those alone.

/// Where you type what Threads' Find looks for.
Finder get findField => find.descendant(
  of: find.byType(ThreadsFind),
  matching: find.byType(EditableText),
);

/// How many Find says it found.
Finder get foundSaid => find.descendant(
  of: find.byType(ThreadsFind),
  matching: find.textContaining('found'),
);

/// Every card the list builds.
Finder get cards =>
    find.descendant(of: threadsList, matching: find.byType(ThreadCard));

/// What those cards' threads are called, down the list.
List<String> topics(WidgetTester tester) => [
  for (final card in tester.widgetList<ThreadCard>(cards)) card.thread.topic,
];

/// How far down the window [thread]'s card's head stands.
double topOf(WidgetTester tester, ChatThread thread) =>
    tester.getTopLeft(cardOf(thread)).dy;

/// Opens [thread]'s card from outside the list, as its line in the chat does.
void openFromChat(WidgetTester tester, ChatThread thread) =>
    ProviderScope.containerOf(
      tester.element(threadsList),
    ).read(sidePanelProvider.notifier).openThread(Threaded.chat.id, thread.id);

/// Shows Design pages' Threads in the panel, its messages still on their way.
Future<void> openThreads(WidgetTester tester, FakeBackend backend) async {
  await startThreaded(tester, backend);
  await goThrough(tester, PanelKind.threads);
  await letPageSettle(tester);
}

/// Scrolls the list so that the foot of [thread]'s card stands [over] the
/// foot of its view.
Future<void> bringFoot(
  WidgetTester tester,
  ChatThread thread, {
  required double over,
}) async {
  final by =
      tester.getRect(cardOf(thread)).bottom -
      tester.getRect(threadsList).bottom +
      over;
  final scroll = threadsScroll(tester);
  scroll.jumpTo(scroll.pixels + by);
  await tester.pump();
}

void main() {
  readsSemantics();

  group("Given Design pages' threads and 200 more, all named Part,", () {
    late FakeBackend backend;

    setUp(() => backend = manyThreads(more: 200));

    testWidgets('when its Threads is opened in the panel, '
        'then it builds less than a quarter of the 200.', (tester) async {
      await showThreads(tester, backend);

      expect(cards.evaluate().length, inExclusiveRange(0, 200 / 4));
    });

    testWidgets(
      'when part is typed in its Find in the panel a letter at a time, '
      'then no letter builds a quarter of the 200 it finds.',
      (tester) async {
        await showThreads(tester, backend);

        final most = await typeLetters(
          tester,
          'part',
          field: findField,
          built: cards,
        );

        expect(most, inExclusiveRange(0, 200 / 4));
      },
    );

    testWidgets('when part is typed in its Find in the panel, then Part 190, '
        'then Part 190 alone stands in the next frame.', (tester) async {
      await showThreads(tester, backend);
      await tester.enterText(findField, 'part');
      await settle(tester);

      await tester.enterText(findField, 'Part 190');
      await tester.pump();

      expect(topics(tester), ['Part 190']);
    });

    testWidgets(
      "when Part 150's card, far under what shows, is opened from its line in the chat, "
      'then it stands whole in sight, its box too.',
      (tester) async {
        await showThreads(tester, backend);

        openFromChat(tester, part(150));
        await settle(tester);

        final view = tester.getRect(threadsList);
        final card = tester.getRect(cardOf(part(150)));
        expect(
          (
            look: lookOf(tester, part(150)),
            inside: card.top >= view.top && card.bottom <= view.bottom,
          ),
          (look: ThreadCardLook.whole, inside: true),
        );
      },
    );

    testWidgets(
      "when you're in Part 100's card, Part 99's left open over it, and the agent replies in Part 99, "
      "then Part 100's head stays where it was in every frame.",
      (tester) async {
        await showThreads(tester, backend);
        openFromChat(tester, part(99));
        await settle(tester);
        openFromChat(tester, part(100));
        await settle(tester);
        final before = topOf(tester, part(100));

        backend.writeToThread(part(99).id, [
          AgentMessage(
            id: 'part:99:4',
            at: Threaded.at(15, 55),
            text: 'One more word on part 99.\n\nIts foot is the page\'s own.',
          ),
        ]);
        await deliver(tester);
        final heads = await eachFrame(
          tester,
          motionLimit,
          () => topOf(tester, part(100)),
        );

        expect(heads.where((at) => (at - before).abs() > .5), isEmpty);
      },
    );

    testWidgets(
      "when you're in Part 100's card, its foot 4 points over the view's, and the wheel is turned up by 40, "
      'then the list scrolls the whole 40.',
      (tester) async {
        await showThreads(tester, backend);
        openFromChat(tester, part(100));
        await settle(tester);
        await bringFoot(tester, part(100), over: 4);
        final before = threadsScroll(tester).pixels;

        await turnWheel(tester, tester.getCenter(headOfCard(part(100))), -40);
        await settle(tester);

        expect(
          threadsScroll(tester).pixels,
          moreOrLessEquals(before - 40, epsilon: 1),
        );
      },
    );

    testWidgets(
      "when you write in Part 100's box and scroll the list to its top, "
      'then the box still has your cursor.',
      (tester) async {
        await showThreads(tester, backend);
        openFromChat(tester, part(100));
        await settle(tester);
        await tester.tap(boxFieldIn(cardOf(part(100))));
        await tester.enterText(boxFieldIn(cardOf(part(100))), 'On the phone');
        await tester.pump();

        threadsScroll(tester).jumpTo(0);
        await settle(tester);

        final box = find.descendant(
          of: cardOf(part(100), inSight: false),
          matching: find.byType(EditableText, skipOffstage: false),
          skipOffstage: false,
        );
        expect(tester.widget<EditableText>(box).focusNode.hasFocus, isTrue);
      },
    );

    testWidgets(
      "when Part 2's card is opened and the ground between it and Part 1's is clicked, "
      'then it folds to its line.',
      (tester) async {
        await showThreads(tester, backend);
        openFromChat(tester, part(2));
        await settle(tester);

        await tester.tapAt(
          tester.getRect(cardOf(part(2))).topCenter -
              const Offset(0, threadsApart / 2),
        );
        await settle(tester);

        expect(lookOf(tester, part(2)), ThreadCardLook.line);
      },
    );

    testWidgets(
      "when its Threads is left scrolled to its foot on the phone, and Done until Clear all's line in the chat is tapped, "
      'then its card stands whole in sight, its box too.',
      (tester) async {
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await settle(tester);
        final scroll = threadsScroll(tester);
        scroll.jumpTo(scroll.maxScrollExtent);
        await settle(tester);
        await pressBack(tester);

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
      },
    );

    testWidgets(
      'when its Threads is left scrolled to its foot on the phone, and Reply in thread is pressed on a message, '
      "then the new thread's card stands in sight.",
      (tester) async {
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await settle(tester);
        final scroll = threadsScroll(tester);
        scroll.jumpTo(scroll.maxScrollExtent);
        await settle(tester);
        await pressBack(tester);

        // A tap on it shows what it offers.
        await tapThenSettle(
          tester,
          find.text(Threaded.onIt.text, findRichText: true),
        );
        await tapThenSettle(tester, replyInThreadOn(Threaded.onIt.text));

        final view = tester.getRect(threadsList);
        final card = tester.getRect(replyCard);
        expect(card.top >= view.top && card.bottom <= view.bottom, isTrue);
      },
    );

    testWidgets(
      'when part is typed in its Find on the phone a letter at a time, '
      'then no letter builds a quarter of the 200 it finds.',
      (tester) async {
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await settle(tester);

        final most = await typeLetters(
          tester,
          'part',
          field: findField,
          built: cards,
        );

        expect(most, inExclusiveRange(0, 200 / 4));
      },
    );
  });

  group(
    "Given Design pages' threads, their messages on their way, and words that The rail at its narrowest's reply alone holds,",
    () {
      const words = 'narrowest: settled';
      late ThreadedBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets('when they are typed in its Find in the panel, '
          'then it says no count.', (tester) async {
        // Held in the test's own time, which its pumps run.
        backend.holdPages();
        await openThreads(tester, backend);

        await tester.enterText(findField, words);
        await letPageSettle(tester);

        expect(foundSaid, findsNothing);
      });

      testWidgets(
        'when they are typed in its Find in the panel and the messages come, '
        "then it says 1 found and The rail at its narrowest's card stands alone.",
        (tester) async {
          // Held in the test's own time, which its pumps run.
          backend.holdPages();
          await openThreads(tester, backend);
          await tester.enterText(findField, words);
          await tester.pump();

          backend.letPagesCome();
          await settle(tester);

          expect(
            [find.text('1 found').evaluate().length, ...topics(tester)],
            [1, 'The rail at its narrowest'],
          );
        },
      );

      testWidgets('when they are typed in its Find on the phone, '
          'then it says no count.', (tester) async {
        backend.holdPages();
        await startThreadedPhone(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await letPageSettle(tester);

        await tester.enterText(findField, words);
        await letPageSettle(tester);

        expect(foundSaid, findsNothing);
      });

      testWidgets(
        'when they are typed in its Find on the phone and the messages come, '
        "then it says 1 found and The rail at its narrowest's card stands alone.",
        (tester) async {
          backend.holdPages();
          await startThreadedPhone(tester, backend);
          await goThrough(tester, PanelKind.threads);
          await letPageSettle(tester);
          await tester.enterText(findField, words);
          await tester.pump();

          backend.letPagesCome();
          await settle(tester);

          expect(
            [find.text('1 found').evaluate().length, ...topics(tester)],
            [1, 'The rail at its narrowest'],
          );
        },
      );
    },
  );

  group(
    "Given Design pages' threads on their way, one of them to be called Avatars at 16 px,",
    () {
      const word = 'Avatars';
      late ThreadedBackend backend;

      setUp(
        () =>
            backend = Threaded.backend()
              ..modelFollows[Threaded.chat.id] = {ModelPart.threads},
      );

      testWidgets('when Avatars is typed in its Find in the panel, '
          'then it says no count.', (tester) async {
        await startThreaded(tester, backend);
        await chooseInChatMenu(tester, 'New thread');
        await letPageSettle(tester);

        await tester.enterText(findField, word);
        await letPageSettle(tester);

        expect(foundSaid, findsNothing);
      });

      testWidgets(
        'when Avatars is typed in its Find in the panel and the threads come, '
        'then it says 1 found and its card stands alone.',
        (tester) async {
          await startThreaded(tester, backend);
          await chooseInChatMenu(tester, 'New thread');
          await letPageSettle(tester);
          await tester.enterText(findField, word);
          await tester.pump();

          backend.partsCome(Threaded.chat.id, {ModelPart.threads});
          await settle(tester);

          expect(
            [find.text('1 found').evaluate().length, ...topics(tester)],
            [1, 'Avatars at 16 px'],
          );
        },
      );

      testWidgets('when Avatars is typed in its Find on the phone, '
          'then it says no count.', (tester) async {
        await startThreadedPhone(tester, backend);
        await chooseInChatMenu(tester, 'New thread');
        await letPageSettle(tester);

        await tester.enterText(findField, word);
        await letPageSettle(tester);

        expect(foundSaid, findsNothing);
      });

      testWidgets(
        'when Avatars is typed in its Find on the phone and the threads come, '
        'then it says 1 found and its card stands alone.',
        (tester) async {
          await startThreadedPhone(tester, backend);
          await chooseInChatMenu(tester, 'New thread');
          await letPageSettle(tester);
          await tester.enterText(findField, word);
          await tester.pump();

          backend.partsCome(Threaded.chat.id, {ModelPart.threads});
          await settle(tester);

          expect(
            [find.text('1 found').evaluate().length, ...topics(tester)],
            [1, 'Avatars at 16 px'],
          );
        },
      );
    },
  );
}
