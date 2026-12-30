import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart'
    show grokPicked, grokReply, grokTurn, grokUser;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart' show modelWindow, weekWindow;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/limit_world.dart';
import 'support/pick_fixtures.dart' show listing;
import 'support/resume_world.dart';

/// What goes by the model a lost agent ran on waits for that agent's own
/// transcript to say it (S987), as its launch does: whether a model you pick is
/// another than the one its plan refused (S506), and whether its limit has room
/// (S500). Its row says the model it last kept meanwhile, which may be another.
/// So as the server starts again, and as hc alone does, the server open still.
void main() {
  withServerpod(
    'What goes by the model a restart\'s lost agent ran on',
    (builder, _) {
      /// A Claude agent of [session] on Main in [world], at rest, launched on
      /// Fable, as its status line says, and last answering on Opus a minute
      /// later, unheard; then stopped at 09:00 on Dec 8 by its week's limit
      /// until [reset], and waiting for it.
      Future<({String agentId, int chatId, String path})> waitingForTheWeek(
        LimitWorld world,
        String session, {
        required DateTime reset,
      }) async {
        final agent = await world.chatOn(
          'Main',
          session,
          model: 'claude-fable-5-2',
        );
        // As Claude's status line labels it once its launch is in.
        world.machine.terminals.label(agent.agentId, {
          LaunchRecipe.modelLabel: 'claude-fable-5-2',
          LaunchRecipe.modelAtLabel: world.clock.now().toIso8601String(),
        });
        await hcHolds(
          world.chats.chats.agents.gateway,
          address: agent.agentId,
          shows: (terminal) =>
              terminal.labels.containsKey(LaunchRecipe.modelAtLabel),
          what: 'its status line\'s labels',
        );
        world.clock.moveTo(world.clock.now().add(const Duration(minutes: 1)));
        await world.chats.writes(agent.path, [
          claudeReply(
            'answer',
            'It passes.',
            world.clock.now(),
            tokens: 41000,
            model: 'claude-opus-5-5',
            requestedModel: 'claude-opus-5-5',
          ),
          claudeTurnEnd('answer-end', world.clock.now()),
        ]);
        final at = DateTime.utc(2026, 12, 8, 9);
        world.clock.moveTo(at);
        await world.limitOf(
          agent,
          id: 'week-limit',
          at: at,
          resetsAt: reset,
          rateLimitType: 'seven_day',
        );
        await until(
          () =>
              world.chats.interruptionOf(agent.chatId)?.nextTryAt ==
              reset.add(const Duration(minutes: 1)),
          what: 'its wait for the week',
        );
        return agent;
      }

      group(
        'Given a Grok agent whose row says 4.7 256k at low, whose session had moved onto GPT-6 Luna, and which waits for you since hc said its plan doesn\'t include GPT-6 Luna, '
        'and the server started again after this PC restarted, its row read and what it ran on still being read,',
        () {
          late ResumeWorld world;
          late int chatId;
          late int other;
          late Completer<void> read;

          setUp(() async {
            final models = await listing('''
grok:
  models:
    GPT-6 Luna: gpt-6-luna
    4.7 256k: grok-4.7[context=256k]
  efforts: [low, medium, high]
''');
            // hc dates its words by the machine's clock.
            final at = DateTime.fromMillisecondsSinceEpoch(
              DateTime.now().millisecondsSinceEpoch ~/ 1000 * 1000,
              isUtc: true,
            );
            final before = await ResumeWorld.start(
              builder,
              clock: FakeClock(at),
              models: models,
            );
            final agent = await before.idleAgent(
              's987-not-in-plan',
              kind: AgentKind.grok,
              model: 'grok-4.7[context=256k]',
              effort: 'low',
            );
            chatId = agent.chatId;
            await before.writes(agent.path, [
              grokUser('s987-not-in-plan', 0, 'Ready?', at),
              grokReply('s987-not-in-plan', 1, 'Ready.', at),
              grokTurn('s987-not-in-plan', 1, at),
            ]);
            await before.readThrough(chatId, agent.path);
            other = (await before.idleAgent(
              's987-beside',
              kind: AgentKind.grok,
              model: 'grok-4.7[context=256k]',
              effort: 'low',
            )).chatId;
            await before.status(agent.agentId, 'working');
            await before.status(
              agent.agentId,
              'error',
              msg:
                  'GPT-6 Luna is not included in your weekly usage: '
                  'Buy credits or switch to a Grok model to continue.',
            );
            await until(
              () => before.interruptionOf(chatId)?.waitsForYouSince != null,
              what: 'its wait for you',
            );
            await before.close();
            await appendLines(agent.path, [
              grokPicked(
                's987-not-in-plan',
                2,
                at,
                model: 'gpt-6-luna',
                effort: 'low',
              ),
            ]);
            before.chats.terminals.restartedPc();
            read = Completer<void>();
            world = await ResumeWorld.start(
              builder,
              clock: before.clock,
              core: before.chats.core,
              terminals: before.chats.terminals,
              models: models,
              waitsForHc: false,
              picksWithin: const Duration(seconds: 10),
              ranOnPace: (id) => id == chatId ? read.future : Future.value(),
            );
            // Before its world closes, which waits for it.
            addTearDown(() {
              if (!read.isCompleted) read.complete();
            });
            await untilDone(world.chats.agents.ready, 'the server\'s state');
            await untilDone(
              world.chats.list.readOnce(chatId),
              'its row\'s own read',
            );
          });

          /// Your pick of [model] at medium for it, then one for the other
          /// agent and a Resume all, both made after it and done before what
          /// it ran on is read.
          Future<void> pickedThenRead(String model) async {
            final picking = world.picks!.pick(
              chatId,
              model: model,
              effort: 'medium',
            );
            await world.picks!.pick(
              other,
              model: 'GPT-6 Luna',
              effort: 'medium',
            );
            await world.resume.resumeAll();
            read.complete();
            await untilDone(picking, 'your pick');
          }

          test(
            'when you pick 4.7 256k at medium, the model its row says, and what it ran on is then read, '
            'then it comes back on 4.7 256k at medium, on its session, by itself.',
            () async {
              await pickedThenRead('4.7 256k');
              await until(
                () => world.runsFor(chatId).length == 2,
                what: 'its launch on your pick',
              );

              expect(
                world.runsFor(chatId).last,
                containsAllInOrder([
                  '-m',
                  'grok-4.7[context=256k]',
                  '--effort',
                  'medium',
                  '--resume',
                  's987-not-in-plan',
                ]),
              );
            },
          );

          test(
            'when you pick GPT-6 Luna at medium, and what it ran on is then read, and the server is watched as long as a test watches for what must not happen, '
            'then it isn\'t launched, and waits for you still, as its plan doesn\'t include that one.',
            () async {
              await pickedThenRead('GPT-6 Luna');
              try {
                await until(
                  () => world.runsFor(chatId).length > 1,
                  within: absentFor,
                  what: 'a launch of it',
                );
              } on TimeoutException {
                // None came, as none should.
              }

              expect(
                [
                  world.runsFor(chatId).length,
                  world.interruptionOf(chatId)?.waitsForYouSince != null,
                  world.chats.list.rowOf(chatId)?.pick?.model,
                ],
                [1, true, 'GPT-6 Luna'],
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent whose row says Fable, which last answered on Opus, and which waits for its account\'s week, used up at 09:00 on Dec 8 until Dec 10 at 14:00, '
        'and the server started again at 10:00 after this PC restarted, what it ran on still being read,',
        () {
          final reset = DateTime.utc(2026, 12, 10, 14);
          late LimitWorld world;
          late int chatId;
          late Completer<void> read;

          setUpAll(() async {
            final clock = FakeClock(DateTime.utc(2026, 12, 8, 8, 55));
            world = await LimitWorld.start(
              builder,
              clock: clock,
              main: [weekWindow(used: 100, resetsAt: reset)],
              models: await listing(
                'claude:\n  models:\n    Opus: claude-opus-5-5\n    Fable: claude-fable-5-2\n',
              ),
            );
            chatId = (await waitingForTheWeek(
              world,
              's987-week',
              reset: reset,
            )).chatId;
            await world.chats.close();
            world.machine.terminals.restartedPc();
            clock.moveTo(DateTime.utc(2026, 12, 8, 10));
            read = Completer<void>();
            await world.restartChats(ranOnPace: (_) => read.future);
            // Before its world closes, which waits for it.
            addTearDown(() {
              if (!read.isCompleted) read.complete();
            });
            await untilDone(
              world.chats.chats.agents.ready,
              'the server\'s state',
            );
          });

          test(
            'when its account reads its week 20% used and Fable\'s used up until that same day, and what it ran on is then read, '
            'then it comes back at once on Opus, whose week has room, on its session.',
            () async {
              await world.readMain([
                weekWindow(used: 20, resetsAt: reset),
                modelWindow('Fable', used: 100, resetsAt: reset),
              ]);
              // Auto resume's turns until now are over.
              await world.chats.resume.resumeAll();
              read.complete();
              await until(
                () => world.chats.runsFor(chatId).length == 2,
                what: 'its launch',
              );

              expect(
                world.chats.runsFor(chatId).last,
                containsAllInOrder([
                  '--model',
                  'claude-opus-5-5',
                  '--resume',
                  's987-week',
                ]),
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent whose row says Fable, which last answered on Opus, and which waits for its account\'s week, used up at 09:00 on Dec 8 until Dec 10 at 14:00, '
        'and hc restarted since, the server open still, what the agent ran on still being read,',
        () {
          final reset = DateTime.utc(2026, 12, 10, 14);
          late LimitWorld world;
          late int chatId;
          late Completer<void> read;

          setUp(() async {
            read = Completer<void>();
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 12, 8, 8, 55)),
              main: [weekWindow(used: 100, resetsAt: reset)],
              models: await listing(
                'claude:\n  models:\n    Opus: claude-opus-5-5\n    Fable: claude-fable-5-2\n',
              ),
              ranOnPace: (_) => read.future,
            );
            // Before its world closes, which waits for it.
            addTearDown(() {
              if (!read.isCompleted) read.complete();
            });
            final agent = await waitingForTheWeek(
              world,
              's987-hc-week',
              reset: reset,
            );
            chatId = agent.chatId;
            world.machine.terminals.stoppedByRestart(agent.agentId);
            await until(
              () =>
                  world.chats.chats.agents.recordOf(chatId)?.stand is m.Paused,
              what: 'its terminal gone',
            );
          });

          test(
            'when its account reads at 10:00 its week 20% used and Fable\'s used up until Dec 12, and what it ran on is then read, '
            'then it comes back at once on Opus, whose week has room, on its session.',
            () async {
              // A read after its limit, as only that ends its wait.
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 10));
              await world.readMain([
                weekWindow(used: 20, resetsAt: reset),
                modelWindow(
                  'Fable',
                  used: 100,
                  resetsAt: DateTime.utc(2026, 12, 12, 14),
                ),
              ]);
              // Auto resume's turns until now are over.
              await world.chats.resume.resumeAll();
              final launchedBefore = world.chats.runsFor(chatId).length;
              read.complete();
              await until(
                () => world.chats.runsFor(chatId).length == 2,
                what: 'its launch',
              );

              expect(
                [launchedBefore, world.chats.runsFor(chatId).last],
                [
                  1,
                  containsAllInOrder([
                    '--model',
                    'claude-opus-5-5',
                    '--resume',
                    's987-hc-week',
                  ]),
                ],
              );
            },
          );

          test(
            'when its account reads Fable\'s week used up until Dec 12, the week\'s reset comes, its try\'s time a minute later, and what it ran on is then read, '
            'then it comes back on Opus, on its session, and not before that read.',
            () async {
              await world.readMain([
                weekWindow(used: 100, resetsAt: reset),
                modelWindow(
                  'Fable',
                  used: 100,
                  resetsAt: DateTime.utc(2026, 12, 12, 14),
                ),
              ]);
              await world.chats.resume.resumeAll();
              world.clock.moveTo(reset.add(const Duration(minutes: 1)));
              await world.chats.resume.resumeAll();
              final launchedBefore = world.chats.runsFor(chatId).length;
              read.complete();
              await until(
                () => world.chats.runsFor(chatId).length == 2,
                what: 'its launch',
              );

              expect(
                [launchedBefore, world.chats.runsFor(chatId).last],
                [
                  1,
                  containsAllInOrder([
                    '--model',
                    'claude-opus-5-5',
                    '--resume',
                    's987-hc-week',
                  ]),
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
