import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart'
    show chatModelProvider;
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show ThreadCardBody;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';
import 'package:ruddr_flutter/src/widgets/unselected.dart';

import '../support/app.dart' show deliver, turnWheel;
import '../support/calls.dart' show containerOf;
import '../support/captures.dart' show desktopDrawing;
import '../support/decision_read.dart' show allAt, topsOf;
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/thread_lines.dart';
import '../support/threads.dart';
import 'chat_threads_test.dart' show fieldIn, longReply, noteOf;
import 'one_card_test.dart' show latestDotShown, latestIn, latestShown;
import 'page_margin_test.dart' show n4Card;
import 'thread_fold_test.dart' show showN4Whole;
import 'thread_foot_test.dart' show endsIn;
import 'thread_lines_test.dart' show altClick;
import 'threads_list_test.dart' show repliedIn, replyIn, topOf;

// A card whose thread is taller than its room. In a chat's Threads, whose list
// scrolls, it stands as tall as what it holds, open and whole, with no scroll
// of its own, its head and its box one gap from its messages: the list scrolls
// it, the box you write in or the line you press standing still, folds it back
// into sight, reads an answer in it once it shows that one's foot, and has the
// chat's To the latest over itself for the card you're in. In a
// page's margin, which has its own room alone, it scrolls between its head and
// its box, and opens on its newest message (threads.md, *A card open whole
// scrolls to its foot*).

/// [thread]'s card's box.
Finder boxOf(ChatThread thread) =>
    find.descendant(of: cardOf(thread), matching: find.byType(ThreadBox));

/// [thread]'s card's head, the row its title stands in.
Finder headRowOf(ChatThread thread) => find
    .ancestor(of: headOfCard(thread), matching: find.byType(Unselected))
    .first;

/// How far under [thread]'s card's head what shows of its messages starts.
double underHeadOf(WidgetTester tester, ChatThread thread) =>
    tester
        .getRect(
          find.descendant(
            of: cardOf(thread),
            matching: find.byType(FollowsFoot),
          ),
        )
        .top -
    tester.getRect(headRowOf(thread)).bottom;

/// [first], then 40 lines more, which a click on its line opens.
String fortyMore(String first) => '$first\n\n${longReply.text}';

/// The reply [replyIn] brings in [thread].
Finder replyOf(ChatThread thread) => noteOf('reply:${thread.id.value}');

/// The chat's threads, their list and what stands over it.
Finder get theThreads => find.byType(ChatThreads);

/// The field of Find in the threads.
Finder get findField => find.descendant(
  of: find.byType(ThreadsFind),
  matching: find.byType(EditableText),
);

/// [thread] as the server has it now.
ChatThread rowOf(WidgetTester tester, ChatThread thread) => containerOf(tester)
    .read(chatModelProvider(thread.chat))!
    .threads
    .firstWhere((each) => each.id == thread.id);

/// Design pages' threads in the panel, A context with no window's last
/// message a 40-line reply of yours.
Future<FakeBackend> showContextLong(
  WidgetTester tester, {
  Size size = desktopDrawing,
}) async {
  final backend = Threaded.backend();
  backend.writeToThread(Threaded.context.id, [longReply]);
  await showThreads(tester, backend, size: size);
  return backend;
}

