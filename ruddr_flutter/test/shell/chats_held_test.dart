import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart' hide boxOf;

import '../backend/threads_test.dart' show contextRow;
import '../support/fake_api.dart';
import '../support/messages_first.dart';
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
        windowOver;
import 'chat_models_test.dart' show gone, listed, tell;

// Coming back, the window keeps the chats it holds (A460; phone-open/p1):
// the server marks each with what it tells of it, the window gives each
// mark back as its stream opens again, and the server alone says what still
// stands. What stands isn't touched; the rest comes as it always did, but for
// the chat you have open, which is read by itself where others come ahead of
// it, so that you see what came meanwhile before the others' (A653).

/// [event] with its chat's [mark] as the server gives it, empty for none.
wire.ChatModelEvent marked(wire.ChatModelEvent event, String mark) =>
    event.copyWith(mark: mark);

/// Every part of chat [chat]'s model in, with nothing on its way.
wire.ChatModelEvent allIn(int chat) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.follows,
  chatId: chat,
  follows: [],
);

/// Chat [chat] stands as the window holds it, but the parts that [follows]
/// names, its box holding [draft] at its [version].
wire.ChatModelEvent stands(
  int chat, {
  List<wire.ChatModelPart> follows = const [],
  String draft = '',
  int version = 0,
  wire.ChatGoal? goal,
}) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.held,
  chatId: chat,
  draft: wire.ChatDraft(
    text: draft,
    at: DateTime.utc(2026, 11, 22, 9),
    version: version,
  ),
  answeredThreads: [],
  goal: goal,
  caughtUp: true,
  follows: follows,
);

/// A coordinator's state's block [block], its newest line [line].
wire.StateBlockView blockOf(String block, {required String line}) {
  final at = DateTime.utc(2026, 11, 22, 9);
  return wire.StateBlockView(
    block: block,
    title: block,
    members: [],
    lines: [wire.StateLine(version: 1, text: line, at: at)],
    changedAt: at,
    thread: [],
  );
}

/// An hour of a chat's map from [hour] on, [messages] in it.
wire.MapStretch stretchAt(int hour, {required int messages}) => wire.MapStretch(
  from: DateTime.utc(2026, 11, 22, hour),
  to: DateTime.utc(2026, 11, 22, hour + 1),
  messages: messages,
  runs: 0,
  lines: messages,
);

/// Drops the chats' models' stream, as while the phone is locked, which
/// opens again.
Future<void> comesBack(FakeApi api) async {
  await api.modelStreams.last.close();
  await pumpEventQueue();
}

/// Chat [chat]'s model as [window] holds it.
ChatModel modelIn(ProviderContainer window, int chat) =>
    window.read(chatModelsProvider)[ChatId(chat)]!;

/// The newest line of each block of chat [chat]'s state in [window].
Map<String, String?> stateIn(ProviderContainer window, int chat) => {
  for (final block in modelIn(window, chat).state!.blocks)
    block.id: block.latest?.text,
};

