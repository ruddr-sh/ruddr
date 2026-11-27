import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/installed_programs.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';
import 'support/version_moves.dart';

/// A move onto a newer Claude Code whose agent can't come back is kept
/// (S147; agents.md, Onto a new Claude Code or Codex; AGENTS.md, Agents
/// survive every change): its chat stays paused on its session, never
/// ended nor resumed again on its own, and its line and its row say why,
/// until your resume brings it back. One hc refuses waits for hc's return,
/// as every relaunch does (§8.6).
void main() {
  withServerpod('A move that can\'t come back', (builder, _) {
    /// A world whose agents follow the launch, and Claude reporting
    /// [session] in it, resting on Claude Code [running], its reply by
    /// [model]; then Claude Code [installed] found installed.
    Future<(PauseWorld, AgentView)> restingOn(
      String session, {
      required String running,
      required String model,
      required String installed,
    }) async {
      final programs = InstalledPrograms(
        claude: '$running (Claude Code)',
        codex: 'codex-cli 0.169.0',
      );
      final world = await PauseWorld.start(
        builder,
        relaunching: true,
        versions: await versionsOf(programs),
      );
      final agent = await claudeIn(
        world,
        session: session,
        replyModel: model,
        state: 'idle',
      );
      programs.claude = '$installed (Claude Code)';
      await world.versions!.read();
      return (world, agent);
    }

    group(
      'Given Claude reporting session "s147-refused", resting on Claude Code 2.1.300, 2.1.330 found since, and hc refusing every new terminal,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent) = await restingOn(
            's147-refused',
            running: '2.1.300',
            model: 'claude-opus-5-5',
            installed: '2.1.330',
          );
          world.terminals.refuseRun = 'spawn_failed';
        });

        group('when its turn ends,', () {
          late m.AgentColumns state;
          late m.VersionPhase? phase;
          late List<ChatItem> lines;

          setUpAll(() async {
            await turnEnds(world, agent, replyModel: 'claude-opus-5-5');
            // Its record holds its relaunch refused, under way still.
            await until(() {
              final record = world.agents.recordOf(agent.chatId);
              final move = record?.openMove;
              return move != null &&
                  record!.launchOf(move.attempt)?.phase ==
                      m.LaunchPhase.refused;
            }, what: 'its relaunch refused, waiting for hc');
            await world.agents.versionLinesWritten(agent.chatId);
            state = world.stateOf(agent.chatId);
            phase = versionMoveOf(world, agent)?.phase;
            lines = world.agents.moveLinesOf(agent.chatId);
          });

          test(
            'then its chat waits, paused on its session and relaunching, to launch again once hc is back, never ended.',
            () {
              expect(
                (state.pausedAt != null, state.relaunching, state.endedAt),
                (true, true, null),
              );
            },
          );

          test(
            'then its move onto 2.1.330 is under way still, with no line yet.',
            () {
              expect((phase, lines.length), (m.VersionPhase.launched, 0));
            },
          );

          test('then hc was asked to resume it once.', () {
            expect(world.runsOf(agent.chatId).length, 2);
          });
        });
      },
    );

    group(
      'Given Claude reporting session "s147-ended", resting on Claude Code 2.1.300, and 2.1.330 found since,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent) = await restingOn(
            's147-ended',
            running: '2.1.300',
            model: 'claude-opus-5-5',
            installed: '2.1.330',
          );
        });

        group(
          'when its turn ends, and its new terminal exits with code 1 before it\'s ready,',
          () {
            late ChatPage page;

            setUpAll(() async {
              await turnEnds(world, agent, replyModel: 'claude-opus-5-5');
              await until(() => world.resumedAgentOf(agent) != null);
              world.terminals.exit(world.resumedAgentOf(agent)!.id);
              await until(
                () => world.agents.moveLinesOf(agent.chatId).isNotEmpty,
                what: 'the move\'s line',
              );
              page = await world.streams.page(agent.chatId);
            });

            test(
              'then its chat stays paused on its session "s147-ended", never ended.',
              () {
                final state = world.stateOf(agent.chatId);

                expect(
                  (
                    state.pausedAt != null,
                    state.endedAt,
                    world.chatOf(agent.chatId).sessionId,
                  ),
                  (true, null, 's147-ended'),
                );
              },
            );

            test(
              'then its chat shows Ruddr\'s line "Claude Code 2.1.330", with why: it ended before it was ready, with exit code 1.',
              () {
                expect(
                  [
                    for (final item in page.items)
                      if (item.kind == ChatItemKind.newVersion ||
                          item.kind == ChatItemKind.paused)
                        (item.kind, item.text, item.failure),
                  ],
                  [
                    (
                      ChatItemKind.newVersion,
                      'Claude Code 2.1.330',
                      'it ended before it was ready, with exit code 1',
                    ),
                  ],
                );
              },
            );

            test(
              'then its row tells it couldn\'t move to 2.1.330, and why.',
              () {
                final row = world.list.rowOf(agent.chatId)!;

                expect(
                  (row.newVersion, row.moveFailure),
                  ('2.1.330', 'it ended before it was ready, with exit code 1'),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude reporting session "s147-unanswered", resting on Claude Code 2.1.300, 2.1.330 found since, and hc dropping its connection as it runs the next terminal, its answer lost,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late void Function() answerAgain;
        String? resumed;

        setUpAll(() async {
          (world, agent) = await restingOn(
            's147-unanswered',
            running: '2.1.300',
            model: 'claude-opus-5-5',
            installed: '2.1.330',
          );
          world.terminals.onRun = (id) => resumed = id;
          answerAgain = runAnswerLost(world);
        });

        group(
          'when its turn ends, its new terminal exits with code 1 before it\'s ready, and hc comes back telling it ended,',
          () {
            late m.AgentColumns state;
            late List<(String?, String?)> lines;

            setUpAll(() async {
              await turnEnds(world, agent, replyModel: 'claude-opus-5-5');
              await launchLost(world, agent);
              world.terminals.exit(resumed!);
              answerAgain();
              await hcBack(world);
              await until(
                () => world.agents.moveLinesOf(agent.chatId).isNotEmpty,
                what: 'the move\'s line',
              );
              state = world.stateOf(agent.chatId);
              lines = [
                for (final line in world.agents.moveLinesOf(agent.chatId))
                  (line.text, line.failure),
              ];
            });

            test(
              'then its chat stays paused on its session "s147-unanswered", neither resuming nor relaunching.',
              () {
                expect(
                  (
                    state.pausedAt != null,
                    world.chatOf(agent.chatId).sessionId,
                    state.resuming,
                    state.relaunching,
                  ),
                  (true, 's147-unanswered', false, false),
                );
              },
            );

            test(
              'then its chat shows Ruddr\'s line "Claude Code 2.1.330", with why: it ended before it was ready, with exit code 1.',
              () {
                expect(lines, [
                  (
                    'Claude Code 2.1.330',
                    'it ended before it was ready, with exit code 1',
                  ),
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude reporting session "s147-held", resting on Claude Code 2.1.300, 2.1.330 found since, and hc holding its answer to the next terminal it runs, which exits with code 1 at once,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late ({Future<void> ran, void Function() release}) held;
        String? resumed;

        setUpAll(() async {
          (world, agent) = await restingOn(
            's147-held',
            running: '2.1.300',
            model: 'claude-opus-5-5',
            installed: '2.1.330',
          );
          world.terminals.onRun = (id) {
            resumed = id;
            world.terminals.exit(id, exitCode: 1);
          };
          held = runAnswerHeld(world);
        });

        group(
          'when its turn ends, the server hears that terminal ended, and hc answers then,',
          () {
            late m.AgentColumns state;
            late List<(String?, String?)> lines;

            setUpAll(() async {
              await turnEnds(world, agent, replyModel: 'claude-opus-5-5');
              await held.ran;
              // Its record's, which lasts: hc's mirror drops the terminal as
              // the server removes it, at once, before hc answers (L234).
              await until(
                () =>
                    world.agents
                        .recordOf(agent.chatId)
                        ?.terminals
                        .any(
                          (terminal) =>
                              terminal.address == resumed &&
                              terminal.phase == m.TerminalPhase.ended,
                        ) ??
                    false,
                what: 'its record to hold the new terminal ended',
              );
              held.release();
              await until(
                () =>
                    world.agents.moveLinesOf(agent.chatId).isNotEmpty &&
                    !world.stateOf(agent.chatId).resuming,
                what: 'the move\'s line',
              );
              state = world.stateOf(agent.chatId);
              lines = [
                for (final line in world.agents.moveLinesOf(agent.chatId))
                  (line.text, line.failure),
              ];
            });

            test(
              'then its chat stays paused on its session "s147-held", never ended, neither resuming nor relaunching.',
              () {
                expect(
                  (
                    state.pausedAt != null,
                    state.endedAt,
                    world.chatOf(agent.chatId).sessionId,
                    state.resuming,
                    state.relaunching,
                  ),
                  (true, null, 's147-held', false, false),
                );
              },
            );

            test(
              'then its chat shows Ruddr\'s line "Claude Code 2.1.330", with why: it ended before it was ready, with exit code 1.',
              () {
                expect(lines, [
                  (
                    'Claude Code 2.1.330',
                    'it ended before it was ready, with exit code 1',
                  ),
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude reporting session "s147-back", whose new terminal on Claude Code 2.1.330 exited before it was ready, paused since,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent) = await restingOn(
            's147-back',
            running: '2.1.300',
            model: 'claude-opus-5-5',
            installed: '2.1.330',
          );
          await turnEnds(world, agent, replyModel: 'claude-opus-5-5');
          await until(() => world.resumedAgentOf(agent) != null);
          world.terminals.exit(world.resumedAgentOf(agent)!.id);
          await until(
            () => world.list.rowOf(agent.chatId)?.moveFailure != null,
          );
        });

        group('when you resume it,', () {
          setUpAll(() async {
            await world.agents.resume(agent.chatId);
            await world.readyResumed(agent);
            await until(
              () => world.list.rowOf(agent.chatId)?.moveFailure == null,
              what: 'its row to drop the failure',
            );
          });

          test(
            'then its row tells it runs 2.1.330, with nothing to move to and no failure.',
            () {
              final row = world.list.rowOf(agent.chatId)!;

              expect(
                (row.agentVersion, row.newVersion, row.moveFailure),
                ('2.1.330', null, null),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
