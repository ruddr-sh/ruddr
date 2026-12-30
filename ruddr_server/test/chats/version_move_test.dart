import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/installed_programs.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';
import 'support/version_moves.dart';

/// An agent on an older Claude Code moves onto the one installed at its
/// next rest (S147; agents.md, Onto a new Claude Code or Codex): its turn
/// ended after the server found that version, then the same relaunch as
/// the launch's (§8.6), the same session coming back with its model and
/// effort, and Ruddr's line in its chat once it's back.
void main() {
  withServerpod(
    'An agent moves onto a newer Claude Code',
    (builder, _) {
      group(
        'Given Claude with --model opus --effort high, reporting session "s147-rest", resting on Claude Code 2.1.300, and Claude Code 2.1.330 found installed since,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final programs = InstalledPrograms(
              claude: '2.1.300 (Claude Code)',
              codex: 'codex-cli 0.169.0',
            );
            final versions = await versionsOf(programs);
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              versions: versions,
            );
            agent = await claudeIn(
              world,
              session: 's147-rest',
              model: 'opus',
              effort: 'high',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            programs.claude = '2.1.330 (Claude Code)';
            await versions.read();
          });

          group('when its next turn ends, and you send it "And now?",', () {
            late bool stoppedAtRest;
            late DateTime ended;
            late AgentView back;
            late ChatPage page;
            late m.AgentColumns state;
            late List<VersionMove> moves;

            setUpAll(() async {
              ended = await turnEnds(
                world,
                agent,
                replyModel: 'claude-opus-5-5',
              );
              await owesLaunch(world, agent);
              stoppedAtRest = stopped(world, agent.id);
              await world.agents.sendToChat(agent.chatId, 'And now?');
              back = await world.readyResumed(agent);
              await until(
                () => world.agents.moveLinesOf(agent.chatId).isNotEmpty,
                what: 'the move\'s line',
              );
              page = await world.streams.page(agent.chatId);
              state = world.stateOf(agent.chatId);
              moves = await VersionMove.db.find(
                builder.build(),
                where: (t) => t.chatId.equals(agent.chatId),
              );
            });

            test('then it ran on at its rest, until your message (S782).', () {
              expect(stoppedAtRest, isFalse);
            });

            test(
              'then it moved once onto 2.1.330, for your message.',
              () {
                expect(
                  [
                    for (final move in moves)
                      (move.version, !move.startedAt.isBefore(ended)),
                  ],
                  [('2.1.330', true)],
                );
              },
            );

            test('then its old agent was stopped.', () {
              expect(stopped(world, agent.id), isTrue);
            });

            test(
              'then its agent comes back on its session, on the claude-opus-5-5 it ran with and its effort high.',
              () {
                expect(
                  world.runsOf(agent.chatId).last,
                  containsAllInOrder([
                    '--model',
                    'claude-opus-5-5',
                    '--effort',
                    'high',
                    '--resume',
                    's147-rest',
                  ]),
                );
              },
            );

            test('then its new terminal is labelled with 2.1.330.', () {
              expect(
                world.agents.gateway.terminals[back.id]!.labels[LaunchRecipe
                    .cliLabel],
                '2.1.330',
              );
            });

            test(
              'then its chat shows Ruddr\'s line "Claude Code 2.1.330", and no pause or resume.',
              () {
                expect(
                  [
                    for (final item in page.items)
                      if (item.kind == ChatItemKind.newVersion ||
                          item.kind == ChatItemKind.paused ||
                          item.kind == ChatItemKind.resumed)
                        (item.kind, item.text, item.failure),
                  ],
                  [(ChatItemKind.newVersion, 'Claude Code 2.1.330', null)],
                );
              },
            );

            test(
              'then its row tells it runs 2.1.330, with nothing to move to.',
              () {
                final row = world.list.rowOf(agent.chatId)!;

                expect((row.agentVersion, row.newVersion), ('2.1.330', null));
              },
            );

            test('then its chat\'s relaunch mark is gone.', () {
              expect((state.relaunching, state.pausedAt), (false, null));
            });
          });
        },
      );

      group(
        'Given Claude reporting session "s147-own", moved from Claude Code 2.1.300 onto 2.1.330, installed since, for your message once its turn ended, its line naming 2.1.330,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            final programs = InstalledPrograms(
              claude: '2.1.300 (Claude Code)',
              codex: 'codex-cli 0.169.0',
            );
            final versions = await versionsOf(programs);
            world = await PauseWorld.start(builder, versions: versions);
            agent = await claudeIn(
              world,
              session: 's147-own',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            path = transcriptOf(world, agent);
            programs.claude = '2.1.330 (Claude Code)';
            await versions.read();
            await turnEnds(world, agent, replyModel: 'claude-opus-5-5');
            await workFor(world, agent, words: 'And now?');
            final back = await world.readyResumed(agent);
            await until(
              () => world.agents.moveLinesOf(agent.chatId).isNotEmpty,
              what: 'the move\'s line',
            );
            // Its session resumed, as Claude's SessionStart hook labels it,
            // its tail reading on.
            await world.labelSession(
              back.id,
              sessionId: 's147-own',
              path: path,
              source: 'resume',
            );
            await world.untilTailReads(agent.chatId, path);
          });

          test(
            'when its resumed session\'s line from before its new terminal started names 2.1.300, '
            'then its line names 2.1.330 still, the version its move launched.',
            () async {
              await turnNaming(
                world,
                agent,
                path,
                version: '2.1.300',
                at: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
              );

              expect(
                [
                  for (final line in world.agents.moveLinesOf(agent.chatId))
                    line.text,
                ],
                ['Claude Code 2.1.330'],
              );
            },
          );

          test(
            'when its new terminal\'s own line names 2.1.331, '
            'then its line names 2.1.331, the version it runs.',
            () async {
              await turnNaming(
                world,
                agent,
                path,
                version: '2.1.331',
                at: DateTime.now().toUtc(),
              );
              await until(
                () =>
                    world.agents.moveLinesOf(agent.chatId).singleOrNull?.text ==
                    'Claude Code 2.1.331',
                what: 'its line to name 2.1.331',
              );

              expect(
                [
                  for (final line in world.agents.moveLinesOf(agent.chatId))
                    line.text,
                ],
                ['Claude Code 2.1.331'],
              );
            },
          );
        },
      );

      group(
        'Given Claude reporting session "s147-lost", resting on Claude Code 2.1.300, Claude Code 2.1.330 found installed since, and hc dropping its connection as it runs the next terminal, its answer lost,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late void Function() answerAgain;
          String? resumed;

          setUpAll(() async {
            final programs = InstalledPrograms(
              claude: '2.1.300 (Claude Code)',
              codex: 'codex-cli 0.169.0',
            );
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              versions: await versionsOf(programs),
            );
            agent = await claudeIn(
              world,
              session: 's147-lost',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            programs.claude = '2.1.330 (Claude Code)';
            await world.versions!.read();
            world.terminals.onRun = (id) => resumed = id;
            answerAgain = runAnswerLost(world);
          });

          group(
            'when its next turn ends, you send it "And now?", and hc comes back with its new terminal ready in its snapshot, telling nothing after,',
            () {
              late List<(String?, String?)> lines;
              late m.AgentColumns state;

              setUpAll(() async {
                await turnEnds(world, agent, replyModel: 'claude-opus-5-5');
                await workFor(world, agent, words: 'And now?');
                await launchLost(world, agent);
                answerAgain();
                world.terminals.records[resumed]!
                  ..['status'] = {'state': 'idle'}
                  ..['reported'] = true;
                await hcBack(world);
                await until(
                  () => world.agents.moveLinesOf(agent.chatId).isNotEmpty,
                  what: 'the move\'s line',
                );
                lines = [
                  for (final line in world.agents.moveLinesOf(agent.chatId))
                    (line.text, line.failure),
                ];
                state = world.stateOf(agent.chatId);
              });

              test(
                'then its chat shows Ruddr\'s line "Claude Code 2.1.330", with no failure.',
                () {
                  expect(lines, [('Claude Code 2.1.330', null)]);
                },
              );

              test(
                'then its chat runs on its new terminal, neither paused, resuming nor relaunching.',
                () {
                  expect(
                    (
                      state.hcAddress,
                      state.pausedAt,
                      state.resuming,
                      state.relaunching,
                    ),
                    (resumed, null, false, false),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a server with Claude Code 2.1.300 installed, '
        'and hc yet to tell it its terminals,',
        () {
          late PauseWorld world;

          setUpAll(() async {
            final core = await FakeHcCore.start();
            addTearDown(core.stop);
            core.holdSubscribeReply = true;
            final versions = await versionsOf(
              InstalledPrograms(
                claude: '2.1.300 (Claude Code)',
                codex: 'codex-cli 0.169.0',
              ),
            );
            world = await PauseWorld.start(
              builder,
              core: core,
              versions: versions,
              waitForCore: false,
            );
            await until(() => core.subscribers.isNotEmpty);
          });

          test(
            'when its agents\' service stops, as the server\'s stop stops it, '
            'then its moves onto a newer version say they never followed the agents.',
            () async {
              await world.agents.close();
              await until(
                () => world.logLines.any(
                  (line) => line.startsWith(
                    'could not follow the agents\' versions',
                  ),
                ),
              );

              expect(
                world.logLines.where(
                  (line) => line.startsWith(
                    'could not follow the agents\' versions',
                  ),
                ),
                [
                  'could not follow the agents\' versions: '
                      'the server stopped before its state was whole',
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
