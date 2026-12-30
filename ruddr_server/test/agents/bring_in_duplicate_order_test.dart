import 'dart:async';
import 'dart:convert';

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
  withServerpod('Bring-in duplicate ordering', (builder, _) {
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
          if (world.nextWrite case final release? when T == Chat) {
            world.nextWrite = null;
            world.writeEntered.complete();
            await release.future;
          }
          return action(builder.build());
        },
      );
      addTearDown(world.agents.close);
      await world.agents.start();
      await until(() => world.agents.gateway.connected);
      return world;
    }

    group(
      'Given one chat reporting a session it took at 200 and another live chat,',
      () {
        const session = '17180000-0000-4000-8000-000000000001';
        late _World world;
        late AgentView later;
        late AgentView earlier;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('late-report');
          world = await start(homes);
          later = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder),
          );
          earlier = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder),
          );
          world.report(later.id, session, at: 200);
          await world.agents.gateway.get(later.id);
        });

        group(
          'when the other reports that it took the same session at 100,',
          () {
            late List<String> stopped;
            late List<String> live;

            setUpAll(() async {
              world.report(earlier.id, session, at: 100);
              // The label event precedes this answer, so its handler and
              // any stop it sends have run by the following round trip.
              await world.agents.gateway.get(earlier.id);
              await world.agents.gateway.get(earlier.id);
              stopped = world.stops(later.id);
              live = world.agents.agents.values
                  .where((agent) => agent.live)
                  .map((agent) => agent.id)
                  .toList();
            });

            test('then the chat that took it later is stopped once.', () {
              expect(stopped, ['terminal.kill']);
            });

            test(
              'then only the chat that took it first remains live in the fleet.',
              () {
                expect(live, [earlier.id]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a second chat on a session whose kill answered finished before its exit event arrived,',
      () {
        const session = '17180000-0000-4000-8000-000000000002';
        late _World world;
        late AgentView keeper;
        late AgentView second;
        late Object? Function(String, Map<String, Object?>) normal;
        late List<String> lines;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('slow-exit');
          world = await start(homes);
          keeper = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder),
          );
          second = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder),
          );
          world.report(keeper.id, session, at: 100);
          await world.agents.gateway.get(keeper.id);
          lines = [];
          final watching = world.agents.liveLines.listen((line) {
            if (line.chatId == second.chatId) lines.add(line.line.text!);
          });
          addTearDown(watching.cancel);
          normal = world.core.onCall;
          world.core.onCall = (method, params) {
            if (method == 'terminal.kill' && params['terminal'] == second.id) {
              // RPC replies and the credited event channel can arrive at
              // different times: hc knows it ended, the mirror not yet.
              return world.terminals.records[second.id]!
                ..['state'] = 'finished'
                ..['reason'] = 'killed';
            }
            return normal(method, params);
          };
          world.report(second.id, session, at: 200);
          await until(() => world.stops(second.id).isNotEmpty);
          await world.agents.gateway.get(keeper.id);
          await pumpEventQueue();
        });

        group(
          'when an earlier status event arrives before the exit event,',
          () {
            late List<String> stopped;
            late List<String> told;
            late Chat ended;
            late String? terminalState;
            late bool keeperLives;

            setUpAll(() async {
              world.terminals.push(second.id, 'status', {
                'status': {'state': 'working'},
                'records': <String, Object?>{},
                'reported': true,
              });
              await world.agents.gateway.get(keeper.id);
              await world.agents.gateway.get(keeper.id);
              await pumpEventQueue();
              // Deliver the exit event, without another request from the test.
              normal('terminal.kill', {'terminal': second.id});
              await until(
                () => world.agents.rowOf(second.chatId)?.endedAt != null,
              );
              stopped = world.stops(second.id);
              told = List.of(lines);
              ended = (await Chat.db.findById(builder.build(), second.chatId))!;
              terminalState =
                  world.terminals.records[second.id]?['state'] as String?;
              keeperLives = world.agents.agents[keeper.id]?.live ?? false;
            });

            test('then it is killed once and never removed.', () {
              expect(stopped, ['terminal.kill']);
            });

            test('then its chat is told once who keeps the session.', () {
              expect(told, [
                'A second agent started on this session and was stopped: '
                    'chat ${keeper.chatId} keeps the session',
              ]);
            });

            test(
              'then its chat ends on disk and its finished terminal stays.',
              () {
                expect(ended.agentState.endedAt, isNotNull);
                expect(terminalState, 'finished');
                expect(keeperLives, isTrue);
              },
            );
          },
        );
      },
    );

    group(
      'Given a stuck Claude chat whose replay waits to write its revival,',
      () {
        const session = '17180000-0000-4000-8000-000000000003';
        late _World world;
        late Chat chat;
        late Future<BringInResult> replay;
        late Completer<void> writing;
        late String terminal;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('gone-before-disconnect');
          await homes.claudeSession(session, cwd: folder);
          chat = await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: folder,
                createdAt: DateTime.utc(2026, 11, 8),
                avatarSeed: 'held chat',
                sessionId: session,
              ),
              AgentColumns(
                launchUnanswered: true,
                endedAt: DateTime.utc(2026, 11, 8, 0, 1),
              ),
            ),
          );
          world = await start(homes);
          // The database's other chats, which this core never ran, end as
          // the server starts (§12.3): their ends are written before the
          // replay runs.
          await until(
            () => world.agents.chats.values.every((other) {
              final state = world.agents.rowOf(other.id!);
              return state?.endedAt != null || state?.pausedAt != null;
            }),
          );
          writing = Completer<void>();
          // The first chat write after the replay's run: its revival.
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
          'when hc reports its terminal removed and disconnects before the write lands,',
          () {
            late Chat stored;
            late AgentColumns shown;

            setUpAll(() async {
              await world.agents.gateway.kill(terminal);
              await world.agents.gateway.rm(terminal);
              await until(
                () => !world.agents.gateway.terminals.containsKey(terminal),
              );
              await world.core.down();
              await until(() => !world.agents.gateway.connected);
              writing.complete();
              await replay;
              stored = (await Chat.db.findById(builder.build(), chat.id!))!;
              shown = world.agents.rowOf(chat.id!)!;
            });

            test(
              'then the durable chat remains ended despite hc being unavailable.',
              () {
                expect(stored.agentState.endedAt, isNotNull);
              },
            );

            test('then readers see that its agent ended.', () {
              expect(shown.endedAt, isNotNull);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

final class _World {
  _World(this.core, this.terminals);

  final FakeHcCore core;
  final FakeTerminals terminals;
  late final AgentService agents;

  /// Holds the next chat write until it completes, once set.
  Completer<void>? nextWrite;
  final writeEntered = Completer<void>();

  void report(String address, String session, {required int at}) {
    terminals.label(address, {
      'ruddr.session': session,
      'ruddr.s.$session': jsonEncode({
        'path': '/scratch/$session.jsonl',
        'source': 'resume',
        'at': at,
      }),
    });
  }

  List<String> stops(String address) => [
    for (final (method, params) in core.calls)
      if (params['terminal'] == address &&
          (method == 'terminal.kill' || method == 'terminal.rm'))
        method,
  ];
}
