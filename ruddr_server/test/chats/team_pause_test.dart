import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// The kinds of a pause's lines, and its resume's.
const _pauseKinds = {ChatItemKind.paused, ChatItemKind.resumed};

void main() {
  withServerpod(
    'Pausing a coordinator',
    (builder, _) {
      Future<Object?> outcomeOf(Future<Object?> future) =>
          future.then<Object?>((_) => null, onError: (Object error) => error);

      /// The pause and resume lines of [chatId]'s first page, by their kinds.
      Future<List<ChatItemKind>> pauseLinesOf(
        PauseWorld world,
        int chatId,
      ) async => [
        for (final item in (await world.streams.page(chatId)).items)
          if (_pauseKinds.contains(item.kind)) item.kind,
      ];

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
            late List<ChatItemKind> lines;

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
              lines = await pauseLinesOf(world, coordinator.chatId);
            });

            test('then its member\'s terminal ends first, '
                'then its own.', () {
              expect(kills, [member.id, coordinator.id]);
            });

            test('then both are paused on disk with their sessions.', () {
              expect(
                (
                  storedMember.agentState.pausedAt != null,
                  storedMember.sessionId,
                  storedCoordinator.agentState.pausedAt != null,
                  storedCoordinator.sessionId,
                ),
                (true, 'tp-order-m', true, 'tp-order-c'),
              );
            });

            test('then its thread has its own pause alone.', () {
              expect(lines, [ChatItemKind.paused]);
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
            await until(() => world.stateOf(member.chatId).pausedAt != null);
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
            await until(() => world.stateOf(member.chatId).pausedAt != null);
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
            await until(() => world.stateOf(member.chatId).pausedAt != null);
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
        'Given a coordinator, its thread open, and its member "implementer", both idle with their sessions,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(world, 'tp-lines');
            events = [];
            final watching = world.streams
                .watch(coordinator.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty, what: 'its open thread');
          });

          group(
            'when you pause its member, and then it, and resume both,',
            () {
              late List<ChatItemKind> toldAsItPaused;
              late List<ChatItemKind> itsLines;
              late List<ChatItemKind> membersLines;

              /// The lines its open thread was told of.
              List<ChatItem> told() => [
                for (final event in events)
                  for (final item in event.items ?? const <ChatItem>[])
                    if (_pauseKinds.contains(item.kind)) item,
              ];

              setUpAll(() async {
                await world.pauses.pause(member.chatId);
                await world.pauses.pause(coordinator.chatId);
                // Its own comes last, as its member paused before it.
                final its = (await world.streams.page(
                  coordinator.chatId,
                )).items.lastWhere((item) => item.kind == ChatItemKind.paused);
                await until(
                  () => told().any((item) => item.id == its.id),
                  what: 'its own pause in its open thread',
                );
                toldAsItPaused = [for (final item in told()) item.kind];
                await world.agents.resume(member.chatId);
                await world.agents.resume(coordinator.chatId);
                itsLines = await pauseLinesOf(world, coordinator.chatId);
                membersLines = await pauseLinesOf(world, member.chatId);
              });

              test('then its open thread was told of its own pause alone.', () {
                expect(toldAsItPaused, [ChatItemKind.paused]);
              });

              test(
                'then its thread, opened again, has its own pause and resume alone.',
                () {
                  expect(itsLines, [ChatItemKind.paused, ChatItemKind.resumed]);
                },
              );

              test('then its member\'s thread has the member\'s.', () {
                expect(membersLines, [
                  ChatItemKind.paused,
                  ChatItemKind.resumed,
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator and its member "implementer", both idle with their sessions,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(world, 'tp-alone');
          });

          group('when you pause the member alone,', () {
            late List<ChatItemKind> coordinatorsLines;
            late List<ChatItemKind> membersLines;

            setUpAll(() async {
              await world.pauses.pause(member.chatId);
              coordinatorsLines = await pauseLinesOf(world, coordinator.chatId);
              membersLines = await pauseLinesOf(world, member.chatId);
            });

            test('then the coordinator\'s thread says nothing of it.', () {
              expect(coordinatorsLines, isEmpty);
            });

            test('then the member\'s own says it paused.', () {
              expect(membersLines, [ChatItemKind.paused]);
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
              expect(storedMember.agentState.pausedAt, isNotNull);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
