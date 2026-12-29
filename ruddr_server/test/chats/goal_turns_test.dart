import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart' show formDigest;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../codex/support/codex_goals.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/goal_lines.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd, codexReply, codexTurnEnd;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The turns a goal or a loop drives read as they ran (S531; S529's map,
/// D1, D2 and D3): a turn its loop's firing starts is at work with nothing
/// of yours, and the prompt the firing wrote is never your message; your
/// `/goal` or `/loop` sent from the box to Claude is taken once its line
/// tells it, and your `/goal pause` to Grok once its mirror tells its goal
/// paused by you, so the chat rests. So are yours to Codex, which draws none of
/// them as a message, once its rollout tells what they did (S534). The
/// transcripts are made up.
void main() {
  withServerpod(
    'The turns a goal or a loop drives',
    (builder, _) {
      /// A time a moment from now, to the millisecond, as transcripts date
      /// their lines (mechanics only).
      DateTime soon(int ms) => DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch + ms,
        isUtc: true,
      );

      /// Waits until chat [chatId]'s record in [world] has read a line that
      /// starts a turn at [at] or after.
      Future<void> untilBegun(ChatWorld world, int chatId, DateTime at) =>
          until(
            () =>
                !(world.agents
                        .recordOf(chatId)
                        ?.liveTerminal
                        ?.begunAt
                        ?.isBefore(at) ??
                    true),
            what: 'chat $chatId\'s turn begun',
          );

      group('Given a resting Claude chat with its transcript,', () {
        late ChatWorld world;
        late AgentView agent;
        late File transcript;

        setUp(() async {
          world = await ChatWorld.start(builder);
          agent = await world.launch();
          transcript = File(
            await world.recordFor(agent, [], session: 'goal-turns'),
          );
          world.terminals.status(agent.id, 'idle');
          await until(
            () =>
                world.agents.recordOf(agent.chatId)?.liveTerminal?.status ==
                AgentState.idle,
            what: 'its terminal idle',
          );
        });

        tearDown(() => world.close());

        test(
          'when its transcript reads its loop\'s firing, "Check the nightly build", nothing of yours before it, '
          'then its row reads at work.',
          () async {
            final at = soon(100);
            await transcript.writeAsString(
              '${claudeFire('f1', at, taskId: 'bd19b933', content: 'Running scheduled task', prompt: 'Check the nightly build')}\n',
            );
            await untilBegun(world, agent.chatId, at);

            expect(world.list.rowOf(agent.chatId)!.atWork, true);
          },
        );

        test(
          'when its transcript reads the prompt a firing of its loop wrote, "Check the nightly build", '
          'then its row\'s latest message is never that prompt.',
          () async {
            final at = soon(100);
            await transcript.writeAsString(
              '${claudePrompt('u1', 'Plan the parser.', at)}\n'
              '${claudeFiredPrompt('p1', 'Check the nightly build', at.add(const Duration(seconds: 1)))}\n',
            );
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.latestMessage ==
                  'Plan the parser.',
              what: 'its row to read your prompt',
            );
            await untilBegun(world, agent.chatId, at);

            expect(
              world.list.rowOf(agent.chatId)!.latestMessage,
              'Plan the parser.',
            );
          },
        );
      });

      group(
        'Given a resting Claude chat your /goal "Capture B with no search history" went into from the box,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await claudeIn(world, session: 's531-goal', state: 'idle');
            await world.agents.sendToChat(
              agent.chatId,
              '/goal Capture B with no search history',
            );
            await world.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any(
                (it) =>
                    it.form ==
                        formDigest('/goal Capture B with no search history') &&
                    it.phase == m.AskPhase.typed,
              ),
              timeout: hangAfter,
            );
          });

          test(
            'when its transcript tells the goal set, as Claude\'s goal_status line does, then its reply and its turn\'s end, '
            'then it rests.',
            () async {
              final set = soon(100);
              final ended = set.add(const Duration(seconds: 2));
              await appendLines(transcriptOf(world, agent), [
                claudeGoalStatus(
                  'g1',
                  set,
                  condition: 'Capture B with no search history',
                  met: false,
                  sentinel: true,
                ),
                claudeReply('r1', 'On it.', ended, tokens: 1000),
                claudeTurnEnd('e1', ended),
              ]);
              final record = await world.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(record?.phase, m.AgentPhase.resting);
            },
          );
        },
      );

      group(
        'Given a resting Claude chat your /loop 5m "Check the nightly build" went into from the box,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await claudeIn(world, session: 's531-loop', state: 'idle');
            await world.agents.sendToChat(
              agent.chatId,
              '/loop 5m Check the nightly build',
            );
            await world.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any(
                (it) =>
                    it.form == formDigest('/loop 5m Check the nightly build') &&
                    it.phase == m.AskPhase.typed,
              ),
              timeout: hangAfter,
            );
          });

          test(
            'when its transcript tells the loop\'s command, as Claude records it, then its reply and its turn\'s end, '
            'then it rests.',
            () async {
              final set = soon(100);
              final ended = set.add(const Duration(seconds: 2));
              await appendLines(transcriptOf(world, agent), [
                claudeLoopCommand('l1', '5m Check the nightly build', set),
                claudeReply('r1', 'On it.', ended, tokens: 1000),
                claudeTurnEnd('e1', ended),
              ]);
              final record = await world.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(record?.phase, m.AgentPhase.resting);
            },
          );
        },
      );
      group(
        'Given a resting Claude chat your /goal clear went into from the box,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await claudeIn(world, session: 's531-clear', state: 'idle');
            await world.agents.sendToChat(agent.chatId, '/goal clear');
            await world.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any(
                (it) =>
                    it.form == formDigest('/goal clear') &&
                    it.phase == m.AskPhase.typed,
              ),
              timeout: hangAfter,
            );
          });

          test(
            'when its transcript tells the goal "Capture B with no search history" cleared, as Claude\'s goal_status line does, with no turn after it, '
            'then it rests.',
            () async {
              await appendLines(transcriptOf(world, agent), [
                claudeGoalStatus(
                  'g1',
                  soon(100),
                  condition: 'Capture B with no search history',
                  met: true,
                  sentinel: true,
                ),
              ]);
              final record = await world.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(record?.phase, m.AgentPhase.resting);
            },
          );
        },
      );

      group(
        'Given a resting Grok chat your /goal pause went into from the box,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await grokIn(world, session: 's531-pause', state: 'idle');
            await world.agents.sendToChat(agent.chatId, '/goal pause');
            await world.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any(
                (it) =>
                    it.form == formDigest('/goal pause') &&
                    it.phase == m.AskPhase.typed,
              ),
              timeout: hangAfter,
            );
          });

          test(
            'when its transcript tells its goal paused by you, as its mirror writes it, '
            'then it rests.',
            () async {
              await appendLines(transcriptOf(world, agent), [
                grokGoalStep('g-1', soon(100), step: 'paused', by: 'you'),
              ]);
              final record = await world.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(record?.phase, m.AgentPhase.resting);
            },
          );
        },
      );

      /// Starts [world]'s resting Codex chat of [session] and sends [command]
      /// from its box, until it went in (mechanics only).
      Future<AgentView> codexSent(
        PauseWorld world,
        String session,
        String command,
      ) async {
        final agent = await codexIn(world, session: session, state: 'idle');
        await world.agents.sendToChat(agent.chatId, command);
        await world.agents.until(
          agent.chatId,
          (record) => record.liveAsks.any(
            (it) =>
                it.form == formDigest(command) && it.phase == m.AskPhase.typed,
          ),
          timeout: hangAfter,
        );
        return agent;
      }

      /// Whether [agent]'s chat comes to rest (mechanics only).
      Future<m.AgentPhase?> restOf(PauseWorld world, AgentView agent) async =>
          (await world.agents.until(
            agent.chatId,
            (record) => record.phase == m.AgentPhase.resting,
            timeout: hangAfter,
          ))?.phase;

      test(
        'Given a resting Codex chat your /goal "Capture B with no search history" went into from the box, '
        'when its rollout tells the goal set, the turn Codex starts toward it, its reply and that turn\'s end, '
        'then it rests.',
        () async {
          final world = await PauseWorld.start(builder);
          final agent = await codexSent(
            world,
            's534-set',
            '/goal Capture B with no search history',
          );
          final set = soon(100);
          final ended = set.add(const Duration(seconds: 2));

          await appendLines(transcriptOf(world, agent), [
            codexGoalUpdated(
              set,
              objective: 'Capture B with no search history',
              status: 'active',
            ),
            codexGoalTurn('t1', set),
            codexReply('r1', 'Captured.', ended),
            codexTurnEnd(ended),
          ]);

          expect(await restOf(world, agent), m.AgentPhase.resting);
        },
      );

      test(
        'Given a resting Codex chat your /goal pause went into from the box, '
        'when its rollout tells the goal paused, '
        'then it rests.',
        () async {
          final world = await PauseWorld.start(builder);
          final agent = await codexSent(world, 's534-pause', '/goal pause');

          await appendLines(transcriptOf(world, agent), [
            codexGoalNoteLine(
              'n1',
              'User set goal status: "paused".',
              soon(100),
            ),
          ]);

          expect(await restOf(world, agent), m.AgentPhase.resting);
        },
      );

      test(
        'Given a resting Codex chat your /goal resume went into from the box, '
        'when its rollout tells the goal resumed, the turn Codex starts toward it, its reply and that turn\'s end, '
        'then it rests.',
        () async {
          final world = await PauseWorld.start(builder);
          final agent = await codexSent(world, 's534-resume', '/goal resume');
          final resumed = soon(100);
          final ended = resumed.add(const Duration(seconds: 2));

          await appendLines(transcriptOf(world, agent), [
            codexGoalNoteLine(
              'n1',
              'User set goal status: "active".',
              resumed,
            ),
            codexGoalTurn('t1', resumed),
            codexReply('r1', 'Captured.', ended),
            codexTurnEnd(ended),
          ]);

          expect(await restOf(world, agent), m.AgentPhase.resting);
        },
      );

      test(
        'Given a resting Codex chat your /goal clear went into from the box, '
        'when its rollout tells the goal cleared, '
        'then it rests.',
        () async {
          final world = await PauseWorld.start(builder);
          final agent = await codexSent(world, 's534-clear', '/goal clear');

          await appendLines(transcriptOf(world, agent), [
            codexGoalNoteLine('n1', 'User cleared the goal.', soon(100)),
          ]);

          expect(await restOf(world, agent), m.AgentPhase.resting);
        },
      );

      test(
        'Given a resting Codex chat with its rollout, '
        'when it tells a turn Codex started toward its goal, nothing of yours before it, '
        'then its row reads at work.',
        () async {
          final world = await PauseWorld.start(builder);
          final agent = await codexIn(
            world,
            session: 's534-turn',
            state: 'idle',
          );
          await appendLines(transcriptOf(world, agent), [
            codexGoalTurn('t1', soon(100)),
          ]);
          await until(
            () => world.list.rowOf(agent.chatId)?.atWork ?? false,
            what: 'its row at work',
          );

          expect(world.list.rowOf(agent.chatId)!.atWork, isTrue);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
