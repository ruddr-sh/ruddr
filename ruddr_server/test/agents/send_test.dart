import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/fleet_shows.dart' show statusShown;
import 'support/timer_gate.dart';

/// Send just sends (SPEC §9.6, the owner, 2026-11-07): the server keeps no
/// queue for a live agent, and types a launch's first task once the agent
/// is ready (§8.3).
void main() {
  withServerpod('Sends', (sessionBuilder, endpoints) {
    late FakeHcCore core;
    late FakeTerminals terminals;
    late AgentService agents;

    setUp(() async {
      core = await FakeHcCore.start();
      addTearDown(core.stop);
      terminals = FakeTerminals(core);
      agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/srv/ruddr/hooks',
        withSession: <T>(action) => action(sessionBuilder.build()),
        firstTaskRetry: const Duration(milliseconds: 50),
      );
      await agents.start();
      addTearDown(agents.close);
      await until(() => agents.gateway.connected);
    });

    /// What [call] threw, or null.
    Future<Object?> failureOf(Future<void> Function() call) async {
      try {
        await call();
      } catch (error) {
        return error;
      }
      return null;
    }

    /// The texts hc was asked to type, in order.
    List<String> typed() => [
      for (final (method, params) in core.calls)
        if (method == 'terminal.send') params['text'] as String,
    ];

    /// Launches [kind] in a scratch folder with [task], and waits for it in
    /// the fleet.
    Future<AgentView> launch({
      AgentKind kind = AgentKind.claude,
      String? task,
    }) async {
      final folder = await Directory.systemTemp.createTemp('work.');
      addTearDown(() => folder.delete(recursive: true));
      final agent = await agents.launch(
        LaunchRequest(kind: kind, cwd: folder.path, task: task),
      );
      await until(() => agents.agents.containsKey(agent.id));
      return agent;
    }

    group(
      'Given a watched chat whose agent has yet to give its first word, hc taking all it\'s asked to type,',
      () {
        late AgentView agent;
        late List<ChatEvent> events;

        setUp(() async {
          agent = await launch();
          final transcripts = TranscriptService(
            gateway: agents.gateway,
            withSession: <T>(action) => action(sessionBuilder.build()),
            chatOf: agents.chat,
            addressOf: agents.addressOf,
          );
          final streams = ChatStreams(agents: agents, transcripts: transcripts);
          addTearDown(transcripts.close);
          // The chat's one tail, which its stream follows (S520), as `run`
          // has it.
          final list = ChatList(agents: agents, transcripts: transcripts)
            ..start();
          addTearDown(list.close);
          events = [];
          final watch = streams.watch(agent.chatId).listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty, what: 'the chat watched');
        });

        group('when a message is sent,', () {
          late Object? outcome;

          setUp(() async {
            outcome = await agents
                .sendToChat(agent.chatId, 'First')
                .then<Object?>((waits) => waits, onError: (Object e) => e);
            // Its line, held, as the chat's stream tells it (S253).
            await until(
              () => events.any(
                (event) =>
                    event.kind == ChatEventKind.items &&
                    (event.items ?? const <ChatItem>[]).any(
                      (item) => item.held == true,
                    ),
              ),
              what: 'its line, held',
            );
          });

          test('then it waits in the server for the agent\'s readiness.', () {
            expect(outcome, isTrue);
          });

          test('then hc was asked to type nothing.', () {
            expect(typed(), isEmpty);
          });

          test('then the chat shows it waiting in the server.', () {
            expect(
              [
                for (final event in events)
                  if (event.kind == ChatEventKind.items)
                    for (final item in event.items ?? <ChatItem>[])
                      (item.text, item.held),
              ],
              [('First', true)],
            );
          });
        });
      },
    );

    group('Given a working agent whose first send hc doesn\'t answer yet,', () {
      late AgentView agent;
      late TimerGate hold;

      setUp(() async {
        agent = await launch();
        terminals.status(agent.id, 'working');
        await until(
          () => agents.agents[agent.id]?.status?.state == AgentState.working,
        );
        final answer = core.onCall;
        var held = false;
        core.onCall = (method, params) {
          if (method == 'terminal.send' && !held) {
            held = true;
            return FakeHcCore.noReply;
          }
          return answer(method, params);
        };
        // Its wait for hc's answer, which holds the second.
        hold = TimerGate(HcGateway.sendTimeout);
        unawaited(
          hold.run(
            () => failureOf(() => agents.sendToChat(agent.chatId, 'First')),
          ),
        );
        await until(() => typed().isNotEmpty);
      });

      test(
        'when a second message is sent, '
        'then hc types it only once the first\'s hold ends, the first never answered.',
        () async {
          final second = agents.sendToChat(agent.chatId, 'Second');
          await until(
            () => agents.unansweredIn(agent.id) == 2,
            what: 'the second behind the first',
          );
          final held = typed();
          hold.fire();
          await second.timeout(hangAfter);

          expect(
            [held, typed()],
            [
              ['First'],
              ['First', 'Second'],
            ],
          );
        },
      );
    });

    group(
      'Given a live agent whose next send hc types and loses the answer to,',
      () {
        late AgentView agent;

        setUp(() async {
          agent = await launch();
          await statusShown(agents, terminals, agent.id, 'idle');
          final answer = core.onCall;
          var lost = false;
          core.onCall = (method, params) {
            if (method == 'terminal.send' && !lost) {
              lost = true;
              answer(method, params);
              core.subscribers.single.drop();
              return FakeHcCore.noReply;
            }
            return answer(method, params);
          };
        });

        group('when a message is sent and the server reconnects,', () {
          late Object? failure;

          setUp(() async {
            failure = await failureOf(
              () => agents.sendToChat(agent.chatId, 'Run once'),
            );
            await until(
              () => core.connections >= 2 && agents.gateway.connected,
            );
            await Future<void>.delayed(const Duration(milliseconds: 250));
          });

          test('then the send fails as unavailable.', () {
            expect(
              (failure as AgentException).kind,
              AgentErrorKind.unavailable,
            );
          });

          test('then hc is never asked to type it again.', () {
            expect(typed(), ['Run once']);
          });
        });
      },
    );

    group('Given an agent blocked on a card,', () {
      late AgentView agent;

      setUp(() async {
        agent = await launch();
        await statusShown(agents, terminals, agent.id, 'idle');
        terminals.refuseSend = 'blocked';
      });

      test(
        'when you send it a message, '
        'then it waits for your answer.',
        () async {
          final waits = await agents.sendToChat(agent.chatId, 'Go on');

          expect(waits, isTrue);
        },
      );

      test(
        'when another agent sends it a message, '
        'then the send fails as blocked.',
        () async {
          final failure = await failureOf(
            () => agents.sendToChat(agent.chatId, 'Go on', caller: 't9'),
          );

          expect((failure as AgentException).kind, AgentErrorKind.blocked);
        },
      );
    });

    group('Given an agent whose terminal has finished,', () {
      late AgentView agent;

      setUp(() async {
        agent = await launch();
        final ended = terminalEnds(agents, agent.chatId, agent.id);
        terminals.records[agent.id]!['state'] = 'finished';
        terminals.push(agent.id, 'finished', {
          'exit_code': 0,
          'finished_ms': DateTime.now().millisecondsSinceEpoch,
        });
        await ended();
        terminals.refuseSend = 'finished';
      });

      test(
        'when a message is sent, '
        'then the send fails as stopped.',
        () async {
          final failure = await failureOf(
            () => agents.sendToChat(agent.chatId, 'Go on'),
          );

          expect((failure as AgentException).kind, AgentErrorKind.stopped);
        },
      );
    });

    group('Given Claude launched with the task "Say hi", not yet ready,', () {
      late AgentView agent;

      setUp(() async {
        agent = await launch(task: 'Say hi');
      });

      test(
        'when a moment passes with no status, '
        'then nothing is typed.',
        () async {
          await Future<void>.delayed(const Duration(milliseconds: 200));

          expect(typed(), isEmpty);
        },
      );

      group('when it reports idle, its first status,', () {
        setUp(() async {
          terminals.status(agent.id, 'idle');
          await until(() => typed().isNotEmpty);
          terminals.status(agent.id, 'working');
          terminals.status(agent.id, 'idle');
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });

        test('then hc is asked to type the task, once.', () {
          expect(typed(), ['Say hi']);
        });
      });

      group(
        'when it reports idle while hc says the launch is still starting, twice,',
        () {
          setUp(() async {
            final answer = core.onCall;
            var refusals = 0;
            core.onCall = (method, params) {
              if (method == 'terminal.send' && refusals < 2) {
                refusals++;
                throw FakeHcError('unavailable', 'still starting');
              }
              return answer(method, params);
            };
            terminals.status(agent.id, 'idle');
            await until(() => typed().length == 3);
            await Future<void>.delayed(const Duration(milliseconds: 200));
          });

          test('then hc is asked again until it takes the task.', () {
            expect(typed(), ['Say hi', 'Say hi', 'Say hi']);
          });
        },
      );

      group('when it reports idle while it is blocked on a card,', () {
        setUp(() async {
          terminals.refuseSend = 'blocked';
          terminals.status(agent.id, 'idle');
          await until(() => typed().isNotEmpty);
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });

        test('then hc is asked once, and not again.', () {
          expect(typed(), ['Say hi']);
        });
      });

      test(
        'when its terminal finishes before it is ready, '
        'then the task is never typed.',
        () async {
          final ended = terminalEnds(agents, agent.chatId, agent.id);
          terminals.records[agent.id]!['state'] = 'finished';
          terminals.push(agent.id, 'finished', {
            'exit_code': 1,
            'finished_ms': DateTime.now().millisecondsSinceEpoch,
          });
          await ended();
          terminals.status(agent.id, 'idle');
          await Future<void>.delayed(const Duration(milliseconds: 200));

          expect(typed(), isEmpty);
        },
      );
    });

    group('Given Codex launched with a task, running its startup turn,', () {
      late AgentView agent;

      setUp(() async {
        agent = await launch(kind: AgentKind.codex, task: 'Look around');
        terminals.status(agent.id, 'working');
        await until(
          () => agents.agents[agent.id]?.status?.state == AgentState.working,
        );
      });

      test(
        'when the startup turn ends at idle, '
        'then hc is asked to type the task only then.',
        () async {
          final before = typed();
          terminals.status(agent.id, 'idle');
          await until(() => typed().isNotEmpty);

          expect(before, isEmpty);
          expect(typed(), ['Look around']);
        },
      );
    });

    group(
      'Given a launch with a task whose answer hc lost with the connection after running it,',
      () {
        late String address;

        setUp(() async {
          address = 't1';
          final normal = core.onCall;
          core.onCall = (method, params) {
            final result = normal(method, params);
            return method == 'terminal.run' ? FakeHcCore.noReply : result;
          };
          final folder = await Directory.systemTemp.createTemp('work.');
          addTearDown(() => folder.delete(recursive: true));
          final launching = agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder.path,
              task: 'Say hi',
            ),
          );
          await until(() => agents.agents.containsKey(address));
          core.subscribers.single.drop();
          await launching;
          await until(() => core.connections >= 2 && agents.gateway.connected);
        });

        test(
          'when the agent that joined its chat reports idle, '
          'then hc is asked to type the task.',
          () async {
            terminals.status(address, 'idle');
            await until(() => typed().isNotEmpty);

            expect(typed(), ['Say hi']);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
