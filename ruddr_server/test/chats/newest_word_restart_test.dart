import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/model_lists.dart' show ModelLists;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart'
    show LaunchChoices;
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart' show grokPicked;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart'
    show claudeReply, claudeTurnEnd, codexSettings;
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// Claude's Haiku and Opus, at low or high; Codex's luna and terra; Grok's 4.7
/// at 256k and at 500k.
const listed = '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high]
codex:
  models:
    luna: gpt-6-luna
    terra: gpt-6.1-terra
  efforts: [low, high]
grok:
  models:
    4.7 256k: grok-4.7[context=256k]
    4.7 500k: grok-4.7[context=500k]
  efforts: [low, high]
''';

/// A pick's waits here: its compaction's end isn't seen, and its agent has all
/// the time it needs to name what it runs on.
const _picking = (
  compactionLimit: Duration(milliseconds: 300),
  takeWithin: Duration(minutes: 10),
);

/// What an agent runs on is the newest word of it, whoever says it, through a
/// restart of this PC or of hc before its next answer (S989; SPEC §8.6, a
/// resume comes back as the session ran): what its status line named after your
/// pick or your own `/model`, where its last answer is older, and that answer
/// where it's newer. A pick that never reached it goes in as it comes back, and
/// one it took unheard, as its status line says, stands as any it took.
void main() {
  withServerpod(
    'What an agent runs on, picked at its rest, through a restart',
    (builder, _) {
      /// A Claude agent of [session] in [world], on [model] at [effort], at
      /// rest, its last answer there and its status line naming them.
      Future<AgentView> claudeAtRest(
        PauseWorld world,
        String session, {
        required String model,
        required String effort,
      }) async {
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 2));
        final agent = await claudeIn(
          world,
          session: session,
          model: model,
          effort: effort,
          state: 'idle',
          replyModel: model,
          lines: [
            claudeReply(
              'answer-$session',
              'It passes.',
              at,
              tokens: 41000,
              model: model,
              requestedModel: model,
              effort: effort,
            ),
            claudeTurnEnd('answer-end-$session', at),
          ],
        );
        await statusLine(world, agent, model: model, effort: effort);
        return agent;
      }

      /// Your pick of [model] at [effort], once [agent] took it and its chat's
      /// line says so.
      Future<void> picked(
        PauseWorld world,
        AgentView agent,
        String model,
        String effort,
      ) async {
        await world.picks!.pick(agent.chatId, model: model, effort: effort);
        await until(
          () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
          what: 'its agent on your pick',
        );
      }

      /// The server started again on what [before], stopped, left, on [models],
      /// once this PC restarted.
      Future<PauseWorld> afterThePcRestarted(
        PauseWorld before,
        ModelLists models,
      ) async {
        await before.close();
        before.terminals.restartedPc();
        final world = await PauseWorld.start(
          builder,
          core: before.core,
          terminals: before.terminals,
          waitForCore: false,
          models: models,
          picking: _picking,
        );
        await untilDone(world.list.ready, 'the list');
        return world;
      }

      /// What [agent]'s status line names once the server [world] is stopped,
      /// [model] at [effort], labelled as that server went, its chat's row not
      /// having it.
      void namesUnheard(
        PauseWorld world,
        AgentView agent, {
        required String model,
        required String effort,
      }) => world.terminals.label(agent.id, {
        'ruddr.model': model,
        'ruddr.effort': effort,
        'ruddr.model-at': DateTime.now().toUtc().toIso8601String(),
      });

      /// What the last launch of [chatId]'s agent named, once you resumed it.
      Future<LaunchChoices> resumed(PauseWorld world, int chatId) async {
        await untilDone(world.agents.resume(chatId), 'its agent back');
        return LaunchRecipe.choicesIn(
          world.chatOf(chatId).agentKind,
          world.runsOf(chatId).last,
        );
      }

      /// The model and effort chat [chatId]'s row says.
      (String?, String?) says(PauseWorld world, int chatId) {
        final runsOn = world.list.rowOf(chatId)?.runsOn;
        return (runsOn?.model, runsOn?.effort);
      }

      group(
        'Given a Claude agent at rest, its last answer on Haiku at low, which has taken your pick of Opus at high since, '
        'and the server started again after this PC restarted,',
        () {
          late PauseWorld world;
          late int chatId;

          setUpAll(() async {
            final models = await listing(listed);
            final before = await PauseWorld.start(
              builder,
              models: models,
              picking: _picking,
            );
            final agent = await claudeAtRest(
              before,
              's989-picked',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            chatId = agent.chatId;
            takesPicks(before, agent);
            await picked(before, agent, 'Opus', 'high');
            world = await afterThePcRestarted(before, models);
          });

          group('when you resume it,', () {
            late LaunchChoices launched;

            setUpAll(() async {
              launched = await resumed(world, chatId);
            });

            test('then it comes back on Opus at high, your pick.', () {
              expect(launched, (
                model: 'claude-opus-5-5',
                effort: 'high',
                permissionMode: null,
              ));
            });

            test('then its row says Opus at high.', () {
              expect(says(world, chatId), ('Opus', 'high'));
            });
          });
        },
      );

      group(
        'Given a Claude agent at rest that took your pick of Opus at high, then, the server stopped, answered on Haiku at high, as after a /model you typed in its terminal, '
        'and the server started again after this PC restarted,',
        () {
          late PauseWorld world;
          late int chatId;

          setUpAll(() async {
            final models = await listing(listed);
            final before = await PauseWorld.start(
              builder,
              models: models,
              picking: _picking,
            );
            final agent = await claudeAtRest(
              before,
              's989-answered',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            chatId = agent.chatId;
            takesPicks(before, agent);
            await picked(before, agent, 'Opus', 'high');
            final transcript = transcriptOf(before, agent);
            await before.close();
            final at = DateTime.now().toUtc();
            await appendLines(transcript, [
              claudeReply(
                'answer-away',
                'Done.',
                at,
                tokens: 42000,
                model: 'claude-haiku-5-5',
                requestedModel: 'claude-haiku-5-5',
                effort: 'high',
              ),
              claudeTurnEnd('answer-away-end', at),
            ]);
            world = await afterThePcRestarted(before, models);
          });

          test(
            'when you resume it, '
            'then it comes back on Haiku at high, as it last answered, following Opus no more.',
            () async {
              expect(await resumed(world, chatId), (
                model: 'claude-haiku-5-5',
                effort: 'high',
                permissionMode: null,
              ));
            },
          );
        },
      );

      group(
        'Given a Claude agent at rest on Opus at low, whose status line named Opus at high as the server stopped, its row not having it, and which answered on Opus after that, its reply naming no effort, '
        'and the server started again after this PC restarted,',
        () {
          late PauseWorld world;
          late int chatId;

          setUpAll(() async {
            final models = await listing(listed);
            final before = await PauseWorld.start(
              builder,
              models: models,
              picking: _picking,
            );
            final agent = await claudeAtRest(
              before,
              's989-no-effort',
              model: 'claude-opus-5-5',
              effort: 'low',
            );
            chatId = agent.chatId;
            final transcript = transcriptOf(before, agent);
            await before.close();
            namesUnheard(
              before,
              agent,
              model: 'claude-opus-5-5',
              effort: 'high',
            );
            final at = DateTime.now().toUtc().add(
              const Duration(milliseconds: 1),
            );
            await appendLines(transcript, [
              claudeReply(
                'answer-no-effort',
                'Done.',
                at,
                tokens: 42000,
                model: 'claude-opus-5-5',
                requestedModel: 'claude-opus-5-5',
              ),
              claudeTurnEnd('answer-no-effort-end', at),
            ]);
            world = await afterThePcRestarted(before, models);
          });

          test(
            'when you resume it, '
            'then it comes back on Opus at high, the newest word of its effort.',
            () async {
              expect(await resumed(world, chatId), (
                model: 'claude-opus-5-5',
                effort: 'high',
                permissionMode: null,
              ));
            },
          );
        },
      );

      group(
        'Given a Claude agent at rest on Opus 5.5 at low, which follows Opus, your pick of Opus at high typed into it, and its status line naming it as the server stopped, before Ruddr heard, '
        'and the server started again after this PC restarted, models.yaml naming Opus 5.6 by then,',
        () {
          late PauseWorld world;
          late int chatId;

          setUpAll(() async {
            final before = await PauseWorld.start(
              builder,
              models: await listing(listed),
              // Its server stops well before.
              picking: (
                compactionLimit: _picking.compactionLimit,
                takeWithin: const Duration(seconds: 5),
              ),
            );
            final agent = await claudeAtRest(
              before,
              's989-unheard',
              model: 'claude-opus-5-5',
              effort: 'low',
            );
            chatId = agent.chatId;
            before.terminals.answeringSend = (terminal, text) {
              if (text == '/compact') unawaited(compacting(before, agent));
            };
            await before.picks!.pick(chatId, model: 'Opus', effort: 'high');
            await until(
              () => before.typedInto(agent.id).contains('/effort high'),
              what: 'your pick typed into it',
            );
            await before.close();
            namesUnheard(
              before,
              agent,
              model: 'claude-opus-5-5',
              effort: 'high',
            );
            world = await afterThePcRestarted(
              before,
              await listing(
                listed.replaceAll('claude-opus-5-5', 'claude-opus-5-6'),
              ),
            );
          });

          group('when you resume it, and its agent is back at rest,', () {
            late LaunchChoices launched;

            setUpAll(() async {
              launched = await resumed(world, chatId);
              await world.status(world.agentOf(chatId)!.id, 'idle');
              await until(
                () => !world.agents.rowOf(chatId)!.resuming,
                what: 'its resume over',
              );
            });

            test(
              'then it comes back on Opus 5.6, its tab\'s newest, at high as you picked.',
              () {
                expect(launched, (
                  model: 'claude-opus-5-6',
                  effort: 'high',
                  permissionMode: null,
                ));
              },
            );

            test('then its row says Opus at high, with no pick waiting.', () {
              expect(
                [says(world, chatId), world.agents.pickOf(chatId)],
                [('Opus', 'high'), null],
              );
            });
          });
        },
      );

      group(
        'Given a Claude agent at rest, its last answer on Opus at high, which has moved to Haiku at low since, by a /model and an /effort you typed in its terminal, '
        'and the server started again after this PC restarted,',
        () {
          late PauseWorld world;
          late int chatId;

          setUpAll(() async {
            final models = await listing(listed);
            final before = await PauseWorld.start(
              builder,
              models: models,
              picking: _picking,
            );
            final agent = await claudeAtRest(
              before,
              's989-typed',
              model: 'claude-opus-5-5',
              effort: 'high',
            );
            chatId = agent.chatId;
            await statusLine(
              before,
              agent,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world = await afterThePcRestarted(before, models);
          });

          test(
            'when you resume it, '
            'then it comes back on Haiku at low, as you typed.',
            () async {
              expect(await resumed(world, chatId), (
                model: 'claude-haiku-5-5',
                effort: 'low',
                permissionMode: null,
              ));
            },
          );
        },
      );

      group(
        'Given a Claude agent at rest that follows Opus, its last answer on Opus 5.5 at low, which has taken your pick of Opus at high since, '
        'and the server started again after this PC restarted, models.yaml naming Opus 5.6 by then,',
        () {
          late PauseWorld world;
          late int chatId;

          setUpAll(() async {
            final before = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: _picking,
            );
            final agent = await claudeAtRest(
              before,
              's989-tab',
              model: 'claude-opus-5-5',
              effort: 'low',
            );
            chatId = agent.chatId;
            takesPicks(before, agent);
            await picked(before, agent, 'Opus', 'high');
            world = await afterThePcRestarted(
              before,
              await listing(
                listed.replaceAll('claude-opus-5-5', 'claude-opus-5-6'),
              ),
            );
          });

          test(
            'when you resume it, '
            'then it comes back on Opus 5.6, at high as you picked.',
            () async {
              expect(await resumed(world, chatId), (
                model: 'claude-opus-5-6',
                effort: 'high',
                permissionMode: null,
              ));
            },
          );
        },
      );

      group(
        'Given a Claude agent at work on Haiku at low, your pick of Opus at high waiting for its rest, '
        'and the server started again after this PC restarted,',
        () {
          late PauseWorld world;
          late int chatId;

          setUpAll(() async {
            final models = await listing(listed);
            final before = await PauseWorld.start(
              builder,
              models: models,
              picking: _picking,
            );
            final agent = await claudeAtRest(
              before,
              's989-waiting',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            chatId = agent.chatId;
            await before.status(agent.id, 'working');
            await before.picks!.pick(chatId, model: 'Opus', effort: 'high');
            world = await afterThePcRestarted(before, models);
          });

          test(
            'when you resume it, '
            'then it comes back on Opus at high, your pick.',
            () async {
              expect(await resumed(world, chatId), (
                model: 'claude-opus-5-5',
                effort: 'high',
                permissionMode: null,
              ));
            },
          );
        },
      );

      group(
        'Given a Claude agent at rest on Haiku at low, your pick of Opus at high typed into it, and its status line not naming it yet,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(listed),
              picking: _picking,
            );
            agent = await claudeAtRest(
              world,
              's989-typing',
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            world.terminals.answeringSend = (terminal, text) {
              if (text == '/compact') unawaited(compacting(world, agent));
            };
            await world.picks!.pick(
              agent.chatId,
              model: 'Opus',
              effort: 'high',
            );
            await until(
              () =>
                  world.typedInto(agent.id).contains('/model claude-opus-5-5'),
              what: 'your pick typed into it',
            );
          });

          group('when hc restarts under the server, and you resume it,', () {
            late RunsOn? waiting;
            late LaunchChoices launched;

            setUpAll(() async {
              world.terminals.stoppedByRestart(agent.id);
              await world.agents.until(
                agent.chatId,
                (record) => record.stand is m.Paused,
                timeout: hangAfter,
              );
              waiting = world.agents.pickOf(agent.chatId);
              launched = await resumed(world, agent.chatId);
            });

            test('then your pick waits on its row till then.', () {
              expect((waiting?.model, waiting?.effort), ('Opus', 'high'));
            });

            test('then it comes back on Opus at high.', () {
              expect(launched, (
                model: 'claude-opus-5-5',
                effort: 'high',
                permissionMode: null,
              ));
            });
          });
        },
      );

      group(
        'Given a Codex agent at rest on luna at low, which has taken your pick of terra at high since its last turn, '
        'and the server started again after this PC restarted,',
        () {
          late PauseWorld world;
          late int chatId;

          setUpAll(() async {
            final models = await listing(listed);
            final before = await PauseWorld.start(
              builder,
              models: models,
              picking: _picking,
            );
            final agent = await codexIn(
              before,
              session: 's989-codex',
              model: 'gpt-6-luna',
              effort: 'low',
              state: 'idle',
            );
            chatId = agent.chatId;
            final transcript = transcriptOf(before, agent);
            before.terminals.answeringSend = (terminal, text) async {
              if (text == '/compact') unawaited(compacting(before, agent));
              if (text.startsWith('/model ')) {
                await appendLines(transcript, [
                  codexSettings('gpt-6.1-terra', 'high', DateTime.now()),
                ]);
              }
            };
            await picked(before, agent, 'terra', 'high');
            world = await afterThePcRestarted(before, models);
          });

          test(
            'when you resume it, '
            'then it comes back on terra at high, your pick.',
            () async {
              expect(await resumed(world, chatId), (
                model: 'gpt-6.1-terra',
                effort: 'high',
                permissionMode: null,
              ));
            },
          );
        },
      );

      group(
        'Given a Grok agent at rest on 4.7 256k at low, which has taken your pick of 4.7 500k at high since its last turn, '
        'and the server started again after this PC restarted,',
        () {
          late PauseWorld world;
          late int chatId;

          setUpAll(() async {
            final models = await listing(listed);
            final before = await PauseWorld.start(
              builder,
              models: models,
              picking: _picking,
            );
            final agent = await grokIn(
              before,
              session: 's989-grok',
              model: 'grok-4.7[context=256k]',
              effort: 'low',
              state: 'idle',
            );
            chatId = agent.chatId;
            final transcript = transcriptOf(before, agent);
            before.terminals.answeringSend = (terminal, text) async {
              if (text == '/compact') unawaited(compacting(before, agent));
              if (text.startsWith('/model ')) {
                await appendLines(transcript, [
                  grokPicked(
                    's989-grok',
                    2,
                    DateTime.now(),
                    model: 'grok-4.7[context=500k]',
                    effort: 'high',
                  ),
                ]);
              }
            };
            await picked(before, agent, '4.7 500k', 'high');
            world = await afterThePcRestarted(before, models);
          });

          test(
            'when you resume it, '
            'then it comes back on its session as that ran, naming no model, and its row says 4.7 500k at high, your pick.',
            () async {
              final launched = await resumed(world, chatId);

              expect(
                [launched.model, says(world, chatId)],
                [
                  null,
                  ('4.7 500k', 'high'),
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
