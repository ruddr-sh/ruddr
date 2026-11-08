import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Pausing a coordinator',
    (builder, _) {
      /// Gives [agent] in [world] a transcript at [session] that records
      /// [task] if given, then a turn that ended now, and waits for its row
      /// to tell it.
      Future<void> turnEnded(
        PauseWorld world,
        AgentView agent,
        String session, {
        String? task,
      }) async {
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, []);
        await world.labelSession(agent.id, sessionId: session, path: path);
        final at = DateTime.now().toUtc();
        await appendLines(path, [
          if (task != null) claudePrompt('task', task, at),
          claudeReply('reply', 'Done.', at, tokens: 40000),
          claudeTurnEnd('end', at),
        ]);
        await until(
          () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == at,
        );
      }

      /// A coordinator in [world] reporting `[prefix]-c` and its Claude
      /// member `implementer` reporting `[prefix]-m`, both idle, their
      /// turns ended, the member's task typed in. The coordinator reports
      /// no session when [coordinatorSession] is false.
      Future<(AgentView, AgentView)> teamOf(
        PauseWorld world,
        String prefix, {
        bool coordinatorSession = true,
      }) async {
        final coordinator = await world.launch();
        await world.status(coordinator.id, 'idle');
        if (coordinatorSession) {
          await turnEnded(world, coordinator, '$prefix-c');
        }
        final name = await world.team.start(
          tokenOf(world.core, coordinator.chatId),
          role: 'implementer',
          task: 'Fix the parser',
        );
        final chat = world.agents.chats.values.singleWhere(
          (chat) =>
              chat.coordinatorChatId == coordinator.chatId &&
              chat.memberName == name,
        );
        await until(() => world.agentOf(chat.id!) != null);
        final member = world.agentOf(chat.id!)!;
        await world.status(member.id, 'idle');
        await until(() => world.agents.waitingCount(chat.id!) == 0);
        await turnEnded(world, member, '$prefix-m', task: 'Fix the parser');
        // Its task went in: its transcript holds it.
        await until(() => world.agents.heldOf(chat.id!).isEmpty);
        return (coordinator, member);
      }

      Future<Object?> outcomeOf(Future<Object?> future) =>
          future.then<Object?>((_) => null, onError: (Object error) => error);

      group(
        'Given a coordinator and its member "implementer", both idle with their sessions,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(world, 'tp-order');
          });

          group('when you pause the coordinator,', () {
            late List<String> kills;
            late Chat storedCoordinator;
            late Chat storedMember;
            late List<(ChatItemKind, String?, int?)> lines;

            setUpAll(() async {
              await world.pauses.pause(coordinator.chatId);
              kills = [
                for (final (method, params) in world.core.calls)
                  if (method == 'terminal.kill') params['terminal']! as String,
              ];
              storedCoordinator = (await Chat.db.findById(
                builder.build(),
                coordinator.chatId,
              ))!;
              storedMember = (await Chat.db.findById(
                builder.build(),
                member.chatId,
              ))!;
              lines = [
                for (final item in (await world.streams.page(
                  coordinator.chatId,
                )).items)
                  if (item.kind == ChatItemKind.paused)
                    (item.kind, item.toName, item.toChatId),
              ];
            });

            test('then its member\'s terminal ends first, '
                'then its own.', () {
              expect(kills, [member.id, coordinator.id]);
            });

            test('then both are paused on disk with their sessions.', () {
              expect(
                (
                  storedMember.pausedAt != null,
                  storedMember.sessionId,
                  storedCoordinator.pausedAt != null,
                  storedCoordinator.sessionId,
                ),
                (true, 'tp-order-m', true, 'tp-order-c'),
              );
            });

            test('then its thread has its member\'s pause, naming it, '
                'then its own.', () {
              expect(lines, [
                (ChatItemKind.paused, 'implementer', member.chatId),
                (ChatItemKind.paused, null, null),
              ]);
            });
          });
        },
      );

      group(
        'Given a coordinator that reports no session yet and its member "implementer", idle with its session, the coordinator\'s pause waiting for its session after its member paused,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(
              world,
              'tp-wait',
              coordinatorSession: false,
            );
            unawaited(outcomeOf(world.pauses.pause(coordinator.chatId)));
            await until(() => world.chatOf(member.chatId).pausedAt != null);
          });

          group('when the coordinator starts another member,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await outcomeOf(
                world.team.start(
                  tokenOf(world.core, coordinator.chatId),
                  role: 'implementer',
                  task: 'Write the docs',
                ),
              );
            });

            test('then the start is refused: it is pausing.', () {
              expect(
                failure,
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.stopped)
                    .having(
                      (e) => e.message,
                      'message',
                      'you are pausing: you start no more members',
                    ),
              );
            });
          });
        },
      );

      group(
        'Given a coordinator that reports no session yet and its member "implementer", idle with its session, the coordinator\'s pause waiting for its session after its member paused,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(
              world,
              'tp-send',
              coordinatorSession: false,
            );
            unawaited(outcomeOf(world.pauses.pause(coordinator.chatId)));
            await until(() => world.chatOf(member.chatId).pausedAt != null);
          });

          group(
            'when the coordinator sends its paused member "Wait for me",',
            () {
              late List<(String, HeldState)> held;
              late int runs;

              setUpAll(() async {
                await world.team.send(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'Wait for me',
                );
                await world.agents.gateway.get(coordinator.id);
                held = await heldOnDisk(builder, member.chatId);
                runs = world.runsOf(member.chatId).length;
              });

              test('then it waits on disk for the member\'s next resume.', () {
                expect(held, [('Wait for me', HeldState.waiting)]);
              });

              test('then it resumes nobody.', () {
                expect(runs, 1);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator that reports no session yet and its member "implementer", idle with its session, the coordinator\'s pause waiting for its session after its member paused,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(
              world,
              'tp-yours',
              coordinatorSession: false,
            );
            unawaited(outcomeOf(world.pauses.pause(coordinator.chatId)));
            await until(() => world.chatOf(member.chatId).pausedAt != null);
          });

          group('when you send the member "Go on",', () {
            late List<List<String>> runs;

            setUpAll(() async {
              await world.agents.sendToChat(member.chatId, 'Go on');
              await until(() => world.runsOf(member.chatId).length == 2);
              runs = world.runsOf(member.chatId);
            });

            test('then the member resumes with its session, as ever.', () {
              expect(runs.last, containsAllInOrder(['--resume', 'tp-yours-m']));
            });
          });
        },
      );

      group(
        'Given a paused coordinator and its paused member "implementer",',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(world, 'tp-only');
            await world.pauses.pause(coordinator.chatId);
          });

          group('when you resume the coordinator,', () {
            late List<List<String>> coordinatorRuns;
            late List<List<String>> memberRuns;
            late Chat storedMember;

            setUpAll(() async {
              await world.agents.resume(coordinator.chatId);
              await world.agents.gateway
                  .get(coordinator.id)
                  .then<void>(
                    (_) {},
                    onError: (Object _) {},
                  );
              coordinatorRuns = world.runsOf(coordinator.chatId);
              memberRuns = world.runsOf(member.chatId);
              storedMember = (await Chat.db.findById(
                builder.build(),
                member.chatId,
              ))!;
            });

            test('then the coordinator resumes with its session.', () {
              expect(
                coordinatorRuns.last,
                containsAllInOrder(['--resume', 'tp-only-c']),
              );
            });

            test('then its member stays paused, run once.', () {
              expect(memberRuns, hasLength(1));
              expect(storedMember.pausedAt, isNotNull);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
