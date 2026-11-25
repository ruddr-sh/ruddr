import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Pausing on its own after a week',
    (builder, _) {
      /// Launches Claude in [world], reporting [session] unless null, with
      /// a turn that ended 5 seconds ago, hc's status [state]. Returns its
      /// agent and its transcript's path.
      Future<(AgentView, String)> chatOf(
        PauseWorld world, {
        required String? session,
        String state = 'idle',
      }) async {
        final agent = await world.launch();
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
        final path = '${(await scratchFolder()).path}/chat.jsonl';
        await writeLines(path, [
          claudeReply('reply', 'Ready.', at, tokens: 40000),
          claudeTurnEnd('end', at),
        ]);
        if (session != null) {
          await world.labelSession(agent.id, sessionId: session, path: path);
        }
        await world.status(agent.id, state);
        return (agent, path);
      }

      /// The server again on [before]'s core, its pauses' clock 8 days on.
      Future<PauseWorld> weekLater(
        PauseWorld before, {
        Duration sessionWithin = const Duration(minutes: 1),
      }) => PauseWorld.start(
        builder,
        core: before.core,
        terminals: before.terminals,
        pausesNow: () => DateTime.now().add(const Duration(days: 8)),
        sessionWithin: sessionWithin,
      );

      /// The stops hc was asked for on [agentId].
      List<String> stopsOf(PauseWorld world, String agentId) => [
        for (final method in world.callsTo(agentId))
          if (method == 'terminal.kill' || method == 'terminal.rm') method,
      ];

      group(
        'Given an idle Claude chat reporting session "ap-week", as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (agent, _) = await chatOf(before, session: 'ap-week');
            await before.close();
          });

          group(
            'when the server looks at it 8 days on, with no turn since,',
            () {
              late Chat stored;

              setUpAll(() async {
                final after = await weekLater(before);
                await until(() => after.stateOf(agent.chatId).pausedAt != null);
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
              });

              test('then it pauses on its own, with its session.', () {
                expect(
                  (
                    stored.agentState.pausedAt != null,
                    stored.sessionId,
                    stored.agentState.endedAt,
                  ),
                  (true, 'ap-week', null),
                );
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat reporting session "ap-blocked", blocked on you, as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (agent, _) = await chatOf(
              before,
              session: 'ap-blocked',
              state: 'blocked',
            );
            await before.close();
          });

          group('when the server looks at it 8 days on,', () {
            late List<String> stops;
            late Chat stored;
            late List<String> lines;

            setUpAll(() async {
              final after = await weekLater(before);
              await after.agents.gateway.get(agent.id);
              await pumpEventQueue();
              stops = stopsOf(after, agent.id);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
              lines = after.logLines;
            });

            test('then it isn\'t paused: it is in a turn.', () {
              expect(stops, isEmpty);
              expect(
                (stored.agentState.pausing, stored.agentState.pausedAt),
                (false, null),
              );
              expect(
                lines,
                isNot(contains(startsWith('chat ${agent.chatId} had no turn'))),
              );
            });
          });
        },
      );

      group(
        'Given an idle Claude chat that reports no session, whose auto-pause 8 days on waits for one,',
        () {
          late PauseWorld before;
          late PauseWorld after;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (agent, path) = await chatOf(before, session: null);
            await before.close();
            after = await weekLater(
              before,
              sessionWithin: const Duration(days: 30),
            );
            await until(
              () => after.logLines.any(
                (line) => line.startsWith('chat ${agent.chatId} had no turn'),
              ),
            );
          });

          group('when it has a turn and reports session "ap-turn",', () {
            late List<String> stops;
            late Chat stored;

            setUpAll(() async {
              await after.status(agent.id, 'working');
              await until(
                () => after.logLines.contains(
                  'chat ${agent.chatId} had a turn: its auto-pause ends',
                ),
              );
              after.reportSession(agent.id, sessionId: 'ap-turn', path: path);
              await until(
                () => after.logLines.any(
                  (line) => line.startsWith(
                    'chat ${agent.chatId}\'s auto-pause stopped:',
                  ),
                ),
              );
              await after.agents.gateway.get(agent.id);
              stops = stopsOf(after, agent.id);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then it stays live: its auto-pause ended.', () {
              expect(stops, isEmpty);
              expect(
                (
                  stored.agentState.pausing,
                  stored.agentState.pausedAt,
                  stored.agentState.endedAt,
                ),
                (false, null, null),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
