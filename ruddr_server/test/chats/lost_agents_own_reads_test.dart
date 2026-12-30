import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/model_lists.dart' show ModelLists;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart' show Roles;
import 'package:ruddr_server/src/transcripts/launch_reads.dart'
    show LaunchChoices;
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart' show grokPicked;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart' show appendLines;
import '../transcripts/support/held_reads.dart';
import 'support/compaction_world.dart'
    show claudeReply, claudeTurnEnd, codexSettings;
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart' show listing, picking;
import 'support/relaunch_fixtures.dart';

/// After the PC restarts, the list and every press come at once, whatever the
/// reads of what each lost agent ran on take (S987; startup.md, *A server
/// restart is invisible unless it fails*): a chat says what its row kept until
/// its own transcript is read, and its agent alone comes back only then, on the
/// model and effort its session ran (S216). A press that goes by what one ran
/// on, as a pick of the model its row says, waits for that one's read too. In
/// each, one agent's transcript is held from being read, as reads take long
/// just after a PC starts.
void main() {
  withServerpod(
    'What a restart\'s lost agents ran on, agent by agent',
    (builder, _) {
      /// The transcript of [world]'s chat [chatId], its newest.
      Future<String> transcriptOf(PauseWorld world, int chatId) async =>
          (await world.transcripts.transcriptsOf(chatId)).last.path;

      /// [world]'s Claude agent of [session], launched on [model] at [effort],
      /// at rest, its last answer on [answeredOn] at [answeredAt].
      Future<AgentView> claudeAnswered(
        PauseWorld world,
        String session, {
        required String model,
        required String effort,
        required String answeredOn,
        required String answeredAt,
      }) {
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 2));
        return claudeIn(
          world,
          session: session,
          model: model,
          effort: effort,
          state: 'idle',
          lines: [
            claudeReply(
              'answer-$session',
              'It passes.',
              at,
              tokens: 41000,
              model: answeredOn,
              requestedModel: answeredOn,
              effort: answeredAt,
            ),
            claudeTurnEnd('answer-end-$session', at),
          ],
        );
      }

      /// The server started again on what [before], closed, left, once this PC
      /// restarted, and once it waits on a read of the transcript [held] holds;
      /// on [models], whose picks it takes, and [roles] when given.
      Future<PauseWorld> afterThePcRestarted(
        PauseWorld before, {
        required HeldReads held,
        ModelLists? models,
        Roles? roles,
      }) async {
        before.terminals.restartedPc();
        final world = await held.run(
          () => PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            waitForCore: false,
            models: models,
            roles: roles,
            picking: models == null ? null : picking,
          ),
        );
        // Before its world closes, which waits for its reads.
        addTearDown(held.release);
        await untilDone(held.held, 'the start to reach the held transcript');
        return world;
      }

      /// The reads of the transcript at [path], held from now until they're
      /// released, or the test or group is over.
      HeldReads holdingReadsOf(String path) => HeldReads(path)..hold();

      /// What each launch of [chatId]'s agent named, in order.
      List<LaunchChoices> launchesOf(PauseWorld world, int chatId) => [
        for (final argv in world.runsOf(chatId))
          LaunchRecipe.choicesIn(world.chatOf(chatId).agentKind, argv),
      ];

      /// The model and effort chat [chatId]'s row says now.
      (String?, String?) says(PauseWorld world, int chatId) {
        final runsOn = world.list.rowOf(chatId)?.runsOn;
        return (runsOn?.model, runsOn?.effort);
      }

      const kept = (model: 'haiku', effort: 'low', permissionMode: null);
      const ran = (
        model: 'claude-sonnet-5-5',
        effort: 'high',
        permissionMode: null,
      );

      group(
        'Given three Claude agents at rest, launched on haiku at low and last answering on claude-sonnet-5-5 at high, a fourth like them that you paused, '
        'and this PC restarted, ending all three,',
        () {
          late PauseWorld before;
          late AgentView first;
          late AgentView second;
          late AgentView third;
          late AgentView paused;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            Future<AgentView> answered(String session) => claudeAnswered(
              before,
              session,
              model: 'haiku',
              effort: 'low',
              answeredOn: 'claude-sonnet-5-5',
              answeredAt: 'high',
            );
            first = await answered('s987-first');
            second = await answered('s987-second');
            third = await answered('s987-third');
            paused = await answered('s987-paused');
            await before.pauses.pause(paused.chatId);
            await before.agents.until(
              paused.chatId,
              (record) => record.stand is m.Paused,
              timeout: hangAfter,
            );
          });

          group(
            'when the server starts again, the first one\'s transcript held from being read,',
            () {
              late HeldReads reads;
              late PauseWorld world;
              late (String?, String?) firstSaid;

              setUpAll(() async {
                reads = holdingReadsOf(
                  await transcriptOf(before, first.chatId),
                );
                await before.close();
                world = await afterThePcRestarted(before, held: reads);
                await untilDone(world.list.ready, 'the list');
                firstSaid = says(world, first.chatId);
                await until(
                  () =>
                      says(world, second.chatId) ==
                          ('claude-sonnet-5-5', 'high') &&
                      says(world, third.chatId) ==
                          ('claude-sonnet-5-5', 'high'),
                  what: 'the other two\'s rows to say what they ran on',
                );
              });

              test(
                'then the list comes, the first one\'s row saying haiku at low, as it was last known.',
                () {
                  expect(firstSaid, ('haiku', 'low'));
                },
              );

              group(
                'and you resume the other two and the paused one, and send the first one "Go on.",',
                () {
                  late bool waits;
                  late List<LaunchChoices> firstLaunches;

                  setUpAll(() async {
                    await untilDone(
                      Future.wait([
                        for (final agent in [second, third, paused])
                          world.agents.resume(agent.chatId),
                      ]),
                      'the three back',
                    );
                    waits = await untilDone(
                      world.agents.sendToChat(first.chatId, 'Go on.'),
                      'your message taken',
                    );
                    await world.agents.until(
                      first.chatId,
                      (record) => record.stand is m.Moving,
                      timeout: hangAfter,
                    );
                    firstLaunches = launchesOf(world, first.chatId);
                  });

                  test(
                    'then the three come back on claude-sonnet-5-5 at high.',
                    () {
                      expect(
                        [
                          for (final agent in [second, third, paused])
                            launchesOf(world, agent.chatId),
                        ],
                        [
                          [kept, ran],
                          [kept, ran],
                          [kept, ran],
                        ],
                      );
                    },
                  );

                  test(
                    'then your message waits for the first one, which isn\'t launched again yet.',
                    () {
                      expect(
                        [waits, firstLaunches],
                        [
                          true,
                          [kept],
                        ],
                      );
                    },
                  );

                  group('and its transcript is then read,', () {
                    setUpAll(() async {
                      reads.release();
                      await until(
                        () => launchesOf(world, first.chatId).length > 1,
                        what: 'the first one launched again',
                      );
                    });

                    test(
                      'then it comes back on claude-sonnet-5-5 at high, never on the haiku its row kept.',
                      () {
                        expect(launchesOf(world, first.chatId), [kept, ran]);
                      },
                    );
                  });
                },
              );
            },
          );
        },
      );

      group(
        'Given two Claude agents at rest, launched on haiku at low, the first last answering on claude-sonnet-5-5 at high, '
        'and the server started again after this PC restarted, its list served and the first one\'s transcript held from being read,',
        () {
          late HeldReads reads;
          late PauseWorld world;
          late AgentView first;
          late List<int> ids;

          setUp(() async {
            final before = await PauseWorld.start(builder);
            first = await claudeAnswered(
              before,
              's987-row-first',
              model: 'haiku',
              effort: 'low',
              answeredOn: 'claude-sonnet-5-5',
              answeredAt: 'high',
            );
            final second = await claudeAnswered(
              before,
              's987-row-second',
              model: 'haiku',
              effort: 'low',
              answeredOn: 'haiku',
              answeredAt: 'low',
            );
            ids = [first.chatId, second.chatId];
            reads = holdingReadsOf(await transcriptOf(before, first.chatId));
            await before.close();
            world = await afterThePcRestarted(before, held: reads);
            await untilDone(world.list.ready, 'the list');
          });

          test(
            'when that transcript is read, '
            'then its row says claude-sonnet-5-5 at high, in the place it had, its agent paused still and not launched.',
            () async {
              List<int> places() => [
                for (final row in world.list.rows)
                  if (ids.contains(row.chatId)) row.chatId,
              ];
              final (saidBefore, placesBefore) = (
                says(world, first.chatId),
                places(),
              );

              reads.release();
              await until(
                () => says(world, first.chatId) != saidBefore,
                what: 'its row to say another',
              );

              expect(
                [
                  saidBefore,
                  says(world, first.chatId),
                  places(),
                  world.list.rowOf(first.chatId)?.pausedAt != null,
                  launchesOf(world, first.chatId),
                ],
                [
                  ('haiku', 'low'),
                  ('claude-sonnet-5-5', 'high'),
                  placesBefore,
                  true,
                  [kept],
                ],
              );
            },
          );
        },
      );

      group(
        'Given two Claude agents at rest, launched on Haiku at low, the first last answering on Sonnet at high, '
        'and the server started again after this PC restarted, its list served and the first one\'s transcript held from being read,',
        () {
          late HeldReads reads;
          late PauseWorld world;
          late AgentView first;
          late AgentView second;

          setUp(() async {
            final models = await listing('''
claude:
  models:
    Haiku: claude-haiku-5-5
    Sonnet: claude-sonnet-5-5
  efforts: [low, high]
''');
            final before = await PauseWorld.start(builder, models: models);
            first = await claudeAnswered(
              before,
              's987-pick-first',
              model: 'claude-haiku-5-5',
              effort: 'low',
              answeredOn: 'claude-sonnet-5-5',
              answeredAt: 'high',
            );
            second = await claudeAnswered(
              before,
              's987-pick-second',
              model: 'claude-haiku-5-5',
              effort: 'low',
              answeredOn: 'claude-haiku-5-5',
              answeredAt: 'low',
            );
            reads = holdingReadsOf(await transcriptOf(before, first.chatId));
            await before.close();
            world = await afterThePcRestarted(
              before,
              held: reads,
              models: models,
            );
            await untilDone(world.list.ready, 'the list');
          });

          test(
            'when you pick Haiku at low for it, as its row says, then Sonnet at high for the second, and that transcript is then read, and you resume it, '
            'then it comes back on Haiku at low, your pick.',
            () async {
              final saidBefore = says(world, first.chatId);
              final pick = world.agents.pick(
                first.chatId,
                model: 'Haiku',
                effort: 'low',
              );
              // Asked after it, so decided after it where that one waits for
              // nothing.
              await untilDone(
                world.agents.pick(
                  second.chatId,
                  model: 'Sonnet',
                  effort: 'high',
                ),
                'the second one\'s pick',
              );
              reads.release();
              await untilDone(pick, 'the first one\'s pick');
              await untilDone(
                world.agents.resume(first.chatId),
                'its agent back',
              );

              expect(
                [saidBefore, launchesOf(world, first.chatId).last],
                [
                  ('Haiku', 'low'),
                  (
                    model: 'claude-haiku-5-5',
                    effort: 'low',
                    permissionMode: null,
                  ),
                ],
              );
            },
          );

          test(
            'when you pick Sonnet at high for it, and that transcript is then read, '
            'then its row says Sonnet at high, with no pick waiting, as it ran on that already.',
            () async {
              final pick = world.agents.pick(
                first.chatId,
                model: 'Sonnet',
                effort: 'high',
              );
              reads.release();
              await untilDone(pick, 'your pick');
              await until(
                () => says(world, first.chatId) == ('Sonnet', 'high'),
                what: 'its row to say what it ran on',
              );

              expect(world.list.rowOf(first.chatId)?.pick, isNull);
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude, back since this PC restarted, and its members first and second, on Claude, both last answering on Sonnet at high, '
        'and the first one\'s transcript held from being read as the server started again,',
        () {
          late HeldReads reads;
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView first;

          setUp(() async {
            final models = await listing('''
claude:
  models:
    Haiku: claude-haiku-5-5
    Sonnet: claude-sonnet-5-5
  efforts: [low, high]
''');
            final roles = await teamRoles();
            final before = await PauseWorld.start(
              builder,
              models: models,
              roles: roles,
            );
            coordinator = await claudeIn(
              before,
              session: 's987-lead',
              state: 'idle',
            );
            Future<AgentView> member(String name) async {
              final agent = await memberIn(
                before,
                coordinator,
                role: 'implementer',
                task: 'Fix the parser',
                session: 's987-member-$name',
                name: name,
              );
              final at = DateTime.now().toUtc();
              await appendLines(await transcriptOf(before, agent.chatId), [
                claudeReply(
                  'answer-$name',
                  'It passes.',
                  at,
                  tokens: 41000,
                  model: 'claude-sonnet-5-5',
                  requestedModel: 'claude-sonnet-5-5',
                  effort: 'high',
                ),
                claudeTurnEnd('answer-end-$name', at),
              ]);
              return agent;
            }

            first = await member('first');
            await member('second');
            reads = holdingReadsOf(await transcriptOf(before, first.chatId));
            await before.close();
            world = await afterThePcRestarted(
              before,
              held: reads,
              models: models,
              roles: roles,
            );
            await untilDone(world.list.ready, 'the list');
            await untilDone(
              world.agents.resume(coordinator.chatId),
              'the coordinator back',
            );
          });

          test(
            'when the coordinator picks Haiku for the first, naming no effort, then for the second, and that transcript is then read, '
            'then the first one\'s pick is Haiku at high, the effort it ran at.',
            () async {
              Future<String> picked(String name) => world.team.pick(
                tokenOf(world.core, coordinator.chatId),
                name,
                'Haiku',
              );
              final pick = picked('first');
              await untilDone(picked('second'), 'the second one\'s pick');
              reads.release();

              expect(
                await untilDone(pick, 'the first one\'s pick'),
                'first runs on Haiku · high from its next idle moment, chat '
                '${first.chatId}',
              );
            },
          );

          test(
            'when you save its team as a template, and that transcript is then read, '
            'then the template has both members on Sonnet at high.',
            () async {
              final saving = world.team.templateOf(coordinator.chatId, 'build');
              // Past what it waits for first, as it was asked before.
              await world.agents.untilRead();
              reads.release();
              final template = await untilDone(saving, 'the template');

              expect(
                [
                  for (final member in template.members)
                    (member.name, member.model, member.effort),
                ],
                [
                  ('first', 'Sonnet', 'high'),
                  ('second', 'Sonnet', 'high'),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Codex agent at rest, launched on gpt-6 at low, whose session moved onto gpt-6-luna at high once the server stopped, '
        'and the server started again after this PC restarted, its rollout held from being read,',
        () {
          late HeldReads reads;
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            final before = await PauseWorld.start(builder);
            agent = await codexIn(
              before,
              session: 's987-codex',
              model: 'gpt-6',
              effort: 'low',
              state: 'idle',
            );
            final path = await transcriptOf(before, agent.chatId);
            await before.close();
            await appendLines(path, [
              codexSettings('gpt-6-luna', 'high', DateTime.now()),
            ]);
            reads = holdingReadsOf(path);
            world = await afterThePcRestarted(before, held: reads);
            await untilDone(world.agents.ready, 'the server\'s state whole');
          });

          test(
            'when you resume it, and its rollout is then read, '
            'then it isn\'t launched before, and comes back on gpt-6-luna at high.',
            () async {
              final resuming = world.agents.resume(agent.chatId);
              await world.agents.until(
                agent.chatId,
                (record) => record.stand is m.Moving,
                timeout: hangAfter,
              );
              final launchedBefore = launchesOf(world, agent.chatId);
              reads.release();
              await untilDone(resuming, 'its agent back');

              expect(
                [launchedBefore, launchesOf(world, agent.chatId)],
                [
                  [(model: 'gpt-6', effort: 'low', permissionMode: null)],
                  [
                    (model: 'gpt-6', effort: 'low', permissionMode: null),
                    (model: 'gpt-6-luna', effort: 'high', permissionMode: null),
                  ],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Grok agent at rest, launched on grok-4.7[context=256k] at low, whose session moved onto grok-4.7[context=500k] at high once the server stopped, '
        'and the server started again after this PC restarted, its transcript held from being read,',
        () {
          late HeldReads reads;
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            final before = await PauseWorld.start(builder);
            agent = await grokIn(
              before,
              session: 's987-grok',
              model: 'grok-4.7[context=256k]',
              effort: 'low',
              state: 'idle',
            );
            final path = await transcriptOf(before, agent.chatId);
            await before.close();
            await appendLines(path, [
              grokPicked(
                's987-grok',
                2,
                DateTime.now(),
                model: 'grok-4.7[context=500k]',
                effort: 'high',
              ),
            ]);
            reads = holdingReadsOf(path);
            world = await afterThePcRestarted(before, held: reads);
            await untilDone(world.list.ready, 'the list');
          });

          test(
            'when you resume it, and its transcript is then read, '
            'then it isn\'t launched before, comes back on its session as that ran, naming no model, and its row says grok-4.7[context=500k] at high.',
            () async {
              final saidBefore = says(world, agent.chatId);
              final resuming = world.agents.resume(agent.chatId);
              await world.agents.until(
                agent.chatId,
                (record) => record.stand is m.Moving,
                timeout: hangAfter,
              );
              final launchedBefore = world.runsOf(agent.chatId).length;
              reads.release();
              await untilDone(resuming, 'its agent back');
              final launched = world.runsOf(agent.chatId);

              expect(
                [
                  saidBefore,
                  launchedBefore,
                  launched.length,
                  launched.last.contains('-m'),
                  says(world, agent.chatId),
                ],
                [
                  ('grok-4.7[context=256k]', 'low'),
                  1,
                  2,
                  false,
                  ('grok-4.7[context=500k]', 'high'),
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
