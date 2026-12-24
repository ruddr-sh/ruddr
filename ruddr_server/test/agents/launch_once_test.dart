import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// A new chat, which the app launches with an id of its own, starts once
/// (S629), as your messages are sent once (S301): launched again at once, a
/// minute later, or after the server started again, it's answered with the
/// chat's agent. Its row carries the id, by which the app knows the chat it
/// already shows.
void main() {
  withServerpod(
    'A chat launched once by its id',
    (builder, _) {
      /// The chats launched with [sendId], as the database keeps them.
      Future<List<Chat>> chatsOf(String sendId) => Chat.db.find(
        builder.build(),
        where: (t) => t.sendId.equals(sendId),
      );

      /// A launch of Claude in [folder], with your "Fix the parser" its first
      /// message.
      LaunchRequest fixTheParser(String folder) => LaunchRequest(
        kind: AgentKind.claude,
        cwd: folder,
        task: 'Fix the parser',
      );

      /// Launches [request] with [sendId] on a server killed while hc's
      /// answer is due, hc never having run it: nothing it wrote from there
      /// is kept. Returns that server's world, hc's calls answered as ever
      /// from there, and the chat's id (mechanics only).
      Future<(ChatWorld, int)> killedBeforeHcTookIt(
        LaunchRequest request, {
        required String sendId,
      }) async {
        var killed = false;
        final before = await ChatWorld.start(
          builder,
          agentSessions: <T>(action) async => killed
              ? throw StateError('the server was killed')
              : await action(builder.build()),
        );
        final chatId = await _stoppedAsHcAnswers(
          before,
          request,
          sendId: sendId,
          stopping: () => killed = true,
        );
        return (before, chatId);
      }

      group('Given a server with no chat of yours,', () {
        late ChatWorld world;
        late String folder;

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          folder = (await scratchFolder()).path;
        });

        group(
          'when the app launches Claude with the id launch-1, and sends the launch again at once,',
          () {
            late List<AgentView> answers;
            late List<Chat> chats;
            late ChatListRow row;

            setUpAll(() async {
              answers = await Future.wait([
                for (var sent = 0; sent < 2; sent++)
                  world.agents.launch(
                    fixTheParser(folder),
                    sendId: 'launch-1',
                  ),
              ]);
              chats = await chatsOf('launch-1');
              await until(
                () => world.list.rowOf(chats.first.id!) != null,
                what: 'its row',
              );
              row = world.list.rowOf(chats.first.id!)!;
            });

            test('then one chat is made, and hc ran one agent for it.', () {
              expect(
                [
                  for (final chat in chats) world.runsOf(chat.id!).length,
                ],
                [1],
              );
            });

            test('then both are answered with its agent.', () {
              expect(
                {
                  for (final agent in answers) (agent.chatId, agent.id),
                },
                {(chats.first.id, answers.first.id)},
              );
            });

            test('then the chat\'s row carries the id.', () {
              expect(row.sendId, 'launch-1');
            });
          },
        );
      });

      group('Given a server at 09:00,', () {
        late ChatWorld world;
        late String folder;
        late DateTime now;

        setUp(() async {
          now = DateTime.utc(2026, 12, 23, 9);
          world = await ChatWorld.start(builder, now: () => now);
          folder = (await scratchFolder()).path;
        });

        test(
          'when the app launches Claude with the id launch-2, and sends the launch again a minute later, '
          'then it\'s answered with the same agent, the one chat\'s.',
          () async {
            final first = await world.agents.launch(
              fixTheParser(folder),
              sendId: 'launch-2',
            );
            now = DateTime.utc(2026, 12, 23, 9, 1);
            final again = await world.agents.launch(
              fixTheParser(folder),
              sendId: 'launch-2',
            );

            expect(
              [(again.id, again.chatId), (await chatsOf('launch-2')).length],
              [(first.id, first.chatId), 1],
            );
          },
        );

        test(
          'when hc refuses the launch sent with the id launch-3, and takes it sent again with launch-3, '
          'then one chat stands, launched by the second.',
          () async {
            world.terminals.refuseRun = 'spawn_failed';
            final refused = await world.agents
                .launch(fixTheParser(folder), sendId: 'launch-3')
                .then<Object?>((agent) => agent, onError: (Object e) => e);
            world.terminals.refuseRun = null;
            final taken = await world.agents.launch(
              fixTheParser(folder),
              sendId: 'launch-3',
            );

            expect(
              [
                refused is AgentException,
                [for (final chat in await chatsOf('launch-3')) chat.id],
              ],
              [
                true,
                [taken.chatId],
              ],
            );
          },
        );

        test(
          'when the chat launched with the id launch-4 has ended, its terminal gone, and the app sends the launch again, '
          'then it\'s answered with that chat, its agent not live.',
          () async {
            final first = await world.agents.launch(
              fixTheParser(folder),
              sendId: 'launch-4',
            );
            world.terminals
              ..finish(first.id, reason: 'exited')
              ..remove(first.id);
            await until(
              () => world.agents.agentOf(first.chatId) == null,
              what: 'its agent gone',
            );
            final again = await world.agents.launch(
              fixTheParser(folder),
              sendId: 'launch-4',
            );

            expect(
              (again.chatId, again.live, world.runsOf(first.chatId).length),
              (first.chatId, false, 1),
            );
          },
        );

        test(
          'when an older app, which sends no id, launches Claude twice, '
          'then two chats are made, with no id.',
          () async {
            final agents = [
              await world.agents.launch(fixTheParser(folder)),
              await world.agents.launch(fixTheParser(folder)),
            ];

            expect(
              [
                {for (final agent in agents) agent.chatId}.length,
                [
                  for (final agent in agents)
                    world.agents.chat(agent.chatId)?.sendId,
                ],
              ],
              [
                2,
                [null, null],
              ],
            );
          },
        );
      });

      group(
        'Given a chat launched with the id launch-5, whose server stopped before hc answered it, hc having run its agent,',
        () {
          late ChatWorld before;
          late String folder;
          late String address;

          setUpAll(() async {
            before = await ChatWorld.start(builder);
            folder = (await scratchFolder()).path;
            final answering = before.core.onCall;
            before.core.onCall = (method, params) {
              final answer = answering(method, params);
              if (method != 'terminal.run') return answer;
              address = (answer! as Map)['address'] as String;
              return FakeHcCore.noReply;
            };
            final launching = before.agents
                .launch(fixTheParser(folder), sendId: 'launch-5')
                .then<Object?>((agent) => agent, onError: (Object e) => e);
            await until(
              () => before.core.calls.any((call) => call.$1 == 'terminal.run'),
              what: 'hc asked to run it',
            );
            await before.close();
            await untilDone(launching, 'the launch the stop broke off');
            before.core.onCall = answering;
          });

          test(
            'when the server starts again and the app sends the launch again with launch-5, '
            'then it\'s answered with the agent hc ran, the one chat\'s.',
            () async {
              final world = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              final again = await untilDone(
                world.agents.launch(fixTheParser(folder), sendId: 'launch-5'),
                'the launch sent again',
              );

              expect(
                [
                  (again.id, again.live),
                  [for (final chat in await chatsOf('launch-5')) chat.id],
                ],
                [
                  (address, true),
                  [again.chatId],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat launched with the id launch-6 and your "Fix the parser", whose server was killed before hc took it,',
        () {
          late ChatWorld before;
          late String folder;
          late int chatId;

          setUpAll(() async {
            folder = (await scratchFolder()).path;
            (before, chatId) = await killedBeforeHcTookIt(
              fixTheParser(folder),
              sendId: 'launch-6',
            );
          });

          group(
            'when the server starts again, the app sends the launch again with launch-6, and its agent is ready,',
            () {
              late ChatWorld world;
              late AgentView again;

              setUpAll(() async {
                world = await ChatWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                again = await untilDone(
                  world.agents.launch(fixTheParser(folder), sendId: 'launch-6'),
                  'the launch sent again',
                );
                world.terminals.status(again.id, 'idle');
                await until(
                  () => world.typedInto(again.id).isNotEmpty,
                  what: 'its first message typed',
                );
              });

              test('then that chat has its agent, live.', () {
                expect((again.chatId, again.live), (chatId, true));
              });

              test('then its agent gets "Fix the parser" once.', () {
                expect(world.typedInto(again.id), ['Fix the parser']);
              });
            },
          );
        },
      );

      group(
        'Given a chat launched with the id launch-7 and your "Fix the parser", whose server was killed before it kept that message for its agent,',
        () {
          late ChatWorld before;
          late String folder;

          setUpAll(() async {
            folder = (await scratchFolder()).path;
            final int chatId;
            (before, chatId) = await killedBeforeHcTookIt(
              fixTheParser(folder),
              sendId: 'launch-7',
            );
            await HeldMessage.db.deleteWhere(
              builder.build(),
              where: (t) => t.chatId.equals(chatId),
            );
          });

          test(
            'when the server starts again, the app sends the launch again with launch-7, and its agent is ready, '
            'then its agent gets "Fix the parser".',
            () async {
              final world = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              final again = await untilDone(
                world.agents.launch(fixTheParser(folder), sendId: 'launch-7'),
                'the launch sent again',
              );
              world.terminals.status(again.id, 'idle');
              await until(
                () => world.typedInto(again.id).isNotEmpty,
                what: 'its first message typed',
              );

              expect(world.typedInto(again.id), ['Fix the parser']);
            },
          );
        },
      );

      group(
        'Given a chat launched with the id launch-8, whose server was killed before hc took it, and hc refusing to run it once the server started again,',
        () {
          late ChatWorld world;
          late String folder;
          late int chatId;

          setUpAll(() async {
            folder = (await scratchFolder()).path;
            final ChatWorld before;
            (before, chatId) = await killedBeforeHcTookIt(
              fixTheParser(folder),
              sendId: 'launch-8',
            );
            world = await ChatWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
            );
            world.terminals.refuseRun = 'spawn_failed';
          });

          test(
            'when the app sends the launch again with launch-8, then once more as hc takes it, '
            'then the first fails, and the second is answered with that chat\'s agent, live.',
            () async {
              final refused = await world.agents
                  .launch(fixTheParser(folder), sendId: 'launch-8')
                  .then<Object?>((agent) => agent, onError: (Object e) => e);
              world.terminals.refuseRun = null;
              final taken = await world.agents.launch(
                fixTheParser(folder),
                sendId: 'launch-8',
              );

              expect(
                [refused is AgentException, taken.chatId, taken.live],
                [true, chatId, true],
              );
            },
          );
        },
      );

      group(
        'Given a chat launched with the id launch-9, whose server stopped as hc\'s answer was due, hc never having run it,',
        () {
          late ChatWorld before;
          late String folder;
          late int chatId;

          setUpAll(() async {
            // How long it waits for hc to report an agent whose launch's
            // answer was lost.
            before = await ChatWorld.start(
              builder,
              attentionAfter: const Duration(seconds: 1),
            );
            folder = (await scratchFolder()).path;
            chatId = await _stoppedAsHcAnswers(
              before,
              fixTheParser(folder),
              sendId: 'launch-9',
            );
          });

          test(
            'when the server starts again, and the app sends the launch again with launch-9 at once, '
            'then that chat\'s agent is launched, once no terminal of the first came.',
            () async {
              final world = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              final again = await untilDone(
                world.agents.launch(fixTheParser(folder), sendId: 'launch-9'),
                'the launch sent again',
              );

              expect(
                [
                  (again.chatId, again.live),
                  [for (final chat in await chatsOf('launch-9')) chat.id],
                ],
                [
                  (chatId, true),
                  [chatId],
                ],
              );
            },
          );
        },
      );

      group(
        'Given an Antigravity chat launched with the id launch-10, whose server was killed before hc took it, and whose folder of rules can\'t be written once the server started again, a file in its place,',
        () {
          late ChatWorld world;
          late LaunchRequest request;
          late int chatId;
          late File inItsPlace;

          setUpAll(() async {
            request = LaunchRequest(
              kind: AgentKind.antigravity,
              cwd: (await scratchFolder()).path,
              task: 'Fix the parser',
            );
            final ChatWorld before;
            (before, chatId) = await killedBeforeHcTookIt(
              request,
              sendId: 'launch-10',
            );
            final rules = before.rulesFolderOf(chatId);
            await Directory(rules).delete(recursive: true);
            inItsPlace = await File(rules).writeAsString('in its place');
            world = await ChatWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              rulesFolders: before.agents.rulesFolders,
            );
          });

          test(
            'when the app sends the launch again with launch-10, then once more with that file gone, '
            'then the first fails, and the second is answered with that chat\'s agent, live.',
            () async {
              final unwritten = await world.agents
                  .launch(request, sendId: 'launch-10')
                  .then<Object?>((agent) => agent, onError: (Object e) => e);
              await inItsPlace.delete();
              final taken = await world.agents.launch(
                request,
                sendId: 'launch-10',
              );

              expect(
                [unwritten is AgentException, taken.chatId, taken.live],
                [true, chatId, true],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Launches [request] in [before] with [sendId], hc never running it, and
/// stops [before] while its answer is due, calling [stopping] first; hc
/// answers as before from there. Returns its chat's id (mechanics only).
Future<int> _stoppedAsHcAnswers(
  ChatWorld before,
  LaunchRequest request, {
  required String sendId,
  void Function()? stopping,
}) async {
  final answering = before.core.onCall;
  before.core.onCall = (method, params) =>
      method == 'terminal.run' ? FakeHcCore.noReply : answering(method, params);
  final launching = before.agents
      .launch(request, sendId: sendId)
      .then<Object?>((agent) => agent, onError: (Object e) => e);
  await until(
    () => before.core.calls.any((call) => call.$1 == 'terminal.run'),
    what: 'hc asked to run it',
  );
  final chatId = before.agents.chats.values
      .singleWhere((chat) => chat.sendId == sendId)
      .id!;
  stopping?.call();
  await before.close();
  await untilDone(launching, 'the launch the stop broke off');
  before.core.onCall = answering;
  return chatId;
}