/// Scrolls the threads' list until [thread]'s card's foot stands at its
/// view's.
Future<void> scrollToFootOf(WidgetTester tester, ChatThread thread) async {
  final scroll = threadsScroll(tester);
  scroll.jumpTo(
    scroll.pixels +
        tester.getRect(cardOf(thread)).bottom -
        tester.getRect(threadsList).bottom,
  );
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given A context with no window open, its last message a 40-line reply of yours, '
    'when the Threads panel shows,',
    () {
      testWidgets('then nothing overflows.', (tester) async {
        await showContextLong(tester);

        expect(tester.takeException(), isNull);
      });

      testWidgets(
        "then its card holds it whole, taller than the list's view, with nothing of its own to scroll.",
        (tester) async {
          await showContextLong(tester);
          final own = tester
              .state<ScrollableState>(
                find
                    .descendant(
                      of: find.descendant(
                        of: cardOf(Threaded.context),
                        matching: find.byType(FollowsFoot),
                      ),
                      matching: find.byType(Scrollable),
                    )
                    .first,
              )
              .position;

          expect(
            (
              taller:
                  tester.getSize(cardOf(Threaded.context)).height >
                  tester.getSize(threadsList).height,
              scrolls: own.maxScrollExtent,
            ),
            (taller: true, scrolls: 0.0),
          );
        },
      );

      testWidgets(
        'then its head stands whole at its top and its box at its foot.',
        (tester) async {
          await showContextLong(tester);
          final card = tester.getRect(cardOf(Threaded.context));
          final head = tester.getRect(headRowOf(Threaded.context));
          final box = tester.getRect(boxOf(Threaded.context));

          expect(
            (headTop: head.top - card.top, boxFoot: card.bottom - box.bottom),
            (headTop: 11, boxFoot: 13),
          );
        },
      );

      testWidgets(
        'then what shows of its messages starts one gap under its head.',
        (tester) async {
          await showContextLong(tester);

          expect(underHeadOf(tester, Threaded.context), ThreadCardBody.gap);
        },
      );

      testWidgets("then your reply's end stands one gap above the box.", (
        tester,
      ) async {
        await showContextLong(tester);

        expect(
          tester.getRect(boxOf(Threaded.context)).top -
              tester.getRect(noteOf(longReply.id)).bottom,
          8,
        );
      });
    },
  );

  // Half its list's room there is more than its messages take as A722 draws them.
  // With less, the card stands on its foot, and its first message is scrolled up.
  const tall = Size(1280, 1000);

  group('Given A context with no window open and short, in a tall window, '
      'when the Threads panel shows,', () {
    testWidgets('then its first message stands one gap under its head.', (
      tester,
    ) async {
      await showThreads(tester, Threaded.backend(), size: tall);
      final notes = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.byType(ThreadNote),
      );

      expect(
        tester.getRect(notes.first).top -
            tester.getRect(headRowOf(Threaded.context)).bottom,
        8,
      );
    });

    testWidgets('then the box stands one gap under its last message.', (
      tester,
    ) async {
      await showThreads(tester, Threaded.backend(), size: tall);
      final notes = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.byType(ThreadNote),
      );

      expect(
        tester.getRect(boxOf(Threaded.context)).top -
            tester.getRect(notes.last).bottom,
        8,
      );
    });
  });

  group(
    'Given A context with no window open in the Threads panel, its last message a 40-line reply of yours,',
    () {
      testWidgets('when its card is clicked and it opens whole, '
          "then your reply's end stands one gap above the box.", (
        tester,
      ) async {
        await showContextLong(tester);

        await tapThenSettle(tester, headRowOf(Threaded.context));

        expect(
          (
            look: lookOf(tester, Threaded.context),
            gap:
                tester.getRect(boxOf(Threaded.context)).top -
                tester.getRect(noteOf(longReply.id)).bottom,
          ),
          (look: ThreadCardLook.whole, gap: 8),
        );
      });

      testWidgets(
        'when its card is clicked and then folded with Escape, '
        "then it stands open again, your reply's end one gap above the box.",
        (tester) async {
          await showContextLong(tester);
          await tapThenSettle(tester, headRowOf(Threaded.context));

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);

          expect(
            (
              look: lookOf(tester, Threaded.context),
              gap:
                  tester.getRect(boxOf(Threaded.context)).top -
                  tester.getRect(noteOf(longReply.id)).bottom,
            ),
            (look: ThreadCardLook.open, gap: 8),
          );
        },
      );
    },
  );

  group(
    'Given you in A context with no window, open whole in the Threads panel, its last message a 40-line reply of yours, its box at the foot of the list\'s view,',
    () {
      Future<FakeBackend> open(WidgetTester tester) async {
        final backend = await showContextLong(tester);
        await tapThenSettle(tester, headRowOf(Threaded.context));
        await scrollToFootOf(tester, Threaded.context);
        return backend;
      }

      testWidgets('when the wheel turns up a notch over its messages, '
          'then the list scrolls it down.', (tester) async {
        await open(tester);
        final stood = topOf(tester, Threaded.context);

        await turnWheel(tester, tester.getCenter(threadsList), -100);
        await settle(tester);

        expect(topOf(tester, Threaded.context), greaterThan(stood));
      });

      testWidgets('when its agent answers as you write in its box, '
          'then the box stays where it stands, frame by frame.', (
        tester,
      ) async {
        final backend = await open(tester);
        final field = fieldIn(cardOf(Threaded.context));
        await tester.enterText(field, 'And on the phone?');
        await settle(tester);
        final stood = tester.getTopLeft(field).dy;

        await replyIn(tester, backend, Threaded.context, 'It says so too.');
        final tops = await topsOf(tester, field);

        expect(tops, allAt(stood));
      });

      testWidgets(
        'when its agent answers, your cursor in no box, '
        'then the reply of yours you read stays where it stands, frame by frame.',
        (tester) async {
          final backend = await open(tester);
          final yours = noteOf(longReply.id);
          final stood = tester.getTopLeft(yours).dy;

          await replyIn(tester, backend, Threaded.context, 'It says so too.');
          final tops = await topsOf(tester, yours);

          expect(tops, allAt(stood));
        },
      );

      testWidgets(
        'when its agent answers in 40 lines, your cursor in no box, '
        "then the answer ends under the list's view, and the server doesn't hear you read it (L748).",
        (tester) async {
          final backend = await open(tester);
          final read = backend.threadsRead.length;

          await replyIn(tester, backend, Threaded.context, longReply.text);
          await settle(tester);

          expect(
            (
              under:
                  tester.getRect(replyOf(Threaded.context)).bottom >
                  tester.getRect(threadsList).bottom,
              read: backend.threadsRead.length - read,
            ),
            (under: true, read: 0),
          );
        },
      );

      testWidgets(
        'when the list is scrolled up until your reply ends under its view, '
        'then To the latest shows, with no dot (L748).',
        (tester) async {
          await open(tester);

          threadsScroll(tester).jumpTo(threadsScroll(tester).pixels - 300);
          await settle(tester);

          expect(
            (
              shown: latestShown(tester, theThreads),
              dot: latestDotShown(tester, theThreads),
            ),
            (shown: 1, dot: 0),
          );
        },
      );

      testWidgets(
        'when its messages are clicked, '
        'then it goes back to the form it waits on you in, standing where it stood.',
        (tester) async {
          await open(tester);
          final stood = topOf(tester, Threaded.context);

          await tester.tapAt(tester.getCenter(threadsList));
          await settle(tester);

          expect(
            (
              look: lookOf(tester, Threaded.context),
              top: topOf(tester, Threaded.context),
            ),
            (look: ThreadCardLook.open, top: stood),
          );
        },
      );
    },
  );

  group(
    'Given you in A context with no window, open whole in the Threads panel, its last message a 40-line reply of yours, the list at its top,',
    () {
      Future<FakeBackend> open(
        WidgetTester tester, {
        Size size = desktopDrawing,
      }) async {
        final backend = await showContextLong(tester, size: size);
        await tapThenSettle(tester, headRowOf(Threaded.context));
        threadsScroll(tester).jumpTo(0);
        await settle(tester);
        return backend;
      }

      testWidgets(
        'when its agent answers, '
        "then the answer stands under the list's view, and the server doesn't hear you read it (L748).",
        (tester) async {
          final backend = await open(tester);
          final read = backend.threadsRead.length;

          await replyIn(tester, backend, Threaded.context, 'It says so too.');
          await settle(tester);

          expect(
            (
              under:
                  tester.getRect(replyOf(Threaded.context)).top >=
                  tester.getRect(threadsList).bottom,
              read: backend.threadsRead.length - read,
            ),
            (under: true, read: 0),
          );
        },
      );

      testWidgets('when its agent answers, and the list is scrolled to it, '
          'then the server hears you read it (L748).', (tester) async {
        final backend = await open(tester);
        final read = backend.threadsRead.length;

        await replyIn(tester, backend, Threaded.context, 'It says so too.');
        await settle(tester);
        await scrollToFootOf(tester, Threaded.context);

        expect(backend.threadsRead.skip(read), [Threaded.context.id]);
      });

      testWidgets(
        'when its agent answers, '
        "then To the latest shows with its dot at the right of the list's foot, over the cards (L748).",
        (tester) async {
          final backend = await open(tester);

          await replyIn(tester, backend, Threaded.context, 'It says so too.');
          await settle(tester);

          final list = tester.getRect(threadsList);
          final latest = tester.getRect(latestIn(theThreads)).center;
          expect(
            (
              shown: latestShown(tester, theThreads),
              dot: latestDotShown(tester, theThreads),
              over:
                  list.contains(latest) &&
                  tester.getRect(cardOf(Threaded.context)).contains(latest),
              right: latest.dx > list.center.dx,
              low: latest.dy > list.center.dy,
            ),
            (shown: 1, dot: 1, over: true, right: true, low: true),
          );
        },
      );

      testWidgets(
        'when its agent answers, and To the latest is pressed, '
        "then the answer and the box under it end in the list's view, and the button is gone (L748).",
        (tester) async {
          final backend = await open(tester);

          await replyIn(tester, backend, Threaded.context, 'It says so too.');
          await settle(tester);
          await tester.tap(latestIn(theThreads));
          await settle(tester);

          final list = tester.getRect(threadsList);
          expect(
            (
              answer: endsIn(
                list,
              ).matches(tester.getRect(replyOf(Threaded.context)), {}),
              box: endsIn(
                list,
              ).matches(tester.getRect(boxOf(Threaded.context)), {}),
              shown: latestShown(tester, theThreads),
            ),
            (answer: true, box: true, shown: 0),
          );
        },
      );

      testWidgets(
        'when its agent answers, To the latest is pressed, and it answers again as the list glides, '
        "then by motion.md's limit the second answer ends in the list's view (L748).",
        (tester) async {
          final backend = await open(tester);
          await replyIn(tester, backend, Threaded.context, 'It says so too.');
          await settle(tester);

          await tester.tap(latestIn(theThreads));
          await tester.pump();
          // At a screen's pace, as it glides.
          await eachFrame(tester, midMotion ~/ 2, () => null);
          final again = Threaded.at(15, 58);
          backend
            ..tellThread(repliedIn(rowOf(tester, Threaded.context), again))
            ..writeToThread(Threaded.context.id, [
              AgentMessage(id: 'again', at: again, text: 'And on the phone.'),
            ]);
          await deliver(tester);
          await eachFrame(tester, motionLimit - midMotion ~/ 2, () => null);

          expect(
            tester.getRect(noteOf('again')),
            endsIn(tester.getRect(threadsList)),
          );
        },
      );

      testWidgets(
        'when you write 60 lines in its box in a window 390 points tall, its agent answers as the list stands at its top, and To the latest is pressed, '
        "then the answer stands whole in the list's view, the box under it as far as there's room, and the server hears you read it (L748).",
        (tester) async {
          final backend = await open(tester, size: const Size(1280, 390));
          await tester.enterText(
            fieldIn(cardOf(Threaded.context)),
            [for (var line = 1; line <= 60; line++) 'Line $line'].join('\n'),
          );
          await settle(tester);
          threadsScroll(tester).jumpTo(0);
          await settle(tester);
          final read = backend.threadsRead.length;

          await replyIn(tester, backend, Threaded.context, 'It says so too.');
          await settle(tester);
          await tester.tap(latestIn(theThreads));
          await settle(tester);

          final list = tester.getRect(threadsList);
          final answer = tester.getRect(replyOf(Threaded.context));
          final box = tester.getRect(boxOf(Threaded.context));
          expect(
            (
              whole:
                  answer.top >= list.top - .5 && answer.bottom <= list.bottom,
              box: box.top < list.bottom && box.bottom > list.bottom,
              read: backend.threadsRead.length - read,
            ),
            (whole: true, box: true, read: 1),
          );
        },
      );

      testWidgets(
        'when its agent answers, and Find shows another thread alone, '
        'then no To the latest shows (L748).',
        (tester) async {
          final backend = await open(tester);
          await replyIn(tester, backend, Threaded.context, 'It says so too.');
          await settle(tester);

          await tester.enterText(findField, Threaded.pause.topic);
          await settle(tester);

          expect(
            (
              card: cardOf(Threaded.context).evaluate().length,
              latest: latestIn(theThreads).hitTestable().evaluate().length,
            ),
            (card: 0, latest: 0),
          );
        },
      );

      testWidgets(
        'when its agent answers, Find shows another thread alone and is cleared, and To the latest is pressed, '
        "then the answer ends in the list's view (L748).",
        (tester) async {
          final backend = await open(tester);
          await replyIn(tester, backend, Threaded.context, 'It says so too.');
          await settle(tester);
          await tester.enterText(findField, Threaded.pause.topic);
          await settle(tester);

          await tester.enterText(findField, '');
          await settle(tester);
          await tester.tap(latestIn(theThreads));
          await settle(tester);

          expect(
            tester.getRect(replyOf(Threaded.context)),
            endsIn(tester.getRect(threadsList)),
          );
        },
      );

      testWidgets(
        "when another thread's agent answers in it, "
        "then no To the latest shows, as it speaks for the card you're in alone (L748).",
        (tester) async {
          final backend = await open(tester);

          await replyIn(tester, backend, Threaded.pause, 'It says so too.');
          await settle(tester);

          expect(latestIn(theThreads), findsNothing);
        },
      );
    },
  );

  testWidgets(
    'Given you in Pause beside the name in the Threads panel, a 40-line answer in it read to its end, the list back at its head, '
    "when the list is scrolled up until its head stands at the view's foot, and Open in the panel there is clicked, "
    'then the thread shows whole in the panel (L748).',
    (tester) async {
      final backend = await showContextLong(tester);
      final scroll = threadsScroll(tester);
      scroll.jumpTo(scroll.maxScrollExtent);
      await settle(tester);
      await tapThenSettle(tester, cardOf(Threaded.pause));
      await replyIn(tester, backend, Threaded.pause, longReply.text);
      await settle(tester);
      await scrollToFootOf(tester, Threaded.pause);
      await tester.ensureVisible(headOfCard(Threaded.pause));
      await settle(tester);

      scroll.jumpTo(
        scroll.pixels +
            tester.getRect(headRowOf(Threaded.pause)).bottom -
            tester.getRect(threadsList).bottom,
      );
      await settle(tester);
      await tapThenSettle(tester, iconNamed('Open in the panel'));

      expect(
        tester
            .widgetList<ThreadWhole>(find.byType(ThreadWhole))
            .map((whole) => whole.thread.id),
        [Threaded.pause.id],
      );
    },
  );

  testWidgets(
    'Given you in Done until Clear all, a 40-line reply of yours and a 40-line answer in it, the list scrolled to its foot, '
    'when it is folded with Escape and each frame takes a tenth of a second, '
    "then its line stands in the list's view (L748).",
    (tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.done.id, [
          longReply,
          AgentMessage(
            id: 'answered',
            at: Threaded.at(15, 58),
            text: longReply.text,
          ),
        ]);
      await showThreads(tester, backend);
      await tapThenSettle(tester, cardOf(Threaded.done));
      await scrollToFootOf(tester, Threaded.done);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      final view = tester.getRect(threadsList);
      final line = tester.getRect(cardOf(Threaded.done));
      expect(
        (
          look: lookOf(tester, Threaded.done),
          inView: line.top >= view.top && line.bottom <= view.bottom,
        ),
        (look: ThreadCardLook.line, inView: true),
      );
    },
  );

  testWidgets(
    'Given you in Done until Clear all, its last message a 40-line reply of yours, its agent\'s answer to it come as you were in it, and read, '
    'when it folds, is opened again, and answered in 40 lines, and the list is scrolled to that answer at once, '
    'then the server hears you read it again (L748).',
    (tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.done.id, [longReply]);
      await showThreads(tester, backend);
      await tapThenSettle(tester, cardOf(Threaded.done));
      await replyIn(tester, backend, Threaded.done, longReply.text);
      await settle(tester);
      await scrollToFootOf(tester, Threaded.done);
      final read = backend.threadsRead.length;

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      await tapThenSettle(tester, cardOf(Threaded.done));
      final again = Threaded.at(15, 58);
      backend
        ..tellThread(repliedIn(rowOf(tester, Threaded.done), again))
        ..writeToThread(Threaded.done.id, [
          AgentMessage(id: 'again', at: again, text: longReply.text),
        ]);
      await deliver(tester);
      await settle(tester);
      await scrollToFootOf(tester, Threaded.done);

      expect(backend.threadsRead.skip(read), [Threaded.done.id]);
    },
  );

  group(
    'Given a thread that waits on you in the Threads panel, its three earlier messages a line each, the first two of 40 lines, you in none,',
    () {
      final said = [
        you('Return before keeping it?'),
        them(fortyMore('One.')),
        you(fortyMore('Two.')),
        them(long('Three.')),
        you('And when the model is null?'),
        them('It never is.'),
      ];
      final card = cardOf(chatThreadSaying(said));

      Future<void> show(WidgetTester tester) =>
          showThreads(tester, chatSaying(chatThreadSaying(said), said));

      testWidgets(
        'when the third is clicked with Alt held, '
        'then its first words stay where they stood, frame by frame, as the two over it open.',
        (tester) async {
          await show(tester);
          final words = firstWordsIn(card, 'Three.');
          final stood = tester.getTopLeft(words).dy;

          await altClick(tester, earlierLine(card, 'Three.'));
          final tops = await topsOf(tester, words);

          expect(tops, allAt(stood));
        },
      );

      testWidgets(
        'when its card is clicked, and then the third with Alt held, '
        'then its first words stay where they stood, frame by frame, as the two over it open.',
        (tester) async {
          await show(tester);
          await tapThenSettle(tester, headOfCard(chatThreadSaying(said)));
          final words = firstWordsIn(card, 'Three.');
          final stood = tester.getTopLeft(words).dy;

          await altClick(tester, earlierLine(card, 'Three.'));
          final tops = await topsOf(tester, words);

          expect(tops, allAt(stood));
        },
      );

      testWidgets(
        'when the third is clicked with Alt held, and its first line then, with Alt held too, '
        'then its first words stay where they stood, frame by frame, as the two over it fold.',
        (tester) async {
          await show(tester);
          await altClick(tester, earlierLine(card, 'Three.'));
          await settle(tester);
          final words = firstWordsIn(card, 'Three.');
          final stood = tester.getTopLeft(words).dy;

          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
          await clickFirstLine(tester, openedIn(card, long('Three.')));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          final tops = await topsOf(tester, words);

          expect(tops, allAt(stood));
        },
      );
    },
  );

  testWidgets(
    'Given you in Done until Clear all, open whole in the Threads panel, its last message a 40-line reply of yours, its head scrolled away, '
    'when its messages are clicked, '
    "then it folds to its line, whole in the list's view.",
    (tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.done.id, [longReply]);
      await showThreads(tester, backend);
      await tapThenSettle(tester, cardOf(Threaded.done));
      await scrollToFootOf(tester, Threaded.done);
      final view = tester.getRect(threadsList);

      await tester.tapAt(view.center);
      await settle(tester);

      final card = tester.getRect(cardOf(Threaded.done));
      expect(
        (
          look: lookOf(tester, Threaded.done),
          inView: card.top >= view.top && card.bottom <= view.bottom,
        ),
        (look: ThreadCardLook.line, inView: true),
      );
    },
  );

  testWidgets(
    'Given Done until Clear all at its line in the Threads panel, its last message a 40-line reply of yours, '
    'when its card is clicked, '
    "then it opens with its head in sight, at the list's top.",
    (tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.done.id, [longReply]);
      await showThreads(tester, backend);

      await tapThenSettle(tester, cardOf(Threaded.done));

      expect(
        topOf(tester, Threaded.done) - tester.getRect(threadsList).top,
        inInclusiveRange(0, ThreadCardBody.gap),
      );
    },
  );

  testWidgets(
    "Given you in Done until Clear all's card, low in the Threads panel, a question of yours in it a line, "
    'when that line is clicked, '
    'then its first words stay where they stood, frame by frame, as it opens.',
    (tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.done.id, [
          YourMessage(
            id: 'done:y1',
            at: Threaded.at(15, 20),
            text: 'Which ones does it keep?\n\n${longReply.text}',
          ),
          AgentMessage(
            id: 'done:m1',
            at: Threaded.at(15, 21),
            text: 'Those of today.',
          ),
          YourMessage(
            id: 'done:y2',
            at: Threaded.at(15, 22),
            text: 'And on the phone?',
          ),
          AgentMessage(
            id: 'done:m2',
            at: Threaded.at(15, 23),
            text: 'The same.',
          ),
        ]);
      await showThreads(tester, backend);
      final card = cardOf(Threaded.done);
      await tapThenSettle(tester, card);
      final words = firstWordsIn(card, 'Which ones does it keep?');
      final stood = tester.getTopLeft(words).dy;

      await tester.tap(earlierLine(card, 'Which ones does it keep?'));
      final tops = await topsOf(tester, words);

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given you in A context with no window's card in the Threads panel, "
    'when you write 60 lines in its box, '
    "then the box is no taller than the list's view, its foot in sight.",
    (tester) async {
      await showThreads(tester, Threaded.backend());
      await tapThenSettle(tester, headRowOf(Threaded.context));

      await tester.enterText(
        fieldIn(cardOf(Threaded.context)),
        [for (var line = 1; line <= 60; line++) 'Line $line'].join('\n'),
      );
      await settle(tester);

      final view = tester.getRect(threadsList);
      final box = tester.getRect(boxOf(Threaded.context));
      expect(
        (
          fits: box.height <= view.height,
          foot: box.bottom > view.top && box.bottom <= view.bottom,
        ),
        (fits: true, foot: true),
      );
    },
  );

  testWidgets(
    "Given v1 given the window with n4's 40-line reply, its threads beside it, "
    "when n4's card is clicked and opens whole, "
    "then the reply's last line stands just above its field.",
    (tester) async {
      await showN4Whole(tester);
      final reply = tester.getRect(
        find
            .descendant(
              of: n4Card,
              matching: find.textContaining(
                'Line 40 of the reply',
                findRichText: true,
              ),
            )
            .first,
      );
      final field = tester.getRect(
        find.descendant(of: n4Card, matching: find.byType(EditableText)).first,
      );

      expect(field.top - reply.bottom, inInclusiveRange(0, 20));
    },
  );
}
