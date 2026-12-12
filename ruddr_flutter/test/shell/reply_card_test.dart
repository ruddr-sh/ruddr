import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_threads_test.dart' show headingOf;

// A new thread's card holds its message in the thread's own scroll, as
// every thread's card does (L288; threads.md, *One core*): a message
// taller than the card's room scrolls in it, from its top to its end,
// between the title and the box, which stay in sight, and the card takes
// no more than its room; a short one reads whole, as before.

/// Your long ask of Design pages, after its agent's last words: 36
/// sentences, taller than the Threads panel once in a card.
final longAsk = YourMessage(
  id: 'ask-long',
  at: Threaded.at(15, 34),
  text: [
    for (var at = 1; at <= 36; at++)
      'Point $at of the threads page, as its drawing has it.',
  ].join(' '),
);

/// Design pages as [Threaded.backend] has it, with [longAsk] last in its
/// chat.
FakeBackend withLongAsk() => FakeBackend(
  chats: [Threaded.chat],
  projects: Projects.all,
  threads: {
    Threaded.chat.id: [...Threaded.items, longAsk],
  },
  chatThreads: {Threaded.chat.id: Threaded.threads},
  threadItems: Threaded.threadItems,
);

/// The new thread's card's thread scroll, which holds its message.
ScrollPosition messageScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.descendant(
              of: replyCard,
              matching: find.byType(FollowsFoot),
            ),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// The new thread's card's box.
Finder get replyBox =>
    find.descendant(of: replyCard, matching: find.byType(MessageBox));

/// Whether the new thread's card's box has the cursor.
bool replyBoxFocused(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(of: replyBox, matching: find.byType(EditableText)).last,
    )
    .focusNode
    .hasFocus;

/// Opens a new thread's card from the chat's message that says [text], as
/// a click on its Reply in thread does once the pointer rests on it.
Future<void> replyInThreadFrom(WidgetTester tester, String text) async {
  await restOn(tester, find.text(text, findRichText: true));
  await tapThenSettle(tester, replyInThreadOn(text));
}

void main() {
  group(
    'Given Design pages with your long ask last in its chat, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = withLongAsk();
      });

      testWidgets(
        "when your long ask's Reply in thread is clicked, "
        'then its card stands within the Threads panel, its title at its top and its box in sight at its foot, with the cursor.',
        (tester) async {
          await startThreaded(tester, backend);

          await replyInThreadFrom(tester, longAsk.text);

          final panel = tester.getRect(find.byType(ChatThreads));
          final card = tester.getRect(replyCard);
          final title = tester.getRect(
            find.descendant(
              of: replyCard,
              matching: find.byType(NewThreadTitle),
            ),
          );
          final box = tester.getRect(replyBox);
          expect(
            (
              inPanel: card.top >= panel.top && card.bottom <= panel.bottom,
              titleOnTop: title.top >= card.top && title.bottom < box.top,
              boxInCard: box.bottom <= card.bottom,
              focused: replyBoxFocused(tester),
            ),
            (inPanel: true, titleOnTop: true, boxInCard: true, focused: true),
          );
        },
      );

      testWidgets(
        "when your long ask's Reply in thread is clicked, "
        'then its message shows from its top, with more of it to scroll to.',
        (tester) async {
          await startThreaded(tester, backend);

          await replyInThreadFrom(tester, longAsk.text);

          final scroll = messageScroll(tester);
          expect(
            (top: scroll.pixels, more: scroll.maxScrollExtent > 0),
            (top: scroll.minScrollExtent, more: true),
          );
        },
      );

      group(
        "when your long ask's Reply in thread is clicked and the wheel turned down over its message, far past its end,",
        () {
          late Rect cardBefore;
          late Rect boxBefore;

          Future<void> wheelPastEnd(WidgetTester tester) async {
            await startThreaded(tester, backend);
            await replyInThreadFrom(tester, longAsk.text);
            cardBefore = tester.getRect(replyCard);
            boxBefore = tester.getRect(replyBox);
            await turnWheel(
              tester,
              tester.getCenter(
                find.descendant(
                  of: replyCard,
                  matching: find.byType(FollowsFoot),
                ),
              ),
              20000,
            );
            await settle(tester);
          }

          testWidgets('then the message stands at its end.', (tester) async {
            await wheelPastEnd(tester);

            final scroll = messageScroll(tester);
            expect(scroll.pixels, scroll.maxScrollExtent);
          });

          testWidgets(
            'then the card and its box stand where they stood, the wheel scrolling the message alone.',
            (tester) async {
              await wheelPastEnd(tester);

              expect(
                (
                  card: tester.getRect(replyCard),
                  box: tester.getRect(replyBox),
                ),
                (card: cardBefore, box: boxBefore),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given Design pages, its ask for the page a short message, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Threaded.backend();
      });

      testWidgets(
        "when the ask's Reply in thread is clicked, "
        'then its card holds the message whole, with nothing to scroll, and its box has the cursor.',
        (tester) async {
          await startThreaded(tester, backend);

          await replyInThreadFrom(tester, Threaded.askThreads.text);

          expect(
            (
              scrolls: messageScroll(tester).maxScrollExtent,
              focused: replyBoxFocused(tester),
            ),
            (scrolls: 0.0, focused: true),
          );
        },
      );

      testWidgets("when the ask's Reply in thread is clicked, "
          'then its card stands under New in Threads (page 73, #words-c).', (
        tester,
      ) async {
        await startThreaded(tester, backend);

        await replyInThreadFrom(tester, Threaded.askThreads.text);

        expect(
          tester.getTopLeft(replyCard).dy,
          greaterThan(tester.getBottomLeft(headingOf('New')).dy),
        );
      });

      testWidgets(
        "when the ask's Reply in thread is clicked, "
        'then A context with no window, waiting on you, folds to its line while you write (page 73, #words-c).',
        (tester) async {
          await startThreaded(tester, backend);

          await replyInThreadFrom(tester, Threaded.askThreads.text);

          expect(lookOf(tester, Threaded.context), ThreadCardLook.line);
        },
      );
    },
  );

  group(
    'Given Design pages with your long ask last in its chat, on the phone,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = withLongAsk();
      });

      testWidgets(
        "when your long ask is tapped and its Reply in thread after it, "
        'then its card holds the message whole, as tall as it is, as every card on the phone is, and the screen shows its box, with the cursor.',
        (tester) async {
          await startThreadedPhone(tester, backend);

          final ask = tester.getRect(
            find.text(longAsk.text, findRichText: true),
          );
          await tester.tapAt(Offset(ask.center.dx, ask.bottom - 8));
          await settle(tester);
          await tester.ensureVisible(replyInThreadOn(longAsk.text));
          await settle(tester);
          await tapThenSettle(tester, replyInThreadOn(longAsk.text));

          final screen = Offset.zero & tester.view.physicalSize;
          final box = tester.getRect(replyBox);
          expect(
            (
              boxInSight: box.top >= screen.top && box.bottom <= screen.bottom,
              scrolls: messageScroll(tester).maxScrollExtent,
              focused: replyBoxFocused(tester),
            ),
            (boxInSight: true, scrolls: 0.0, focused: true),
          );
        },
      );
    },
  );
}
