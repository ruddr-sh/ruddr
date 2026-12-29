import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show isResumeNote;
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart'
    show appendLines, fixtureLines, scratchFolder, writeLines;
import '../transcripts/support/goal_lines.dart'
    show grokGoal, grokGoalEnded, grokGoalStep;
import 'support/chat_world.dart';
import 'support/fake_clock.dart';
import 'support/pause_world.dart';
import 'support/resume_world.dart';
import 'support/sends.dart' show fateOnce;

/// A resume brings Grok's goal and loop back as they ran, and a stop of
/// its loop has its own line (S541; goals.md, A resume brings each back
/// as it ran; A pause, a resume, a clear or a stop shows as a line of its
/// own). Each loop of Grok's runs as a command of its process, which ends
/// with it, and a resume restores none (S530), so once its resumed agent
/// first rests, Ruddr types `/loop` again once, with its interval and its
/// words, or its words alone for one at its own pace; a restart that ended
/// nothing but that loop types no line of its own before it. Grok pauses
/// its active goal as its process ends, so Ruddr types `/goal resume` once
/// where its goal stood active then, whose line draws as the goal resumed,
/// by no one; a goal you paused stays paused. The await Grok ends its
/// loop's command with is that loop's stop line, by you in the turn your
/// Stop opened. The loops are S541's probe's (loop-again.jsonl,
/// wake-again.jsonl); the goal is made up.
void main() {
  withServerpod(
    'A resume of Grok\'s goal and loop',
    (builder, _) {
      const tick =
          'run the shell command `echo tick`, then reply with the word tick';
      const tock =
          'run the shell command `echo tock`, then reply with the word tock';
      const objective = 'Make the importer\'s tests pass';

      /// A time of the clock's now, to the millisecond, as Grok's lines
      /// write theirs (mechanics only).
      DateTime nowToMs() => DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch,
        isUtc: true,
      );

      /// Before any of S541's probe's lines: the terminal that wrote them.
      final beforeProbe = DateTime.utc(2026, 12, 20, 7, 42);

      /// [world]'s Grok chat of [session], idle, its terminal made at [at]
      /// and its transcript, as its mirror writes it, holding [lines] from
      /// then, its process's (S239), once its record holds what [settled]
      /// reads of its terminal (mechanics only): its agent, and its
      /// transcript's path. Its later terminals are made as the clock reads,
      /// after its lines, as a resume's is.
      Future<(AgentView, String)> grokIdleWith(
        PauseWorld world,
        String session,
        DateTime at,
        List<String> lines, {
        required bool Function(m.TerminalRec terminal) settled,
      }) async {
        world.terminals.createdAt = at;
        final agent = await world.launch(kind: AgentKind.grok);
        world.terminals.createdAt = null;
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, const []);
        await world.labelSession(agent.id, sessionId: session, path: path);
        await world.status(agent.id, 'idle');
        await appendLines(path, lines);
        await world.agents.until(
          agent.chatId,
          (record) => switch (record.liveTerminal) {
            final terminal? => settled(terminal),
            null => false,
          },
          timeout: hangAfter,
        );
        return (agent, path);
      }

      /// [back], [world]'s terminal resumed on [session], its transcript
      /// at [path], labelled as its mirror labels a resume, once its chat's
      /// tail follows that transcript (mechanics only).
      Future<void> resumedOn(
        PauseWorld world,
        AgentView back,
        String session,
        String path,
      ) async {
        await world.labelSession(
          back.id,
          sessionId: session,
          path: path,
          source: 'resume',
        );
        await until(
          () => world.list.follows(back.chatId),
          what: 'its tail to follow its transcript',
        );
      }

      /// Whether chat [chatId]'s record in [world] holds an ask of [what]
      /// it closed with nothing typed (mechanics only).
      bool askClosed(PauseWorld world, int chatId, m.Typing what) =>
          world.agents
              .recordOf(chatId)
              ?.asks
              .any((ask) => ask.what == what && !ask.open) ??
          false;

      // The scenario of a restart's world goes first: such a world takes up
      // the chats the scenarios before it left in the file's database, and
      // its own go once it's done (ResumeWorld.start), as a pause's world's
      // stay (mechanics only).
      group(
        'Given a Grok chat of session "loop-restart" at rest, whose loop every minute, set with your "/loop 1m run the shell command `echo tick`, then reply with the word tick", runs its command in the background, as S541\'s probe recorded its first turn, as the server stopped at 07:43,',
        () {
          final stoppedAt = DateTime.utc(2026, 12, 20, 7, 43);
          late ResumeWorld before;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made before the probe's lines, so its process
            // set their loop (S239; mechanics only).
            before.chats.terminals.createdAt = beforeProbe;
            agent = await before.idleAgent(
              'loop-restart',
              kind: AgentKind.grok,
            );
            await before.writes(agent.path, [
              ...fixtureLines('grok/loop-again.jsonl').sublist(0, 18),
              grokTurn(
                'loop-restart',
                1,
                DateTime.utc(2026, 12, 20, 7, 42, 40),
              ),
            ]);
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.leftRunning ?? false,
              timeout: hangAfter,
            );
            await before.close();
          });

          group(
            'when the server starts again in WSL at 07:45 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its agent comes back at rest,',
            () {
              final backAt = DateTime.utc(2026, 12, 20, 7, 45);
              late List<String> typed;

              setUpAll(() async {
                before.chats.terminals.finishedAway(
                  agent.agentId,
                  reason: 'stopped_by_restart',
                );
                before.clock.moveTo(backAt);
                // Its new terminal made as the clock reads, after the loop
                // its old process set (S239; mechanics only).
                before.chats.terminals.createdAt = backAt;
                final world = await ResumeWorld.start(
                  builder,
                  clock: before.clock,
                  core: before.chats.core,
                  terminals: before.chats.terminals,
                  onWsl: true,
                );
                await until(
                  () => world.runsFor(agent.chatId).length == 2,
                  what: 'its resume',
                );
                final back = world.latestTerminalOf(agent.chatId);
                await world.chats.labelSession(
                  back,
                  sessionId: 'loop-restart',
                  path: agent.path,
                  source: 'resume',
                );
                await until(
                  () => world.chats.list.follows(agent.chatId),
                  what: 'its tail to follow its transcript',
                );
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () =>
                      world
                          .typedInto(back)
                          .any((it) => it.startsWith('/loop')) ||
                      world.typedInto(back).any(isResumeNote),
                  what: 'its /loop, or a line of the restart\'s',
                );
                typed = world.typedInto(back);
              });

              test(
                'then no restart line goes into its new terminal: the restart ended nothing but its loop\'s command, which Ruddr sets again itself.',
                () {
                  expect(typed.where(isResumeNote), isEmpty);
                },
              );

              test(
                'then Ruddr types "/loop 1m run the shell command `echo tick`, then reply with the word tick" into its new terminal once, and nothing else.',
                () {
                  expect(typed, ['/loop 1m $tick']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Grok chat of session "loop-again" whose loop every minute, set with your "/loop 1m run the shell command `echo tick`, then reply with the word tick", runs its command in the background, as S541\'s probe recorded its first turn, paused,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              stopWithin: const Duration(seconds: 1),
            );
            (paused, path) = await grokIdleWith(
              world,
              'loop-again',
              beforeProbe,
              fixtureLines('grok/loop-again.jsonl').sublist(0, 18),
              settled: (terminal) => terminal.wakes.isNotEmpty,
            );
            await world.pauses.pause(paused.chatId);
          });

          group('when you resume it and its agent rests,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              final back = await world.readyResumed(paused);
              await resumedOn(world, back, 'loop-again', path);
              await until(
                () => world
                    .typedInto(back.id)
                    .any(
                      (text) => text.startsWith('/loop'),
                    ),
                what: 'its /loop',
              );
              typed = world.typedInto(back.id);
            });

            test(
              'then Ruddr types "/loop 1m run the shell command `echo tick`, then reply with the word tick" into its new terminal once, its loop\'s interval and its words.',
              () {
                expect(typed, ['/loop 1m $tick']);
              },
            );
          });
        },
      );

      group(
        'Given a Grok chat of session "wake-again" whose loop at its own pace, set with your "/loop run the shell command `echo tock`, then reply with the word tock", waits for its wake, a command its agent runs in the background, as S541\'s probe recorded its first turn, paused,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              stopWithin: const Duration(seconds: 1),
            );
            (paused, path) = await grokIdleWith(
              world,
              'wake-again',
              beforeProbe,
              fixtureLines('grok/wake-again.jsonl').sublist(0, 21),
              settled: (terminal) => terminal.wakes.isNotEmpty,
            );
            await world.pauses.pause(paused.chatId);
          });

          group('when you resume it and its agent rests,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              final back = await world.readyResumed(paused);
              await resumedOn(world, back, 'wake-again', path);
              await until(
                () => world
                    .typedInto(back.id)
                    .any(
                      (text) => text.startsWith('/loop'),
                    ),
                what: 'its /loop',
              );
              typed = world.typedInto(back.id);
            });

            test(
              'then Ruddr types "/loop run the shell command `echo tock`, then reply with the word tock" into its new terminal once, its loop\'s words alone.',
              () {
                expect(typed, ['/loop $tock']);
              },
            );
          });
        },
      );

      group(
        'Given a Grok chat of session "goal-ended" whose goal "Make the importer\'s tests pass", set with your /goal, stood active as you paused the chat, its process\'s end pausing it, as its mirror writes them,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await grokIdleWith(
              world,
              'goal-ended',
              at,
              [
                grokUser('goal-ended', 1, '/goal $objective', at),
                grokGoal(objective: objective, status: 'active'),
                grokTurn('goal-ended', 1, at),
              ],
              settled: (terminal) => terminal.status == AgentState.idle,
            );
            await world.untilTailReads(paused.chatId, path);
            await world.pauses.pause(paused.chatId);
            await appendLines(path, [
              grokGoal(objective: objective, status: 'paused'),
              grokGoalEnded('g-1', nowToMs()),
            ]);
          });

          group(
            'when you resume it and its agent rests, '
            'and Grok records its goal going on, its resume\'s step written as its mirror writes it,',
            () {
              late List<String> typed;
              late ChatItem line;

              setUpAll(() async {
                await world.agents.resume(paused.chatId);
                final back = await world.readyResumed(paused);
                await resumedOn(world, back, 'goal-ended', path);
                await until(
                  () => world.typedInto(back.id).contains('/goal resume'),
                  what: 'its /goal resume',
                );
                typed = world.typedInto(back.id);
                final proved = world.agents.sendOnce.typings.firstWhere(
                  (typing) => typing.chatId == paused.chatId,
                );
                final at = nowToMs();
                await appendLines(path, [
                  grokGoal(objective: objective, status: 'active'),
                  grokGoalStep('g-1', at, step: 'resumed', by: 'you'),
                ]);
                await untilDone(proved, 'its line proving /goal resume typed');
                line = (await world.transcripts.page(paused.chatId)).items
                    .singleWhere(
                      (item) => item.goalLine?.step == GoalStep.resumed,
                    );
              });

              test(
                'then Ruddr types "/goal resume" into its new terminal once, and nothing else.',
                () {
                  expect(typed, ['/goal resume']);
                },
              );

              test(
                'then its thread draws its goal resumed, by no one: Ruddr\'s, never yours (the coordinator\'s answer 3).',
                () {
                  expect(
                    (line.kind, line.goalLine?.by, line.text),
                    (ChatItemKind.notice, null, 'Goal resumed'),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Grok chat of session "goal-late" whose goal "Make the importer\'s tests pass", set with your /goal, stood active as you paused the chat, its process\'s end pausing it in its store, which its mirror writes only once Ruddr asks it to catch up with that store,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await grokIdleWith(
              world,
              'goal-late',
              at,
              [
                grokUser('goal-late', 1, '/goal $objective', at),
                grokGoal(objective: objective, status: 'active'),
                grokTurn('goal-late', 1, at),
              ],
              settled: (terminal) => terminal.status == AgentState.idle,
            );
            await world.untilTailReads(paused.chatId, path);
            await world.pauses.pause(paused.chatId);
            // The mirror, as it writes the end's pause its first read of
            // the resumed session finds (mechanics only).
            world.agents.mirrorCaughtUp = (_) => appendLines(path, [
              grokGoalEnded('g-1', nowToMs()),
              grokGoal(objective: objective, status: 'paused'),
            ]);
          });

          group('when you resume it and its agent rests,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              final back = await world.readyResumed(paused);
              await resumedOn(world, back, 'goal-late', path);
              await until(
                () =>
                    world.typedInto(back.id).isNotEmpty ||
                    askClosed(world, paused.chatId, m.Typing.goal),
                what: 'something typed, or Ruddr\'s ask of its goal closed',
              );
              typed = world.typedInto(back.id);
            });

            test(
              'then Ruddr types "/goal resume" into its new terminal once, and nothing else: it reads the goal once its mirror caught up, which tells it active as its process ended.',
              () {
                expect(typed, ['/goal resume']);
              },
            );
          });
        },
      );

      group(
        'Given a Grok chat of session "goal-program" whose goal "Make the importer\'s tests pass", set with your /goal, Grok paused itself after its third goal turn that called nothing, just before you paused the chat, which its mirror writes only once Ruddr asks it to catch up with its store,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await grokIdleWith(
              world,
              'goal-program',
              at,
              [
                grokUser('goal-program', 1, '/goal $objective', at),
                grokGoal(objective: objective, status: 'active', idleRounds: 2),
                grokTurn('goal-program', 1, at),
              ],
              settled: (terminal) => terminal.status == AgentState.idle,
            );
            await world.untilTailReads(paused.chatId, path);
            await world.pauses.pause(paused.chatId);
            // The mirror, as it writes Grok's own pause its first read of
            // the resumed session finds (mechanics only).
            world.agents.mirrorCaughtUp = (_) => appendLines(path, [
              grokGoalStep('g-1', nowToMs(), step: 'paused', by: 'program'),
              grokGoal(objective: objective, status: 'paused', idleRounds: 3),
            ]);
          });

          group('when you resume it and its agent rests,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              final back = await world.readyResumed(paused);
              await resumedOn(world, back, 'goal-program', path);
              await until(
                () =>
                    world.typedInto(back.id).isNotEmpty ||
                    askClosed(world, paused.chatId, m.Typing.goal),
                what: 'something typed, or Ruddr\'s ask of its goal closed',
              );
              typed = world.typedInto(back.id);
            });

            test(
              'then nothing goes into its new terminal: a goal Grok paused itself stays paused.',
              () {
                expect(typed, isEmpty);
              },
            );
          });
        },
      );

      group(
        'Given a paused Grok chat of session "goal-new" that holds no goal,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await grokIdleWith(
              world,
              'goal-new',
              at,
              [
                grokUser('goal-new', 1, 'Reply with one word: ready.', at),
                grokReply('goal-new', 2, 'ready', at),
                grokTurn('goal-new', 1, at),
              ],
              settled: (terminal) => terminal.status == AgentState.idle,
            );
            await world.untilTailReads(paused.chatId, path);
            await world.pauses.pause(paused.chatId);
          });

          group(
            'when you send "/goal Make the importer\'s tests pass" from the box, which resumes it, '
            'and Grok takes it and sets that goal, then rests,',
            () {
              late List<String> typed;

              setUpAll(() async {
                await world.agents.sendToChat(
                  paused.chatId,
                  '/goal $objective',
                  sendId: 'goal-new-1',
                );
                final back = await world.readyResumed(paused);
                await resumedOn(world, back, 'goal-new', path);
                await until(
                  () => world.typedInto(back.id).contains('/goal $objective'),
                  what: 'your /goal',
                );
                await world.status(back.id, 'working');
                final at = nowToMs();
                await appendLines(path, [
                  grokUser('goal-new', 3, '/goal $objective', at),
                  grokGoal(objective: objective, status: 'active'),
                  grokTurn('goal-new', 2, at.add(const Duration(seconds: 1))),
                ]);
                await world.list.readToEnd(paused.chatId);
                await world.status(back.id, 'idle');
                await until(
                  () =>
                      world.typedInto(back.id).length > 1 ||
                      askClosed(world, paused.chatId, m.Typing.goal),
                  what: 'a second typing, or Ruddr\'s ask of its goal closed',
                );
                typed = world.typedInto(back.id);
              });

              test(
                'then your /goal alone goes into its new terminal, and no /goal resume: the chat held no goal as its process ended.',
                () {
                  expect(typed, ['/goal $objective']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Grok chat of session "goal-mine" whose goal "Make the importer\'s tests pass", set with your /goal, you paused, its mirror writing your pause at its rest, then paused,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await grokIdleWith(
              world,
              'goal-mine',
              at,
              [
                grokUser('goal-mine', 1, '/goal $objective', at),
                grokGoal(objective: objective, status: 'active'),
                grokGoal(objective: objective, status: 'paused'),
                grokGoalStep('g-1', at, step: 'paused', by: 'you'),
                grokTurn('goal-mine', 1, at),
              ],
              settled: (terminal) => terminal.status == AgentState.idle,
            );
            await world.untilTailReads(paused.chatId, path);
            await world.pauses.pause(paused.chatId);
          });

          group('when you resume it and its agent rests,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              final back = await world.readyResumed(paused);
              await resumedOn(world, back, 'goal-mine', path);
              await until(
                () =>
                    world.typedInto(back.id).isNotEmpty ||
                    askClosed(world, paused.chatId, m.Typing.goal),
                what: 'something typed, or Ruddr\'s ask of its goal closed',
              );
              typed = world.typedInto(back.id);
            });

            test(
              'then nothing goes into its new terminal: a goal you paused stays paused.',
              () {
                expect(typed, isEmpty);
              },
            );
          });
        },
      );

      group(
        'Given an idle Grok chat running its loop every minute, task 659545, as S541\'s probe recorded it through its first firing, your Stop of it sent from the strip with the id stop-1, its line as Grok\'s mirror writes it, then Grok\'s kill of its command and its await that saw it end, in the turn it opened, and that turn\'s end,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            world = await ChatWorld.start(builder);
            world.terminals.createdAt = beforeProbe;
            agent = await world.launch(kind: AgentKind.grok);
            world.terminals.createdAt = null;
            final path = '${(await scratchFolder()).path}/loop-stop.jsonl';
            await writeLines(
              path,
              fixtureLines('grok/loop-again.jsonl').sublist(0, 41),
            );
            await world.labelSession(
              agent.id,
              sessionId: 'loop-stop',
              path: path,
            );
            world.terminals.status(agent.id, 'idle');
            await until(
              () =>
                  world.agents.recordOf(agent.chatId)?.liveTerminal?.status ==
                  AgentState.idle,
              what: 'its terminal idle',
            );
            const stop = 'Stop the loop "$tick".';
            await world.agents.sendToChat(
              agent.chatId,
              stop,
              sendId: 'stop-1',
              stopsLoop: true,
            );
            // Its line comes after it was typed, as Grok writes it.
            final at = nowToMs();
            await appendLines(path, [grokUser('loop-stop', 1, stop, at)]);
            await fateOnce(world, 'stop-1', SendFateKind.typed);
            final endedAt = at.add(const Duration(seconds: 1));
            await appendLines(path, [
              grokCall('loop-stop', 2, 'shellToolCall', {
                'command': 'kill 1373594',
              }, at),
              grokLoopStop('loop-stop', 3, '659545', at),
              grokReply('loop-stop', 4, 'Loop stopped.', at),
              grokTurn('loop-stop', 1, endedAt),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == endedAt,
              what: 'its turn\'s end read',
            );
          });

          test(
            'when a page of its thread is read, '
            'then the loop\'s stop is one line, in the place of Grok\'s await, by you, with your Stop\'s id.',
            () async {
              final items = (await world.transcripts.page(agent.chatId)).items;

              expect(
                [
                  for (final item in items)
                    if (item.goalLine?.step == GoalStep.stopped)
                      (item.id, item.goalLine?.by, item.sendId),
                ],
                [('loop-stop:3', GoalActor.you, 'stop-1')],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
