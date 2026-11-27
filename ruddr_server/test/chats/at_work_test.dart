import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show typedNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTaskNotice, claudeTurnEnd;

/// At work (S211; chat-list/p2 A; the ruling on round 3): a chat's row is
/// at work while its turn is open as its transcript reads it, from a line
/// that starts one (your message, a mail, the server's watch line, a
/// background job's notice) to its own end, live and after a restart
/// alike; shells, running or not, never decide it.
void main() {
  withServerpod('A chat at work', (sessionBuilder, _) {
    /// Chat [chatId]'s row in [world] now.
    ChatListRow rowOf(ChatWorld world, int chatId) => world.list.rowOf(chatId)!;

    /// Waits until chat [chatId]'s record in [world] has read a line that
    /// starts a turn at [at] or after.
    Future<void> untilBegun(ChatWorld world, int chatId, DateTime at) => until(
      () =>
          !(world.agents
                  .recordOf(chatId)
                  ?.liveTerminal
                  ?.begunAt
                  ?.isBefore(
                    at,
                  ) ??
              true),
    );

    group('Given a resting Claude chat with its transcript,', () {
      late ChatWorld world;
      late AgentView agent;
      late File transcript;
      late DateTime at;

      setUp(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        transcript = File(
          await world.recordFor(agent, [], session: 'at-work'),
        );
        world.terminals.status(agent.id, 'idle');
        await until(
          () =>
              world.agents.recordOf(agent.chatId)?.liveTerminal?.status ==
              AgentState.idle,
        );
        at = DateTime.now().toUtc();
      });

      tearDown(() => world.close());

      test(
        'when its transcript reads your prompt "Check the parser.", hc saying it works, '
        'then its row reads at work.',
        () async {
          world.terminals.status(agent.id, 'working');
          await transcript.writeAsString(
            '${claudePrompt('u1', 'Check the parser.', at)}\n',
          );
          await untilBegun(world, agent.chatId, at);

          expect(rowOf(world, agent.chatId).atWork, true);
        },
      );

      test(
        'when its transcript reads your prompt "Check the parser.", its reply and its turn\'s end, hc still saying it works, '
        'then its row reads at rest: its end is read from its transcript.',
        () async {
          world.terminals.status(agent.id, 'working');
          final end = at.add(const Duration(seconds: 2));
          await transcript.writeAsString(
            '${claudePrompt('u1', 'Check the parser.', at)}\n'
            '${claudeReply('r1', 'The parser is fine.', at.add(const Duration(seconds: 1)), tokens: 3000)}\n'
            '${claudeTurnEnd('e1', end)}\n',
          );
          await until(
            () =>
                world.agents.recordOf(agent.chatId)?.liveTerminal?.endedAt !=
                null,
          );

          expect(
            (
              rowOf(world, agent.chatId).status?.state,
              rowOf(world, agent.chatId).atWork,
            ),
            (AgentState.working, false),
          );
        },
      );

      test(
        'when its transcript reads the server\'s watch line "unit S1 is yours", '
        'then its row reads at work: a note the server types starts its turn.',
        () async {
          await transcript.writeAsString(
            '${claudePrompt('w1', typedNote(['unit S1 is yours']), at)}\n',
          );
          await untilBegun(world, agent.chatId, at);

          expect(rowOf(world, agent.chatId).atWork, true);
        },
      );

      test(
        'when its transcript reads another agent\'s mail "Review the parser", '
        'then its row reads at work.',
        () async {
          await transcript.writeAsString(
            '${claudePrompt('m1', '<hc from="t9 reviewer">Review the parser</hc>', at)}\n',
          );
          await untilBegun(world, agent.chatId, at);

          expect(rowOf(world, agent.chatId).atWork, true);
        },
      );

      test(
        'when its turn ends with two background shells running, and its transcript reads the first job\'s completion notice, hc saying "1 shell still running", '
        'then its row reads at work: shells never decide it.',
        () async {
          await transcript.writeAsString(
            '${claudePrompt('u1', 'Run both jobs.', at)}\n'
            '${claudeReply('r1', 'Started both jobs.', at, tokens: 9000)}\n'
            '${claudeTurnEnd('e1', at)}\n',
          );
          world.terminals.status(
            agent.id,
            'working',
            msg: '2 shells still running',
          );
          await until(
            () =>
                world.agents.recordOf(agent.chatId)?.liveTerminal?.endedAt !=
                null,
          );
          final notice = at.add(const Duration(seconds: 3));
          world.terminals.status(
            agent.id,
            'working',
            msg: '1 shell still running',
          );
          await transcript.writeAsString(
            '${claudeTaskNotice('n1', 'First job completed.', notice)}\n',
            mode: FileMode.append,
          );
          await untilBegun(world, agent.chatId, notice);

          expect(rowOf(world, agent.chatId).atWork, true);
        },
      );
    });

    group(
      'Given a resting Claude chat with its transcript, and the server stopped,',
      () {
        late int chatId;
        late File transcript;
        late Map<String, Object?> terminal;

        setUp(() async {
          final before = await ChatWorld.start(sessionBuilder);
          final agent = await before.launch();
          chatId = agent.chatId;
          transcript = File(
            await before.recordFor(agent, [], session: 'job-done'),
          );
          before.terminals.status(agent.id, 'idle');
          await until(
            () =>
                before.agents.recordOf(chatId)?.liveTerminal?.status ==
                AgentState.idle,
          );
          terminal = Map.of(before.terminals.records[agent.id]!);
          await before.close();
        });

        test(
          'when a background job\'s notice begins a Claude turn while the server is down, hc saying it works, and the server starts again, '
          'then its row reads at work.',
          () async {
            final at = DateTime.now().toUtc();
            await transcript.writeAsString(
              '${claudeTaskNotice('job', 'The tests completed.', at)}\n',
            );
            terminal['status'] = {'state': 'working'};
            terminal['status_ms'] = DateTime.now().millisecondsSinceEpoch;
            final world = await ChatWorld.start(
              sessionBuilder,
              hcTerminals: [terminal],
            );
            addTearDown(world.close);
            await untilBegun(world, chatId, at);

            final row = rowOf(world, chatId);
            expect((row.status?.state, row.atWork), (AgentState.working, true));
          },
        );
      },
    );

    group(
      'Given a Claude chat whose turn ended with two background shells running, and whose server stopped,',
      () {
        late int chatId;
        late File transcript;
        late Map<String, Object?> terminal;

        setUp(() async {
          final before = await ChatWorld.start(sessionBuilder);
          final agent = await before.launch();
          chatId = agent.chatId;
          final ended = DateTime.now().toUtc().subtract(
            const Duration(minutes: 1),
          );
          transcript = File(
            await before.recordFor(agent, [
              claudeReply('r1', 'Started both jobs.', ended, tokens: 9000),
              claudeTurnEnd('e1', ended),
            ], session: 'two-background-jobs'),
          );
          before.terminals.status(
            agent.id,
            'working',
            msg: '2 shells still running',
          );
          await until(
            () => before.agents.recordOf(chatId)?.liveTerminal?.shells == true,
          );
          terminal = Map.of(before.terminals.records[agent.id]!);
          await before.close();
        });

        test(
          'when the first job completes while the server is down, Claude handling its notice as it starts again, the second shell still running, '
          'then its row reads at work.',
          () async {
            final at = DateTime.now().toUtc();
            const reply = 'Reading the first job result.';
            await transcript.writeAsString(
              '${claudeTaskNotice('n1', 'First job completed.', at)}\n'
              '${claudeReply('r2', reply, at, tokens: 9100)}\n',
              mode: FileMode.append,
            );
            terminal['status'] = {
              'state': 'working',
              'msg': '1 shell still running',
            };
            final world = await ChatWorld.start(
              sessionBuilder,
              hcTerminals: [terminal],
            );
            addTearDown(world.close);
            await until(
              () =>
                  world.agents.recordOf(chatId)?.liveTerminal?.shells == true &&
                  world.list.rowOf(chatId)?.latestMessage == reply,
            );
            await untilBegun(world, chatId, at);

            final row = rowOf(world, chatId);
            expect((row.status?.state, row.atWork), (AgentState.working, true));
          },
        );

        test(
          'when the server starts again before either job completes, '
          'then its row reads at rest, both shells still running.',
          () async {
            final world = await ChatWorld.start(
              sessionBuilder,
              hcTerminals: [terminal],
            );
            addTearDown(world.close);
            await until(
              () =>
                  world.agents.recordOf(chatId)?.liveTerminal?.shells == true &&
                  world.list.rowOf(chatId)?.latestMessage ==
                      'Started both jobs.',
            );

            final row = rowOf(world, chatId);
            expect(
              (row.status?.state, row.atWork),
              (AgentState.working, false),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
