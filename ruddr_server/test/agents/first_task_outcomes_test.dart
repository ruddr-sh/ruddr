import 'dart:io';

import 'package:command_server/src/agents/agent_service.dart';
import 'package:command_server/src/chats/chat_streams.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/gateway.dart';
import 'package:command_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/timer_gate.dart';

/// What becomes of a launch's first task (SPEC §8.3, §12.3): it goes only
/// into the chat's own agent, and a task that doesn't go in reaches the
/// chat's watchers as a line only the live tail brings.
void main() {
  withServerpod('First task outcomes', (sessionBuilder, endpoints) {
    /// A service on a new fake core, connected.
    Future<({FakeHcCore core, FakeTerminals terminals, AgentService agents})>
    start({
      DateTime Function()? now,
      Duration firstTaskRetry = const Duration(milliseconds: 20),
    }) async {
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      final terminals = FakeTerminals(core);
      final agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/scratch/hooks',
        withSession: <T>(action) => action(sessionBuilder.build()),
        firstTaskRetry: firstTaskRetry,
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
      );
      addTearDown(transcripts.close);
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
          'app': 'command',
          'command.agent': 'claude',
          'command.chat': '$chatId',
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
        late FakeTerminals terminals;
        late AgentService agents;
        late AgentView agent;
        late List<ChatEvent> events;

        setUpAll(() async {
          final world = await start();
          (terminals, agents) = (world.terminals, world.agents);
          agent = await launch(agents, 'Say hi');
          events = await watch(agents, agent.chatId);
          terminals.refuseSend = 'blocked';
        });

        group('when it reports idle,', () {
          late List<ChatItem> lines;

          setUpAll(() async {
            terminals.status(agent.id, 'idle');
            await until(() => notices(events).isNotEmpty);
            await agents.gateway.get(agent.id);
            lines = notices(events);
          });

          test(
            'then the chat is told the first message didn\'t go in, with hc\'s reason.',
            () {
              expect(lines.map((line) => line.text), [
                'Your first message didn\'t go in: refused: blocked',
              ]);
            },
          );

          test('then the line\'s id marks it as only the live tail\'s.', () {
            expect(lines.single.id, startsWith('live:'));
          });
        });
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

        setUpAll(() async {
          clock = DateTime.now();
          final world = await start(now: () => clock);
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

            setUpAll(() async {
              terminals.status(agent.id, 'idle');
              await until(() => typed(core).length >= 2);
              beforeDeadline = notices(events);
              clock = clock.add(const Duration(seconds: 21));
              await until(() => notices(events).isNotEmpty);
              lines = notices(events);
            });

            test(
              'then the chat is told nothing while hc may still take it.',
              () {
                expect(beforeDeadline, isEmpty);
              },
            );

            test(
              'then the chat is told the first message didn\'t go in, with hc\'s reason.',
              () {
                expect(lines.map((line) => line.text), [
                  'Your first message didn\'t go in: refused: unavailable',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a watched chat launched with the task "Say hi", whose agent\'s send hc types and loses the answer to,',
      () {
        late FakeTerminals terminals;
        late AgentView agent;
        late List<ChatEvent> events;

        setUpAll(() async {
          final world = await start();
          terminals = world.terminals;
          agent = await launch(world.agents, 'Say hi');
          events = await watch(world.agents, agent.chatId);
          final core = world.core;
          final answer = core.onCall;
          core.onCall = (method, params) {
            if (method != 'terminal.send') return answer(method, params);
            core.onCall = answer;
            answer(method, params);
            core.subscribers.single.drop();
            return FakeHcCore.noReply;
          };
        });

        test(
          'when it reports idle, '
          'then the chat is told the first message may not have gone in.',
          () async {
            terminals.status(agent.id, 'idle');
            await until(() => notices(events).isNotEmpty);

            expect(notices(events).map((line) => line.text), [
              'Your first message may not have gone in: its answer was lost',
            ]);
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
          terminals.label(agent.id, {'command.chat': '999999'});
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
            terminals.label(agent.id, {'command.chat': '${agent.chatId}'});
            await until(() => typed(core).isNotEmpty);
            await agents.gateway.get(agent.id);

            expect(typed(core), [(agent.id, 'Come back')]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
