import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/fake_terminals.dart';
import '../support/sessions.dart';

const hooks = '/srv/ruddr/hooks';

void main() {
  withServerpod(
    'Given the agent service following a fake hc core,',
    (
      sessionBuilder,
      endpoints,
    ) {
      late FakeHcCore core;
      late FakeTerminals terminals;
      late AgentService agents;
      late List<FleetEvent> fleet;
      late Directory folder;

      setUp(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        terminals = FakeTerminals(core);
        folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        agents = await startedService(core, sessionBuilder);
        fleet = await watchedFleet(agents);
      });

      group('when Claude is launched in a folder with a model and a task,', () {
        late AgentView launched;
        late Chat launchedChat;

        setUp(() async {
          launched = await agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder.path,
              model: 'haiku',
              task: 'Say hi',
            ),
          );
          await until(() => fleet.any((e) => e.agent?.id == launched.id));
          launchedChat = (await Chat.db.findById(
            sessionBuilder.build(),
            launched.chatId,
          ))!;
        });

        test(
          'then the core ran the §8.1 recipe in that folder, without a parent, and no task in argv.',
          () {
            final (_, params) = core.calls.firstWhere(
              (call) => call.$1 == 'terminal.run',
            );

            expect(params, {
              'argv': [
                '/bin/bash',
                '-lic',
                r'exec "$0" "$@"',
                'claude',
                '--settings',
                '$hooks/claude-settings.json',
                '--plugin-dir',
                '$hooks/plugin',
                '--plugin-dir',
                '$hooks/quiet',
                '--model',
                'haiku',
              ],
              'cwd': folder.path,
              'env': {
                'RUDDR_AGENT': '1',
                'RUDDR_HOOKS': hooks,
                // Its own, for the agents' CLI (§20).
                'RUDDR_TOKEN': matches(RegExp(r'^[A-Za-z0-9_-]{43}$')),
                // Claude's suggestion of your next message, which Ruddr
                // never shows, off (S680).
                'CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION': 'false',
                'CLAUDE_CODE_MAX_RETRIES': '10',
              },
              'labels': {
                'app': 'ruddr',
                'ruddr.agent': 'claude',
                'ruddr.chat': '${launched.chatId}',
                // The launch it runs under (§8.6).
                'ruddr.launch': '${LaunchRecipe.version}',
                // Its record's first attempt, as its outcomes name it
                // (S156, attempts).
                'ruddr.attempt': '1',
                // The launch record it runs for, by its id (S147).
                'ruddr.try': matches(RegExp(r'^\d+$')),
              },
              'no_parent': true,
            });
          },
        );

        test(
          'then its chat row holds Claude, the folder and its hc address.',
          () {
            expect(
              (
                launchedChat.agentKind,
                launchedChat.cwd,
                launchedChat.agentState.hcAddress,
                launchedChat.agentState.endedAt,
              ),
              (AgentKind.claude, folder.path, launched.id, null),
            );
          },
        );

        test('then it returns the live Claude agent of that chat.', () {
          expect(
            (launched.kind, launched.live, launched.cwd),
            (
              AgentKind.claude,
              true,
              folder.path,
            ),
          );
        });

        test('then the fleet adds it.', () {
          expect(
            fleet.where((e) => e.kind == FleetEventKind.added).single.agent!.id,
            launched.id,
          );
        });
      });

      test(
        'when an agent is launched in a folder that does not exist, '
        'then it fails as invalid and leaves no chat row.',
        () async {
          final chats = await Chat.db.count(sessionBuilder.build());

          await expectLater(
            agents.launch(
              LaunchRequest(kind: AgentKind.codex, cwd: '${folder.path}/gone'),
            ),
            throwsA(isAgentException(AgentErrorKind.invalid)),
          );
          expect(await Chat.db.count(sessionBuilder.build()), chats);
        },
      );

      test(
        'when hc cannot spawn the agent, '
        'then the launch fails as invalid and leaves no chat row.',
        () async {
          terminals.refuseRun = 'spawn_failed';
          final chats = await Chat.db.count(sessionBuilder.build());

          await expectLater(
            agents.launch(
              LaunchRequest(kind: AgentKind.codex, cwd: folder.path),
            ),
            throwsA(isAgentException(AgentErrorKind.invalid)),
          );
          expect(await Chat.db.count(sessionBuilder.build()), chats);
        },
      );

      group('and a launched Claude agent,', () {
        late AgentView agent;

        setUp(() async {
          agent = await agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
          );
          await until(() => agents.agents.containsKey(agent.id));
        });

        test(
          'when it reports being blocked on a permission, '
          'then the fleet shows it blocked on a permission.',
          () async {
            terminals.status(agent.id, 'blocked', kind: 'permission');
            await until(
              () =>
                  fleet.lastOrNull?.agent?.status?.state == AgentState.blocked,
              what: 'the fleet telling it blocked',
            );

            final changed = fleet.last.agent!.status!;
            expect(
              (changed.state, changed.blockKind),
              (
                AgentState.blocked,
                'permission',
              ),
            );
          },
        );

        test(
          'when it reports nothing for the 300 ms it has to start, '
          'then its chat stopped with no status.',
          () async {
            await until(
              () => agents.stopOf(agent.chatId) != null,
              what: 'its start called',
            );

            expect(agents.stopOf(agent.chatId), AgentStop.noStatus);
          },
        );

        test(
          'when it reports idle after stopping with no status, '
          'then it no longer counts as stopped.',
          () async {
            await until(
              () => agents.stopOf(agent.chatId) == AgentStop.noStatus,
              what: 'its start called',
            );

            terminals.status(agent.id, 'idle');
            await until(
              () => agents.agents[agent.id]!.status != null,
              what: 'its first status',
            );
            await agents.recordHeard(agent.chatId);

            expect(agents.stopOf(agent.chatId), isNull);
          },
        );

        group('that reported idle,', () {
          setUp(() async {
            // Reported, it's no longer starting: what's sent goes in at
            // once (S168; the stages table's Starting row: it waits).
            terminals.status(agent.id, 'idle');
            await until(
              () =>
                  agents.recordOf(agent.chatId)?.phase == m.AgentPhase.resting,
            );
          });

          test(
            'when a message is sent, '
            'then hc pastes it into the agent.',
            () async {
              await agents.send(agent.id, 'Also check the docs');

              // Its screen may be read after it, to see that it went in.
              expect(
                [
                  for (final (method, params) in core.calls)
                    if (method == 'terminal.send') params,
                ],
                [
                  {'terminal': agent.id, 'text': 'Also check the docs'},
                ],
              );
            },
          );

          test(
            'when you send a message while hc refuses it as blocked, '
            'then it waits for your answer.',
            () async {
              terminals.refuseSend = 'blocked';

              final waits = await agents.send(agent.id, 'Go on');

              expect(waits, isTrue);
            },
          );
        });

        group('and it is working,', () {
          setUp(() async {
            terminals.status(agent.id, 'working');
            await until(
              () =>
                  agents.agents[agent.id]!.status?.state == AgentState.working,
            );
          });

          test(
            'when a message is sent without interrupt, '
            'then it goes straight in, its Enter after its words, while the agent still works (S661).',
            () async {
              await agents.send(agent.id, 'Also check the docs');
              final sentWhile = agents.agents[agent.id]!.status?.state;

              expect(terminals.typed, [
                '${agent.id} paste Also check the docs',
                '${agent.id} enter',
              ]);
              expect(
                core.calls.map((call) => call.$1),
                isNot(contains('terminal.interrupt')),
              );
              expect(sentWhile, AgentState.working);
            },
          );

          group('and an interrupt that leaves it working,', () {
            late AgentState? stateAtSend;

            setUp(() {
              stateAtSend = null;
              terminals.onSend = () =>
                  stateAtSend = agents.agents[agent.id]!.status?.state;
            });

            test(
              'when a message is sent with interrupt, '
              'then hc presses its stop key and pastes the message at once, while it still works.',
              () async {
                await agents.send(
                  agent.id,
                  'Stop and do this',
                  interrupt: true,
                );

                expect(
                  [
                    for (final (method, _) in core.calls)
                      if (method == 'terminal.interrupt' ||
                          method == 'terminal.send')
                        method,
                  ],
                  ['terminal.interrupt', 'terminal.send'],
                );
                expect(stateAtSend, AgentState.working);
              },
            );
          });
        });

        test(
          'when it is interrupted, '
          'then hc presses its stop key.',
          () async {
            await agents.interrupt(agent.id);

            expect(
              [
                for (final (method, params) in core.calls)
                  if (method == 'terminal.interrupt') params,
              ],
              [
                {'terminal': agent.id},
              ],
            );
          },
        );

        group('when it is stopped,', () {
          late Chat endedChat;

          setUp(() async {
            await agents.stop(agent.id);
            await until(() => fleet.last.kind == FleetEventKind.removed);
            endedChat = (await eventually(
              () => Chat.db.findById(sessionBuilder.build(), agent.chatId),
              (chat) => chat?.agentState.endedAt != null,
            ))!;
          });

          test('then hc killed its program and removed its terminal.', () {
            expect(
              [
                for (final (method, _) in core.calls)
                  if (method == 'terminal.kill' || method == 'terminal.rm')
                    method,
              ],
              ['terminal.kill', 'terminal.rm'],
            );
          });

          test('then the fleet removes it.', () {
            expect(fleet.last.agentId, agent.id);
          });

          test('then its chat row stays, ended.', () {
            expect(endedChat.agentState.endedAt, isNotNull);
          });
        });
      });

      test(
        'when a message is sent to an agent the fleet does not hold, '
        'then it fails as not found.',
        () async {
          await expectLater(
            agents.send('t99', 'Hello'),
            throwsA(isAgentException(AgentErrorKind.notFound)),
          );
        },
      );

      test(
        'when the fleet is watched through the endpoint, '
        'then a snapshot comes first.',
        () async {
          RuddrServices.agents = agents;
          addTearDown(() => RuddrServices.agents = null);

          final first = await endpoints.agents
              .watchFleet(asOwner(sessionBuilder))
              .first;

          expect(first.kind, FleetEventKind.snapshot);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );

  withServerpod(
    'Given a core with a ruddr terminal in chat 999 which no chat row names,',
    (sessionBuilder, endpoints) {
      late FakeHcCore core;

      setUp(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        core.terminals = [
          terminalRecord(
            't1',
            labels: {
              'app': 'ruddr',
              'ruddr.agent': 'claude',
              'ruddr.chat': '999',
            },
          ),
        ];
      });

      group('when the agent service starts,', () {
        late List<FleetEvent> fleet;

        setUp(() async {
          final agents = await startedService(core, sessionBuilder);
          fleet = await watchedFleet(agents);
          await until(() => agents.gateway.connected);
        });

        test('then the fleet leaves it out.', () {
          expect(fleet.last.agents, isEmpty);
        });

        test('then the service never kills or removes it.', () {
          expect(
            [
              for (final (method, _) in core.calls)
                if (method != 'terminal.list' && method != 'events.subscribe')
                  method,
            ],
            isEmpty,
          );
        });
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );

  withServerpod(
    'Given chat rows whose agents t1 and t9 were live and a core where only t1 still runs,',
    (sessionBuilder, endpoints) {
      late FakeHcCore core;
      late Chat stillRunning;
      late Chat gone;

      setUp(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        final session = sessionBuilder.build();
        stillRunning = await Chat.db.insertRow(
          session,
          withState(
            Chat(
              agentKind: AgentKind.claude,
              cwd: '/work/demo',
              createdAt: DateTime.utc(2026, 11, 7),
            ),
            AgentColumns(
              hcAddress: 't1',
            ),
          ),
        );
        gone = await Chat.db.insertRow(
          session,
          withState(
            Chat(
              agentKind: AgentKind.codex,
              cwd: '/work/demo',
              createdAt: DateTime.utc(2026, 11, 7),
            ),
            AgentColumns(
              hcAddress: 't9',
            ),
          ),
        );
        core.terminals = [
          terminalRecord(
            't1',
            labels: {
              'app': 'ruddr',
              'ruddr.agent': 'claude',
              'ruddr.chat': '${stillRunning.id}',
            },
          ),
        ];
      });

      group('when the agent service starts and syncs with the core,', () {
        late List<FleetEvent> fleet;
        late Chat endedChat;
        late Chat liveChat;

        setUp(() async {
          final agents = await startedService(core, sessionBuilder);
          fleet = await watchedFleet(agents);
          await until(() => agents.agents.isNotEmpty);
          endedChat = (await eventually(
            () => Chat.db.findById(sessionBuilder.build(), gone.id!),
            (chat) => chat?.agentState.endedAt != null,
          ))!;
          liveChat = (await Chat.db.findById(
            sessionBuilder.build(),
            stillRunning.id!,
          ))!;
        });

        test('then the fleet holds t1 in its chat.', () {
          expect(
            [for (final agent in fleet.last.agents!) (agent.id, agent.chatId)],
            [('t1', stillRunning.id)],
          );
        });

        test('then t9\'s chat is marked ended.', () {
          expect(endedChat.agentState.endedAt, isNotNull);
        });

        test('then t1\'s chat is not ended.', () {
          expect(liveChat.agentState.endedAt, isNull);
        });
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// An agent service on [core], quick to retry and to give up on a start,
/// with its chat rows in the test database; closed after the test.
Future<AgentService> startedService(
  FakeHcCore core,
  TestSessionBuilder sessionBuilder,
) async {
  final agents = AgentService(
    gateway: HcGateway(
      socketPath: core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    ),
    hooksDirectory: hooks,
    withSession: <T>(action) => action(sessionBuilder.build()),
    startLimit: const Duration(milliseconds: 300),
  );
  await agents.start();
  addTearDown(agents.close);
  await until(() => agents.gateway.connected);
  return agents;
}

/// The events of a fleet watch on [agents], from its first snapshot.
Future<List<FleetEvent>> watchedFleet(AgentService agents) async {
  final events = <FleetEvent>[];
  final watch = agents.watchFleet().listen(events.add);
  addTearDown(watch.cancel);
  await until(() => events.isNotEmpty);
  return events;
}

Matcher isAgentException(AgentErrorKind kind) =>
    isA<AgentException>().having((error) => error.kind, 'kind', kind);

/// [read]'s value once it passes [done], checking every 20 ms for up to
/// [hangAfter].
Future<T> eventually<T>(
  Future<T> Function() read,
  bool Function(T value) done,
) async {
  final deadline = DateTime.now().add(hangAfter);
  while (true) {
    final value = await read();
    if (done(value) || DateTime.now().isAfter(deadline)) return value;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
