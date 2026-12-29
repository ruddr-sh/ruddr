import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/fake_terminals.dart';
import 'support/timer_gate.dart';

/// A launch whose answer hc lost (SPEC §12.3): only hc's refusal removes
/// the chat row; when the answer is lost, the row stays, and the terminal hc
/// reports with its `ruddr.chat` label joins it.
void main() {
  withServerpod('A launch hc may have run', (sessionBuilder, endpoints) {
    /// What [call] threw, or null.
    Future<Object?> failureOf(Future<void> Function() call) async {
      try {
        await call();
      } catch (error) {
        return error;
      }
      return null;
    }

    Future<int> chatCount() => Chat.db.count(sessionBuilder.build());

    Future<Chat?> chatRow(int chatId) =>
        Chat.db.findById(sessionBuilder.build(), chatId);

    /// The newest chat row.
    Future<Chat> newestChat() async => (await Chat.db.find(
      sessionBuilder.build(),
    )).reduce((a, b) => a.id! > b.id! ? a : b);

    /// An agent service on [core], waiting [startLimit] for a start to
    /// tell, and [runTimeout] for hc's answer to a launch, its clock [now]
    /// when given.
    Future<AgentService> serverOn(
      FakeHcCore core, {
      Duration startLimit = const Duration(minutes: 5),
      Duration runTimeout = const Duration(seconds: 60),
      DateTime Function()? now,
    }) async {
      final agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/srv/ruddr/hooks',
        withSession: <T>(action) => action(sessionBuilder.build()),
        startLimit: startLimit,
        runTimeout: runTimeout,
        now: now,
      );
      await agents.start();
      addTearDown(agents.close);
      await until(() => agents.gateway.connected);
      return agents;
    }

    /// A scratch folder to launch in.
    Future<String> folder() async {
      final folder = await Directory.systemTemp.createTemp('work.');
      addTearDown(() => folder.delete(recursive: true));
      return folder.path;
    }

    /// Makes [terminals]' core run the next launch as [address] and record
    /// it, so its next snapshot holds it, then lose the answer and the
    /// `created` event with the connection.
    void runThenDropTheConnection(FakeTerminals terminals, String address) {
      final core = terminals.core;
      final answer = core.onCall;
      core.onCall = (method, params) {
        if (method != 'terminal.run') return answer(method, params);
        core.onCall = answer;
        terminals.records[address] = {
          ...terminalRecord(
            address,
            labels: (params['labels'] as Map).cast<String, String>(),
          ),
          'argv': params['argv'],
          'cwd': params['cwd'],
          'created_ms': DateTime.now().millisecondsSinceEpoch,
        };
        core.terminals = terminals.records.values.toList();
        for (final client in core.subscribers) {
          client.drop();
        }
        return FakeHcCore.noReply;
      };
    }

    group(
      'Given a core that runs a launch\'s terminal and loses its answer and its created event with the connection,',
      () {
        late FakeTerminals terminals;
        late AgentService agents;

        setUpAll(() async {
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          terminals = FakeTerminals(core);
          agents = await serverOn(core);
          runThenDropTheConnection(terminals, 't77');
        });

        group('when Claude is launched,', () {
          late int chatsBefore;
          late Object? failure;
          late Chat chat;
          late AgentView? agent;
          late int chatsAfter;

          setUpAll(() async {
            chatsBefore = await chatCount();
            failure = await failureOf(
              () async => agents.launch(
                LaunchRequest(kind: AgentKind.claude, cwd: await folder()),
              ),
            );
            chat = await newestChat();
            await until(() => agents.agentOf(chat.id!) != null);
            agent = agents.agentOf(chat.id!);
            chat = (await eventually(
              () => chatRow(chat.id!),
              (row) => row?.agentState.hcAddress != null,
            ))!;
            chatsAfter = await chatCount();
          });

          test(
            'then the launch fails as unavailable, saying the chat stays for its agent.',
            () {
              final error = failure as AgentException;

              expect(error.kind, AgentErrorKind.unavailable);
              expect(
                error.message,
                endsWith(
                  '; chat ${chat.id} stays, and its agent joins it once hc '
                  'reports it',
                ),
              );
            },
          );

          test('then one chat row was made, and it stays.', () {
            expect(chatsAfter, chatsBefore + 1);
          });

          test(
            'then the terminal hc reported after reconnecting is the chat\'s agent.',
            () {
              expect((agent?.id, agent?.chatId), ('t77', chat.id));
            },
          );

          test('then the chat row records its address and has not ended.', () {
            expect(
              (chat.agentState.hcAddress, chat.agentState.endedAt),
              ('t77', null),
            );
          });
        });
      },
    );

    group(
      'Given a core that runs a launch\'s terminal and tells it and loses the answer with the connection,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentService agents;

        setUpAll(() async {
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          terminals = FakeTerminals(core);
          agents = await serverOn(core);
          final answer = core.onCall;
          core.onCall = (method, params) {
            final result = answer(method, params);
            return method == 'terminal.run' ? FakeHcCore.noReply : result;
          };
        });

        group('when Claude is launched,', () {
          late AgentView launched;
          late Chat chat;

          setUpAll(() async {
            final pending = agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: await folder()),
            );
            await until(() => agents.agents.isNotEmpty);
            for (final client in core.subscribers) {
              client.drop();
            }
            launched = await pending;
            chat = (await chatRow(launched.chatId))!;
          });

          test(
            'then it returns the chat\'s agent, the terminal hc told of.',
            () {
              expect(
                (launched.id, terminals.records.keys.single),
                ('t1', 't1'),
              );
            },
          );

          test('then the chat row records its address.', () {
            expect(chat.agentState.hcAddress, 't1');
          });
        });
      },
    );

    group(
      'Given a core that leaves a launch unanswered until its deadline,',
      () {
        late FakeHcCore core;
        late TimerGate reply;
        late FakeTerminals terminals;
        late AgentService agents;

        setUpAll(() async {
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          terminals = FakeTerminals(core);
          reply = TimerGate(const Duration(milliseconds: 200));
          agents = await serverOn(core, runTimeout: reply.delay);
          final answer = core.onCall;
          core.onCall = (method, params) => method == 'terminal.run'
              ? FakeHcCore.noReply
              : answer(method, params);
        });

        group(
          'when Claude is launched and hc reports its terminal after the wait,',
          () {
            late Object? failure;
            late Chat chat;
            late AgentView? agent;

            setUpAll(() async {
              final pending = reply.run(
                () => failureOf(
                  () async => agents.launch(
                    LaunchRequest(kind: AgentKind.claude, cwd: await folder()),
                  ),
                ),
              );
              await until(
                () => core.calls.any((call) => call.$1 == 'terminal.run'),
              );
              reply.fire();
              failure = await pending;
              chat = await newestChat();
              final record = terminalRecord(
                't5',
                labels: {
                  'app': 'ruddr',
                  'ruddr.agent': 'claude',
                  'ruddr.chat': '${chat.id}',
                },
              );
              terminals.records['t5'] = record;
              terminals.push('t5', 'created', record);
              await until(() => agents.agentOf(chat.id!) != null);
              agent = agents.agentOf(chat.id!);
              chat = (await eventually(
                () => chatRow(chat.id!),
                (row) => row?.agentState.hcAddress != null,
              ))!;
            });

            test('then the launch failed as unavailable.', () {
              expect(
                (failure as AgentException).kind,
                AgentErrorKind.unavailable,
              );
            });

            test('then the terminal joins the kept chat as its agent.', () {
              expect((agent?.id, chat.agentState.hcAddress), ('t5', 't5'));
            });
          },
        );
      },
    );

    group(
      'Given a core that loses a launch\'s answer and never reports its terminal, and a controlled wait for an agent,',
      () {
        late AgentService agents;
        late TimerGate appearance;

        setUpAll(() async {
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core);
          appearance = TimerGate(const Duration(milliseconds: 300));
          agents = await serverOn(core, startLimit: appearance.delay);
          final answer = core.onCall;
          core.onCall = (method, params) {
            if (method != 'terminal.run') return answer(method, params);
            core.onCall = answer;
            for (final client in core.subscribers) {
              client.drop();
            }
            return FakeHcCore.noReply;
          };
        });

        group('when Claude is launched and the wait passes,', () {
          late Chat during;
          late Chat after;

          setUpAll(() async {
            await appearance.run(
              () => failureOf(
                () async => agents.launch(
                  LaunchRequest(kind: AgentKind.claude, cwd: await folder()),
                ),
              ),
            );
            during = await newestChat();
            appearance.fire();
            await until(() => agents.rowOf(during.id!)?.endedAt != null);
            after = (await eventually(
              () => chatRow(during.id!),
              (row) => row?.agentState.endedAt != null,
            ))!;
          });

          test('then the chat stayed while it waited.', () {
            expect(
              (during.agentState.hcAddress, during.agentState.endedAt),
              (null, null),
            );
          });

          test('then the chat ended, with no agent.', () {
            expect(
              (
                after.agentState.endedAt != null,
                after.agentState.hcAddress,
                agents.agentOf(after.id!),
              ),
              (true, null, null),
            );
          });
        });
      },
    );

    group(
      'Given a chat whose launch lost its answer and ended waiting for its terminal,',
      () {
        late FakeTerminals terminals;
        late AgentService agents;
        late Chat chat;

        setUpAll(() async {
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          terminals = FakeTerminals(core);
          agents = await serverOn(
            core,
            startLimit: const Duration(milliseconds: 100),
          );
          final answer = core.onCall;
          core.onCall = (method, params) {
            if (method != 'terminal.run') return answer(method, params);
            core.onCall = answer;
            for (final client in core.subscribers) {
              client.drop();
            }
            return FakeHcCore.noReply;
          };
          await failureOf(
            () async => agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: await folder()),
            ),
          );
          chat = await newestChat();
          await until(() => agents.rowOf(chat.id!)?.endedAt != null);
          chat = (await eventually(
            () => chatRow(chat.id!),
            (row) => row?.agentState.endedAt != null,
          ))!;
        });

        group('when hc reports its terminal at last,', () {
          late Chat row;
          late AgentView? agent;

          setUpAll(() async {
            final record = terminalRecord(
              't9',
              labels: {
                'app': 'ruddr',
                'ruddr.agent': 'claude',
                'ruddr.chat': '${chat.id}',
              },
            );
            terminals.records['t9'] = record;
            terminals.push('t9', 'created', record);
            await until(() => agents.agentOf(chat.id!) != null);
            agent = agents.agentOf(chat.id!);
            row = (await eventually(
              () => chatRow(chat.id!),
              (row) => row?.agentState.hcAddress != null,
            ))!;
          });

          test('then the terminal is the chat\'s agent.', () {
            expect(agent?.id, 't9');
          });

          test('then the chat is live again, with its address.', () {
            expect(
              (row.agentState.hcAddress, row.agentState.endedAt),
              ('t9', null),
            );
          });
        });
      },
    );

    group(
      'Given a server that stopped after a launch lost its answer, on a core whose snapshot holds the terminal hc ran,',
      () {
        late FakeHcCore core;
        late Chat chat;

        setUpAll(() async {
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          final terminals = FakeTerminals(core);
          final first = await serverOn(core);
          // hc runs it, then goes away with the answer, so this server
          // never hears of the terminal before it stops.
          final answer = core.onCall;
          core.onCall = (method, params) {
            if (method != 'terminal.run') return answer(method, params);
            core.onCall = answer;
            terminals.records['t77'] = {
              ...terminalRecord(
                't77',
                labels: (params['labels'] as Map).cast<String, String>(),
              ),
              'created_ms': DateTime.now().millisecondsSinceEpoch,
            };
            core.terminals = terminals.records.values.toList();
            unawaited(core.down());
            return FakeHcCore.noReply;
          };
          await failureOf(
            () async => first.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: await folder()),
            ),
          );
          await first.close();
          await core.listen();
          chat = await newestChat();
        });

        group('when another server starts on that core,', () {
          late AgentService second;
          late Chat row;

          setUpAll(() async {
            second = await serverOn(core);
            await until(() => second.agentOf(chat.id!) != null);
            row = (await eventually(
              () => chatRow(chat.id!),
              (row) => row?.agentState.hcAddress != null,
            ))!;
          });

          test('then the terminal joins the chat as its agent.', () {
            expect(second.agentOf(chat.id!)?.id, 't77');
          });

          test('then the chat row records its address.', () {
            expect(
              (row.agentState.hcAddress, row.agentState.endedAt),
              ('t77', null),
            );
          });
        });
      },
    );

    group(
      'Given a server that stopped after a launch lost its answer, on a core that never ran it,',
      () {
        late FakeHcCore core;
        late Chat chat;

        setUpAll(() async {
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core);
          final first = await serverOn(core);
          final answer = core.onCall;
          core.onCall = (method, params) {
            if (method != 'terminal.run') return answer(method, params);
            core.onCall = answer;
            for (final client in core.subscribers) {
              client.drop();
            }
            return FakeHcCore.noReply;
          };
          await failureOf(
            () async => first.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: await folder()),
            ),
          );
          await first.close();
          chat = await newestChat();
        });

        test(
          'when another server starts on that core 5 minutes later, '
          'then the chat ends, with no agent.',
          () async {
            final second = await serverOn(
              core,
              now: () => DateTime.now().add(const Duration(minutes: 5)),
            );
            final row = await eventually(
              () => chatRow(chat.id!),
              (row) => row?.agentState.endedAt != null,
            );

            expect(
              (
                row?.agentState.endedAt != null,
                row?.agentState.hcAddress,
                second.agentOf(chat.id!),
              ),
              (true, null, null),
            );
          },
        );
      },
    );

    group(
      'Given a core that refuses the launch with an unfamiliar error kind,',
      () {
        late AgentService agents;

        setUpAll(() async {
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          agents = await serverOn(core);
          core.onCall = (method, params) => throw FakeHcError(
            'new_launch_refusal',
            'the launch was refused before spawning',
          );
        });

        group('when Claude is launched,', () {
          late Object? failure;
          late int before;
          late int after;

          setUpAll(() async {
            before = await chatCount();
            failure = await failureOf(
              () async => agents.launch(
                LaunchRequest(kind: AgentKind.claude, cwd: await folder()),
              ),
            );
            after = await chatCount();
          });

          test('then the refusal is reported without retaining a chat.', () {
            expect((failure as AgentException).kind, AgentErrorKind.failed);
            expect(
              (failure as AgentException).message,
              'the launch was refused before spawning',
            );
            expect(after, before);
          });
        });
      },
    );

    group(
      'Given a core that answers a launch with an unreadable success record,',
      () {
        late AgentService agents;
        late FakeTerminals terminals;

        setUpAll(() async {
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          terminals = FakeTerminals(core);
          agents = await serverOn(core);
          core.onCall = (method, params) => {'state': 'live'};
        });

        group(
          'when the launch fails to decode and hc later reports its terminal,',
          () {
            late Object? failure;
            late Chat saved;
            late AgentView? agent;
            late int before;
            late int after;

            setUpAll(() async {
              before = await chatCount();
              failure = await failureOf(
                () async => agents.launch(
                  LaunchRequest(kind: AgentKind.claude, cwd: await folder()),
                ),
              );
              saved = await newestChat();
              final record = terminalRecord(
                't42',
                labels: {
                  'app': 'ruddr',
                  'ruddr.agent': 'claude',
                  'ruddr.chat': '${saved.id}',
                },
              );
              terminals.records['t42'] = record;
              terminals.push('t42', 'created', record);
              await until(() => agents.agentOf(saved.id!) != null);
              agent = agents.agentOf(saved.id!);
              saved = (await eventually(
                () => chatRow(saved.id!),
                (row) => row?.agentState.hcAddress != null,
              ))!;
              after = await chatCount();
            });

            test(
              'then an unreadable success is not treated as hc refusing to run.',
              () {
                expect((failure as AgentException).kind, AgentErrorKind.failed);
                expect(after, before + 1);
              },
            );

            test(
              'then the reported terminal joins the retained live chat.',
              () {
                expect((agent?.chatId, agent?.id), (saved.id, 't42'));
                expect(
                  (saved.agentState.hcAddress, saved.agentState.endedAt),
                  ('t42', null),
                );
              },
            );
          },
        );
      },
    );

    group('Given a server whose core is gone,', () {
      late AgentService agents;

      setUpAll(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        FakeTerminals(core);
        agents = await serverOn(core);
        await core.down();
        await until(() => !agents.gateway.connected);
      });

      test(
        'when Claude is launched, '
        'then it fails as unavailable and leaves no chat row, since hc never got it.',
        () async {
          final before = await chatCount();
          final failure = await failureOf(
            () async => agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: await folder()),
            ),
          );

          expect((failure as AgentException).kind, AgentErrorKind.unavailable);
          expect(await chatCount(), before);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// [read]'s value once it passes [done], checking every 20 ms for up to
/// [hangAfter].
Future<T> eventually<T>(
  Future<T> Function() read,
  bool Function(T value) done,
) async {
  final deadline = DateTime.now().add(hangAfter);
  var value = await read();
  while (!done(value) && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    value = await read();
  }
  return value;
}
