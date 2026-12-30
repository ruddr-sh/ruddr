import 'dart:async';

import 'package:ruddr_server/src/chats/chat_models.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';
import 'support/pause_world.dart';

/// A chat's model and whether the server is caught up with it (S301;
/// startup.md, *What the app shows stays until the server has it whole
/// again*, *A message is on its way until a caught-up server confirms or
/// refuses it*): a live chat's model comes once its tail follows its
/// transcript, or settles not to, never holding up the others'; and says
/// whether the server follows its transcript, told again as that changes,
/// as when it comes back from a pause.
void main() {
  // Before either chat was made: each one's activity is when it was made.
  DateTime at(int minute) => DateTime.utc(2026, 11, 1, 9, minute);

  withServerpod(
    'A chat\'s model and the server caught up with it',
    (
      builder,
      _,
    ) {
      group(
        'Given the live chats "ada", then "bea", whose rows read their agents\' last words, '
        'and the server started again with bea\'s tail held from opening,',
        () {
          late ModelWorld after;
          late Teammate ada;
          late Teammate bea;
          late Completer<void> opens;

          setUpAll(() async {
            final before = await ModelWorld.start(builder);
            ada = await before.chatWith('ada', [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Planned.', at(1), tokens: 1000),
            ], last: 'Planned.');
            bea = await before.chatWith('bea', [
              claudePrompt('p2', 'Plan the docs.', at(2)),
              claudeReply('r2', 'Drafted.', at(3), tokens: 1000),
            ], last: 'Drafted.');
            await before.close();
            opens = Completer();
            after = await ModelWorld.start(
              builder,
              after: before,
              tailPace: (chatId) => chatId == bea.chatId ? opens.future : null,
            );
          });

          group('when the app watches the models, and ada\'s comes,', () {
            late ModelStream stream;
            late List<int> modeled;

            setUpAll(() async {
              stream = after.watch();
              await stream.modelSentOf(ada.chatId);
              modeled = [
                for (final event in stream.events)
                  if (event.model case final model?) model.chatId,
              ];
            });

            test(
              'then bea\'s, the most recently active, hasn\'t come while its tail opens.',
              () {
                expect(modeled, [ada.chatId]);
              },
            );

            group('when bea\'s tail then opens,', () {
              late ChatModel model;

              setUpAll(() async {
                opens.complete();
                model = await stream.modelOf(bea.chatId);
              });

              test(
                'then bea\'s model comes, saying the server is caught up with it.',
                () {
                  expect(model.caughtUp, isTrue);
                },
              );
            });
          });
        },
      );

      group(
        'Given a live Claude chat whose terminal names no transcript yet, and the app watching the models,',
        () {
          late ModelWorld world;
          late ModelStream stream;
          late Teammate chat;
          late ChatModel model;

          setUpAll(() async {
            world = await ModelWorld.start(builder);
            chat = await world.world.coordinatorOf('cara');
            stream = world.watch();
            model = await stream.modelOf(chat.chatId);
          });

          test('then its model says the server isn\'t caught up with it.', () {
            expect(model.caughtUp, isFalse);
          });

          group('when its terminal then names its transcript,', () {
            setUpAll(() async {
              await world.chats.recordFor(chat.agent, [
                claudePrompt('p1', 'Plan the tests.', at(0)),
              ], session: 'caught-up-later');
              await stream.until(
                (events) => events.any(
                  (event) =>
                      event.kind == ChatModelEventKind.caughtUp &&
                      event.chatId == chat.chatId,
                ),
                what: 'cara\'s caught-up word',
              );
            });

            test(
              'then the app hears the server is caught up with it now.',
              () {
                expect(
                  [
                    for (final event in stream.after(chat.chatId))
                      if (event.kind == ChatModelEventKind.caughtUp)
                        event.caughtUp,
                  ],
                  [true],
                );
              },
            );
          });
        },
      );

      group(
        'Given a paused Claude chat, and the app watching the models,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String transcript;
          late ModelStream stream;
          Completer<void>? opens;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              tailPace: (chatId) => opens?.future,
            );
            (paused, transcript) = await world.pausedChat('caught-up-resumed');
            final models = ChatModels(
              agents: world.agents,
              list: world.list,
              transcripts: world.transcripts,
            )..start();
            addTearDown(models.close);
            stream = ModelStream(models.watch());
            await stream.modelOf(paused.chatId);
          });

          group('when you resume it, its tail held from opening,', () {
            setUpAll(() async {
              opens = Completer();
              await world.agents.resume(paused.chatId);
              final resumed = await world.readyResumed(paused);
              // As Claude names its session's transcript as it comes back.
              await world.labelSession(
                resumed.id,
                sessionId: 'caught-up-resumed',
                path: transcript,
              );
              await stream.until(
                (events) => caughtUpOf(events, paused.chatId).isNotEmpty,
                what: 'the word it isn\'t caught up',
              );
            });

            test(
              'then the app hears the server isn\'t caught up with it.',
              () {
                expect(caughtUpOf(stream.events, paused.chatId), [false]);
              },
            );

            group('when its tail then opens,', () {
              setUpAll(() async {
                opens!.complete();
                await stream.until(
                  (events) => caughtUpOf(events, paused.chatId).length > 1,
                  what: 'the word it\'s caught up',
                );
              });

              test(
                'then the app hears the server is caught up with it again.',
                () {
                  expect(caughtUpOf(stream.events, paused.chatId), [
                    false,
                    true,
                  ]);
                },
              );
            });
          });
        },
      );

      group(
        'Given a chat whose agent runs, its transcript still being read as the server starts, and an app that asks for the chats meanwhile,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late ChatModels models;
          late ModelStream stream;
          Completer<void>? opens;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              tailPace: (chatId) => opens?.future,
            );
            String transcript;
            (paused, transcript) = await world.pausedChat('asked-at-start');
            opens = Completer();
            await world.agents.resume(paused.chatId);
            final resumed = await world.readyResumed(paused);
            await world.labelSession(
              resumed.id,
              sessionId: 'asked-at-start',
              path: transcript,
            );
            await until(
              () => world.list.opening(paused.chatId),
              what: 'the chat\'s transcript to be read',
            );
            // Not started yet, as while the server's start is on its way.
            models = ChatModels(
              agents: world.agents,
              list: world.list,
              transcripts: world.transcripts,
            );
            addTearDown(models.close);
            stream = ModelStream(models.watch());
            await pumpEventQueue();
          });

          group(
            'when that read ends before the server follows what changes in the chats,',
            () {
              late ChatModel model;

              setUpAll(() async {
                opens!.complete();
                await until(
                  () => !world.list.opening(paused.chatId),
                  what: 'the chat\'s transcript read',
                );
                models.start();
                model = await stream.modelOf(paused.chatId);
              });

              test('then the app has the chat, with what its agent said.', () {
                expect(
                  [
                    for (final item in model.turn.items)
                      if (item.kind == ChatItemKind.assistantText) item.text,
                  ],
                  ['Ready.'],
                );
              });

              test('then it hears the server is caught up with it.', () {
                expect(model.caughtUp, isTrue);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// What [events] told of whether the server is caught up with chat
/// [chatId], in order, its model's word apart.
List<bool?> caughtUpOf(List<ChatModelEvent> events, int chatId) => [
  for (final event in events)
    if (event.kind == ChatModelEventKind.caughtUp && event.chatId == chatId)
      event.caughtUp,
];
