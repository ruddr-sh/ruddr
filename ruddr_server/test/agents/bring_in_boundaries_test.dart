import 'dart:async';
import 'dart:io';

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
import 'support/brought_in.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';
import 'support/timer_gate.dart';

void main() {
  withServerpod(
    'Bringing sessions across boundaries',
    (builder, endpoints) {
      Future<AgentService> start(
        OutsideHomes homes,
        FakeHcCore core, {
        WithSession? withSession,
        Duration sessionPoll = const Duration(milliseconds: 20),
      }) async {
        final agents = AgentService(
          gateway: HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
            minBackoff: const Duration(milliseconds: 10),
            maxBackoff: const Duration(milliseconds: 40),
          ),
          hooksDirectory: '${homes.root}/hooks',
          withSession: withSession ?? <T>(action) => action(builder.build()),
          outside: OutsideSessions(
            homes: {
              AgentKind.claude: homes.claude,
              AgentKind.codex: homes.codex,
            },
          ),
          sessionPoll: sessionPoll,
        );
        addTearDown(agents.close);
        await agents.start();
        await until(() => agents.gateway.connected);
        return agents;
      }

      group(
        'Given an idle Claude session that becomes busy while its new chat is saved,',
        () {
          const session = '5b03cc11-1111-4111-8111-000000000001';
          const poll = Duration(hours: 2);
          late OutsideHomes homes;
          late OutsideProcess process;
          late String procStart;
          late String folder;
          late FakeHcCore core;
          late AgentService agents;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            folder = await homes.folder('turn-starts-during-save');
            await homes.claudeSession(session, cwd: folder);
            process = await OutsideProcess.start();
            procStart = process.procStart;
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: procStart,
            );
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            FakeTerminals(core, outside: homes.sessions);
            // Its first save alone, the new chat's: the row's later writes,
            // as how it's coming (S100), find the turn as it is.
            var saved = false;
            agents = await start(
              homes,
              core,
              sessionPoll: poll,
              withSession: <T>(action) async {
                final result = await action(builder.build());
                if (!saved && result is Chat && result.cwd == folder) {
                  saved = true;
                  await homes.record(
                    process.pid,
                    sessionId: session,
                    procStart: procStart,
                    status: 'busy',
                  );
                }
                return result;
              },
            );
          });

          group('when the requested stop reaches that busy session,', () {
            late bool stillRunning;
            late bool resumedEarly;

            setUpAll(() async {
              final gate = TimerGate(poll);
              var finished = false;
              final launch = gate.run(
                () => outcomeOf(
                  agents.launch(
                    LaunchRequest(
                      kind: AgentKind.claude,
                      cwd: folder,
                      session: session,
                      stop: true,
                    ),
                  ),
                ),
              );
              unawaited(launch.then((_) => finished = true));
              await until(() => gate.pending || finished);
              stillRunning = process.running;
              resumedEarly = core.calls.any(
                (call) => call.$1 == 'terminal.run',
              );

              // Finish the test's pending launch only after observing the busy turn.
              if (!finished) {
                await homes.record(
                  process.pid,
                  sessionId: session,
                  procStart: procStart,
                );
                gate.fire();
              }
              await launch;
            });

            test('then the busy process has not been signalled.', () {
              expect(stillRunning, isTrue);
            });

            test('then no replacement has started during that turn.', () {
              expect(resumedEarly, isFalse);
            });
          });
        },
      );

      group(
        'Given a Codex session resumed into a chat before its session hook arrives,',
        () {
          const session = '5b03cc11-2222-4222-8222-000000000002';
          late OutsideHomes homes;
          late String folder;
          late FakeHcCore core;
          late AgentService first;
          late AgentView original;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            folder = await homes.folder('restart-before-session-hook');
            await homes.codexRollout(session, cwd: folder);
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            FakeTerminals(core, outside: homes.sessions);
            first = await start(homes, core);
            original = await codexComesIn(
              first,
              homes,
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: folder,
                session: session,
              ),
            );
          });

          group(
            'when the server restarts and the same session is brought in again,',
            () {
              late Object result;
              late List<AgentSession> listed;
              late List<String> liveTerminals;
              late AgentColumns? retained;

              setUpAll(() async {
                await first.close();
                final restarted = await start(homes, core);
                await until(() => restarted.agentOf(original.chatId) != null);
                listed = await restarted.sessions(AgentKind.codex, folder);
                result = await outcomeOf(
                  restarted.launch(
                    LaunchRequest(
                      kind: AgentKind.codex,
                      cwd: folder,
                      session: session,
                    ),
                  ),
                );
                liveTerminals = restarted.agents.keys.toList();
                retained = restarted.rowOf(original.chatId);
              });

              test('then the first chat still holds the session.', () {
                expect(retained?.endedAt, isNull);
                expect(retained?.hcAddress, original.id);
                expect(listed, isEmpty);
              });

              test(
                'then it is already in, the original agent, and only that one runs.',
                () {
                  expect(
                    result,
                    isA<AgentView>()
                        .having((agent) => agent.id, 'id', original.id)
                        .having(
                          (agent) => agent.chatId,
                          'chatId',
                          original.chatId,
                        ),
                  );
                  expect(liveTerminals, [original.id]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Codex session whose ruddr.s label arrives during the ownership check,',
        () {
          const session = '5b03cc11-3333-4333-8333-000000000003';
          late OutsideHomes homes;
          late String folder;
          late FakeHcCore core;
          late AgentService agents;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            folder = await homes.folder('late-session-label');
            await homes.codexRollout(session, cwd: folder);
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            final terminals = FakeTerminals(core, outside: homes.sessions);
            var published = false;
            agents = await start(
              homes,
              core,
              withSession: <T>(action) async {
                final result = await action(builder.build());
                if (!published && result == null) {
                  published = true;
                  final record = terminalRecord(
                    'existing',
                    labels: {
                      'app': 'ruddr',
                      'ruddr.chat': '999999',
                      'ruddr.agent': 'codex',
                      'ruddr.s.$session': '{}',
                    },
                  );
                  terminals.records['existing'] = record;
                  core.terminals = [record];
                  terminals.push('existing', 'created', record);
                  await hcHolds(agents.gateway, address: 'existing');
                }
                return result;
              },
            );
          });

          group('when that session is brought in,', () {
            late Object result;
            late List<String> launched;

            setUpAll(() async {
              result = await outcomeOf(
                agents.launch(
                  LaunchRequest(
                    kind: AgentKind.codex,
                    cwd: folder,
                    session: session,
                  ),
                ),
              );
              launched = [
                for (final call in core.calls)
                  if (call.$1 == 'terminal.run') call.$1,
              ];
            });

            test('then the newly held session is refused.', () {
              expect(
                result,
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.invalid,
                ),
              );
            });

            test('then no second writer is launched.', () {
              expect(launched, isEmpty);
            });
          });
        },
      );

      group(
        'Given a live process with a Claude record containing an empty JSON object,',
        () {
          const session = '5b03cc11-4444-4444-8444-000000000004';
          late OutsideHomes homes;
          late OutsideProcess process;
          late String folder;
          late FakeHcCore core;
          late AgentService agents;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            folder = await homes.folder('incomplete-record');
            await homes.claudeSession(session, cwd: folder);
            process = await OutsideProcess.start();
            await Directory('${homes.claude}/sessions').create();
            await File(
              '${homes.claude}/sessions/${process.pid}.json',
            ).writeAsString('{}');
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            FakeTerminals(core, outside: homes.sessions);
            agents = await start(homes, core);
          });

          group(
            'when sessions are listed and this session is brought in with stop,',
            () {
              late List<AgentSession> listed;
              late Object result;
              late bool outsideAlive;
              late int chatCount;

              setUpAll(() async {
                final before = agents.chats.length;
                listed = await agents.sessions(AgentKind.claude, folder);
                result = await outcomeOf(
                  agents.launch(
                    LaunchRequest(
                      kind: AgentKind.claude,
                      cwd: folder,
                      session: session,
                      stop: true,
                    ),
                  ),
                );
                outsideAlive = process.running;
                chatCount = agents.chats.length - before;
              });

              test('then the session state is unknown.', () {
                expect(listed.single.state, SessionState.unknown);
              });

              test(
                'then it is refused as running without creating a chat.',
                () {
                  expect(
                    result,
                    isA<AgentException>().having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.running,
                    ),
                  );
                  expect(chatCount, 0);
                  expect(outsideAlive, isTrue);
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

Future<Object> outcomeOf(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
