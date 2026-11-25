import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart' show FakeHcError, terminalRecord;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';

/// A paused chat reads paused, whatever hc kept (S104; the owner,
/// 2026-11-14: "Why are there 5 agents of mine that I paused yesterday and
/// are now showing as exited?"): a chat's row takes only its own terminal
/// or one launching for it, and a restart's recovery that pauses a chat
/// whose terminal hc stopped (S99) removes that terminal, as a pause's own
/// end does.
void main() {
  withServerpod('A paused chat\'s row', (builder, _) {
    /// A live Claude chat on a server of its own reporting [session], at a
    /// transcript of one turn that ended 5 seconds ago, idle, then that
    /// server stopped. Returns the stopped server and the chat's agent.
    Future<(PauseWorld, AgentView)> liveAsStopped(String session) async {
      final world = await PauseWorld.start(builder);
      final agent = await world.launch();
      final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
      final path = '${(await scratchFolder()).path}/$session.jsonl';
      await writeLines(path, [
        claudeReply('reply', 'Ready.', at, tokens: 40000),
        claudeTurnEnd('end', at),
      ]);
      await world.labelSession(agent.id, sessionId: session, path: path);
      await world.status(agent.id, 'idle');
      await world.close();
      return (world, agent);
    }

    group(
      'Given a Claude chat paused with session "s104-old", '
      'and a finished terminal of its label from before in hc, '
      'as the server stopped,',
      () {
        late PauseWorld before;
        late int chatId;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          final (agent, _) = await before.pausedChat('s104-old');
          chatId = agent.chatId;
          await until(() => before.stateOf(chatId).pausedAt != null);
          await before.close();
          before.terminals.records['t900'] = terminalRecord(
            't900',
            state: 'finished',
            labels: {
              'app': 'ruddr',
              'ruddr.agent': 'claude',
              'ruddr.chat': '$chatId',
            },
          )..['reason'] = 'killed';
          before.core.terminals = before.terminals.records.values.toList();
        });

        group('when the server starts again and reads hc\'s snapshot,', () {
          late ChatListRow row;

          setUpAll(() async {
            final after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
            );
            await until(() => after.list.rowOf(chatId) != null);
            row = after.list.rowOf(chatId)!;
          });

          test(
            'then its row reads paused, with no agent and no stop for Needs you.',
            () {
              expect(
                (row.pausedAt != null, row.agentId, row.stopped),
                (
                  true,
                  null,
                  null,
                ),
              );
            },
          );
        });
      },
    );

    group(
      'Given a live Claude chat reporting session "s104-row", '
      'as the server stopped,',
      () {
        late PauseWorld before;
        late AgentView agent;

        setUpAll(() async {
          (before, agent) = await liveAsStopped('s104-row');
        });

        group(
          'when the server starts again on an hc that keeps its terminal finished for the reason stopped_by_restart, '
          'as after WSL restarts, '
          'and pauses the chat,',
          () {
            late ChatListRow row;

            setUpAll(() async {
              before.terminals.finishedAway(
                agent.id,
                reason: 'stopped_by_restart',
              );
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(
                () => after.list.rowOf(agent.chatId)?.pausedAt != null,
              );
              row = after.list.rowOf(agent.chatId)!;
            });

            test(
              'then its row reads paused, with no agent and no stop for Needs you.',
              () {
                expect((row.agentId, row.stopped), (null, null));
              },
            );
          },
        );
      },
    );

    group(
      'Given a live Claude chat reporting session "s104-removed", '
      'as the server stopped,',
      () {
        late PauseWorld before;
        late AgentView agent;

        setUpAll(() async {
          (before, agent) = await liveAsStopped('s104-removed');
        });

        group(
          'when the server starts again on an hc that keeps its terminal finished for the reason stopped_by_restart, '
          'as after WSL restarts, '
          'and pauses the chat,',
          () {
            late PauseWorld after;

            setUpAll(() async {
              before.terminals.finishedAway(
                agent.id,
                reason: 'stopped_by_restart',
              );
              after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(
                () =>
                    after.stateOf(agent.chatId).pausedAt != null &&
                    !after.agents.gateway.terminals.containsKey(agent.id),
              );
            });

            test('then hc was asked to remove that finished terminal.', () {
              expect(after.callsTo(agent.id), contains('terminal.rm'));
            });
          },
        );
      },
    );

    group(
      'Given a live Claude chat reporting session "s104-kept", '
      'as the server stopped,',
      () {
        late PauseWorld before;
        late AgentView agent;

        setUpAll(() async {
          (before, agent) = await liveAsStopped('s104-kept');
        });

        group(
          'when the server starts again on an hc that keeps its terminal finished for the reason stopped_by_restart, '
          'as after WSL restarts, '
          'and refuses to remove it, '
          'and pauses the chat,',
          () {
            late ChatListRow row;

            setUpAll(() async {
              before.terminals.finishedAway(
                agent.id,
                reason: 'stopped_by_restart',
              );
              final answer = before.core.onCall;
              before.core.onCall = (method, params) => method == 'terminal.rm'
                  ? throw FakeHcError('internal', 'refused')
                  : answer(method, params);
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(
                () =>
                    after.list.rowOf(agent.chatId)?.pausedAt != null &&
                    after.callsTo(agent.id).contains('terminal.rm'),
              );
              row = after.list.rowOf(agent.chatId)!;
            });

            test(
              'then its row reads paused, with no agent and no stop for Needs you.',
              () {
                expect((row.agentId, row.stopped), (null, null));
              },
            );
          },
        );
      },
    );

    group('Given a live Claude chat,', () {
      late PauseWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await PauseWorld.start(builder);
        agent = await world.launch();
        await world.status(agent.id, 'idle');
      });

      test(
        'when its own program exits, '
        'then its row reads exited, with its agent.',
        () async {
          world.terminals.exit(agent.id);
          await until(
            () => world.list.rowOf(agent.chatId)?.stopped == AgentStop.exited,
          );

          final row = world.list.rowOf(agent.chatId)!;

          expect((row.agentId, row.stopped), (agent.id, AgentStop.exited));
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
