import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/tokens.dart';
import 'package:ruddr_server/src/team/team_service.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';
import 'support/timer_gate.dart';

/// Bringing a session in again, as often as it's asked (SPEC §8.5): a
/// session already in is that chat's agent, and nothing else is done; a
/// chat whose launch hc never answered, with nothing telling it ran, goes
/// again in the same chat; and never two agents on one session.
void main() {
  withServerpod('Bringing a session in again', (sessionBuilder, _) {
    var sessions = 0;

    /// A session id of its own for each scenario: the database is shared.
    String newSession() =>
        '0b0e5d9c-1717-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

    /// The services on a new fake core, reading scratch homes, whose hc
    /// takes the first `terminal.run` without answering until the test
    /// runs it: a launch's answer lost.
    Future<_World> start() async {
      final homes = await OutsideHomes.create();
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      final terminals = FakeTerminals(core, outside: homes.sessions);
      final normal = core.onCall;
      final world = _World(homes, core, terminals, normal);
      core.onCall = (method, params) {
        if (method == 'terminal.run' && world.loseFirstRun) {
          world.loseFirstRun = false;
          world.firstRun = Map.of(params);
          return FakeHcCore.noReply;
        }
        return normal(method, params);
      };
      world.agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/srv/ruddr/hooks',
        withSession: <T>(action) async {
          if (world.holdNextCall case final release?) {
            world.holdNextCall = null;
            world.heldCall = true;
            await release.future;
          }
          world.databaseCalls++;
          return action(sessionBuilder.build());
        },
        outside: OutsideSessions(
          homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
        ),
        runTimeout: world.answer.delay,
        startLimit: world.wait.delay,
        stopWait: const Duration(seconds: 2),
      );
      addTearDown(world.agents.close);
      await world.agents.start();
      await until(() => world.agents.gateway.connected);
      return world;
    }

    /// Brings [session], of [kind], in through [world], its launch's answer
    /// lost and its wait for the terminal run out, so its chat ends holding
    /// it: stuck. Returns the chat's id.
    Future<int> stuck(
      _World world,
      String session,
      String folder, {
      AgentKind kind = AgentKind.claude,
    }) async {
      world.loseFirstRun = true;
      // It ran where it was, so its agent loads it here at once (S944).
      final codex = kind == AgentKind.codex;
      final there = codex
          ? await world.homes.codexOpens(session)
          : await world.homes.claudeRuns(session);
      final launching = world.wait.run(
        () => world.answer.run(
          () => _outcome(
            codex
                ? world.agents.beginBringIn(
                    LaunchRequest(kind: kind, cwd: folder, session: session),
                  )
                : world.agents.bringIn(
                    LaunchRequest(
                      kind: kind,
                      cwd: folder,
                      session: session,
                      stop: true,
                    ),
                  ),
          ),
        ),
      );
      if (codex) {
        await launching;
        await there.close();
      }
      await until(() => world.firstRun != null);
      world.answer.fire();
      await launching;
      await until(() => world.wait.pending);
      world.wait.fire();
      final chatId = int.parse(
        (world.firstRun!['labels'] as Map)['ruddr.chat'] as String,
      );
      await until(() => world.agents.rowOf(chatId)?.endedAt != null);
      return chatId;
    }

    group('Given a stuck launch followed by an unanswered replay,', () {
      late _World world;
      late int chatId;
      late Map<String, Object?> original;

      setUpAll(() async {
        world = await start();
        final folder = await world.homes.folder('late-original-token');
        final session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        chatId = await stuck(world, session, folder);
        original = Map.of(world.firstRun!);
        world.loseFirstRun = true;
        world.firstRun = null;
        final replay = world.wait.run(
          () => world.answer.run(
            () => _outcome(
              world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              ),
            ),
          ),
        );
        await until(() => world.firstRun != null);
        world.answer.fire();
        await replay;
      });

      group(
        'when hc finally reports the original launch and its agent calls,',
        () {
          late Object answer;

          setUpAll(() async {
            final record = world.normal('terminal.run', original) as Map;
            await until(
              () => world.agents.rowOf(chatId)?.hcAddress == record['address'],
            );
            answer = await _outcome(
              TeamService(agents: world.agents).list(
                (original['env'] as Map)['RUDDR_TOKEN'] as String,
              ),
            );
          });

          test('then the adopted live agent can use its launch token.', () {
            expect(answer, isA<List<TeamMemberView>>());
          });
        },
      );
    });

    group('Given a replay whose agent runs before its revival is written,', () {
      late _World world;
      late int chatId;
      late String token;
      late Completer<void> release;
      late Future<Object> replay;

      setUpAll(() async {
        world = await start();
        final folder = await world.homes.folder('replay-token-reload');
        final session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        chatId = await stuck(world, session, folder);
        release = Completer<void>();
        addTearDown(() {
          if (!release.isCompleted) release.complete();
        });
        world.core.onCall = (method, params) {
          final answer = world.normal(method, params);
          if (method == 'terminal.run') {
            token = (params['env'] as Map)['RUDDR_TOKEN'] as String;
            world.holdNextCall = release;
          }
          return answer;
        };
        replay = _outcome(
          world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          ),
        );
        await until(() => world.heldCall);
      });

      group(
        'when another server loads the last durable row and adopts that agent,',
        () {
          late Object answer;

          setUpAll(() async {
            final restarted = AgentService(
              gateway: HcGateway(
                socketPath: world.core.socketPath,
                filter: ServerHc.filter,
                requiredFeatures: ServerHc.requiredFeatures,
              ),
              hooksDirectory: '/srv/ruddr/hooks',
              withSession: <T>(action) => action(sessionBuilder.build()),
            );
            addTearDown(restarted.close);
            await restarted.start();
            await until(() => restarted.agentOf(chatId)?.live ?? false);
            answer = await _outcome(TeamService(agents: restarted).list(token));
            await restarted.close();
            release.complete();
            await replay;
          });

          test(
            'then the live agent can still use the token it was launched with.',
            () {
              expect(answer, isA<List<TeamMemberView>>());
            },
          );
        },
      );
    });

    group('Given a Claude session brought in, its agent running,', () {
      late _World world;
      late String folder;
      late String session;
      late BringInResult first;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('running');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        await world.homes.claudeRuns(session);
        first = await world.agents.bringIn(
          LaunchRequest(
            kind: AgentKind.claude,
            cwd: folder,
            session: session,
            stop: true,
          ),
        );
        await until(() => world.agents.agents.containsKey(first.agent.id));
      });

      group('when it is brought in again,', () {
        late BringInResult again;
        late int chats;
        late int runs;

        setUpAll(() async {
          final chatsBefore = world.agents.chats.length;
          final runsBefore = world.runs;
          again = await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          );
          chats = world.agents.chats.length - chatsBefore;
          runs = world.runs - runsBefore;
        });

        test('then the first came in as brought in.', () {
          expect(first.outcome, BringInOutcome.broughtIn);
        });

        test('then it is already in, the same chat and agent.', () {
          expect(
            (again.outcome, again.agent.id, again.agent.chatId),
            (BringInOutcome.alreadyIn, first.agent.id, first.agent.chatId),
          );
        });

        test('then nothing else is done: no chat, no launch.', () {
          expect((chats, runs), (0, 0));
        });
      });
    });

    group(
      'Given a Claude session whose launch hc took and never answered, its chat ended waiting for its terminal, no process running it,',
      () {
        late _World world;
        late String folder;
        late String session;
        late int chatId;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('stuck');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          chatId = await stuck(world, session, folder);
        });

        group('when it is brought in again,', () {
          late BringInResult again;
          late Map<String, Object?> replay;
          late int chats;
          late Chat? row;

          setUpAll(() async {
            final chatsBefore = world.agents.chats.length;
            again = await world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            );
            replay = world.core.calls
                .lastWhere((call) => call.$1 == 'terminal.run')
                .$2;
            chats = world.agents.chats.length - chatsBefore;
            row = await Chat.db.findById(sessionBuilder.build(), chatId);
          });

          test('then it is replayed, in the same chat.', () {
            expect(
              (again.outcome, again.agent.chatId, chats),
              (BringInOutcome.replayed, chatId, 0),
            );
          });

          test(
            'then hc ran it again with the same labels, argv and folder.',
            () {
              final first = world.firstRun!;

              expect(replay['labels'], first['labels']);
              expect(replay['argv'], first['argv']);
              expect(replay['cwd'], first['cwd']);
            },
          );

          test(
            'then the chat has the new agent, live again, the hold settled.',
            () {
              expect(
                (
                  row?.agentState.hcAddress,
                  row?.agentState.endedAt,
                  row?.agentState.launchUnanswered,
                ),
                (again.agent.id, null, false),
              );
            },
          );

          test(
            'then the new agent has a token of its own, whose hash the row keeps (SPEC §20).',
            () {
              final token = (replay['env'] as Map)['RUDDR_TOKEN'] as String;
              final first = (world.firstRun!['env'] as Map)['RUDDR_TOKEN'];

              expect(
                (token == first, row?.tokenHash),
                (false, tokenHashOf(token)),
              );
            },
          );

          group('and hc runs the first launch after all,', () {
            late String late;
            late List<String> stopped;
            late List<String> lines;
            late AgentColumns? kept;
            late List<int> running;

            setUpAll(() async {
              lines = [];
              final told = world.agents.liveLines.listen((line) {
                if (line.chatId == chatId) lines.add(line.line.text ?? '');
              });
              addTearDown(told.cancel);
              final record = world.normal('terminal.run', world.firstRun!)!;
              late = (record as Map)['address'] as String;
              await until(
                () => world.core.calls.any(
                  (call) =>
                      call.$1 == 'terminal.rm' && call.$2['terminal'] == late,
                ),
              );
              stopped = [
                for (final (method, params) in world.core.calls)
                  if (params['terminal'] == late &&
                      (method == 'terminal.kill' || method == 'terminal.rm'))
                    method,
              ];
              kept = world.agents.rowOf(chatId);
              running = [
                for (final agent in world.agents.agents.values)
                  if (agent.live) agent.chatId,
              ];
            });

            test('then the late one is stopped and removed.', () {
              expect(stopped, ['terminal.kill', 'terminal.rm']);
            });

            test('then the chat keeps its agent, and isn\'t ended.', () {
              expect(
                (kept?.hcAddress, kept?.endedAt),
                (again.agent.id, null),
              );
              expect(running, [chatId]);
            });

            test('then the chat is told.', () {
              expect(lines, [
                'A second agent started on this session and was stopped: '
                    'this chat keeps its own',
              ]);
            });
          });
        });
      },
    );

    group(
      'Given a Claude session whose launch hc took and never answered, its chat still waiting for its terminal,',
      () {
        late _World world;
        late String folder;
        late String session;
        late int chatId;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('waiting');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          await world.homes.claudeRuns(session);
          world.loseFirstRun = true;
          final launching = world.wait.run(
            () => world.answer.run(
              () => _outcome(
                world.agents.bringIn(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: folder,
                    session: session,
                    stop: true,
                  ),
                ),
              ),
            ),
          );
          await until(() => world.firstRun != null);
          world.answer.fire();
          await launching;
          await until(() => world.wait.pending);
          chatId = int.parse(
            (world.firstRun!['labels'] as Map)['ruddr.chat'] as String,
          );
        });

        group(
          'when it is brought in again, the wait running out while hc runs it, the chat\'s end slow to write,',
          () {
            late BringInResult again;
            late Chat? row;
            late AgentColumns? shown;
            late int writesBeforeEnd;

            setUpAll(() async {
              final ended = <Chat>[];
              final changes = world.agents.chatChanges.listen((change) {
                final chat = change.chat;
                if (chat.id == chatId &&
                    world.agents.rowOf(chatId)?.endedAt != null) {
                  ended.add(chat);
                }
              });
              addTearDown(changes.cancel);
              final answering = Completer<void>();
              world.core.onCall = (method, params) => method == 'terminal.run'
                  ? answering.future.then((_) => world.normal(method, params))
                  : world.normal(method, params);
              final bringing = world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              );
              await until(() => world.runs == 2);
              final writing = Completer<void>();
              world.holdNextCall = writing;
              world.wait.fire();
              await until(() => world.heldCall);
              final calls = world.databaseCalls;
              answering.complete();
              final terminal = await hcHolds(
                world.agents.gateway,
                shows: (terminal) => terminal.labels['ruddr.chat'] == '$chatId',
              );
              // Its run answer precedes this round trip. Let its continuations
              // reach the held end, without depending on a wall-clock delay.
              await world.agents.gateway.get(terminal.address);
              await pumpEventQueue();
              writesBeforeEnd = world.databaseCalls - calls;
              writing.complete();
              again = await bringing;
              await until(() => ended.isNotEmpty);
              await pumpEventQueue();
              row = await Chat.db.findById(sessionBuilder.build(), chatId);
              shown = world.agents.rowOf(chatId);
            });

            test('then it is replayed, in the same chat.', () {
              expect(
                (again.outcome, again.agent.chatId),
                (BringInOutcome.replayed, chatId),
              );
            });

            test('then no revival write starts ahead of the held end.', () {
              expect(writesBeforeEnd, 0);
            });

            test('then its row has the new agent, live.', () {
              expect(
                (row?.agentState.hcAddress, row?.agentState.endedAt),
                (again.agent.id, null),
              );
            });

            test('then the server shows it with the new agent, live.', () {
              expect(
                (shown?.hcAddress, shown?.endedAt),
                (again.agent.id, null),
              );
            });
          },
        );
      },
    );

    group('Given a stuck Claude session, no process running it,', () {
      late _World world;
      late String folder;
      late String session;
      late int chatId;
      late String firstToken;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('refused-replay');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        chatId = await stuck(world, session, folder);
        firstToken = (world.firstRun!['env'] as Map)['RUDDR_TOKEN'] as String;
      });

      group('when hc refuses its replay,', () {
        late Object outcome;
        late String? kept;
        late Chat? row;

        setUpAll(() async {
          world.terminals.refuseRun = 'spawn_failed';
          outcome = await _outcome(
            world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            ),
          );
          world.terminals.refuseRun = null;
          kept = world.agents.chat(chatId)?.tokenHash;
          row = await Chat.db.findById(sessionBuilder.build(), chatId);
        });

        test('then the replay is refused.', () {
          expect(outcome, isA<AgentException>());
        });

        test(
          'then the chat keeps its first launch\'s token, which that launch may still call with (SPEC §20).',
          () {
            expect(
              (kept, row?.tokenHash),
              (tokenHashOf(firstToken), tokenHashOf(firstToken)),
            );
          },
        );
      });
    });

    group('Given a stuck Claude session, no process running it,', () {
      late _World world;
      late String folder;
      late String session;
      late int chatId;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('lost-replay');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        chatId = await stuck(world, session, folder);
      });

      group('when hc takes its replay and never answers either,', () {
        late String replayToken;
        late String? kept;
        late Chat? row;

        setUpAll(() async {
          world.loseFirstRun = true;
          world.firstRun = null;
          final replaying = world.wait.run(
            () => world.answer.run(
              () => _outcome(
                world.agents.bringIn(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: folder,
                    session: session,
                  ),
                ),
              ),
            ),
          );
          await until(() => world.firstRun != null);
          world.answer.fire();
          await replaying;
          replayToken =
              (world.firstRun!['env'] as Map)['RUDDR_TOKEN'] as String;
          kept = world.agents.chat(chatId)?.tokenHash;
          row = await Chat.db.findById(sessionBuilder.build(), chatId);
        });

        test(
          'then the chat and its row keep the replay\'s token, which its agent calls with once hc reports it (SPEC §20).',
          () {
            expect(
              (kept, row?.tokenHash),
              (tokenHashOf(replayToken), tokenHashOf(replayToken)),
            );
          },
        );
      });
    });

    group(
      'Given a stuck Claude session whose first launch hc then reports, running,',
      () {
        late _World world;
        late String folder;
        late String session;
        late int chatId;
        late String reported;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('stuck-then-reported');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          chatId = await stuck(world, session, folder);
          reported =
              (world.normal('terminal.run', world.firstRun!)! as Map)['address']
                  as String;
          await until(() => world.agents.rowOf(chatId)?.hcAddress == reported);
        });

        test(
          'when it is brought in again, '
          'then it is already in, with that terminal, and nothing is launched.',
          () async {
            final runsBefore = world.runs;

            final again = await world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            );

            expect(
              (again.outcome, again.agent.id, world.runs - runsBefore),
              (BringInOutcome.alreadyIn, reported, 0),
            );
          },
        );
      },
    );

    group(
      'Given a stuck Claude session that a live process\'s record names, hc showing nothing of it,',
      () {
        late _World world;
        late String folder;
        late String session;
        late OutsideProcess outside;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('stuck-running');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          await stuck(world, session, folder);
          outside = await OutsideProcess.start();
          await world.homes.record(
            outside.pid,
            sessionId: session,
            procStart: outside.procStart,
          );
        });

        group('when it is brought in again with stop,', () {
          late Object again;
          late int runs;

          setUpAll(() async {
            final runsBefore = world.runs;
            again = await _outcome(
              world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                  stop: true,
                ),
              ),
            );
            runs = world.runs - runsBefore;
          });

          test('then it is refused as held, and nothing is launched.', () {
            expect(
              again,
              isA<AgentException>().having(
                (error) => error.kind,
                'kind',
                AgentErrorKind.invalid,
              ),
            );
            expect(runs, 0);
          });

          test('then the process is never signalled.', () {
            expect(outside.running, isTrue);
          });
        });
      },
    );

    group(
      'Given a stuck Codex thread that another process holds, as Codex Desktop\'s daemon holds one it opened, hc showing nothing of it,',
      () {
        late _World world;
        late String folder;
        late String thread;
        late OutsideProcess holder;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('stuck-held');
          thread = newSession();
          await world.homes.codexRollout(thread, cwd: folder);
          await stuck(world, thread, folder, kind: AgentKind.codex);
          holder = await OutsideProcess.start(
            holding: '${world.homes.codex}/thread-writer-locks/$thread.lock',
          );
        });

        group('when it is brought in again,', () {
          late Object again;
          late int runs;

          setUpAll(() async {
            final runsBefore = world.runs;
            again = await _outcome(
              world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: thread,
                ),
              ),
            );
            runs = world.runs - runsBefore;
          });

          test('then it is refused as running: it\'s open elsewhere.', () {
            expect(
              again,
              isA<AgentException>()
                  .having((error) => error.kind, 'kind', AgentErrorKind.running)
                  .having(
                    (error) => error.message,
                    'message',
                    'it\'s open elsewhere: close it there first',
                  ),
            );
          });

          test('then nothing is launched.', () {
            expect(runs, 0);
          });

          test('then the process that holds it runs on.', () {
            expect(holder.running, isTrue);
          });
        });
      },
    );

    group(
      'Given a stuck Claude session whose label a terminal of the app carries, that terminal ended,',
      () {
        late _World world;
        late String folder;
        late String session;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('stuck-labelled');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          await stuck(world, session, folder);
          final other = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder),
          );
          world.terminals.label(other.id, {
            'ruddr.s.$session':
                '{"path":"/scratch/$session.jsonl","source":"resume","at":1}',
          });
          // The label while hc holds the terminal, then its end on its
          // record, which lasts once the terminal goes (L235).
          await hcHolds(
            world.agents.gateway,
            address: other.id,
            shows: (terminal) =>
                terminal.labels.containsKey('ruddr.s.$session'),
          );
          final ended = terminalEnds(world.agents, other.chatId, other.id);
          await world.agents.gateway.kill(other.id);
          await ended();
        });

        test(
          'when it is brought in again, '
          'then it is refused as held, and nothing is launched.',
          () async {
            final runsBefore = world.runs;

            final again = await _outcome(
              world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              ),
            );

            expect(
              again,
              isA<AgentException>().having(
                (error) => error.kind,
                'kind',
                AgentErrorKind.invalid,
              ),
            );
            expect(world.runs - runsBefore, 0);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// A server's agents on a fake core, with scratch homes.
final class _World {
  _World(this.homes, this.core, this.terminals, this.normal);

  final OutsideHomes homes;
  final FakeHcCore core;
  final FakeTerminals terminals;

  /// The fake core's own answer to a call, as hc would give it.
  final Object? Function(String method, Map<String, Object?> params) normal;
  late final AgentService agents;

  /// The launch's wait for hc's answer, and then for its terminal.
  final answer = TimerGate(const Duration(hours: 1));
  final wait = TimerGate(const Duration(hours: 2));

  /// Whether hc takes the next `terminal.run` without answering it, and
  /// what that run asked.
  var loseFirstRun = false;
  Map<String, Object?>? firstRun;

  /// How many times hc was asked to run a terminal.
  int get runs => core.calls.where((call) => call.$1 == 'terminal.run').length;

  /// What holds the server's next database call until it completes, and
  /// whether one was held.
  Completer<void>? holdNextCall;
  var heldCall = false;

  /// How many database calls the server made.
  var databaseCalls = 0;
}

/// What [action] came to: its value, or the error it threw.
Future<Object> _outcome(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
