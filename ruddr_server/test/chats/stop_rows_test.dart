import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;

/// A chat's stop, read from its agent's machine (S213; shell.md, *At work
/// is the agent's own turn*): its row says why its agent stopped as its
/// machine has it, never guessed from hc's word, and only the machine's
/// stops need you: an exit its program made itself other than code 0, and
/// a block no Allow? answers, until it goes on. Any other end reads exited,
/// needing nothing; a command left running in the background is no stop.
/// A restart keeps each.
void main() {
  withServerpod('A chat\'s stop', (sessionBuilder, _) {
    /// Chat [chatId]'s stop on its row in [world] now, and the item of the
    /// stop that needs you, if any (ChatList.stopNeedingYou).
    List<Object?> stopOf(ChatWorld world, int chatId) {
      final row = world.list.rowOf(chatId)!;
      return [row.stopped, world.list.stopNeedingYou(row)?.item];
    }

    /// Waits until [agent]'s row in [world] says a stop.
    Future<void> untilStopped(ChatWorld world, AgentView agent) =>
        until(() => world.list.rowOf(agent.chatId)?.stopped != null);

    /// Waits until the transcript's turn has ended and hc still reports shells.
    Future<void> untilRestingWithShells(ChatWorld world, int chatId) =>
        until(() {
          final record = world.agents.recordOf(chatId);
          final live = record?.liveTerminal;
          return live != null &&
              live.shells &&
              live.endedAt != null &&
              !record!.atWork;
        });

    /// Reports [agent]'s [state], with its [kind] and [msg], as hc does,
    /// and waits until its record took it.
    Future<void> report(
      ChatWorld world,
      AgentView agent,
      String state, {
      String? kind,
      String? msg,
    }) async {
      world.terminals.status(agent.id, state, kind: kind, msg: msg);
      await until(
        () =>
            world.agents
                .recordOf(agent.chatId)
                ?.terminalAt(agent.id)
                ?.status
                .name ==
            state,
      );
    }

    group('Given a working Claude chat,', () {
      late ChatWorld world;
      late AgentView agent;

      setUp(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        await report(world, agent, 'working');
      });

      tearDown(() => world.close());

      test(
        'when its program exits on its own with code 1, '
        'then its row reads that its program exited, a stop that needs you.',
        () async {
          world.terminals.exit(agent.id, exitCode: 1);
          await untilStopped(world, agent);

          expect(stopOf(world, agent.chatId), [
            AgentStop.exited,
            'exited:${agent.id}',
          ]);
        },
      );

      test(
        'when its program exits on its own with code 0, '
        'then its row reads exited, needing nothing.',
        () async {
          world.terminals.exit(agent.id, exitCode: 0);
          await untilStopped(world, agent);

          expect(stopOf(world, agent.chatId), [AgentStop.exited, null]);
        },
      );

      test(
        'when hc kills its program, '
        'then its row reads exited, needing nothing: someone ended it.',
        () async {
          await world.agents.gateway.kill(agent.id);
          await untilStopped(world, agent);

          expect(stopOf(world, agent.chatId), [AgentStop.exited, null]);
        },
      );

      test(
        'when it blocks on its own question, its screen showing no usage limit\'s question, '
        'then its row reads its own dialog, a stop that needs you.',
        () async {
          await report(world, agent, 'blocked', kind: 'question');
          await world.blockLooked(agent);

          expect(stopOf(world, agent.chatId), [
            AgentStop.ownDialog,
            startsWith('blocked:${agent.id}:'),
          ]);
        },
      );

      test(
        'when its turn ends with a command running in the background, hc saying "1 shell still running", '
        'then its row reads no stop, and nothing needs you.',
        () async {
          final ended = DateTime.now().toUtc();
          await world.recordFor(agent, [
            claudeReply('r1', 'Started the tests.', ended, tokens: 9000),
            claudeTurnEnd('e1', ended),
          ], session: 'background-tests');
          await report(world, agent, 'working', msg: '1 shell still running');
          await untilRestingWithShells(world, agent.chatId);

          expect(stopOf(world, agent.chatId), [null, null]);
        },
      );
    });

    group(
      'Given a working Claude chat that you pause, its pause waiting for its turn to end,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          await report(world, agent, 'working');
          await world.agents.ask(agent.chatId, const m.Pause());
        });

        tearDown(() => world.close());

        test(
          'when its program exits on its own with code 3, '
          'then its row reads that its program exited, a stop that needs you: no pause asked it.',
          () async {
            world.terminals.exit(agent.id, exitCode: 3);
            await untilStopped(world, agent);

            expect(stopOf(world, agent.chatId), [
              AgentStop.exited,
              'exited:${agent.id}',
            ]);
          },
        );
      },
    );

    group('Given a Claude chat blocked on its own question,', () {
      late ChatWorld world;
      late AgentView agent;

      setUp(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        await report(world, agent, 'blocked', kind: 'question');
      });

      tearDown(() => world.close());

      test(
        'when it goes on working, '
        'then its row reads no stop, and nothing needs you.',
        () async {
          await report(world, agent, 'working');

          expect(stopOf(world, agent.chatId), [null, null]);
        },
      );
    });

    group('Given a working Claude chat, and the server stopped,', () {
      late int chatId;
      late String address;
      late Map<String, Object?> terminal;

      setUp(() async {
        final before = await ChatWorld.start(sessionBuilder);
        final agent = await before.launch();
        await report(before, agent, 'working');
        chatId = agent.chatId;
        address = agent.id;
        terminal = Map.of(before.terminals.records[agent.id]!);
        await before.close();
      });

      test(
        'when its program exits on its own with code 1 while the server is down, and the server starts again, '
        'then its row reads that its program exited, a stop that needs you.',
        () async {
          terminal
            ..['state'] = 'finished'
            ..['reason'] = 'exited'
            ..['exit_code'] = 1
            ..['finished_ms'] = DateTime.now().millisecondsSinceEpoch;
          final world = await ChatWorld.start(
            sessionBuilder,
            hcTerminals: [terminal],
          );
          addTearDown(world.close);
          await until(() => world.list.rowOf(chatId)?.stopped != null);

          expect(stopOf(world, chatId), [AgentStop.exited, 'exited:$address']);
        },
      );

      test(
        'when its program exits on its own with code 0 while the server is down, and the server starts again, '
        'then its row reads exited, needing nothing.',
        () async {
          terminal
            ..['state'] = 'finished'
            ..['reason'] = 'exited'
            ..['exit_code'] = 0
            ..['finished_ms'] = DateTime.now().millisecondsSinceEpoch;
          final world = await ChatWorld.start(
            sessionBuilder,
            hcTerminals: [terminal],
          );
          addTearDown(world.close);
          await until(() => world.list.rowOf(chatId)?.stopped != null);

          expect(stopOf(world, chatId), [AgentStop.exited, null]);
        },
      );
    });

    group(
      'Given a Claude chat whose program exited on its own with code 1, and the server stopped,',
      () {
        late int chatId;
        late String address;
        late Map<String, Object?> terminal;

        setUp(() async {
          final before = await ChatWorld.start(sessionBuilder);
          final agent = await before.launch();
          await report(before, agent, 'working');
          before.terminals.exit(agent.id, exitCode: 1);
          await untilStopped(before, agent);
          chatId = agent.chatId;
          address = agent.id;
          terminal = Map.of(before.terminals.records[agent.id]!);
          await before.close();
        });

        test(
          'when the server starts again, hc keeping its finished terminal, '
          'then its row reads that its program exited, the same stop needing you.',
          () async {
            final world = await ChatWorld.start(
              sessionBuilder,
              hcTerminals: [terminal],
            );
            addTearDown(world.close);
            await until(() => world.list.rowOf(chatId)?.stopped != null);

            expect(stopOf(world, chatId), [
              AgentStop.exited,
              'exited:$address',
            ]);
          },
        );

        test(
          'when the server starts again, hc listing its terminal no more, '
          'then its row still reads that its program exited, the same stop needing you.',
          () async {
            final world = await ChatWorld.start(sessionBuilder);
            addTearDown(world.close);
            await until(() => world.list.rowOf(chatId)?.stopped != null);

            expect(stopOf(world, chatId), [
              AgentStop.exited,
              'exited:$address',
            ]);
          },
        );
      },
    );

    group(
      'Given a Claude chat whose program exited on its own with code 1, recorded by a server before S213 with no word of whose end it was, and the server stopped,',
      () {
        late int chatId;
        late String address;
        late Map<String, Object?> terminal;

        setUp(() async {
          final before = await ChatWorld.start(sessionBuilder);
          final agent = await before.launch();
          await report(before, agent, 'working');
          before.terminals.exit(agent.id, exitCode: 1);
          await untilStopped(before, agent);
          chatId = agent.chatId;
          address = agent.id;
          terminal = Map.of(before.terminals.records[agent.id]!);
          await before.close();
          // Its record as a server before S213 kept it.
          final session = sessionBuilder.build();
          final chat = (await Chat.db.findById(session, chatId))!;
          final record = jsonDecode(chat.agentRecord!) as Map<String, Object?>;
          for (final terminal in record['terminals']! as List) {
            (terminal as Map).remove('ownEnd');
          }
          await Chat.db.updateRow(
            session,
            chat.copyWith(agentRecord: jsonEncode(record)),
            columns: (t) => [t.agentRecord],
          );
        });

        test(
          'when the server starts again, hc keeping its finished terminal, '
          'then its row reads that its program exited, a stop that needs you, as before.',
          () async {
            final world = await ChatWorld.start(
              sessionBuilder,
              hcTerminals: [terminal],
            );
            addTearDown(world.close);
            await until(
              () =>
                  world.list.stopNeedingYou(world.list.rowOf(chatId)!) != null,
            );

            expect(stopOf(world, chatId), [
              AgentStop.exited,
              'exited:$address',
            ]);
          },
        );
      },
    );

    group(
      'Given a Claude chat blocked on its own question, its screen showing no usage limit\'s question, and the server stopped,',
      () {
        late int chatId;
        late String address;
        late List<Object?> beforeStop;
        late Map<String, Object?> terminal;

        setUp(() async {
          final before = await ChatWorld.start(sessionBuilder);
          final agent = await before.launch();
          await report(before, agent, 'blocked', kind: 'question');
          await before.blockLooked(agent);
          chatId = agent.chatId;
          address = agent.id;
          beforeStop = stopOf(before, chatId);
          terminal = Map.of(before.terminals.records[agent.id]!);
          await before.close();
        });

        test(
          'when the server starts again, hc saying it is still blocked on it, '
          'then its row reads its own dialog, the same stop needing you.',
          () async {
            final world = await ChatWorld.start(
              sessionBuilder,
              hcTerminals: [terminal],
            );
            addTearDown(world.close);
            await until(() => world.list.rowOf(chatId)?.stopped != null);

            expect(beforeStop, [
              AgentStop.ownDialog,
              startsWith('blocked:$address:'),
            ]);
            expect(stopOf(world, chatId), beforeStop);
          },
        );
      },
    );

    group(
      'Given a Claude chat resting with a command running in the background, and the server stopped,',
      () {
        late int chatId;
        late Map<String, Object?> terminal;

        setUp(() async {
          final before = await ChatWorld.start(sessionBuilder);
          final agent = await before.launch();
          final ended = DateTime.now().toUtc();
          await before.recordFor(agent, [
            claudeReply('r1', 'Started the tests.', ended, tokens: 9000),
            claudeTurnEnd('e1', ended),
          ], session: 'background-restart');
          await report(before, agent, 'working', msg: '1 shell still running');
          chatId = agent.chatId;
          await untilRestingWithShells(before, chatId);
          terminal = Map.of(before.terminals.records[agent.id]!);
          await before.close();
        });

        test(
          'when the server starts again, the command still running, '
          'then its row reads no stop, and nothing needs you.',
          () async {
            final world = await ChatWorld.start(
              sessionBuilder,
              hcTerminals: [terminal],
            );
            addTearDown(world.close);
            await untilRestingWithShells(world, chatId);
            await until(
              () =>
                  world.list.rowOf(chatId)?.latestMessage ==
                  'Started the tests.',
            );

            expect(stopOf(world, chatId), [null, null]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
