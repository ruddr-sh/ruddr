import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

void main() {
  withServerpod('Bring-in replay boundaries', (sessionBuilder, _) {
    Future<_World> start(OutsideHomes homes) async {
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      final world = _World(core, FakeTerminals(core, outside: homes.sessions));
      world.agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
        ),
        hooksDirectory: '/scratch/ruddr/hooks',
        outside: OutsideSessions(
          homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
        ),
        withSession: <T>(action) async {
          if (world.nextWrite case final release?) {
            world.nextWrite = null;
            world.writeEntered.complete();
            await release.future;
          }
          return action(sessionBuilder.build());
        },
      );
      addTearDown(world.agents.close);
      await world.agents.start();
      await until(() => world.agents.gateway.connected);
      return world;
    }

    group(
      'Given a stuck Claude chat whose replay has run but waits to write its revival,',
      () {
        const session = '17170000-0000-4000-8000-000000000001';
        late _World world;
        late Chat chat;
        late Future<BringInResult> replay;
        late Completer<void> writing;
        late String terminal;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('removed-during-revival');
          await homes.claudeSession(session, cwd: folder);
          chat = await Chat.db.insertRow(
            sessionBuilder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: folder,
                createdAt: DateTime.utc(2026, 11, 7),
                avatarSeed: 'stuck chat',
                sessionId: session,
              ),
              AgentColumns(
                launchUnanswered: true,
                endedAt: DateTime.utc(2026, 11, 7, 0, 1),
              ),
            ),
          );
          world = await start(homes);
          writing = Completer<void>();
          // The first write after the replay's run: its revival (S168: its
          // record's move to run it again is written before it).
          world.terminals.onRun = (_) => world.nextWrite = writing;
          replay = world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          );
          await untilDone(
            world.writeEntered.future,
            'its revival\'s write begun',
          );
          terminal = world.terminals.records.keys.single;
          await hcHolds(world.agents.gateway, address: terminal);
        });

        group(
          'when the terminal finishes and is removed before that write lands,',
          () {
            late Chat stored;
            late AgentColumns shown;

            setUpAll(() async {
              await world.agents.gateway.kill(terminal);
              await world.agents.gateway.rm(terminal);
              await until(
                () => !world.agents.gateway.terminals.containsKey(terminal),
              );
              writing.complete();
              await replay;
              stored = (await Chat.db.findById(
                sessionBuilder.build(),
                chat.id!,
              ))!;
              shown = world.agents.rowOf(chat.id!)!;
            });

            test('then the durable chat is ended.', () {
              expect(stored.agentState.hcAddress, terminal);
              expect(stored.agentState.endedAt, isNotNull);
            });

            test('then the chat shown to readers is ended.', () {
              expect(shown.endedAt, isNotNull);
            });
          },
        );
      },
    );

    group(
      'Given a brought-in Claude agent and a stranger labelled with its session but no known chat,',
      () {
        const session = '17170000-0000-4000-8000-000000000002';
        late _World world;
        late String folder;
        late AgentView own;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          folder = await homes.folder('stranger');
          await homes.claudeSession(session, cwd: folder);
          await homes.claudeRuns(session);
          world = await start(homes);
          own = (await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              stop: true,
            ),
          )).agent;
          world.terminals.label(own.id, {'ruddr.session': session});
          final stranger = terminalRecord(
            't900',
            labels: {
              'app': 'ruddr',
              'ruddr.agent': 'claude',
              'ruddr.chat': '900000',
              'ruddr.session': session,
            },
          );
          world.terminals.records['t900'] = stranger;
          world.core.terminals = world.terminals.records.values.toList();
          world.terminals.push('t900', 'created', stranger);
          await hcHolds(world.agents.gateway, address: 't900');
        });

        group('when another chat launches and duplicates are checked,', () {
          late List<String> commands;
          late bool strangerLives;

          setUpAll(() async {
            await world.agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: folder),
            );
            await world.agents.gateway.get(own.id);
            commands = world.stops('t900');
            strangerLives = world.terminals.records['t900']?['state'] == 'live';
          });

          test('then the stranger is never stopped or removed.', () {
            expect(commands, isEmpty);
            expect(strangerLives, isTrue);
          });
        });
      },
    );

    group(
      'Given two ordinary chats with their own live Claude agents,',
      () {
        const session = '17170000-0000-4000-8000-000000000003';
        late _World world;
        late AgentView first;
        late AgentView second;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('shared-current-session');
          world = await start(homes);
          first = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder),
          );
          second = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder),
          );
          world.terminals.label(first.id, {'ruddr.session': session});
          await hcHolds(
            world.agents.gateway,
            address: first.id,
            shows: (terminal) => terminal.labels['ruddr.session'] == session,
          );
        });

        group(
          'when the second reports the session that the first is running,',
          () {
            late List<String> stopped;
            late List<String> live;

            setUpAll(() async {
              world.terminals.label(second.id, {'ruddr.session': session});
              await hcHolds(
                world.agents.gateway,
                address: second.id,
                shows: (terminal) =>
                    terminal.labels['ruddr.session'] == session,
              );
              await world.agents.gateway.get(first.id);
              stopped = world.stops(second.id);
              live = world.agents.agents.values
                  .where((agent) => agent.live)
                  .map((agent) => agent.id)
                  .toList();
            });

            test('then only the first remains in the fleet.', () {
              expect(live, [first.id]);
            });

            test('then the second is stopped once.', () {
              expect(stopped.where((method) => method == 'terminal.kill'), [
                'terminal.kill',
              ]);
            });
          },
        );
      },
    );
    group(
      'Given a brought-in chat whose original terminal ended and whose late launch is now live,',
      () {
        const session = '17170000-0000-4000-8000-000000000004';
        late _World world;
        late String folder;
        late AgentView first;
        late String lateTerminal;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          folder = await homes.folder('late-after-own-end');
          await homes.claudeSession(session, cwd: folder);
          await homes.claudeRuns(session);
          world = await start(homes);
          first = (await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              stop: true,
            ),
          )).agent;
          final launch = world.core.calls
              .lastWhere((call) => call.$1 == 'terminal.run')
              .$2;
          await world.agents.gateway.kill(first.id);
          await until(() => world.agents.rowOf(first.chatId)?.endedAt != null);
          lateTerminal =
              (world.core.onCall('terminal.run', launch) as Map)['address']
                  as String;
          await until(() => world.agents.agents[lateTerminal]?.live ?? false);
        });

        group('when the same session is brought in again,', () {
          late BringInResult result;
          late int runs;

          setUpAll(() async {
            final before = world.core.calls
                .where((call) => call.$1 == 'terminal.run')
                .length;
            result = await world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            );
            runs =
                world.core.calls
                    .where((call) => call.$1 == 'terminal.run')
                    .length -
                before;
          });

          test('then already in names the live agent in that chat.', () {
            expect(
              (
                result.outcome,
                result.agent.chatId,
                result.agent.id,
                result.agent.live,
              ),
              (BringInOutcome.alreadyIn, first.chatId, lateTerminal, true),
            );
          });

          test('then nothing else launches.', () {
            expect(runs, 0);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

final class _World {
  _World(this.core, this.terminals);

  final FakeHcCore core;
  final FakeTerminals terminals;
  late final AgentService agents;
  Completer<void>? nextWrite;
  final writeEntered = Completer<void>();

  List<String> stops(String address) => [
    for (final (method, params) in core.calls)
      if (params['terminal'] == address &&
          (method == 'terminal.kill' || method == 'terminal.rm'))
        method,
  ];
}
