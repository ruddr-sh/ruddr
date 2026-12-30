import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart' hide boxOf;

import '../backend/server_backend_test.dart' show snapshotOf;
import '../support/app.dart';
import '../support/card_comes.dart';
import '../support/fake_api.dart';
import '../support/messages_first.dart';
import '../support/motion.dart';
import '../support/retry_fix.dart' show retryFix;
import '../support/wire_fixtures.dart' show retryFixRow;
import 'card_comes_wire_test.dart'
    show cardOf, p9, recordOf, serverTells, underCard;
import 'chat_ahead_test.dart'
    show
        boxOf,
        broughtBy,
        modelWith,
        newIn,
        open,
        readsOf,
        reply,
        saidIn,
        windowOver,
        yours;
import 'chat_models_test.dart' show gone, listed, tell;
import 'chats_held_test.dart' show comesBack, marked;

// A chat you open before its model has come is answered with its messages
// first (A518; S728): its thread shows them at once, its cards and its other
// parts on their way. The stream's own copy brings those. It may have been
// built before the answer, so it stands behind the answer until the server
// says that it holds every message the answer did, and then takes its place.

/// The parts of chat [chat]'s model still on their way to [window].
Set<ModelPart> comingTo(ProviderContainer window, int chat) =>
    window.read(chatModelsProvider)[ChatId(chat)]!.follows;

/// Chat [chat]'s draft, [text] at its [version], as the stream tells it.
wire.ChatModelEvent draftIn(int chat, String text, {required int version}) =>
    wire.ChatModelEvent(
      kind: wire.ChatModelEventKind.draft,
      chatId: chat,
      draft: wire.ChatDraft(
        text: text,
        at: DateTime.utc(2026, 11, 22, 9),
        version: version,
      ),
    );

/// What chat [chat]'s thread in [window] says at each of its changes, from
/// now on, as they come.
List<List<String>> saidFromNow(ProviderContainer window, int chat) {
  final said = <List<String>>[];
  window.listen(
    threadProvider(ChatId(chat)),
    (_, _) => said.add(saidIn(window, chat)),
  );
  return said;
}

