import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/pause_world.dart';

/// Another agent's message goes in named as its sender's, whatever became of
/// that one's terminal meanwhile, and never as yours (S684; shell.md, *An
/// agent reaches another chat only as itself*).
void main() {
  withServerpod(
    'Who a message is from',
    (builder, _) {
      /// [world]'s Claude chat named [name], at rest on [session].
      Future<AgentView> chatAtRest(
        PauseWorld world, {
        required String name,
        required String session,
      }) async {
        final agent = await world.launch();
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, []);
        await world.labelSession(agent.id, sessionId: session, path: path);
        await world.status(agent.id, 'idle');
        await world.agents.rename(agent.chatId, name);
        return agent;
      }

      /// [from]'s agent sends [words] to [to]'s chat, as `ruddr agent send
      /// chat:<n>` does.
      Future<void> mails(
        PauseWorld world, {
        required AgentView from,
        required AgentView to,
        required String words,
      }) => world.team.send(
        tokenOf(world.core, from.chatId),
        'chat:${to.chatId}',
        words,
      );

      /// The chat named [reader], paused, which [sender]'s agent mailed
      /// [words], and whose agent was coming back for it as the machine
      /// restarted: hc keeps every terminal of before finished, and the
      /// server started again, the mail still waiting. Each chat runs a
      /// session of its own, [run]'s.
      Future<({PauseWorld world, AgentView sender, AgentView reader})>
      restartedWithMail(
        String run, {
        required String sender,
        required String reader,
        required String words,
      }) async {
        final before = await PauseWorld.start(builder);
        final (to, _) = await before.pausedChat('$run-reader');
        await before.agents.rename(to.chatId, reader);
        final from = await chatAtRest(
          before,
          name: sender,
          session: '$run-sender',
        );
        await mails(before, from: from, to: to, words: words);
        await until(
          () => before.resumedAgentOf(to) != null,
          what: '$reader coming back for its mail',
        );
        final coming = before.resumedAgentOf(to)!;
        await before.close();
        for (final lost in [from.id, coming.id]) {
          before.terminals.finishedAway(lost, reason: 'stopped_by_restart');
        }
        final world = await PauseWorld.start(
          builder,
          core: before.core,
          terminals: before.terminals,
        );
        await until(
          () => world.stateOf(from.chatId).pausedAt != null,
          what: '$sender paused by the restart',
        );
        return (world: world, sender: from, reader: coming);
      }

      /// [reader]'s agent, back for its mail, ready: what the server then
      /// types into it, and how its chat draws that once its transcript
      /// holds it.
      Future<({List<String> typed, ChatItem drawn})> readsMail(
        PauseWorld world,
        AgentView reader,
      ) async {
        await world.agents.resume(reader.chatId);
        final agent = await world.readyResumed(reader);
        await until(
          () => world.typedInto(agent.id).isNotEmpty,
          what: 'its mail typed',
        );
        final typed = world.typedInto(agent.id);
        final path = '${(await scratchFolder()).path}/${agent.id}.jsonl';
        await writeLines(path, [
          claudePrompt('mail', typed.last, DateTime.now().toUtc()),
        ]);
        await world.labelSession(
          agent.id,
          sessionId: 'read-${agent.chatId}',
          path: path,
        );
        await world.untilTailReads(agent.chatId, path);
        final page = await world.transcripts.page(agent.chatId);
        return (
          typed: typed,
          drawn: page.items.singleWhere((item) => item.id == 'mail'),
        );
      }

      group(
        'Given "The docs are in.", which Docs pass\'s agent mailed Release notes, a paused chat, waiting there since before the machine restarted,',
        () {
          late PauseWorld world;
          late AgentView sender;
          late AgentView reader;

          setUp(() async {
            (:world, :sender, :reader) = await restartedWithMail(
              's684-lost',
              sender: 'Docs pass',
              reader: 'Release notes',
              words: 'The docs are in.',
            );
          });

          test(
            'when Release notes is opened before its agent is back, '
            'then the mail waits there as Docs pass\'s.',
            () {
              final waiting = world.agents.heldOf(reader.chatId).single;

              expect(
                (waiting.kind, waiting.text, waiting.fromChatId),
                (
                  ChatItemKind.fromAgent,
                  'The docs are in.',
                  sender.chatId,
                ),
              );
            },
          );

          group(
            'when Docs pass is back on another terminal, and then Release notes,',
            () {
              late AgentView back;
              late List<String> typed;
              late ChatItem drawn;

              setUp(() async {
                await world.agents.resume(sender.chatId);
                back = await world.readyResumed(sender);
                (:typed, :drawn) = await readsMail(world, reader);
              });

              test(
                'then its agent reads it once, from Docs pass on its terminal now.',
                () {
                  expect(typed, [
                    '<hc from="${back.id} Docs pass">The docs are in.</hc>',
                  ]);
                },
              );

              test('then its chat draws it as Docs pass\'s.', () {
                expect(
                  (drawn.kind, drawn.text, drawn.fromChatId),
                  (
                    ChatItemKind.fromAgent,
                    'The docs are in.',
                    sender.chatId,
                  ),
                );
              });
            },
          );

          group('when Release notes is back, Docs pass still paused,', () {
            late List<String> typed;
            late ChatItem drawn;

            setUp(() async {
              (:typed, :drawn) = await readsMail(world, reader);
            });

            test(
              'then its agent reads it once, from Docs pass by its chat\'s number.',
              () {
                expect(typed, [
                  '<hc from="chat:${sender.chatId} Docs pass">'
                      'The docs are in.</hc>',
                ]);
              },
            );

            test('then its chat draws it as Docs pass\'s.', () {
              expect(
                (drawn.kind, drawn.text, drawn.fromChatId),
                (ChatItemKind.fromAgent, 'The docs are in.', sender.chatId),
              );
            });
          });

          group(
            'when you delete Docs pass, and then Release notes is back,',
            () {
              late List<String> typed;
              late ChatItem drawn;

              setUp(() async {
                await world.agents.forget([sender.chatId]);
                (:typed, :drawn) = await readsMail(world, reader);
              });

              test(
                'then its agent reads it once, by the name Docs pass had.',
                () {
                  expect(typed, [
                    '<hc from="chat:${sender.chatId} Docs pass">'
                        'The docs are in.</hc>',
                  ]);
                },
              );

              test(
                'then its chat draws it by that name, as no chat\'s of yours.',
                () {
                  expect(
                    (
                      drawn.kind,
                      drawn.text,
                      drawn.fromName,
                      drawn.fromChatId,
                    ),
                    (
                      ChatItemKind.fromAgent,
                      'The docs are in.',
                      'Docs pass',
                      null,
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Docs pass and Release notes, two chats whose agents rest,',
        () {
          late PauseWorld world;
          late AgentView sender;
          late AgentView reader;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            sender = await chatAtRest(
              world,
              name: 'Docs pass',
              session: 's684-rest-sender',
            );
            reader = await chatAtRest(
              world,
              name: 'Release notes',
              session: 's684-rest-reader',
            );
          });

          test(
            'when Docs pass\'s agent mails Release notes "The docs are in.", '
            'then its agent reads it at once, from Docs pass on its terminal.',
            () async {
              await mails(
                world,
                from: sender,
                to: reader,
                words: 'The docs are in.',
              );

              expect(world.typedInto(reader.id), [
                '<hc from="${sender.id} Docs pass">The docs are in.</hc>',
              ]);
            },
          );
        },
      );

      group(
        'Given Release notes, a chat that ended, coming back for your "Go on", and Docs pass, a chat whose agent rests,',
        () {
          late PauseWorld world;
          late AgentView sender;
          late AgentView ended;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            sender = await chatAtRest(
              world,
              name: 'Docs pass',
              session: 's684-ended-sender',
            );
            ended = await chatAtRest(
              world,
              name: 'Release notes',
              session: 's684-ended-reader',
            );
            world.terminals.exit(ended.id);
            await until(
              () => world.stateOf(ended.chatId).endedAt != null,
              what: 'Release notes ended',
            );
            await world.agents.sendToChat(ended.chatId, 'Go on');
            await until(
              () => world.resumedAgentOf(ended) != null,
              what: 'Release notes coming back',
            );
          });

          group(
            'when Docs pass\'s agent mails it "The docs are in.", and its agent is ready for both,',
            () {
              late List<String> typed;

              setUpAll(() async {
                await mails(
                  world,
                  from: sender,
                  to: ended,
                  words: 'The docs are in.',
                );
                final agent = await world.readyResumed(ended);
                await until(
                  () => world.typedInto(agent.id).isNotEmpty,
                  what: 'your words typed',
                );
                await world.status(agent.id, 'working');
                await world.status(agent.id, 'idle');
                await untilHeld(builder, ended.chatId, [
                  ('Go on', HeldState.typed),
                  ('The docs are in.', HeldState.typed),
                ]);
                typed = world.typedInto(agent.id);
              });

              test(
                'then its agent reads your words as yours, and the mail as Docs pass\'s.',
                () {
                  expect(typed, [
                    'Go on',
                    '<hc from="${sender.id} Docs pass">The docs are in.</hc>',
                  ]);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
