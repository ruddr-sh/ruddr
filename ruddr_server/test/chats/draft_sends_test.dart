import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';
import '../support/sessions.dart';

/// A send of yours the server takes for a chat, typed or held, clears its
/// draft for every watcher; one it refuses leaves it, and so does another
/// agent's send to the chat, and the app's that keeps it, as for a note
/// (SPEC §6, §12.3, L156).
void main() {
  withServerpod(
    'Sends and a chat\'s draft',
    (sessionBuilder, endpoints) {
      /// [stream]'s events as they come, cancelled after the test or group.
      List<ChatEvent> collect(Stream<ChatEvent> stream) {
        final events = <ChatEvent>[];
        final subscription = stream.listen(events.add);
        addTearDown(subscription.cancel);
        return events;
      }

      /// The drafts the `draft` events in [events] bring, as (text, number).
      List<(String, int)> draftsIn(List<ChatEvent> events) => [
        for (final event in events)
          if (event.kind == ChatEventKind.draft)
            (event.draft!.text, event.draft!.version),
      ];

      group(
        'Given an idle Claude chat with the draft "Fix the parser", numbered 1, watched,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> events;

          setUp(() async {
            world = await PauseWorld.start(sessionBuilder);
            (agent, _) = await idleChat(world, 'draft-send-typed');
            await world.agents.setDraft(agent.chatId, 'Fix the parser');
            events = collect(world.streams.watch(agent.chatId));
            await until(() => events.isNotEmpty);
          });

          test(
            'when you send "Fix the parser" to the chat and it is typed in, '
            'then its watcher gets the draft cleared, numbered 2.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Fix the parser');
              await until(() => draftsIn(events).isNotEmpty);

              expect(draftsIn(events), [('', 2)]);
            },
          );

          test(
            'when you send "Fix the parser" to its agent and it is typed in, '
            'then its watcher gets the draft cleared, numbered 2.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Fix the parser');
              await until(() => draftsIn(events).isNotEmpty);

              expect(draftsIn(events), [('', 2)]);
            },
          );
        },
      );

      group(
        'Given an idle Claude chat with the draft "Fix the parser", numbered 1, watched, and served to the app\'s calls,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> events;

          setUp(() async {
            world = await PauseWorld.start(sessionBuilder);
            RuddrServices.agents = world.agents;
            addTearDown(() => RuddrServices.agents = null);
            (agent, _) = await idleChat(world, 'draft-send-call');
            await world.agents.setDraft(agent.chatId, 'Fix the parser');
            events = collect(world.streams.watch(agent.chatId));
            await until(() => events.isNotEmpty);
          });

          test(
            'when the app sends "Fix the parser" through agents.sendToChat, '
            'then its watcher gets the draft cleared, numbered 2.',
            () async {
              await endpoints.agents.sendToChat(
                asOwner(sessionBuilder),
                agent.chatId,
                'Fix the parser',
              );
              await until(() => draftsIn(events).isNotEmpty);

              expect(draftsIn(events), [('', 2)]);
            },
          );

          group(
            'when the app sends "See the note" through agents.sendToChat keeping the draft, '
            'and a device then writes "Fix the parser fast",',
            () {
              late ChatDraft left;
              late ChatDraft answer;

              setUp(() async {
                await endpoints.agents.sendToChat(
                  asOwner(sessionBuilder),
                  agent.chatId,
                  'See the note',
                  keepsDraft: true,
                );
                left = world.agents.draftOf(agent.chatId)!;
                answer = await world.agents.setDraft(
                  agent.chatId,
                  'Fix the parser fast',
                );
                await until(() => draftsIn(events).isNotEmpty);
              });

              test('then the send leaves the draft "Fix the parser".', () {
                expect(left.text, 'Fix the parser');
              });

              test(
                'then the write is numbered 2, one more than the draft the send left.',
                () {
                  expect(answer.version, 2);
                },
              );

              test(
                'then its watcher gets that write alone, never an empty draft.',
                () {
                  expect(draftsIn(events), [('Fix the parser fast', 2)]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose first task waits for its agent to be ready, with the draft "Also fix the lexer", numbered 1, watched,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await PauseWorld.start(sessionBuilder);
            agent = await world.launch(task: 'Fix the parser');
            final path = '${(await scratchFolder()).path}/draft-held.jsonl';
            await writeLines(path, []);
            await world.labelSession(
              agent.id,
              sessionId: 'draft-held',
              path: path,
            );
            await world.agents.setDraft(agent.chatId, 'Also fix the lexer');
            events = collect(world.streams.watch(agent.chatId));
            await until(() => events.isNotEmpty);
          });

          group(
            'when you send "Also fix the lexer" to the chat and it waits behind the task,',
            () {
              late bool waits;

              setUpAll(() async {
                waits = await world.agents.sendToChat(
                  agent.chatId,
                  'Also fix the lexer',
                );
                await until(() => draftsIn(events).isNotEmpty);
              });

              test('then the server keeps it for the agent.', () {
                expect(waits, isTrue);
              });

              test('then its watcher gets the draft cleared, numbered 2.', () {
                expect(draftsIn(events), [('', 2)]);
              });
            },
          );
        },
      );

      group(
        'Given a paused Claude chat with the draft "Fix the parser", numbered 1,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(sessionBuilder);
            (agent, _) = await world.pausedChat('draft-send-paused');
            await world.agents.setDraft(agent.chatId, 'Fix the parser');
          });

          group('when you send "Fix the parser" to the chat,', () {
            late bool waits;
            late ChatDraft stored;

            setUpAll(() async {
              waits = await world.agents.sendToChat(
                agent.chatId,
                'Fix the parser',
              );
              await until(
                () => world.agents.draftOf(agent.chatId)!.version > 1,
              );
              stored = world.agents.draftOf(agent.chatId)!;
            });

            test('then the server keeps it for the agent.', () {
              expect(waits, isTrue);
            });

            test('then the chat\'s draft is cleared, numbered 2.', () {
              expect((stored.text, stored.version), ('', 2));
            });
          });
        },
      );

      group(
        'Given an idle Claude chat with the draft "Fix the parser", numbered 1, watched, and your send of it refused, its agent\'s terminal ended,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await PauseWorld.start(sessionBuilder);
            (agent, _) = await idleChat(world, 'draft-send-refused');
            await world.agents.setDraft(agent.chatId, 'Fix the parser');
            events = collect(world.streams.watch(agent.chatId));
            await until(() => events.isNotEmpty);
            world.terminals.refuseSend = 'finished';
            await failureOf(
              () => world.agents.sendToChat(agent.chatId, 'Fix the parser'),
            );
          });

          group('when a device writes "Fix the parser fast",', () {
            late ChatDraft answer;

            setUpAll(() async {
              answer = await world.agents.setDraft(
                agent.chatId,
                'Fix the parser fast',
              );
              await until(() => draftsIn(events).isNotEmpty);
            });

            test(
              'then it is numbered 2, one more than the draft the refused send left.',
              () {
                expect(answer.version, 2);
              },
            );

            test('then its watcher gets that write alone.', () {
              expect(draftsIn(events), [('Fix the parser fast', 2)]);
            });
          });
        },
      );

      group(
        'Given a coordinator\'s chat with the draft "Fix the parser", numbered 1, watched, and its implementer\'s send "Done" typed into it,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await teamWorld(sessionBuilder);
            coordinator = await coordinatorIn(world);
            final path = '${(await scratchFolder()).path}/draft-agent.jsonl';
            await writeLines(path, []);
            await world.labelSession(
              coordinator.agent.id,
              sessionId: 'draft-agent',
              path: path,
            );
            final implementer = await startIn(
              world,
              coordinator,
              'implementer',
            );
            await readyIn(world, implementer);
            await world.agents.setDraft(coordinator.chatId, 'Fix the parser');
            events = collect(world.streams.watch(coordinator.chatId));
            await until(() => events.isNotEmpty);
            await world.team.send(implementer.token, 'coordinator', 'Done');
          });

          group('when a device writes "Fix the parser fast",', () {
            late ChatDraft answer;

            setUpAll(() async {
              answer = await world.agents.setDraft(
                coordinator.chatId,
                'Fix the parser fast',
              );
              await until(() => draftsIn(events).isNotEmpty);
            });

            test(
              'then it is numbered 2, one more than the draft the agent\'s send left.',
              () {
                expect(answer.version, 2);
              },
            );

            test('then its watcher gets that write alone.', () {
              expect(draftsIn(events), [('Fix the parser fast', 2)]);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