void main() {
  group(
    'Given chats 1 and 2 listed, none of their models come, and the server answering for chat 2 with its messages first,',
    () {
      late FakeApi api;
      late ProviderContainer window;

      setUp(() async {
        api = FakeApi()
          ..wholeModels[2] = messagesFirst(
            modelWith(2, [
              yours('Is it done?', id: 'line-1', minute: 1),
              reply('Halfway.', minute: 2),
            ]),
            key: 'first',
          );
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 2]),
        ]);
      });

      group('when you open chat 2,', () {
        setUp(() => open(window, 2));

        test('then its thread shows its messages.', () {
          expect(saidIn(window, 2), ['Is it done?', 'Halfway.']);
        });

        test('then every other part of it is on its way.', () {
          expect(comingTo(window, 2), ModelPart.values.toSet());
        });
      });
    },
  );

  group(
    'Given chat 2 open on its messages, sent first, the reply Halfway. the last of them, and the draft "And the docs" at version 5,',
    () {
      late FakeApi api;
      late ProviderContainer window;

      setUp(() async {
        api = FakeApi()
          ..wholeModels[2] = messagesFirst(
            modelWith(
              2,
              [
                yours('Is it done?', id: 'line-1', minute: 1),
                reply('Halfway.', minute: 2),
              ],
              draft: 'And the docs',
              version: 5,
            ),
            key: 'first',
          );
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 2]),
        ]);
        await open(window, 2);
      });

      /// The stream's copy as it was before you asked: the turn before, the
      /// draft at version 3.
      final builtBefore = broughtBy(
        modelWith(2, [reply('Built.', minute: 0)], draft: 'And', version: 3),
      );

      /// Your question and Halfway., as they came in that copy since.
      final cameSince = newIn(2, [
        yours('Is it done?', id: 'line-1', minute: 1),
        reply('Halfway.', minute: 2),
      ]);

      group(
        "when the stream brings its copy, built before your question, and hasn't said that it caught up,",
        () {
          setUp(() => tell(api, [builtBefore]));

          test('then the thread shows the messages it showed.', () {
            expect(saidIn(window, 2), ['Is it done?', 'Halfway.']);
          });

          test("then the window isn't caught up with the chat.", () {
            expect(
              window.read(chatModelProvider(const ChatId(2)))!.caughtUp,
              isFalse,
            );
          });
        },
      );

      group(
        'when the stream brings its copy, built before your question, then what came since with the reply Done., and says that it caught up,',
        () {
          late List<List<String>> said;
          late List<String?> boxes;

          setUp(() async {
            said = saidFromNow(window, 2);
            boxes = [boxOf(window, 2)];
            window.listen(
              composerDraftsProvider,
              (_, _) => boxes.add(boxOf(window, 2)),
            );
            await tell(api, [
              builtBefore,
              cameSince,
              draftIn(2, 'And the docs', version: 5),
              newIn(2, [reply('Done.', minute: 3)]),
              caughtUpWith(2, key: 'first'),
            ]);
          });

          test('then the thread shows each message once, Done. the last.', () {
            expect(saidIn(window, 2), [
              'Built.',
              'Is it done?',
              'Halfway.',
              'Done.',
            ]);
          });

          test('then no message it showed left it meanwhile.', () {
            expect(
              said,
              everyElement(containsAllInOrder(['Is it done?', 'Halfway.'])),
            );
          });

          test('then its box held the draft at version 5 throughout.', () {
            expect(boxes, everyElement('And the docs'));
          });

          test('then the window is caught up with the chat.', () {
            expect(
              window.read(chatModelProvider(const ChatId(2)))!.caughtUp,
              isTrue,
            );
          });
        },
      );

      test(
        'when the stream says that its copy caught up with another answer of the chat, '
        'then the thread shows the messages it showed.',
        () async {
          await tell(api, [builtBefore, caughtUpWith(2, key: 'another')]);

          expect(saidIn(window, 2), ['Is it done?', 'Halfway.']);
        },
      );

      test(
        'when the stream brings its copy, its map and its records on their way, and says that it caught up with its records on their way alone, '
        'then its records alone are on their way.',
        () async {
          await tell(api, [
            broughtBy(
              modelWith(2, [
                yours('Is it done?', id: 'line-1', minute: 1),
                reply('Halfway.', minute: 2),
              ]).copyWith(
                follows: [wire.ChatModelPart.map, wire.ChatModelPart.records],
              ),
            ),
            caughtUpWith(
              2,
              key: 'first',
              follows: [wire.ChatModelPart.records],
            ),
          ]);

          expect(comingTo(window, 2), {ModelPart.records});
        },
      );

      test(
        "when a reply comes in a thread of the chat's with the stream's copy, which then says that it caught up, "
        'then that thread shows it.',
        () async {
          final side = chatThreadItemsProvider((
            const ChatId(2),
            const ChatThreadId(7),
          ));
          window.listen(side, (_, _) {});
          await pumpEventQueue();

          await tell(api, [
            builtBefore,
            cameSince,
            newIn(2, [
              reply('In the thread.', minute: 3).copyWith(threadId: 7),
            ]),
            caughtUpWith(2, key: 'first'),
          ]);

          expect(
            [for (final item in window.read(side).items) item.id],
            ['In the thread.'],
          );
        },
      );

      test(
        "when the stream's copy, marked two, says that it caught up, and the stream drops, "
        'then the window names chat 2 by that mark as it opens again.',
        () async {
          await tell(api, [
            marked(builtBefore, 'one'),
            marked(cameSince, 'two'),
            caughtUpWith(2, key: 'first'),
          ]);

          await comesBack(api);

          expect(api.modelsHolds.last, {2: 'two'});
        },
      );

      group(
        "when the stream's copy comes, marked one, and the stream drops before it caught up,",
        () {
          setUp(() async {
            await tell(api, [marked(builtBefore, 'one')]);
            await comesBack(api);
          });

          test('then the thread shows the messages it showed.', () {
            expect(saidIn(window, 2), ['Is it done?', 'Halfway.']);
          });

          test('then the window names no chat it holds.', () {
            expect(api.modelsHolds.last, <int, String>{});
          });
        },
      );

      test(
        'when the stream drops, and the next one brings the chat with the reply Done., naming no answer, '
        'then the thread shows Done. too.',
        () async {
          await comesBack(api);
          // Its read by itself answers no sooner than the stream.
          api.modelReadsHeld[2] = Completer();

          await tell(api, [
            listed([1, 2]),
            broughtBy(
              modelWith(2, [
                yours('Is it done?', id: 'line-1', minute: 1),
                reply('Halfway.', minute: 2),
                reply('Done.', minute: 3),
              ]),
            ),
          ]);

          expect(saidIn(window, 2), ['Is it done?', 'Halfway.', 'Done.']);
        },
      );

      test('when the server tells that chat 2 went, and then brings it again, '
          'then the thread shows it as it came.', () async {
        await tell(api, [
          gone(2),
          broughtBy(modelWith(2, [reply('Back.', minute: 4)])),
        ]);

        expect(saidIn(window, 2), contains('Back.'));
      });
    },
  );

  group(
    'Given chat 1 come, and chat 2 opened before its model, its messages on their way,',
    () {
      late FakeApi api;
      late ProviderContainer window;
      late Completer<void> answer;

      setUp(() async {
        api = FakeApi()
          ..wholeModels[2] = messagesFirst(
            modelWith(2, [reply('Halfway.', minute: 2)]),
            key: 'first',
          )
          ..modelReadsHeld[2] = answer = Completer();
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 3, 2]),
          broughtBy(modelWith(1, [reply('In chat 1.', minute: 1)])),
        ]);
        await open(window, 2);
      });

      group(
        'when you leave it for chat 1, its messages come, and you open it again,',
        () {
          setUp(() async {
            await open(window, 1);
            answer.complete();
            await pumpEventQueue();
            await open(window, 2);
          });

          test('then its thread shows them.', () {
            expect(saidIn(window, 2), ['Halfway.']);
          });

          test('then they were asked for once.', () {
            expect(readsOf(api), [2]);
          });
        },
      );

      test(
        "when you leave it for chat 1, its messages come, and the stream's copy with the reply Done. says that it caught up, "
        'then the window holds Done. for when you open it again.',
        () async {
          await open(window, 1);
          answer.complete();
          await pumpEventQueue();
          await tell(api, [
            broughtBy(
              modelWith(2, [
                reply('Halfway.', minute: 2),
                reply('Done.', minute: 3),
              ]),
            ),
            caughtUpWith(2, key: 'first'),
          ]);

          expect(saidIn(window, 2), ['Halfway.', 'Done.']);
        },
      );

      test(
        "when the stream's copy comes and says that it caught up, then its messages asked for, and then the reply Done. on the stream, "
        'then its thread shows Done.',
        () async {
          await tell(api, [
            broughtBy(modelWith(2, [reply('Halfway.', minute: 2)])),
            caughtUpWith(2, key: 'first'),
          ]);
          answer.complete();
          await pumpEventQueue();
          await tell(api, [
            newIn(2, [reply('Done.', minute: 3)]),
          ]);

          expect(saidIn(window, 2), ['Halfway.', 'Done.']);
        },
      );

      group(
        'when the stream drops, its messages come, and the next stream lists the chats,',
        () {
          setUp(() async {
            await comesBack(api);
            answer.complete();
            await pumpEventQueue();
            api.wholeModels[2] = messagesFirst(
              modelWith(2, [
                reply('Halfway.', minute: 2),
                reply('Done.', minute: 3),
              ]),
              key: 'second',
            );
            await tell(api, [
              listed([1, 3, 2]),
            ]);
          });

          test('then its messages were asked for again.', () {
            expect(readsOf(api), [2, 2]);
          });

          test('then its thread shows them as they stand now.', () {
            expect(saidIn(window, 2), ['Halfway.', 'Done.']);
          });
        },
      );

      test(
        'when the server tells that chat 2 went, and then its messages come, '
        'then the window holds chat 1 alone.',
        () async {
          await tell(api, [gone(2)]);
          answer.complete();
          await pumpEventQueue();

          expect(window.read(chatModelsProvider).keys, [const ChatId(1)]);
        },
      );

      test(
        'when the list says chat 2 is archived, and the server tells that it went, '
        'then it comes whole, asked for again.',
        () async {
          api
            ..modelReadsHeld.clear()
            ..wholeModels[2] = modelWith(2, [reply('Halfway.', minute: 2)])
            ..lists.last.add(
              snapshotOf([
                retryFixRow().copyWith(
                  chatId: 2,
                  archivedAt: DateTime.utc(2026, 11, 22),
                ),
              ]),
            );
          await pumpEventQueue();
          await tell(api, [gone(2)]);

          expect(
            (
              said: saidIn(window, 2).join(' '),
              asked: readsOf(api).join(' '),
              coming: comingTo(window, 2).length,
            ),
            (said: 'Halfway.', asked: '2 2', coming: 0),
          );
        },
      );
    },
  );

  group(
    'Given chat 1 come, the stream dropped with the models of chats 3 and 2 still to come, and chat 2 opened since,',
    () {
      late FakeApi api;
      late ProviderContainer window;

      setUp(() async {
        api = FakeApi()
          ..wholeModels[2] = messagesFirst(
            modelWith(2, [reply('Halfway.', minute: 2)]),
            key: 'the stream that dropped',
          );
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 3, 2]),
          broughtBy(modelWith(1, [reply('In chat 1.', minute: 1)])),
        ]);
        await comesBack(api);
        await open(window, 2);
      });

      test(
        'when the next stream has listed nothing yet, '
        "then chat 2's messages aren't asked for.",
        () => expect(readsOf(api), isEmpty),
      );

      test(
        'when the next stream lists the chats, brings chat 2 with the reply Done., says that it caught up with what was asked since, and brings the reply And more., '
        'then its thread shows every message.',
        () async {
          api.wholeModels[2] = messagesFirst(
            modelWith(2, [reply('Halfway.', minute: 2)]),
            key: 'the next stream',
          );

          await tell(api, [
            listed([1, 3, 2]),
          ]);
          await tell(api, [
            broughtBy(
              modelWith(2, [
                reply('Halfway.', minute: 2),
                reply('Done.', minute: 3),
              ]),
            ),
            caughtUpWith(2, key: 'the next stream'),
            newIn(2, [reply('And more.', minute: 4)]),
          ]);

          expect(saidIn(window, 2), ['Halfway.', 'Done.', 'And more.']);
        },
      );
    },
  );

  test(
    'Given chat 2 opened before its model came, and sent whole by a server from before, naming no key, '
    'when the stream brings its copy, built before Halfway., and then what came since, naming none either, '
    'then the thread shows each message once.',
    () async {
      final api = FakeApi()
        ..wholeModels[2] = modelWith(2, [
          reply('Reading.', minute: 1),
          reply('Halfway.', minute: 2),
        ]);
      final window = windowOver(api);
      await pumpEventQueue();
      await tell(api, [
        listed([1, 2]),
      ]);
      await open(window, 2);

      await tell(api, [
        broughtBy(modelWith(2, [reply('Reading.', minute: 1)])),
        newIn(2, [reply('Halfway.', minute: 2)]),
        newIn(2, [reply('Done.', minute: 3)]),
      ]);

      expect(saidIn(window, 2), ['Reading.', 'Halfway.', 'Done.']);
    },
  );

  group(
    "Given Retry fix opened in the window before its model came, sent with P9's card over your message, P9's record on its way,",
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..modelsInLine.addAll([1, 2])
          ..modelFollows[1] = [wire.ChatModelPart.records]
          ..pages[(1, null)] = wire.ChatPage(items: [cardOf(9), underCard])
          ..wholeModels[1] = messagesFirst(
            wireModelOf(1, turn: wire.ChatTurn(items: [cardOf(9), underCard])),
            key: 'first',
          ),
      );

      testWidgets('when its messages are in, '
          "then P9's card stands as still bars over your message.", (
        tester,
      ) async {
        await openBehindSearch(tester, api);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
        expect(
          tester.getRect(find.byType(DecisionCardView)).bottom,
          lessThanOrEqualTo(tester.getRect(underShown).top),
        );
      });

      testWidgets(
        "when the stream's copy comes, says that it caught up, and brings P9's record, "
        "then P9's card reads its question, its bars gone.",
        (tester) async {
          await openBehindSearch(tester, api);

          api.letModelCome(1);
          await serverTells(tester, api, [
            caughtUpWith(
              1,
              key: 'first',
              follows: [wire.ChatModelPart.records],
            ),
            recordOf(p9),
          ]);

          expect(
            (
              question: drawsIn(
                find.byType(DecisionCardView),
                'Which way does the retry go?',
              ),
              bars: barsIn(find.byType(DecisionCardView)).evaluate().length,
            ),
            (question: true, bars: 0),
          );
        },
      );

      testWidgets(
        "when the stream's copy comes, says that it caught up, and brings P9's record, "
        'then your message under the card stands where it stood.',
        (tester) async {
          await openBehindSearch(tester, api);
          final stood = tester.getRect(underShown);

          api.letModelCome(1);
          await serverTells(tester, api, [
            caughtUpWith(
              1,
              key: 'first',
              follows: [wire.ChatModelPart.records],
            ),
            recordOf(p9),
          ]);

          expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
        },
      );
    },
  );

  group(
    "Given Retry fix opened in the window before its model came, sent with P9's card over your message, P9's record on its way, and its agent on a new turn that starts with your message,",
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..modelsInLine.addAll([1, 2])
          ..modelFollows[1] = [wire.ChatModelPart.records]
          ..pages[(1, null)] = wire.ChatPage(
            items: [underCard, reply('Newer.', minute: 50)],
            before: '40',
          )
          ..histories[(1, '40')] = wire.ChatHistory(
            items: [cardOf(9)],
            decisions: [],
            pages: [],
            follows: [wire.ChatModelPart.records],
          )
          ..wholeModels[1] = messagesFirst(
            wireModelOf(1, turn: wire.ChatTurn(items: [cardOf(9), underCard])),
            key: 'first',
          ),
      );

      testWidgets(
        "when the stream's copy comes, of the new turn, and says that it caught up, its records all in, "
        "then P9's card still stands as still bars.",
        (tester) async {
          await openBehindSearch(tester, api);

          api.letModelCome(1);
          await serverTells(tester, api, [caughtUpWith(1, key: 'first')]);

          expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
        },
      );

      testWidgets(
        "when the stream's copy comes, of the new turn, says that it caught up, and brings P9's record with the page above that turn, "
        "then P9's card reads its question, its bars gone.",
        (tester) async {
          await openBehindSearch(tester, api);

          api.letModelCome(1);
          await serverTells(tester, api, [
            caughtUpWith(1, key: 'first'),
            recordOf(p9),
            pageRecordsIn(1, before: '40'),
          ]);

          expect(
            (
              question: drawsIn(
                find.byType(DecisionCardView),
                'Which way does the retry go?',
              ),
              bars: barsIn(find.byType(DecisionCardView)).evaluate().length,
            ),
            (question: true, bars: 0),
          );
        },
      );
    },
  );

  group(
    "Given chat 1 open on its messages, sent first, P9's card two pages above its new turn, and P9's record on its way,",
    () {
      late FakeApi api;
      late ProviderContainer window;
      final newTurn = modelWith(1, [
        underCard,
        reply('Newer.', minute: 50),
      ], before: '40');

      setUp(() async {
        api = FakeApi()
          ..histories[(1, '40')] = wire.ChatHistory(
            items: [reply('Between.', minute: 35)],
            before: '20',
            decisions: [],
            pages: [],
          )
          ..histories[(1, '20')] = wire.ChatHistory(
            items: [cardOf(9)],
            decisions: [p9],
            pages: [],
          )
          ..wholeModels[1] = messagesFirst(
            modelWith(1, [cardOf(9), reply('Between.', minute: 35), underCard]),
            key: 'first',
          );
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([2, 1]),
        ]);
        await open(window, 1);
      });

      test(
        "when the stream's copy comes, of the new turn, and says that it caught up, "
        'then the window holds P9 for its card.',
        () async {
          await tell(api, [broughtBy(newTurn), caughtUpWith(1, key: 'first')]);

          expect(recordIn(window, 1, 9), (held: true, coming: false));
        },
      );

      test(
        'when the stream drops, and the next one brings the chat on its new turn, '
        'then the window holds P9 for its card.',
        () async {
          await comesBack(api);
          // Its read by itself answers no sooner than the stream.
          api.modelReadsHeld[1] = Completer();
          await tell(api, [
            listed([2, 1]),
            broughtBy(newTurn),
          ]);

          expect(recordIn(window, 1, 9), (held: true, coming: false));
        },
      );

      test(
        'when the stream drops, the chat is read by itself again, and the next stream brings it on its new turn and says that it caught up, '
        'then the window holds P9 for its card.',
        () async {
          await comesBack(api);
          await tell(api, [
            listed([2, 1]),
          ]);
          await tell(api, [broughtBy(newTurn), caughtUpWith(1, key: 'first')]);

          expect(recordIn(window, 1, 9), (held: true, coming: false));
        },
      );

      test(
        "when the stream's copy comes, of the new turn, and says that it caught up, but P9 has gone from the chat's history, "
        "then P9 isn't on its way any more.",
        () async {
          api.histories[(1, '40')] = wire.ChatHistory(
            items: [reply('Between.', minute: 35)],
            decisions: [],
            pages: [],
          );

          await tell(api, [broughtBy(newTurn), caughtUpWith(1, key: 'first')]);

          expect(recordIn(window, 1, 9), (held: false, coming: false));
        },
      );
    },
  );
}

/// Whether [window] holds decision [id] of chat [chat] for the card that
/// draws it, and whether it's still on its way.
({bool held, bool coming}) recordIn(
  ProviderContainer window,
  int chat,
  int id,
) {
  final of = (ChatId(chat), DecisionId(id));
  window
    ..listen(chatDecisionProvider(of), (_, _) {})
    ..listen(decisionComingProvider(of), (_, _) {});
  return (
    held: window.read(chatDecisionProvider(of)) != null,
    coming: window.read(decisionComingProvider(of)),
  );
}

/// Starts the app over [api], which lists Search and then Retry fix, and
/// opens Retry fix.
Future<void> openBehindSearch(WidgetTester tester, FakeApi api) async {
  await pumpApp(tester, backend: ServerBackend(api));
  api.lists.last.add(searchThenRetryFix);
  await deliver(tester);
  openChat(tester, retryFix);
  await settle(tester);
}
