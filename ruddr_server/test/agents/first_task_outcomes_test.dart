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
import 'support/held_messages.dart';
import 'support/pull_world.dart' show claudeScreen;
import 'support/timer_gate.dart';

/// What becomes of a launch's first task (SPEC §8.3, §21): it goes only
/// into the chat's own agent, and waits on disk as any waiting message
/// does: a refusal sends it back to waiting, and a lost answer is settled.
void main() {
  withServerpod('First task outcomes', (sessionBuilder, endpoints) {
    /// A service on a new fake core, connected.
    Future<({FakeHcCore core, FakeTerminals terminals, AgentService agents})>
    start({
      DateTime Function()? now,
      Duration firstTaskRetry = const Duration(milliseconds: 20),
      Duration settleAfter = const Duration(seconds: 10),
    }) async {
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      final terminals = FakeTerminals(core);
      final agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/scratch/hooks',
        withSession: <T>(action) => action(sessionBuilder.build()),
        firstTaskRetry: firstTaskRetry,
        settleAfter: settleAfter,
        now: now,
      );
      await agents.start();
      addTearDown(agents.close);
      await until(() => agents.gateway.connected);
      return (core: core, terminals: terminals, agents: agents);
    }

    /// Launches Claude in a scratch folder with [task], and waits for it in
    /// the fleet.
    Future<AgentView> launch(AgentService agents, String task) async {
      final folder = await Directory.systemTemp.createTemp('first-task.');
      addTearDown(() => folder.delete(recursive: true));
      final agent = await agents.launch(
        LaunchRequest(kind: AgentKind.claude, cwd: folder.path, task: task),
      );
      await until(() => agents.agents.containsKey(agent.id));
      return agent;
    }

    /// The events of [chatId]'s chat stream, once its resync has come.
    Future<List<ChatEvent>> watch(AgentService agents, int chatId) async {
      final transcripts = TranscriptService(
        gateway: agents.gateway,
        withSession: <T>(action) => action(sessionBuilder.build()),
        chatOf: agents.chat,
        addressOf: agents.addressOf,
      );
      addTearDown(transcripts.close);
      // The chat's one tail, which its stream follows (S520), as `run` has
      // it.
      final list = ChatList(agents: agents, transcripts: transcripts)..start();
      addTearDown(list.close);
      final streams = ChatStreams(agents: agents, transcripts: transcripts);
      final events = <ChatEvent>[];
      final watching = streams.watch(chatId).listen(events.add);
      addTearDown(watching.cancel);
      await until(() => events.isNotEmpty);
      return events;
    }

    List<ChatItem> notices(List<ChatEvent> events) => [
      for (final event in events)
        if (event.kind == ChatEventKind.items)
          for (final item in event.items ?? <ChatItem>[])
            if (item.kind == ChatItemKind.notice) item,
    ];

    /// The terminals and texts hc was asked to type, in order.
    List<(String, String)> typed(FakeHcCore core) => [
      for (final (method, params) in core.calls)
        if (method == 'terminal.send')
          (params['terminal'] as String, params['text'] as String),
    ];

    /// Adds the live terminal [address] to the core, labelled with
    /// [chatId]'s chat as the app's agents are, its status [state] if
    /// given, and reports it.
    void labelled(
      FakeTerminals terminals,
      String address, {
      required int chatId,
      String? state,
    }) {
      final record = terminalRecord(
        address,
        labels: {
          'app': 'ruddr',
          'ruddr.agent': 'claude',
          'ruddr.chat': '$chatId',
        },
        status: state == null ? null : {'state': state},
      );
      terminals.records[address] = record;
      terminals.core.terminals = terminals.records.values.toList();
      terminals.push(address, 'created', record);
    }

    /// What hc was asked to do to [address] to stop it, in order.
    List<String> stops(FakeHcCore core, String address) => [
      for (final (method, params) in core.calls)
        if (params['terminal'] == address &&
            (method == 'terminal.kill' || method == 'terminal.rm'))
          method,
    ];

    /// Whether hc was asked to remove [address].
    bool removed(FakeHcCore core, String address) =>
        stops(core, address).contains('terminal.rm');

    group(
      'Given a watched chat launched with the task "Say hi", whose agent is blocked on a card,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentView agent;
        late List<ChatEvent> events;

        setUpAll(() async {
          final world = await start();
          (core, terminals) = (world.core, world.terminals);
          agent = await launch(world.agents, 'Say hi');
          events = await watch(world.agents, agent.chatId);
          terminals.refuseSend = 'blocked';
        });

        group('when it reports idle and hc refuses the first message,', () {
          late List<ChatItem> lines;
          late List<(String, HeldState)> held;

          setUpAll(() async {
            terminals.status(agent.id, 'idle');
            await until(() => typed(core).isNotEmpty);
            await untilHeld(sessionBuilder, agent.chatId, [
              ('Say hi', HeldState.waiting),
            ]);
            lines = notices(events);
            held = await heldOnDisk(sessionBuilder, agent.chatId);
          });

          test('then the chat is told nothing.', () {
            expect(lines, isEmpty);
          });

          test(
            'then the first message waits on disk for the next readiness.',
            () {
              expect(held, [('Say hi', HeldState.waiting)]);
            },
          );
        });
      },
    );

    group(
      'Given a watched chat launched with the task "Say hi", whose first message hc refused as blocked at its first readiness,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentService agents;
        late AgentView agent;

        setUpAll(() async {
          final world = await start();
          (core, terminals, agents) = (
            world.core,
            world.terminals,
            world.agents,
          );
          agent = await launch(agents, 'Say hi');
          terminals.refuseSend = 'blocked';
          terminals.status(agent.id, 'idle');
          await until(() => typed(core).isNotEmpty);
          await untilHeld(sessionBuilder, agent.chatId, [
            ('Say hi', HeldState.waiting),
          ]);
          terminals.refuseSend = null;
        });

        test(
          'when it reports idle again, '
          'then the first message is typed into it again.',
          () async {
            terminals.status(agent.id, 'idle');
            await until(() => typed(core).length > 1);
            await agents.gateway.get(agent.id);

            expect(typed(core), [(agent.id, 'Say hi'), (agent.id, 'Say hi')]);
          },
        );
      },
    );

    group(
      'Given a watched chat launched with the task "Say hi", whose launch hc says is still starting,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentView agent;
        late List<ChatEvent> events;
        late DateTime clock;
        late TimerGate retry;

        setUpAll(() async {
          clock = DateTime.now();
          retry = TimerGate(const Duration(hours: 1));
          final world = await retry.run(
            () => start(now: () => clock, firstTaskRetry: retry.delay),
          );
          (core, terminals) = (world.core, world.terminals);
          agent = await launch(world.agents, 'Say hi');
          events = await watch(world.agents, agent.chatId);
          terminals.refuseSend = 'unavailable';
        });

        group(
          'when it reports idle and hc still refuses after the attention deadline,',
          () {
            late List<ChatItem> beforeDeadline;
            late List<ChatItem> lines;
            late List<(String, HeldState)> held;

            setUpAll(() async {
              terminals.status(agent.id, 'idle');
              await until(() => retry.pending);
              beforeDeadline = notices(events);
              clock = clock.add(const Duration(seconds: 21));
              retry.fire();
              await until(() => typed(core).length > 1);
              await untilHeld(sessionBuilder, agent.chatId, [
                ('Say hi', HeldState.waiting),
              ]);
              lines = notices(events);
              held = await heldOnDisk(sessionBuilder, agent.chatId);
            });

            test(
              'then the chat is told nothing while hc may still take it.',
              () {
                expect(beforeDeadline, isEmpty);
              },
            );

            test(
              'then the chat is told nothing after the deadline either.',
              () {
                expect(lines, isEmpty);
              },
            );

            test(
              'then the first message waits on disk for the next readiness.',
              () {
                expect(held, [('Say hi', HeldState.waiting)]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a watched chat launched with the task "Say hi", whose agent\'s send hc types and loses the answer to,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentService agents;
        late AgentView agent;
        late List<ChatEvent> events;
        late TimerGate settle;

        setUpAll(() async {
          final clock = DateTime.now();
          settle = TimerGate(const Duration(hours: 1));
          final world = await settle.run(
            () => start(now: () => clock, settleAfter: settle.delay),
          );
          (core, terminals, agents) = (
            world.core,
            world.terminals,
            world.agents,
          );
          agent = await launch(agents, 'Say hi');
          terminals.screens[agent.id] = claudeScreen('');
          events = await watch(agents, agent.chatId);
          final answer = core.onCall;
          core.onCall = (method, params) {
            if (method != 'terminal.send') return answer(method, params);
            core.onCall = answer;
            answer(method, params);
            core.subscribers.single.drop();
            return FakeHcCore.noReply;
          };
        });

        group(
          'when it reports idle, and the settle time passes with no transcript holding it,',
          () {
            late List<ChatItem> lines;
            late List<(String, String)> calls;

            setUpAll(() async {
              terminals.status(agent.id, 'idle');
              await until(
                () =>
                    core.connections >= 2 &&
                    agents.gateway.connected &&
                    settle.pending,
              );
              settle.fire();
              await until(() => typed(core).length > 1);
              await agents.gateway.get(agent.id);
              lines = notices(events);
              calls = typed(core);
            });

            test('then the chat is told nothing.', () {
              expect(lines, isEmpty);
            });

            test('then the first message is typed into it again.', () {
              expect(calls, [(agent.id, 'Say hi'), (agent.id, 'Say hi')]);
            });
          },
        );
      },
    );

    group(
      'Given a watched chat launched with the task "Say hi", whose agent takes it,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentService agents;
        late AgentView agent;
        late List<ChatEvent> events;

        setUpAll(() async {
          final world = await start();
          (core, terminals, agents) = (
            world.core,
            world.terminals,
            world.agents,
          );
          agent = await launch(agents, 'Say hi');
          events = await watch(agents, agent.chatId);
        });

        test(
          'when it reports idle, '
          'then the chat is told nothing.',
          () async {
            terminals.status(agent.id, 'idle');
            await until(() => typed(core).isNotEmpty);
            await agents.gateway.get(agent.id);

            expect(notices(events), isEmpty);
          },
        );
      },
    );

    group(
      'Given Claude launched with the task "Mine only", not yet ready,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentView agent;

        setUpAll(() async {
          final world = await start();
          (core, terminals) = (world.core, world.terminals);
          agent = await launch(world.agents, 'Mine only');
        });

        group('when hc reports a second terminal labelled with its chat, '
            'idle,', () {
          setUpAll(() async {
            labelled(terminals, 't77', chatId: agent.chatId, state: 'idle');
            // Never two agents on one chat (SPEC §8.5): the chat keeps its
            // own, and the second is stopped.
            await until(() => removed(core, 't77'));
          });

          test('then it is stopped.', () {
            expect(stops(core, 't77'), ['terminal.kill', 'terminal.rm']);
          });

          test('then nothing is typed into it.', () {
            expect(typed(core), isEmpty);
          });
        });
      },
    );

    group(
      'Given Claude launched with the task "Mine only", not yet ready, and a second terminal labelled with its chat that reported idle,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentService agents;
        late AgentView agent;

        setUpAll(() async {
          final world = await start();
          (core, terminals, agents) = (
            world.core,
            world.terminals,
            world.agents,
          );
          agent = await launch(agents, 'Mine only');
          labelled(terminals, 't77', chatId: agent.chatId, state: 'idle');
          // The server stops it, a second agent on the chat (SPEC §8.5).
          await until(() => removed(core, 't77'));
        });

        test(
          'when the chat\'s own agent reports idle, '
          'then the task is typed into it, once.',
          () async {
            terminals.status(agent.id, 'idle');
            await until(() => typed(core).isNotEmpty);
            await agents.gateway.get(agent.id);

            expect(typed(core), [(agent.id, 'Mine only')]);
          },
        );
      },
    );

    group(
      'Given a ready agent whose first task "Come back" hc refused as still starting, '
      'and whose retry came while it was labelled to a chat of no server,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentService agents;
        late AgentView agent;

        setUpAll(() async {
          final retry = TimerGate(const Duration(hours: 1));
          final world = await retry.run(
            () => start(firstTaskRetry: retry.delay),
          );
          (core, terminals, agents) = (
            world.core,
            world.terminals,
            world.agents,
          );
          agent = await launch(agents, 'Come back');
          terminals.refuseSend = 'unavailable';
          terminals.status(agent.id, 'idle');
          await until(() => retry.pending);
          terminals.label(agent.id, {'ruddr.chat': '999999'});
          await until(() => !agents.agents.containsKey(agent.id));
          terminals.refuseSend = null;
          retry.fire();
          // The retry resumes before this round trip.
          await Future<void>.delayed(Duration.zero);
          await agents.gateway.get(agent.id);
          core.calls.clear();
        });

        test(
          'when it is labelled back to its chat, '
          'then the task is typed into it, once.',
          () async {
            terminals.label(agent.id, {'ruddr.chat': '${agent.chatId}'});
            await until(() => typed(core).isNotEmpty);
            await agents.gateway.get(agent.id);

            expect(typed(core), [(agent.id, 'Come back')]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
