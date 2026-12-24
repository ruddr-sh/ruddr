import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/thread_fixtures.dart';
import '../support/transcript.dart';
import 'on_its_way_test.dart' show Unwritten, land, open, recorded, send;
import 'queue_test.dart' as queue;
import 'thread_view_test.dart' as thread show messages;
import 'to_the_latest_test.dart' as latest show scrollUp, scrolledUp;

// A thread's order is its transcript's, whether its lines came one by one or
// all at once (A514): what of yours waits to go in stands under everything
// the thread holds, and once taken, where its own line stands.

/// Opens A context with no window's thread in a window of its own on
/// [backend].
Future<ProviderContainer> _openContext(FakeBackend backend) async {
  final window = ProviderContainer.test(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  window.listen(
    chatThreadItemsProvider((Threaded.chat.id, Threaded.context.id)),
    (_, _) {},
  );
  await pumpEventQueue();
  return window;
}

/// The messages A context with no window's thread holds in [window], yours
/// and its agent's, in their order.
List<String> _inContext(ProviderContainer window) => [
  for (final item
      in window
          .read(
            chatThreadItemsProvider((Threaded.chat.id, Threaded.context.id)),
          )
          .items)
    if (item case YourMessage(:final text) || AgentMessage(:final text)) text,
];

void main() {
  const asked = 'And on Mondays?';
  const reply = 'Mondays are as the rest.';
  const words = 'Thanks, and on holidays?';

  group(
    "Given Retry fix open on the desktop, its agent at work on 'And on Mondays?', and your 'Thanks, and on holidays?' on its way to it, not read yet,",
    () {
      late Transcript transcript;

      setUp(() {
        transcript = Transcript([yours('m1', asked, second: 0)]);
      });

      Future<void> onItsWay(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await transcript.open(tester);
        await sendWithButton(tester, words);
      }

      testWidgets(
        'when its reply and your line come in one event, '
        'then yours stands under the reply, as when the chat is opened again.',
        (tester) async {
          await onItsWay(tester);

          transcript.tell(
            items: [
              agents('r1', reply, second: 20),
              yours('m2', words, second: 20),
            ],
          );
          await deliver(tester);
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, reply, words]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        'when its reply comes, then your line in the next event, '
        'then yours stands under the reply, as when the chat is opened again.',
        (tester) async {
          await onItsWay(tester);

          transcript.tell(items: [agents('r1', reply, second: 20)]);
          await deliver(tester);
          transcript.tell(items: [yours('m2', words, second: 20)]);
          await deliver(tester);
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, reply, words]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        'when your line comes, then its reply in the next event, '
        'then yours stands over the reply, as when the chat is opened again.',
        (tester) async {
          await onItsWay(tester);

          transcript.tell(items: [yours('m2', words, second: 20)]);
          await deliver(tester);
          transcript.tell(items: [agents('r1', reply, second: 21)]);
          await deliver(tester);
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, words, reply]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        'when its server restarts, its reply written meanwhile, and your line comes after, '
        'then yours stands under the reply, as when the chat is opened again.',
        (tester) async {
          await onItsWay(tester);

          await transcript.restarts(
            tester,
            items: [agents('r1', reply, second: 20)],
          );
          transcript.tell(items: [yours('m2', words, second: 20)]);
          await deliver(tester);
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, reply, words]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        'when its server restarts, its reply and your line written meanwhile, '
        'then yours stands under the reply, as when the chat is opened again.',
        (tester) async {
          await onItsWay(tester);

          await transcript.restarts(
            tester,
            items: [
              agents('r1', reply, second: 20),
              yours('m2', words, second: 20),
            ],
          );
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, reply, words]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets('when its reply comes, '
          'then the reply opens in above yours, which stays where it is.', (
        tester,
      ) async {
        await onItsWay(tester);
        final before = queue.bubbleRect(tester, words).top;

        transcript.tell(items: [agents('r1', reply, second: 20)]);
        await deliver(tester);
        await tester.pump(midMotion);
        final opening = queue.shownOf(tester, reply);
        final meanwhile = queue.bubbleRect(tester, words).top;
        await tester.pump(motionLimit);

        expect(opening, inExclusiveRange(0, queue.shownOf(tester, reply)));
        expect([
          meanwhile,
          queue.bubbleRect(tester, words).top,
        ], everyElement(moreOrLessEquals(before, epsilon: 0.01)));
      });
    },
  );

  group(
    "Given Retry fix open on the desktop, its agent at work on 'And on Mondays?', and your 'Thanks, and on holidays?' in its queue,",
    () {
      late Transcript transcript;

      setUp(() {
        transcript = Transcript([yours('m1', asked, second: 0)]);
      });

      Future<void> queued(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await transcript.open(tester);
        await sendWithButton(tester, words);
        transcript.tell(
          items: [yours('live:q:1', words, second: 11, queued: true)],
        );
        await deliver(tester);
      }

      testWidgets(
        'when its reply and your line come in one event, '
        'then yours stands under the reply, as when the chat is opened again.',
        (tester) async {
          await queued(tester);

          transcript.tell(
            items: [
              agents('r1', reply, second: 20),
              yours('m2', words, second: 20),
            ],
            gone: ['live:q:1'],
          );
          await deliver(tester);
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, reply, words]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        'when its server restarts, its reply written and your line taken meanwhile, '
        'then yours stands under the reply, as when the chat is opened again.',
        (tester) async {
          await queued(tester);

          await transcript.restarts(
            tester,
            items: [
              agents('r1', reply, second: 20),
              yours('m2', words, second: 20),
            ],
            gone: ['live:q:1'],
          );
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, reply, words]);
          expect(shown.openedAgain, shown.live);
        },
      );
    },
  );

  group(
    "Given Retry fix open on the desktop, its agent at work on 'And on Mondays?', and your 'Thanks, and on holidays?' then 'And at night?' on their way to it, not read yet,",
    () {
      const last = 'And at night?';
      late Transcript transcript;

      setUp(() {
        transcript = Transcript([yours('m1', asked, second: 0)]);
      });

      Future<void> bothOnTheirWay(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await transcript.open(tester);
        await sendWithButton(tester, words);
        await sendWithButton(tester, last);
      }

      testWidgets(
        "when its reply and the first's line come in one event, "
        'then the first stands under the reply, and the last waits under it.',
        (tester) async {
          await bothOnTheirWay(tester);

          transcript.tell(
            items: [
              agents('r1', reply, second: 20),
              yours('m2', words, second: 20),
            ],
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(messagesIn(tester), [asked, reply, words, last]);
        },
      );

      testWidgets(
        "when its reply and the last's line come, none of the first's, "
        'then both stand under the reply as sent, the first over the last.',
        (tester) async {
          await bothOnTheirWay(tester);

          transcript.tell(
            items: [
              agents('r1', reply, second: 20),
              yours('m3', last, second: 20),
            ],
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(messagesIn(tester), [asked, reply, words, last]);
        },
      );

      testWidgets(
        "when its reply and the first's line come, then its next reply and the last's, "
        'then each stands under the reply before it, as when the chat is opened again.',
        (tester) async {
          const next = 'Closed on holidays.';
          await bothOnTheirWay(tester);

          transcript.tell(
            items: [
              agents('r1', reply, second: 20),
              yours('m2', words, second: 20),
            ],
          );
          await deliver(tester);
          transcript.tell(
            items: [
              agents('r2', next, second: 30),
              yours('m3', last, second: 30),
            ],
          );
          await deliver(tester);
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, reply, words, next, last]);
          expect(shown.openedAgain, shown.live);
        },
      );
    },
  );

  group(
    "Given one of Design pages' threads open, and your 'Thanks, and on holidays?' on its way in it, its server slow to answer,",
    () {
      late FakeBackend backend;
      late ProviderContainer window;

      setUp(() async {
        backend = Threaded.backend()..threadsAfter = Completer<void>().future;
        window = await _openContext(backend);
        unawaited(
          window
              .read(
                chatThreadItemsProvider((
                  Threaded.chat.id,
                  Threaded.context.id,
                )).notifier,
              )
              .send(words),
        );
        await pumpEventQueue();
      });

      test(
        "when the agent's reply comes there, then your line, "
        'then yours stands under the reply, as when the thread is opened again.',
        () async {
          backend.writeToThread(Threaded.context.id, [
            AgentMessage(id: 'r1', at: Threaded.at(15, 58), text: reply),
          ]);
          await pumpEventQueue();
          backend.writeToThread(Threaded.context.id, [
            YourMessage(id: 'm2', at: Threaded.at(15, 58), text: words),
          ]);
          await pumpEventQueue();
          final live = _inContext(window);
          final openedAgain = _inContext(await _openContext(backend));

          expect(live.skip(live.length - 2), [reply, words]);
          expect(openedAgain, live);
        },
      );
    },
  );

  group(
    "Given Retry fix open on the phone, its agent at work on 'And on Mondays?', and your 'Thanks, and on holidays?' on its way to it, not read yet,",
    () {
      late Transcript transcript;

      setUp(() {
        transcript = Transcript([yours('m1', asked, second: 0)]);
      });

      Future<void> onItsWay(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await transcript.open(tester);
        await sendWithButton(tester, words);
      }

      testWidgets(
        'when its reply and your line come in one event, '
        'then yours stands under the reply, as when the chat is opened again.',
        (tester) async {
          await onItsWay(tester);

          transcript.tell(
            items: [
              agents('r1', reply, second: 20),
              yours('m2', words, second: 20),
            ],
          );
          await deliver(tester);
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, reply, words]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        'when its reply comes, then your line in the next event, '
        'then yours stands under the reply, as when the chat is opened again.',
        (tester) async {
          await onItsWay(tester);

          transcript.tell(items: [agents('r1', reply, second: 20)]);
          await deliver(tester);
          transcript.tell(items: [yours('m2', words, second: 20)]);
          await deliver(tester);
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, reply, words]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        'when its server restarts, its reply written meanwhile, and your line comes after, '
        'then yours stands under the reply, as when the chat is opened again.',
        (tester) async {
          await onItsWay(tester);

          await transcript.restarts(
            tester,
            items: [agents('r1', reply, second: 20)],
          );
          transcript.tell(items: [yours('m2', words, second: 20)]);
          await deliver(tester);
          final shown = await liveThenOpenedAgain(tester, transcript);

          expect(shown.live, [asked, reply, words]);
          expect(shown.openedAgain, shown.live);
        },
      );
    },
  );

  group('Given Search open on a long thread,', () {
    late Unwritten backend;

    setUp(() {
      backend = Unwritten(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: thread.messages(40)},
      );
    });

    testWidgets(
      "when you scroll up from its end and send 'Thanks, and on holidays?', "
      'then the view goes to the foot, where yours stands on its way.',
      (tester) async {
        await open(tester, backend, ChatState.search.id);
        await latest.scrollUp(tester, 900);

        await sendWithButton(tester, words);
        await settle(tester);

        expect(
          (latest.scrolledUp(tester), messagesIn(tester).last),
          (0, words),
        );
      },
    );

    testWidgets(
      "when you scroll up from its end, send 'Thanks, and on holidays?' and turn the wheel up as the view goes to the foot, "
      'then the view stays where the turn takes it.',
      (tester) async {
        await open(tester, backend, ChatState.search.id);
        await latest.scrollUp(tester, 900);

        await pressSend(tester, words);
        await tester.pump(midMotion);
        final met = latest.scrolledUp(tester);
        await turnWheel(tester, tester.getCenter(find.byType(ThreadView)), -40);
        await settle(tester);

        expect(met, greaterThan(0));
        expect(latest.scrolledUp(tester), moreOrLessEquals(met + 40));
      },
    );

    testWidgets(
      "when 'Thanks, and on holidays?' says Not sent, twelve replies come under it, and you scroll up to it and press Send again, "
      'then the view goes to the foot, where yours stands on its way.',
      (tester) async {
        await open(tester, backend, ChatState.search.id);
        await send(tester, words);
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(motionLimit);
        backend.write(ChatState.search.id, [
          for (var nth = 1; nth <= 12; nth++)
            AgentMessage(
              id: 'later-$nth',
              at: DateTime(2026, 11, 6, 14, 32),
              text: 'Later, $nth of 12.',
            ),
        ]);
        await deliver(tester);
        await settle(tester);
        await tester.scrollUntilVisible(
          find.text('Send again'),
          100,
          scrollable: find.descendant(
            of: find.byType(ThreadView),
            matching: find.byType(Scrollable),
          ),
        );
        await settle(tester);

        await tester.tap(find.text('Send again'));
        await settle(tester);

        expect(
          (latest.scrolledUp(tester), messagesIn(tester).last),
          (0, words),
        );
      },
    );
  });

  group(
    "Given Search open with its agent done, your 'First, the sizes.' that says Not sent, and the agent's 'Drawn.' come under it since,",
    () {
      const unsent = 'First, the sizes.';
      const since = 'Drawn.';
      late Unwritten backend;

      setUp(() {
        backend = Unwritten(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [queue.asked(asked)],
          },
        );
      });

      Future<void> notSent(WidgetTester tester) async {
        await open(tester, backend, ChatState.search.id);
        await send(tester, unsent);
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(motionLimit);
        backend.write(ChatState.search.id, [
          AgentMessage(
            id: 'r1',
            at: DateTime(2026, 11, 6, 14, 31),
            text: since,
          ),
        ]);
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();
      }

      testWidgets('when you press Send again, '
          "then it goes on its way under the agent's words, once.", (
        tester,
      ) async {
        await notSent(tester);

        await tester.tap(find.text('Send again'));
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(messagesIn(tester), [asked, since, unsent]);
      });

      testWidgets('when you press Send again, '
          'then it folds away where it was as it opens in at the end.', (
        tester,
      ) async {
        await notSent(tester);
        final full = queue.shownOf(tester, unsent);

        await tester.tap(find.text('Send again'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(messagesIn(tester), [asked, unsent, since, unsent]);
        expect([
          for (final each in queue.inThread(unsent).evaluate())
            tester
                .getSize(
                  foldAround(find.byElementPredicate((other) => other == each)),
                )
                .height,
        ], everyElement(inExclusiveRange(0, full)));
      });

      testWidgets('when its line comes after all, '
          "then it stands under the agent's words, once.", (tester) async {
        await notSent(tester);

        await land(
          tester,
          backend,
          ChatState.search.id,
          recorded('m2', unsent),
        );
        await tester.pump(motionLimit);
        await tester.pump();

        expect(messagesIn(tester), [asked, since, unsent]);
      });
    },
  );
}
