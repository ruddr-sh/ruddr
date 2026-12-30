import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show isResumeNote, resumeLineIn;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart'
    show appendLines, scratchFolder, writeLines;
import '../transcripts/support/goal_lines.dart' show claudeLoopCommand;
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCronSet,
        claudeLoopStopped,
        claudePrompt,
        claudeTaskStarted,
        claudeTurnEnd,
        claudeWakeCall,
        claudeWakeSet;
import 'support/fake_clock.dart';
import 'support/link_lines.dart' show claudeToolUse;
import 'support/pause_world.dart';
import 'support/resume_world.dart';

/// A resume sets Claude's loop at its own pace again (S532; goals.md, A
/// resume brings each back as it ran; goals/p1 A): Claude drops a loop
/// with no interval on a resume, with nothing written to say so (L461), so
/// once its resumed agent first rests, Ruddr types `/loop <its words>`
/// once; a restart that ended nothing but that loop's wake types no line
/// of its own before it. Its line draws as the loop set again, Ruddr's,
/// and the loop stands again with its next firing. A cron loop comes back
/// with its session on its own: Ruddr sets none. Nor does it set again a
/// loop your Stop stopped, whether or not its resumed agent, which no
/// longer held it, wrote that stop. The places: your pause and resume, a
/// restart's return, and a crash's, hc's holder lost while the server
/// runs. The chats and their loop are made up.
void main() {
  withServerpod(
    'A loop at its own pace on a resume',
    (builder, _) {
      const words = 'Check the nightly build';
      const loop = '/loop $words';
      const stop = 'Stop the loop "$words".';

      /// A time of the clock's now, to the millisecond, as Claude's lines
      /// write theirs (mechanics only).
      DateTime nowToMs() => DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch,
        isUtc: true,
      );

      /// [world]'s Claude chat of [session], idle, its terminal made at
      /// [at] and its transcript holding [lines] from then, its process's
      /// (S239), once its record holds what they left running past their
      /// turn as [leftRunning] reads it (mechanics only): its agent, and its
      /// transcript's path. Its later terminals are made as the clock reads,
      /// after its lines, as a resume's is.
      Future<(AgentView, String)> idleWith(
        PauseWorld world,
        String session,
        DateTime at,
        List<String> lines, {
        required bool Function(m.TerminalRec terminal) leftRunning,
      }) async {
        world.terminals.createdAt = at;
        final agent = await world.launch();
        world.terminals.createdAt = null;
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, const []);
        await world.labelSession(agent.id, sessionId: session, path: path);
        await world.status(agent.id, 'idle');
        await appendLines(path, lines);
        await world.agents.until(
          agent.chatId,
          (record) => switch (record.liveTerminal) {
            final terminal? => leftRunning(terminal),
            null => false,
          },
          timeout: hangAfter,
        );
        return (agent, path);
      }

      /// [back], [world]'s terminal resumed on [session], its transcript
      /// at [path], labelled as Claude's SessionStart hook labels a resume,
      /// once its chat's tail follows that transcript (mechanics only).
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

      /// [terminal], [world]'s, launched again on [agent]'s [session],
      /// labelled as Claude's SessionStart hook labels a resume, once its
      /// chat's tail follows its transcript (mechanics only).
      Future<void> sessionOf(
        ResumeWorld world,
        String terminal,
        String session,
        ({String agentId, int chatId, String path}) agent,
      ) async {
        await world.chats.labelSession(
          terminal,
          sessionId: session,
          path: agent.path,
          source: 'resume',
        );
        await until(
          () => world.chats.list.follows(agent.chatId),
          what: 'its tail to follow its transcript',
        );
      }

      /// Whether chat [chatId]'s record in [world] holds a `/loop` it asked
      /// and closed with nothing typed (mechanics only).
      bool loopAskClosed(PauseWorld world, int chatId) =>
          world.agents
              .recordOf(chatId)
              ?.asks
              .any((ask) => ask.what == m.Typing.loop && !ask.open) ??
          false;

      // The scenarios of a restart's world go first: such a world takes up
      // the chats the scenarios before it left in the file's database, and
      // its own go once it's done (ResumeWorld.start), as a pause's world's
      // stay (mechanics only).
      group(
        'Given a Claude chat of session "loop-restart" at rest, whose loop at its own pace, set with "/loop Check the nightly build", waits for its wake due at 14:40, as the server stopped at 14:33,',
        () {
          final stoppedAt = DateTime.utc(2026, 12, 19, 14, 33);
          late ResumeWorld before;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so its
            // process set their wake (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('loop-restart');
            await before.writes(agent.path, [
              claudeLoopCommand('u1', words, stoppedAt),
              claudeWakeCall('w1', loop, stoppedAt),
              claudeWakeSet(
                'w1',
                DateTime.utc(2026, 12, 19, 14, 40),
                stoppedAt,
              ),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.leftRunning ?? false,
              timeout: hangAfter,
            );
            await before.close();
          });

          group(
            'when the server starts again in WSL at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its agent comes back at rest,',
            () {
              final backAt = DateTime.utc(2026, 12, 19, 14, 35);
              late List<String> typed;

              setUpAll(() async {
                before.chats.terminals.finishedAway(
                  agent.agentId,
                  reason: 'stopped_by_restart',
                );
                before.clock.moveTo(backAt);
                // Its new terminal made as the clock reads, after the wake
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
                await sessionOf(world, back, 'loop-restart', agent);
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () =>
                      world.typedInto(back).contains(loop) ||
                      world.typedInto(back).any(isResumeNote),
                  what: 'its /loop, or a line of the restart\'s',
                );
                typed = world.typedInto(back);
              });

              test(
                'then no restart line goes into its new terminal: the restart ended nothing but its loop\'s wake, which Ruddr sets again itself (goals/p1 A).',
                () {
                  expect(typed.where(isResumeNote), isEmpty);
                },
              );

              test(
                'then Ruddr types "/loop Check the nightly build" into its new terminal once, and nothing else.',
                () {
                  expect(typed, [loop]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "loop-commands" at rest, with `sleep 30` it left running in the background, and whose loop at its own pace, set with "/loop Check the nightly build", waits for its wake due at 14:40, as the server stopped at 14:33,',
        () {
          final stoppedAt = DateTime.utc(2026, 12, 19, 14, 33);
          late ResumeWorld before;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so its
            // process set their wake and left their task running (S239;
            // mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('loop-commands');
            await before.writes(agent.path, [
              claudeLoopCommand('u1', words, stoppedAt),
              claudeBackgroundCall('b1', 'sleep 30', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeWakeCall('w1', loop, stoppedAt),
              claudeWakeSet(
                'w1',
                DateTime.utc(2026, 12, 19, 14, 40),
                stoppedAt,
              ),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await before.chats.agents.until(
              agent.chatId,
              (record) => switch (record.liveTerminal) {
                final terminal? =>
                  terminal.tasks.isNotEmpty && terminal.wakes.isNotEmpty,
                null => false,
              },
              timeout: hangAfter,
            );
            await before.close();
          });

          group(
            'when the server starts again in WSL at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its agent, back at rest, takes the restart\'s line and ends that turn,',
            () {
              final backAt = DateTime.utc(2026, 12, 19, 14, 35);
              late List<String> typed;

              setUpAll(() async {
                before.chats.terminals.finishedAway(
                  agent.agentId,
                  reason: 'stopped_by_restart',
                );
                before.clock.moveTo(backAt);
                // Its new terminal made as the clock reads, after the wake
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
                await sessionOf(world, back, 'loop-commands', agent);
                final takenAt = backAt.add(const Duration(seconds: 1));
                world.clock.moveTo(takenAt);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).any(isResumeNote),
                  what: 'the restart\'s line',
                );
                await world.writes(agent.path, [
                  claudePrompt(
                    'u2',
                    world.typedInto(back).firstWhere(isResumeNote),
                    takenAt,
                  ),
                  claudeTurnEnd('e2', takenAt),
                ]);
                await until(
                  () => world.typedInto(back).contains(loop),
                  what: 'its /loop',
                );
                typed = world.typedInto(back);
              });

              test(
                'then the restart\'s line names the commands it ended, and asks its agent to run them again, naming no wake (goals/p1 A).',
                () {
                  expect(
                    [
                      for (final text in typed)
                        if (isResumeNote(text)) resumeLineIn(text),
                    ],
                    [
                      'WSL restarted at 14:35, ending the command you had '
                          'running, `sleep 30`: look at what it had done '
                          'before you run it again, and go on from there.',
                    ],
                  );
                },
              );

              test(
                'then Ruddr types "/loop Check the nightly build" into its new terminal once, after that line.',
                () {
                  expect(
                    [
                      for (final text in typed)
                        isResumeNote(text) ? 'restart' : text,
                    ],
                    ['restart', loop],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "loop-holder" at rest, whose loop at its own pace, set with "/loop Check the nightly build", waits for its wake due at 14:40,',
        () {
          final startedAt = DateTime.utc(2026, 12, 19, 14, 33);
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(startedAt),
            );
            // Its terminal made as the clock reads, before its lines, so its
            // process set their wake (S239; mechanics only).
            world.chats.terminals.createdAt = startedAt;
            agent = await world.idleAgent('loop-holder');
            await world.writes(agent.path, [
              claudeLoopCommand('u1', words, startedAt),
              claudeWakeCall('w1', loop, startedAt),
              claudeWakeSet(
                'w1',
                DateTime.utc(2026, 12, 19, 14, 40),
                startedAt,
              ),
              claudeTurnEnd('e1', startedAt),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.leftRunning ?? false,
              timeout: hangAfter,
            );
          });

          group(
            'when hc tells its terminal finished at 14:35 for the reason holder_lost, its holder having died while hc and the server stay up, '
            'and its agent, launched again, rests,',
            () {
              late List<String> typed;

              setUpAll(() async {
                final lostAt = DateTime.utc(2026, 12, 19, 14, 35);
                world.clock.moveTo(lostAt);
                // Its new terminal made as the clock reads, after the wake
                // its old process set (S239; mechanics only).
                world.chats.terminals.createdAt = lostAt;
                world.chats.terminals.finish(
                  agent.agentId,
                  reason: 'holder_lost',
                );
                await until(
                  () => world.runsFor(agent.chatId).length == 2,
                  what: 'the chat launched again',
                );
                final again = world.latestTerminalOf(agent.chatId);
                await sessionOf(world, again, 'loop-holder', agent);
                await world.status(again, 'idle');
                await until(
                  () =>
                      world.typedInto(again).contains(loop) ||
                      world.typedInto(again).any(isResumeNote),
                  what: 'its /loop, or a line of Ruddr\'s as it goes on',
                );
                typed = world.typedInto(again);
              });

              test(
                'then Ruddr types "/loop Check the nightly build" into its new terminal once, and no line of its own: the crash ended nothing but its loop\'s wake (goals/p1 A).',
                () {
                  expect(typed, [loop]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "loop-paused" whose loop at its own pace, set with "/loop Check the nightly build", waits for its next wake, paused,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await idleWith(
              world,
              'loop-paused',
              at,
              [
                claudeLoopCommand('u1', words, at),
                claudeWakeCall('w1', loop, at),
                claudeWakeSet('w1', at.add(const Duration(minutes: 2)), at),
                claudeTurnEnd('e1', at),
              ],
              leftRunning: (terminal) => terminal.wakes.isNotEmpty,
            );
            await world.pauses.pause(paused.chatId);
          });

          group('when you resume it and its agent rests,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              final back = await world.readyResumed(paused);
              await resumedOn(world, back, 'loop-paused', path);
              await until(
                () => world.typedInto(back.id).contains(loop),
                what: 'its /loop',
              );
              typed = world.typedInto(back.id);
            });

            test(
              'then Ruddr types "/loop Check the nightly build" into its new terminal once, its loop\'s own words (goals/p1 A).',
              () {
                expect(typed.where((text) => text.startsWith('/loop')), [loop]);
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat of session "loop-refused" whose loop at its own pace, set with "/loop Check the nightly build", waits for its next wake, paused,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await idleWith(
              world,
              'loop-refused',
              at,
              [
                claudeLoopCommand('u1', words, at),
                claudeWakeCall('w1', loop, at),
                claudeWakeSet('w1', at.add(const Duration(minutes: 2)), at),
                claudeTurnEnd('e1', at),
              ],
              leftRunning: (terminal) => terminal.wakes.isNotEmpty,
            );
            await world.pauses.pause(paused.chatId);
          });

          group(
            'when you resume it and its agent rests, hc refusing what is typed into it,',
            () {
              late List<String> logged;

              setUpAll(() async {
                await world.agents.resume(paused.chatId);
                final back = await world.readyResumed(paused);
                world.terminals.refuseSend = 'internal';
                await resumedOn(world, back, 'loop-refused', path);
                await until(
                  () => world.logLines.any(
                    (line) => line.contains('could not type'),
                  ),
                  what: 'its log to say that it could not type',
                );
                logged = [
                  for (final line in world.logLines)
                    if (line.contains('could not type')) line,
                ];
              });

              test(
                'then the log names the chat, /loop and why, and none of the loop\'s words (S839).',
                () {
                  expect(
                    logged.first,
                    allOf(
                      startsWith(
                        'chat ${paused.chatId}: could not type /loop: ',
                      ),
                      contains('refused: internal'),
                      isNot(contains(words)),
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "loop-stopped" whose loop at its own pace, set with "/loop Check the nightly build", waits for its next wake, paused,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await idleWith(
              world,
              'loop-stopped',
              at,
              [
                claudeLoopCommand('u1', words, at),
                claudeWakeCall('w1', loop, at),
                claudeWakeSet('w1', at.add(const Duration(minutes: 2)), at),
                claudeTurnEnd('e1', at),
              ],
              leftRunning: (terminal) => terminal.wakes.isNotEmpty,
            );
            await world.pauses.pause(paused.chatId);
          });

          group(
            'when you press the strip\'s Stop, sent with the id stop-7, which resumes it, '
            'and its agent, back at rest, takes your Stop and ends that turn writing no stop, as it no longer held the loop,',
            () {
              late List<String> typed;

              setUpAll(() async {
                await world.agents.sendToChat(
                  paused.chatId,
                  stop,
                  sendId: 'stop-7',
                  stopsLoop: true,
                );
                final back = await world.readyResumed(paused);
                await resumedOn(world, back, 'loop-stopped', path);
                await until(
                  () => world.typedInto(back.id).contains(stop),
                  what: 'your Stop',
                );
                final at = nowToMs();
                await appendLines(path, [
                  claudePrompt('u2', stop, at),
                  claudeTurnEnd('e2', at),
                ]);
                await until(
                  () =>
                      world.typedInto(back.id).contains(loop) ||
                      loopAskClosed(world, paused.chatId),
                  what: 'its /loop, or Ruddr\'s ask of it closed',
                );
                typed = world.typedInto(back.id);
              });

              test(
                'then your Stop alone goes into its new terminal, and no /loop after it: Ruddr sets no loop your Stop stopped (goals/p1 A).',
                () {
                  expect(typed, [stop]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "loop-stop-line" whose loop at its own pace, set with "/loop Check the nightly build", waits for its next wake, paused,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await idleWith(
              world,
              'loop-stop-line',
              at,
              [
                claudeLoopCommand('u1', words, at),
                claudeWakeCall('w1', loop, at),
                claudeWakeSet('w1', at.add(const Duration(minutes: 2)), at),
                claudeTurnEnd('e1', at),
              ],
              leftRunning: (terminal) => terminal.wakes.isNotEmpty,
            );
            await world.pauses.pause(paused.chatId);
          });

          group(
            'when you press the strip\'s Stop, sent with the id stop-8, which resumes it, '
            'and its agent, back at rest, takes your Stop, stops the loop with ScheduleWakeup, and ends that turn,',
            () {
              late List<String> typed;
              late ChatLoop? stands;

              setUpAll(() async {
                await world.agents.sendToChat(
                  paused.chatId,
                  stop,
                  sendId: 'stop-8',
                  stopsLoop: true,
                );
                final back = await world.readyResumed(paused);
                await resumedOn(world, back, 'loop-stop-line', path);
                await until(
                  () => world.typedInto(back.id).contains(stop),
                  what: 'your Stop',
                );
                final at = nowToMs();
                await appendLines(path, [
                  claudePrompt('u2', stop, at),
                  claudeToolUse('toolu_w2', 'ScheduleWakeup', {
                    'stop': true,
                  }, at),
                  claudeLoopStopped('w2', at),
                  claudeTurnEnd('e2', at),
                ]);
                await until(
                  () =>
                      world.typedInto(back.id).contains(loop) ||
                      loopAskClosed(world, paused.chatId),
                  what: 'its /loop, or Ruddr\'s ask of it closed',
                );
                typed = world.typedInto(back.id);
                stands = (await world.transcripts.goals(paused.chatId)).loop;
              });

              test(
                'then your Stop alone goes into its new terminal, and no /loop after it.',
                () {
                  expect(typed, [stop]);
                },
              );

              test(
                'then its loop stands no more: its agent\'s stop ended it.',
                () {
                  expect(stands, isNull);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "loop-later" whose loop at its own pace your Stop stopped, its agent taking your Stop and stopping that loop, '
        'and after that a new loop at its own pace, set with "/loop Check the nightly build", waiting for its next wake, paused,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await idleWith(
              world,
              'loop-later',
              at,
              [
                claudeLoopCommand('u1', words, at),
                claudeWakeCall('w1', loop, at),
                claudeWakeSet('w1', at.add(const Duration(minutes: 2)), at),
                claudeTurnEnd('e1', at),
              ],
              leftRunning: (terminal) => terminal.wakes.isNotEmpty,
            );
            await world.agents.sendToChat(
              paused.chatId,
              stop,
              sendId: 'stop-9',
              stopsLoop: true,
            );
            await until(
              () => world.typedInto(paused.id).contains(stop),
              what: 'your Stop',
            );
            final proved = world.agents.sendOnce.typings.firstWhere(
              (typing) => typing.sendId == 'stop-9',
            );
            final stoppedAt = nowToMs();
            await appendLines(path, [
              claudePrompt('u2', stop, stoppedAt),
              claudeToolUse('toolu_w2', 'ScheduleWakeup', {
                'stop': true,
              }, stoppedAt),
              claudeLoopStopped('w2', stoppedAt),
              claudeTurnEnd('e2', stoppedAt),
            ]);
            await untilDone(proved, 'your Stop proved typed');
            final setAt = nowToMs().add(const Duration(seconds: 1));
            await appendLines(path, [
              claudeLoopCommand('u3', words, setAt),
              claudeWakeCall('w3', loop, setAt),
              claudeWakeSet('w3', setAt.add(const Duration(minutes: 2)), setAt),
              claudeTurnEnd('e3', setAt),
            ]);
            await world.agents.until(
              paused.chatId,
              (record) => record.liveTerminal?.wakes.isNotEmpty ?? false,
              timeout: hangAfter,
            );
            await world.pauses.pause(paused.chatId);
          });

          group('when you resume it and its agent rests,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              final back = await world.readyResumed(paused);
              await resumedOn(world, back, 'loop-later', path);
              await until(
                () =>
                    world.typedInto(back.id).contains(loop) ||
                    loopAskClosed(world, paused.chatId),
                what: 'its /loop, or Ruddr\'s ask of it closed',
              );
              typed = world.typedInto(back.id);
            });

            test(
              'then Ruddr types "/loop Check the nightly build" into its new terminal once: your Stop came before that loop was set.',
              () {
                expect(typed, [loop]);
              },
            );
          });
        },
      );

      group(
        'Given two Claude chats, "loop-mine" and "loop-other", each with a loop at its own pace, set with "/loop Check the nightly build", waiting for its next wake, '
        'and your Stop of "loop-other"\'s loop taken by its agent after "loop-mine"\'s was set, with "loop-mine" paused,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await idleWith(
              world,
              'loop-mine',
              at,
              [
                claudeLoopCommand('u1', words, at),
                claudeWakeCall('w1', loop, at),
                claudeWakeSet('w1', at.add(const Duration(minutes: 2)), at),
                claudeTurnEnd('e1', at),
              ],
              leftRunning: (terminal) => terminal.wakes.isNotEmpty,
            );
            final otherAt = nowToMs().add(const Duration(seconds: 1));
            final (other, otherPath) = await idleWith(
              world,
              'loop-other',
              otherAt,
              [
                claudeLoopCommand('o1', words, otherAt),
                claudeWakeCall('ow1', loop, otherAt),
                claudeWakeSet(
                  'ow1',
                  otherAt.add(const Duration(minutes: 2)),
                  otherAt,
                ),
                claudeTurnEnd('oe1', otherAt),
              ],
              leftRunning: (terminal) => terminal.wakes.isNotEmpty,
            );
            await world.agents.sendToChat(
              other.chatId,
              stop,
              sendId: 'stop-10',
              stopsLoop: true,
            );
            await until(
              () => world.typedInto(other.id).contains(stop),
              what: 'your Stop',
            );
            final proved = world.agents.sendOnce.typings.firstWhere(
              (typing) => typing.sendId == 'stop-10',
            );
            final stoppedAt = nowToMs().add(const Duration(seconds: 2));
            await appendLines(otherPath, [
              claudePrompt('o2', stop, stoppedAt),
              claudeTurnEnd('oe2', stoppedAt),
            ]);
            await untilDone(proved, 'your Stop proved typed');
            await world.pauses.pause(paused.chatId);
          });

          group('when you resume "loop-mine" and its agent rests,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              final back = await world.readyResumed(paused);
              await resumedOn(world, back, 'loop-mine', path);
              await until(
                () =>
                    world.typedInto(back.id).contains(loop) ||
                    loopAskClosed(world, paused.chatId),
                what: 'its /loop, or Ruddr\'s ask of it closed',
              );
              typed = world.typedInto(back.id);
            });

            test(
              'then Ruddr types "/loop Check the nightly build" into its new terminal once: a Stop of another chat\'s loop stops none of its own.',
              () {
                expect(typed, [loop]);
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat of session "loop-refused" whose loop at its own pace, set with "/loop Check the nightly build", waits for its next wake, '
        'and your Stop of it, sent with the id stop-11, refused as hc took nothing, before it was paused,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await idleWith(
              world,
              'loop-refused',
              at,
              [
                claudeLoopCommand('u1', words, at),
                claudeWakeCall('w1', loop, at),
                claudeWakeSet('w1', at.add(const Duration(minutes: 2)), at),
                claudeTurnEnd('e1', at),
              ],
              leftRunning: (terminal) => terminal.wakes.isNotEmpty,
            );
            world.terminals.refuseSend = 'finished';
            await expectLater(
              world.agents.sendToChat(
                paused.chatId,
                stop,
                sendId: 'stop-11',
                stopsLoop: true,
              ),
              throwsA(isA<AgentException>()),
            );
            world.terminals.refuseSend = null;
            await world.pauses.pause(paused.chatId);
          });

          group('when you resume it and its agent rests,', () {
            late List<String> typed;

            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              final back = await world.readyResumed(paused);
              await resumedOn(world, back, 'loop-refused', path);
              await until(
                () =>
                    world.typedInto(back.id).contains(loop) ||
                    loopAskClosed(world, paused.chatId),
                what: 'its /loop, or Ruddr\'s ask of it closed',
              );
              typed = world.typedInto(back.id);
            });

            test(
              'then Ruddr types "/loop Check the nightly build" into its new terminal once: a Stop that never went in stopped nothing.',
              () {
                expect(typed, [loop]);
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat of session "loop-again" whose loop at its own pace, set with "/loop Check the nightly build", Ruddr typed again into its new terminal as its resume first rested,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, path) = await idleWith(
              world,
              'loop-again',
              at,
              [
                claudeLoopCommand('u1', words, at),
                claudeWakeCall('w1', loop, at),
                claudeWakeSet('w1', at.add(const Duration(minutes: 2)), at),
                claudeTurnEnd('e1', at),
              ],
              leftRunning: (terminal) => terminal.wakes.isNotEmpty,
            );
            await world.pauses.pause(paused.chatId);
            await world.agents.resume(paused.chatId);
            final back = await world.readyResumed(paused);
            await resumedOn(world, back, 'loop-again', path);
            await until(
              () => world.typedInto(back.id).contains(loop),
              what: 'its /loop',
            );
          });

          group(
            'when Claude records that /loop\'s line, runs its words, and sets its next wake, due two minutes on,',
            () {
              late DateTime due;
              late ChatItem line;
              late ChatLoop? stands;

              setUpAll(() async {
                final at = nowToMs();
                due = at.add(const Duration(minutes: 2));
                final proved = world.agents.sendOnce.typings.firstWhere(
                  (typing) => typing.chatId == paused.chatId,
                );
                await appendLines(path, [
                  claudeLoopCommand('u2', words, at),
                  claudeWakeCall('w2', loop, at),
                  claudeWakeSet('w2', due, at),
                  claudeTurnEnd('e2', at),
                ]);
                await untilDone(proved, 'its line proving the /loop typed');
                line = (await world.transcripts.page(
                  paused.chatId,
                )).items.singleWhere((item) => item.id == 'u2');
                stands = (await world.transcripts.goals(paused.chatId)).loop;
              });

              test(
                'then its thread draws that line as the loop set again, Ruddr\'s, with its words, and no message of yours (goals/p1 A).',
                () {
                  expect(
                    (
                      line.kind,
                      line.goalLine?.step,
                      line.goalLine?.loop,
                      line.text,
                    ),
                    (ChatItemKind.notice, GoalStep.setAgain, true, words),
                  );
                },
              );

              test(
                'then its loop stands at its own pace again, with its words, its next firing named for its new wake.',
                () {
                  expect(
                    (stands?.prompt, stands?.everySeconds, stands?.nextAt),
                    (words, null, due),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "loop-kept" whose loop at its own pace, set with "/loop Check the nightly build", Ruddr typed again into its new terminal as its resume first rested, its line recorded as Claude records it and proving that typing,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            final String path;
            (paused, path) = await idleWith(
              world,
              'loop-kept',
              at,
              [
                claudeLoopCommand('u1', words, at),
                claudeWakeCall('w1', loop, at),
                claudeWakeSet('w1', at.add(const Duration(minutes: 2)), at),
                claudeTurnEnd('e1', at),
              ],
              leftRunning: (terminal) => terminal.wakes.isNotEmpty,
            );
            await world.pauses.pause(paused.chatId);
            await world.agents.resume(paused.chatId);
            final back = await world.readyResumed(paused);
            await resumedOn(world, back, 'loop-kept', path);
            await until(
              () => world.typedInto(back.id).contains(loop),
              what: 'its /loop',
            );
            final again = nowToMs();
            final proved = world.agents.sendOnce.typings.firstWhere(
              (typing) => typing.chatId == paused.chatId,
            );
            await appendLines(path, [
              claudeLoopCommand('u2', words, again),
              claudeTurnEnd('e2', again),
            ]);
            await untilDone(proved, 'its line proving the /loop typed');
          });

          group(
            'when the server starts again two days later and its thread is read,',
            () {
              late ChatItem line;

              setUpAll(() async {
                await world.close();
                final after = await PauseWorld.start(
                  builder,
                  core: world.core,
                  terminals: world.terminals,
                  now: () =>
                      DateTime.now().toUtc().add(const Duration(days: 2)),
                );
                await until(
                  () => after.list.caughtUp(paused.chatId),
                  what: 'the chat caught up',
                );
                line = (await after.transcripts.page(
                  paused.chatId,
                )).items.singleWhere((item) => item.id == 'u2');
              });

              test(
                'then that line is still the loop set again, Ruddr\'s: its record is kept as long as its chat.',
                () {
                  expect(
                    (line.kind, line.goalLine?.step, line.text),
                    (ChatItemKind.notice, GoalStep.setAgain, words),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "loop-cron" whose loop every 5 minutes, set with CronCreate, waits for its next firing, paused,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final at = nowToMs();
            (paused, _) = await idleWith(
              world,
              'loop-cron',
              at,
              [
                claudeLoopCommand('u1', '5m $words', at),
                claudeToolUse('toolu_c1', 'CronCreate', {
                  'cron': '*/5 * * * *',
                  'prompt': words,
                  'recurring': true,
                }, at),
                claudeCronSet('c1', 'bf38a3fb', at),
                claudeTurnEnd('e1', at),
              ],
              leftRunning: (terminal) => terminal.crons.isNotEmpty,
            );
            await world.pauses.pause(paused.chatId);
          });

          group(
            'when you resume it, its agent rests, and you send "Go on.",',
            () {
              late List<String> typed;
              late Iterable<m.AskRec> loopAsks;

              setUpAll(() async {
                await world.agents.resume(paused.chatId);
                final back = await world.readyResumed(paused);
                await world.agents.sendToChat(paused.chatId, 'Go on.');
                await until(
                  () => world.typedInto(back.id).contains('Go on.'),
                  what: 'your message',
                );
                typed = world.typedInto(back.id);
                loopAsks = [
                  ...?world.agents
                      .recordOf(paused.chatId)
                      ?.asks
                      .where((ask) => ask.what == m.Typing.loop),
                ];
              });

              test(
                'then your message is all that goes into its new terminal, and Ruddr asks no /loop: its cron loop comes back with its session, with no second one set.',
                () {
                  expect(typed, ['Go on.']);
                  expect(loopAsks, isEmpty);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