void main() {
  test('Given Ruddr closed, '
      "when it starts and opens the chats' stream, "
      'then it takes marks, and names no chat it holds.', () async {
    final api = FakeApi();

    windowOver(api);
    await pumpEventQueue();

    expect(api.modelsHolds, [<int, String>{}]);
  });

  group(
    "Given the window holding chat 1, marked one, then one-b as its state came, and chat 2, marked two,",
    () {
      late FakeApi api;
      late ProviderContainer window;

      setUp(() async {
        api = FakeApi();
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 2]),
          marked(
            broughtBy(modelWith(1, [reply('In chat 1.', minute: 1)])),
            'one',
          ),
          marked(
            broughtBy(modelWith(2, [reply('In chat 2.', minute: 1)])),
            'two',
          ),
          marked(allIn(1), 'one-b'),
        ]);
      });

      test('when it comes back, '
          'then it names each by the last mark it was given.', () async {
        await comesBack(api);

        expect(api.modelsHolds.last, {1: 'one-b', 2: 'two'});
      });

      test(
        "when a reply comes in chat 1, which ends its mark, as the connection drops, "
        'then it comes back naming chat 2 alone.',
        () async {
          api.modelStreams.last.add(
            marked(newIn(1, [reply('More in chat 1.', minute: 2)]), ''),
          );
          await comesBack(api);

          expect(api.modelsHolds.last, {2: 'two'});
        },
      );

      test('when chat 2 is archived and it comes back, '
          'then it names chat 1 alone.', () async {
        await tell(api, [gone(2)]);
        await comesBack(api);

        expect(api.modelsHolds.last, {1: 'one-b'});
      });

      test('when it comes back twice, chat 2 not listed the first time, '
          'then it names chat 1 alone.', () async {
        await comesBack(api);
        await tell(api, [
          listed([1]),
          stands(1),
        ]);
        await comesBack(api);

        expect(api.modelsHolds.last, {1: 'one-b'});
      });

      test(
        'when it comes back twice, the first time before the server answers, '
        'then it names both as it did.',
        () async {
          await comesBack(api);
          await comesBack(api);

          expect(api.modelsHolds.last, {1: 'one-b', 2: 'two'});
        },
      );

      test(
        'when it comes back to a server from before marks, which tells chat 1 whole with a reply more, and it comes back again, '
        'then it names chat 2 alone, whose model never came.',
        () async {
          await comesBack(api);
          await tell(api, [
            listed([1, 2]),
            broughtBy(
              modelWith(1, [
                reply('In chat 1.', minute: 1),
                reply('More in chat 1.', minute: 2),
              ]),
            ),
          ]);
          await comesBack(api);

          expect(api.modelsHolds.last, {2: 'two'});
        },
      );

      test(
        'when it comes back, and the server tells chat 1 whole but its threads, which stand, with no word on its mark, and it comes back again, '
        "then it names chat 1 by the mark it had.",
        () async {
          await comesBack(api);
          await tell(api, [
            listed([1, 2]),
            broughtBy(
              modelWith(1, [reply('More in chat 1.', minute: 2)]),
            ).copyWith(asHeld: [wire.ChatModelPart.threads]),
          ]);
          await comesBack(api);

          expect(api.modelsHolds.last, {1: 'one-b', 2: 'two'});
        },
      );

      test('when its chats are read from the start again, none held yet, '
          'then it names no chat.', () async {
        window.invalidate(chatModelsProvider);
        window.read(chatModelsProvider);
        await pumpEventQueue();

        expect(api.modelsHolds.last, isEmpty);
      });

      test('when it comes back to a list of chat 1 alone, which stands, '
          'then it holds chat 1 alone.', () async {
        await comesBack(api);
        await tell(api, [
          listed([1]),
          stands(1),
        ]);

        expect(window.read(chatModelsProvider).keys, [const ChatId(1)]);
      });

      test(
        'when it comes back and you open chat 2 before the server answers for it, '
        "then chat 2's model alone is read by itself (A653).",
        () async {
          await comesBack(api);
          await tell(api, [
            listed([1, 2]),
          ]);
          await open(window, 2);

          expect(readsOf(api), [2]);
        },
      );
    },
  );

  group(
    'Given chat 1 open with the reply Reading., its state\'s plan "Planned" and tests "None yet", a thread and an hour of map, and the connection dropped and back,',
    () {
      late FakeApi api;
      late ProviderContainer window;
      late ChatModel was;
      late Thread shown;

      setUp(() async {
        api = FakeApi();
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1]),
          marked(
            broughtBy(
              modelWith(1, [reply('Reading.', minute: 1)]).copyWith(
                state: wire.ChatState(
                  blocks: [
                    blockOf('plan', line: 'Planned'),
                    blockOf('tests', line: 'None yet'),
                  ],
                  units: [],
                ),
                threads: [contextRow().copyWith(chatId: 1)],
                map: wire.ChatMap(
                  first: 0,
                  stretches: [stretchAt(9, messages: 1)],
                  days: [],
                ),
              ),
            ),
            'one',
          ),
        ]);
        await open(window, 1);
        was = modelIn(window, 1);
        shown = window.read(threadProvider(const ChatId(1)));
        await comesBack(api);
        await tell(api, [
          listed([1]),
        ]);
      });

      test('when the server has yet to answer for it, '
          'then its thread is as it was shown.', () {
        expect(window.read(threadProvider(const ChatId(1))), same(shown));
      });

      test(
        'when the server says it stands, '
        'then its thread is as it was shown, nothing in it taken again.',
        () async {
          await tell(api, [stands(1)]);

          expect(window.read(threadProvider(const ChatId(1))), same(shown));
        },
      );

      test('when the server says it stands, '
          'then its turn, state, threads and map are those it held.', () async {
        await tell(api, [stands(1)]);

        final now = modelIn(window, 1);
        expect(
          [now.turn, now.state, now.threads, now.map],
          [same(was.turn), same(was.state), same(was.threads), same(was.map)],
        );
      });

      test('when the server says it stands, '
          'then the window is caught up with it.', () async {
        await tell(api, [stands(1)]);

        expect(modelIn(window, 1).caughtUp, isTrue);
      });

      test(
        'when the server says it stands, with a draft you wrote on another device, '
        'then its box holds the draft.',
        () async {
          await tell(api, [stands(1, draft: 'And the docs', version: 5)]);

          expect(boxOf(window, 1), 'And the docs');
        },
      );

      test('when the server says it stands, with a goal set meanwhile, '
          'then it has the goal.', () async {
        await tell(api, [
          stands(
            1,
            goal: wire.ChatGoal(
              objective: 'Capture B in dark',
              state: wire.ChatGoalState.checking,
            ),
          ),
        ]);

        expect(modelIn(window, 1).goal?.objective, 'Capture B in dark');
      });

      test('when the server says it stands, and then the reply Done. comes, '
          'then its thread shows Reading. and Done.', () async {
        await tell(api, [
          stands(1),
          marked(newIn(1, [reply('Done.', minute: 2)]), ''),
        ]);

        expect(saidIn(window, 1), ['Reading.', 'Done.']);
      });

      test(
        'when the server says it stands, and then its plan becomes "Designed", '
        'then its tests still say "None yet" beside it.',
        () async {
          await tell(api, [
            stands(1),
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.state,
              chatId: 1,
              stateChange: wire.StateEvent(
                kind: wire.StateEventKind.changed,
                block: blockOf('plan', line: 'Designed'),
              ),
            ),
          ]);

          expect(stateIn(window, 1), {'plan': 'Designed', 'tests': 'None yet'});
        },
      );

      test('when the server says it stands but its map, which grew by an hour, '
          'then its map holds both hours.', () async {
        await tell(api, [
          stands(1, follows: [wire.ChatModelPart.map]),
          wire.ChatModelEvent(
            kind: wire.ChatModelEventKind.map,
            chatId: 1,
            map: wire.ChatMap(
              first: 1,
              stretches: [stretchAt(10, messages: 4)],
              days: [],
            ),
          ),
          allIn(1),
        ]);

        expect(
          [
            for (final stretch in modelIn(window, 1).map!.stretches)
              stretch.messages,
          ],
          [1, 4],
        );
      });

      test('when the server says it stands but its state, still on its way, '
          'then it shows the state it held, and none as on its way.', () async {
        await tell(api, [
          stands(1, follows: [wire.ChatModelPart.state]),
        ]);

        expect(
          (
            modelIn(window, 1).state,
            window.read(partComingProvider((const ChatId(1), ModelPart.state))),
          ),
          (was.state, false),
        );
      });

      /// Its model with the reply Done. since, whole but its state, its
      /// threads and its map, which stand as the window holds them.
      final wholeButParts =
          broughtBy(
            modelWith(1, [
              reply('Reading.', minute: 1),
              reply('Done.', minute: 2),
            ]).copyWith(follows: []),
          ).copyWith(
            asHeld: [
              wire.ChatModelPart.state,
              wire.ChatModelPart.threads,
              wire.ChatModelPart.map,
            ],
          );

      test(
        'when the server tells it whole with the reply Done. but its state, which stands, and then its plan becomes "Designed", '
        'then its tests still say "None yet" beside it.',
        () async {
          await tell(api, [
            wholeButParts,
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.state,
              chatId: 1,
              stateChange: wire.StateEvent(
                kind: wire.StateEventKind.changed,
                block: blockOf('plan', line: 'Designed'),
              ),
            ),
          ]);

          expect(stateIn(window, 1), {'plan': 'Designed', 'tests': 'None yet'});
        },
      );

      test(
        'when the server tells it whole with the reply Done., its state still on its way, then says that state stands, and then its plan becomes "Designed", '
        'then its tests still say "None yet" beside it.',
        () async {
          await tell(api, [
            broughtBy(
              modelWith(1, [
                reply('Reading.', minute: 1),
                reply('Done.', minute: 2),
              ]).copyWith(follows: [wire.ChatModelPart.state]),
            ),
            allIn(1).copyWith(asHeld: [wire.ChatModelPart.state]),
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.state,
              chatId: 1,
              stateChange: wire.StateEvent(
                kind: wire.StateEventKind.changed,
                block: blockOf('plan', line: 'Designed'),
              ),
            ),
          ]);

          expect(stateIn(window, 1), {'plan': 'Designed', 'tests': 'None yet'});
        },
      );

      group(
        'when the server tells it whole with the reply Done., but its state, threads and map, which stand,',
        () {
          setUp(() => tell(api, [wholeButParts]));

          test('then its thread shows Reading. and Done.', () {
            expect(saidIn(window, 1), ['Reading.', 'Done.']);
          });

          test('then its state, threads and map are those it held.', () {
            final now = modelIn(window, 1);
            expect(
              [now.state, now.threads, now.map],
              [same(was.state), same(was.threads), same(was.map)],
            );
          });
        },
      );
    },
  );

  test("Given chat 1 with the goal \"Capture B in dark\", marked one, "
      'when it comes back and the server says chat 1 stands, that goal still set, '
      'then nothing that draws its goal draws it again.', () async {
    final api = FakeApi();
    final window = windowOver(api);
    await pumpEventQueue();
    await tell(api, [
      listed([1]),
      marked(
        broughtBy(
          modelWith(1, []).copyWith(
            goal: wire.ChatGoal(
              objective: 'Capture B in dark',
              state: wire.ChatGoalState.checking,
            ),
          ),
        ),
        'one',
      ),
    ]);
    final drawn = <Object?>[];
    window.listen(
      chatModelProvider(
        const ChatId(1),
      ).select((model) => (model?.goal, model?.loop)),
      (_, now) => drawn.add(now),
    );

    await comesBack(api);
    await tell(api, [
      listed([1]),
      stands(
        1,
        goal: wire.ChatGoal(
          objective: 'Capture B in dark',
          state: wire.ChatGoalState.checking,
        ),
      ),
    ]);

    expect(drawn, isEmpty);
  });

  group(
    "Given chat 1 marked one, and chat 2 open before its model came, sent first with the replies Reading. and Halfway.,",
    () {
      late FakeApi api;
      late ProviderContainer window;

      setUp(() async {
        api = FakeApi()
          ..wholeModels[2] = messagesFirst(
            modelWith(2, [
              reply('Reading.', minute: 1),
              reply('Halfway.', minute: 2),
            ]),
            key: 'first',
          );
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 3, 2]),
          marked(broughtBy(modelWith(1, [])), 'one'),
        ]);
        await open(window, 2);
      });

      test("when it comes back before the stream brought chat 2's model, "
          'then it names chat 1 alone.', () async {
        await comesBack(api);

        expect(api.modelsHolds.last, {1: 'one'});
      });

      test(
        "when the stream brings chat 2's model, marked two, with both replies, and says that it caught up, and it comes back, "
        'then it names chat 2 by its mark.',
        () async {
          await tell(api, [
            marked(
              broughtBy(
                modelWith(2, [
                  reply('Reading.', minute: 1),
                  reply('Halfway.', minute: 2),
                ]),
              ),
              'two',
            ),
            caughtUpWith(2, key: 'first'),
          ]);
          await comesBack(api);

          expect(api.modelsHolds.last, {1: 'one', 2: 'two'});
        },
      );

      group(
        "when the stream brings chat 2's model, built before Halfway., marked two and then two-b as its state came, and it comes back,",
        () {
          setUp(() async {
            await tell(api, [
              marked(
                broughtBy(modelWith(2, [reply('Reading.', minute: 1)])),
                'two',
              ),
              marked(allIn(2), 'two-b'),
            ]);
            await comesBack(api);
          });

          test(
            'then it names chat 1 alone, as it holds a reply of chat 2 that no mark says.',
            () {
              expect(api.modelsHolds.last, {1: 'one'});
            },
          );

          test("then chat 2's thread still shows Reading. and Halfway.", () {
            expect(saidIn(window, 2), ['Reading.', 'Halfway.']);
          });
        },
      );

      test(
        "when the stream brings chat 2's model, built before Halfway., and it comes back twice, chat 2 whole and marked three the first time, "
        'then it names chat 2 by three.',
        () async {
          await tell(api, [
            marked(
              broughtBy(modelWith(2, [reply('Reading.', minute: 1)])),
              'two',
            ),
          ]);
          await comesBack(api);
          // Its read by itself answers no sooner than the stream.
          api.modelReadsHeld[2] = Completer();
          await tell(api, [
            listed([1, 3, 2]),
            marked(
              broughtBy(
                modelWith(2, [
                  reply('Reading.', minute: 1),
                  reply('Halfway.', minute: 2),
                ]),
              ),
              'three',
            ),
          ]);
          await comesBack(api);

          expect(api.modelsHolds.last, {1: 'one', 2: 'three'});
        },
      );
    },
  );

  group(
    'Given chat 2 open with the reply Reading., chat 1 held beside it, and the connection dropped and back, chat 2 with the reply Done. since,',
    () {
      late FakeApi api;
      late ProviderContainer window;

      /// Chat 2's model as the server has it now.
      final now = modelWith(2, [
        reply('Reading.', minute: 1),
        reply('Done.', minute: 2),
      ]);

      setUp(() async {
        api = FakeApi()..wholeModels[2] = messagesFirst(now, key: 'back');
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 2]),
          marked(broughtBy(modelWith(1, [])), 'one'),
          marked(
            broughtBy(modelWith(2, [reply('Reading.', minute: 1)])),
            'two',
          ),
        ]);
        await open(window, 2);
        await comesBack(api);
      });

      test('when the server lists chat 1 ahead of it, '
          'then its thread shows Done. with chat 1 still to come.', () async {
        await tell(api, [
          listed([1, 2]),
        ]);

        expect(saidIn(window, 2), ['Reading.', 'Done.']);
      });

      test('when the server lists it first, '
          "then no chat's model is read by itself.", () async {
        await tell(api, [
          listed([2, 1]),
        ]);

        expect(readsOf(api), isEmpty);
      });

      group(
        'when the server lists chat 1 ahead of it, and then brings both and says that chat 2 caught up,',
        () {
          setUp(() async {
            await tell(api, [
              listed([1, 2]),
            ]);
            await tell(api, [
              stands(1),
              marked(broughtBy(now), 'three'),
              caughtUpWith(2, key: 'back'),
            ]);
          });

          test('then its thread shows Reading. and Done., each once.', () {
            expect(saidIn(window, 2), ['Reading.', 'Done.']);
          });

          test('then the window is caught up with it.', () {
            expect(modelIn(window, 2).caughtUp, isTrue);
          });

          test('then it was read by itself once.', () {
            expect(readsOf(api), [2]);
          });
        },
      );
    },
  );

  test(
    'Given chat 2 open with nothing new since, chat 1 held beside it, and the connection dropped and back, '
    'when the server lists chat 1 ahead of it, answers for it by itself, and then says that it stands, '
    'then the window is caught up with it.',
    () async {
      final held = modelWith(2, [reply('Reading.', minute: 1)]);
      final api = FakeApi()..wholeModels[2] = messagesFirst(held, key: 'back');
      final window = windowOver(api);
      await pumpEventQueue();
      await tell(api, [
        listed([1, 2]),
        marked(broughtBy(modelWith(1, [])), 'one'),
        marked(broughtBy(held), 'two'),
      ]);
      await open(window, 2);
      await comesBack(api);

      await tell(api, [
        listed([1, 2]),
      ]);
      await tell(api, [stands(1), stands(2), caughtUpWith(2, key: 'back')]);

      expect(
        (said: saidIn(window, 2).join(' '), all: modelIn(window, 2).caughtUp),
        (said: 'Reading.', all: true),
      );
    },
  );

  test(
    'Given chat 2 open and scrolled up to the page above its turn, whose records were on their way as the connection dropped, chat 1 held beside it, '
    'when it comes back and chat 2 is read by itself ahead of chat 1, '
    'then that page is read again, for its records.',
    () async {
      final held = modelWith(2, [reply('Reading.', minute: 1)], before: '40');
      final api = FakeApi()
        ..wholeModels[2] = messagesFirst(held, key: 'back')
        ..histories[(2, '40')] = wire.ChatHistory(
          items: [reply('Started.', minute: 0)],
          decisions: [],
          pages: [],
          follows: [wire.ChatModelPart.records],
        );
      final window = windowOver(api);
      await pumpEventQueue();
      await tell(api, [
        listed([1, 2]),
        marked(broughtBy(modelWith(1, [])), 'one'),
        marked(broughtBy(held), 'two'),
      ]);
      await open(window, 2);
      await window.read(threadProvider(const ChatId(2)).notifier).loadOlder();

      await comesBack(api);
      await tell(api, [
        listed([1, 2]),
      ]);

      expect(
        [
          for (final call in api.calls)
            if (call.first == 'history') call,
        ],
        [
          ['history', 2, '40', true],
          ['history', 2, '40', true],
        ],
      );
    },
  );

  test(
    'Given chat 1 marked one, scrolled up to the page above its turn, whose records were on their way as the connection dropped, '
    'when it comes back and the server says chat 1 stands, '
    'then that page is read again, for its records.',
    () async {
      final api = FakeApi()
        ..histories[(1, '40')] = wire.ChatHistory(
          items: [reply('Started.', minute: 0)],
          decisions: [],
          pages: [],
          follows: [wire.ChatModelPart.records],
        );
      final window = windowOver(api);
      await pumpEventQueue();
      await tell(api, [
        listed([1]),
        marked(
          broughtBy(modelWith(1, [reply('Reading.', minute: 1)], before: '40')),
          'one',
        ),
      ]);
      await open(window, 1);
      await window.read(threadProvider(const ChatId(1)).notifier).loadOlder();

      await comesBack(api);
      await tell(api, [
        listed([1]),
        stands(1),
      ]);

      expect(
        [
          for (final call in api.calls)
            if (call.first == 'history') call,
        ],
        [
          ['history', 1, '40', true],
          ['history', 1, '40', true],
        ],
      );
    },
  );
}
