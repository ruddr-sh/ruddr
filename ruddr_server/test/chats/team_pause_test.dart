import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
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
    (builder, endpoints) {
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

      /// Waits for [chatId]'s pause's line in its thread: a pause ends with
      /// its agent's record, and its line is kept right after (L618).
      Future<void> untilPauseShows(PauseWorld world, int chatId) => until(
        () async =>
            (await pauseLinesOf(world, chatId)).contains(ChatItemKind.paused),
        what: 'chat $chatId\'s pause in its thread',
      );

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
              await untilPauseShows(world, coordinator.chatId);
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
        'Given a coordinator, idle, starting its member "writer", hc not having run it yet, and which you paused since,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late Completer<void> run;

          setUp(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, _) = await idleChat(world, 'tp-starting');
            run = Completer<void>();
            final asked = Completer<void>();
            final answer = world.core.onCall;
            world.core.onCall = (method, params) {
              if (method != 'terminal.run') return answer(method, params);
              if (!asked.isCompleted) asked.complete();
              return run.future.then((_) => answer(method, params));
            };
            final starting = outcomeOf(
              world.team.start(
                tokenOf(world.core, coordinator.chatId),
                role: 'implementer',
                name: 'writer',
                task: 'Write the docs',
              ),
            );
            addTearDown(() async {
              if (!run.isCompleted) run.complete();
              await starting;
            });
            await asked.future.timeout(hangAfter);
            unawaited(outcomeOf(world.pauses.begin(coordinator.chatId)));
            await until(
              () => world.list.rowOf(coordinator.chatId)?.pausing ?? false,
              what: 'the coordinator\'s row pausing',
            );
          });

          test(
            'when it starts another member, '
            'then that start is refused: it is pausing.',
            () async {
              final failure = await outcomeOf(
                world.team.start(
                  tokenOf(world.core, coordinator.chatId),
                  role: 'implementer',
                  name: 'reader',
                  task: 'Read the docs',
                ),
              ).timeout(hangAfter);

              expect(
                failure,
                isA<AgentException>().having(
                  (e) => e.message,
                  'message',
                  'you are pausing: you start no more members',
                ),
              );
            },
          );
        },
      );

      group('Given a coordinator and its member "implementer", both idle,', () {
        late PauseWorld world;
        late AgentView coordinator;

        setUp(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          (coordinator, _) = await teamOf(world, 'tp-again');
        });

        test(
          'when you pause the coordinator, resume it, and it starts a member, '
          'then the member starts.',
          () async {
            await world.pauses.pause(coordinator.chatId).timeout(hangAfter);
            await world.agents.resume(coordinator.chatId);
            final name = await world.team.start(
              tokenOf(world.core, coordinator.chatId),
              role: 'implementer',
              name: 'writer',
              task: 'Write the docs',
            );

            expect(name, 'writer');
          },
        );

        test(
          'when you archive the coordinator, reopen and resume it, and it starts a member, '
          'then the member starts.',
          () async {
            await world.pauses.archive(coordinator.chatId);
            await world.agents.until(
              coordinator.chatId,
              (record) => record.archived && record.liveTerminal == null,
              timeout: hangAfter,
            );
            await world.pauses.reopen(coordinator.chatId);
            await world.agents.resume(coordinator.chatId);
            final name = await world.team.start(
              tokenOf(world.core, coordinator.chatId),
              role: 'implementer',
              name: 'writer',
              task: 'Write the docs',
            );

            expect(name, 'writer');
          },
        );
      });

      group(
        'Given a coordinator in its turn on "Split the work.", which you paused, and the server restarted since,',
        () {
          late PauseWorld world;
          late AgentView coordinator;

          setUp(() async {
            final before = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
            );
            final String path;
            (coordinator, path) = await idleChat(before, 'tp-restart');
            await typedTurn(before, coordinator, path, 'Split the work.');
            await before.pauses.begin(coordinator.chatId);
            await before.close();
            world = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              roles: await teamRoles(),
            );
            await world.agents.ready;
          });

          test(
            'when it starts a member, '
            'then the start is refused: it is pausing (S685).',
            () async {
              final failure = await outcomeOf(
                world.team.start(
                  tokenOf(world.core, coordinator.chatId),
                  role: 'implementer',
                  task: 'Write the docs',
                ),
              );

              expect(
                failure,
                isA<AgentException>().having(
                  (e) => e.message,
                  'message',
                  'you are pausing: you start no more members',
                ),
              );
            },
          );

          test(
            'when it brings a session in, '
            'then that is refused: it is pausing (S685).',
            () async {
              final failure = await outcomeOf(
                world.team.bringInMember(
                  tokenOf(world.core, coordinator.chatId),
                  role: 'implementer',
                  name: 'writer',
                  session: 'tp-outside',
                  kind: AgentKind.claude,
                ),
              );

              expect(
                failure,
                isA<AgentException>().having(
                  (e) => e.message,
                  'message',
                  'you are pausing: you bring in no more members',
                ),
              );
            },
          );

          test(
            'when you drop a session onto it, '
            'then that is refused: it is pausing (S685).',
            () async {
              final failure = await outcomeOf(
                world.team.bringInDropped(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: world.agents.chat(coordinator.chatId)!.cwd,
                    session: 'tp-outside',
                    name: 'writer',
                    coordinatorChatId: coordinator.chatId,
                  ),
                ),
              );

              expect(
                failure,
                isA<AgentException>().having(
                  (e) => e.message,
                  'message',
                  'chat ${coordinator.chatId} is pausing: it takes no more members',
                ),
              );
            },
          );

          test(
            'when you resume it before its turn ends, and it starts a member, '
            'then the member starts.',
            () async {
              await world.agents.resume(coordinator.chatId);
              final name = await world.team.start(
                tokenOf(world.core, coordinator.chatId),
                role: 'implementer',
                task: 'Write the docs',
              );

              expect(name, 'implementer');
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
              late String line;

              setUpAll(() async {
                RuddrServices.team = world.team;
                addTearDown(() => RuddrServices.team = null);
                line = await endpoints.team.send(
                  builder,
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

              test('then its line says it waits for the member\'s resume.', () {
                expect(
                  line,
                  'sent to implementer, chat ${member.chatId} · waits for its resume',
                );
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
                await untilPauseShows(world, coordinator.chatId);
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
              await untilPauseShows(world, member.chatId);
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
