import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/team_support.dart';

/// Launches a chat of its own and reports it ready, idle, as hc does.
Future<AgentView> readyChatIn(ChatWorld world) async {
  final agent = await world.launch();
  world.terminals.status(agent.id, 'idle');
  await until(
    () => world.agents.agents[agent.id]?.status?.state == AgentState.idle,
  );
  return agent;
}

/// An agent reaches any chat only as itself (S68; shell.md, Messages from
/// other agents): `ruddr agent send chat:<n>` types the message into that
/// chat's terminal as from the caller's, named as its sender's, as a
/// send in the team does; and the caller's line names that chat.
void main() {
  withServerpod('Sending to a chat by its number', (sessionBuilder, _) {
    group(
      'Given a coordinator, and another chat of its own, outside its team, ready,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late AgentView other;

        setUp(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          other = await readyChatIn(world);
        });

        test(
          'when the coordinator sends "Sync with me" to that chat by its number, '
          'then hc types it into that chat\'s terminal as from the coordinator\'s, and the send names that chat.',
          () async {
            final chat = await world.team.send(
              coordinator.token,
              'chat:${other.chatId}',
              'Sync with me',
            );

            expect(
              [chat, sends(world.core).last],
              [
                other.chatId,
                (other.id, 'Sync with me', coordinator.agent.id),
              ],
            );
          },
        );

        test(
          'when the coordinator sends to its own chat by its number, '
          'then it is refused as itself, and nothing is typed.',
          () async {
            final failure = await failureOf(
              () => world.team.send(
                coordinator.token,
                'chat:${coordinator.chatId}',
                'Hi',
              ),
            );

            expect(
              [failure, sends(world.core)],
              [
                agentError(
                  AgentErrorKind.invalid,
                  'chat:${coordinator.chatId} is you',
                ),
                isEmpty,
              ],
            );
          },
        );

        test(
          'when the coordinator sends to a number no chat has, '
          'then it is refused as not found.',
          () async {
            final failure = await failureOf(
              () => world.team.send(coordinator.token, 'chat:999999', 'Hi'),
            );

            expect(
              failure,
              agentError(AgentErrorKind.notFound, 'no chat 999999'),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator, and another chat of its own paused at session "s68-other",',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late AgentView other;

        setUpAll(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          other = await world.launch();
          await world.pause(other.chatId, session: 's68-other');
        });

        group(
          'when the coordinator sends "Sync with me" to that chat by its number,',
          () {
            late Map<String, Object?> run;
            late AgentView back;
            late (Object?, Object?, Object?) typed;

            setUpAll(() async {
              await world.team.send(
                coordinator.token,
                'chat:${other.chatId}',
                'Sync with me',
              );
              back = await world.readyBack(other.chatId);
              await until(
                () => sends(world.core).any((send) => send.$1 == back.id),
              );
              run = runOf(world.core, other.chatId);
              typed = sends(
                world.core,
              ).lastWhere((send) => send.$1 == back.id);
            });

            test('then the chat resumes for it, on its session.', () {
              final argv = (run['argv'] as List).cast<String>();
              expect(argv.skipWhile((arg) => arg != '--resume').take(2), [
                '--resume',
                's68-other',
              ]);
            });

            test(
              'then, once it is ready, hc types it in as from the coordinator\'s terminal.',
              () {
                expect(typed, (back.id, 'Sync with me', coordinator.agent.id));
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator, and another chat of its own, ready, which asks you a question,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late AgentView other;

        setUpAll(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          other = await readyChatIn(world);
          world.terminals.status(other.id, 'blocked', kind: 'question');
          await world.agents.until(
            other.chatId,
            (record) => record.waitsOnYou,
            timeout: hangAfter,
          );
        });

        test(
          'when the coordinator sends it "Hi" by its number, '
          'then it waits for your answer, and nothing is typed.',
          () async {
            final before = sends(world.core).length;

            await world.team.send(
              coordinator.token,
              'chat:${other.chatId}',
              'Hi',
            );

            expect(
              [
                world.agents.theirsWaitFor(other.chatId),
                sends(world.core).length,
              ],
              ['the owner\'s answer', before],
            );
          },
        );
      },
    );

    group('Given a coordinator, and another chat of its own that ended,', () {
      late ChatWorld world;
      late Teammate coordinator;
      late AgentView other;

      setUpAll(() async {
        world = await teamWorld(sessionBuilder);
        coordinator = await coordinatorIn(world);
        other = await world.launch();
        await world.agents.gateway.kill(other.id);
        await until(() => world.agents.rowOf(other.chatId)?.endedAt != null);
      });

      test(
        'when the coordinator sends it a message by its number, '
        'then it is not sent: the chat has ended.',
        () async {
          final failure = await failureOf(
            () => world.team.send(
              coordinator.token,
              'chat:${other.chatId}',
              'Hi',
            ),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.stopped,
              'chat:${other.chatId} has ended',
            ),
          );
        },
      );
    });

    group(
      'Given a coordinator, and two other chats of their own,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late AgentView other;
        late AgentView third;

        setUpAll(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          other = await world.launch();
          third = await world.launch();
        });

        group(
          'when the coordinator\'s transcript records two sends to the first by its number, one printing that chat and one printing the second\'s,',
          () {
            late ChatItem named;
            late ChatItem mismatched;

            setUpAll(() async {
              final path = '${(await scratchFolder()).path}/sends.jsonl';
              await writeLines(path, [
                _bash(
                  'named',
                  "ruddr agent send chat:${other.chatId} <<'MD'\nSync with me\nMD",
                ),
                _printed(
                  'named',
                  'sent to chat:${other.chatId}, chat ${other.chatId}',
                ),
                _bash(
                  'mismatched',
                  "ruddr agent send chat:${other.chatId} <<'MD'\nAgain\nMD",
                ),
                _printed(
                  'mismatched',
                  'sent to chat:${other.chatId}, chat ${third.chatId}',
                ),
              ]);
              await world.labelSession(
                coordinator.agent.id,
                sessionId: 'sends',
                path: path,
              );
              named = await _line(world, coordinator.chatId, 'named');
              mismatched = await _line(
                world,
                coordinator.chatId,
                'mismatched',
              );
            });

            test(
              'then the send is a line to that chat, with the message it sent.',
              () {
                expect(
                  (named.kind, named.toName, named.toChatId, named.text),
                  (
                    ChatItemKind.toAgent,
                    'chat:${other.chatId}',
                    other.chatId,
                    'Sync with me',
                  ),
                );
              },
            );

            test(
              'then the send printing another chat than it named names no chat.',
              () {
                expect(mismatched.toChatId, isNull);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// A Claude Bash call of [command], with the id [id].
String _bash(String id, String command) => jsonEncode({
  'type': 'assistant',
  'uuid': id,
  'timestamp': DateTime.now().toUtc().toIso8601String(),
  'message': {
    'id': 'message-$id',
    'content': [
      {
        'type': 'tool_use',
        'id': 'call-$id',
        'name': 'Bash',
        'input': {'command': command},
      },
    ],
  },
});

/// What call [id] printed, [output], as Claude records it.
String _printed(String id, String output) => jsonEncode({
  'type': 'user',
  'uuid': 'result-$id',
  'timestamp': DateTime.now().toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'call-$id',
        'content': '$output\n',
      },
    ],
  },
});

/// The line [id] of [chatId]'s newest page.
Future<ChatItem> _line(ChatWorld world, int chatId, String id) async =>
    (await world.streams.page(chatId)).items.singleWhere(
      (item) => item.id == id,
    );
