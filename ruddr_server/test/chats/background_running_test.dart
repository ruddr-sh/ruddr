import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

/// A command an agent left running in the background shows on its row until
/// it reports back (S58): Claude's background task until its notice or its
/// TaskStop, Codex's command past its exec call until its CommandExecution,
/// and the turn's end leaves either.
void main() {
  withServerpod(
    'A command running in the background',
    (sessionBuilder, _) {
      /// [chatId]'s row in [world]'s rail.
      ChatListRow rowOf(ChatWorld world, int chatId) =>
          world.list.rows.singleWhere((row) => row.chatId == chatId);

      /// [chatId]'s row in [world]'s rail: its running command and since when.
      (String?, DateTime?) runningIn(ChatWorld world, int chatId) {
        final row = rowOf(world, chatId);
        return (row.runningCommand, row.runningSince);
      }

      /// Waits until [chatId]'s row shows [command] running, or none.
      Future<void> untilRunning(
        ChatWorld world,
        int chatId,
        String? command,
      ) => until(() => rowOf(world, chatId).runningCommand == command);

      /// Waits until [chatId]'s row has read [path] as it is now: its
      /// latest line's time is the file's.
      Future<void> untilRead(ChatWorld world, int chatId, String path) async {
        final written = (await File(path).lastModified()).toUtc();
        await until(() => rowOf(world, chatId).latestLineAt == written);
      }

      /// Appends [written] to [path], and waits until [chatId]'s row took
      /// them: its tail told it wrote them, after their items, and its
      /// latest line's time is then the one it told.
      Future<void> appendRead(
        ChatWorld world,
        int chatId,
        String path,
        List<String> written,
      ) async {
        final wrote = world.list.tailEvents
            .map((told) => told.chatId == chatId ? told.event : null)
            .where((event) => event is TailWrote)
            .first;
        await appendLines(path, written);
        final at = (await wrote as TailWrote).at;
        await until(() => rowOf(world, chatId).latestLineAt == at);
      }

      /// The lines of fixture [name] from line [from] to line [to], counting
      /// from 1.
      List<String> lines(String name, int from, int to) =>
          fixtureLines(name).sublist(from - 1, to);

      /// A [kind] agent in [world] whose transcript holds [written], its
      /// session labelled once they're written, as after a restart: its
      /// terminal made before the probes' lines, on 2026-11-09, so its
      /// process wrote them (S239; mechanics only).
      Future<(AgentView, String)> withTranscript(
        ChatWorld world,
        AgentKind kind,
        List<String> written,
      ) async {
        world.terminals.createdAt = DateTime.utc(2026, 11, 9);
        final agent = await world.launch(kind: kind);
        final path = '${(await scratchFolder()).path}/running.jsonl';
        await writeLines(path, written);
        await world.labelSession(agent.id, sessionId: 'running', path: path);
        return (agent, path);
      }

      const tasks = 'claude/background_tasks.jsonl';
      const stopped = 'claude/task_stop.jsonl';
      const commands = 'codex/background_commands.jsonl';

      group(
        'Given a Claude chat whose agent left `sleep 20` running in the background, its turn ended (the probe up to line 56),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            // Its turn's end as its tail reads it, after the transcript's
            // end told its row the command, and its record taking it: what
            // its row reads of its work is its record's (L235).
            final tailEnded = world.list.tailEvents
                .where((told) => told.event is TailTurnFinished)
                .first;
            (agent, path) = await withTranscript(
              world,
              AgentKind.claude,
              lines(tasks, 1, 56),
            );
            await untilRunning(
              world,
              agent.chatId,
              'Run a 20-second background sleep probe',
            );
            await untilDone(tailEnded, 'its tail to read its turn\'s end');
            await untilDone(
              world.agents.versionLinesWritten(agent.chatId),
              'its record to take its turn\'s end',
            );
          });

          test(
            'when its row is read, '
            'then it shows the call\'s summary as running since the call.',
            () {
              expect(runningIn(world, agent.chatId), (
                'Run a 20-second background sleep probe',
                DateTime.parse('2026-11-10T20:59:38.954Z'),
              ));
            },
          );

          test(
            'when its row is read, '
            'then the summary it shows running, the call\'s description, is words, never code (S426).',
            () {
              expect(rowOf(world, agent.chatId).runningCommandCode, isFalse);
            },
          );

          test(
            'when hc says it works beside its shell, "1 shell still running", '
            'then its row reads at rest, the command and its time still on it: a command left running is no work (S211).',
            () async {
              world.terminals.status(
                agent.id,
                'working',
                msg: '1 shell still running',
              );
              await until(
                () =>
                    world.agents.recordOf(agent.chatId)?.liveTerminal?.shells ??
                    false,
              );

              final row = rowOf(world, agent.chatId);
              expect(
                (row.atWork, row.runningCommand, row.runningSince),
                (
                  false,
                  'Run a 20-second background sleep probe',
                  DateTime.parse('2026-11-10T20:59:38.954Z'),
                ),
              );
            },
          );

          test(
            'when the agent takes the task\'s notice at rest (lines 57 to 59), '
            'then nothing shows running.',
            () async {
              await appendLines(path, lines(tasks, 57, 59));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null));
            },
          );

          test(
            'when its session switches to another transcript, '
            'then nothing shows running.',
            () async {
              await world.labelSession(
                agent.id,
                sessionId: 'next',
                path: '$path.next',
                source: 'clear',
              );
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null));
            },
          );

          test(
            'when its agent is stopped, '
            'then nothing shows running.',
            () async {
              await world.agents.stop(agent.id);
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null));
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent left `sleep 20; echo probe-done` running in the background, its Bash call with no description, its turn ended (the probe up to line 56, the call\'s description taken out),',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, _) = await withTranscript(world, AgentKind.claude, [
              for (final line in lines(tasks, 1, 56))
                line.replaceAll(
                  '"command":"sleep 20; echo probe-done",'
                      '"description":"Run a 20-second background sleep probe",',
                  '"command":"sleep 20; echo probe-done",',
                ),
            ]);
            await untilRunning(
              world,
              agent.chatId,
              'sleep 20; echo probe-done',
            );
          });

          test(
            'when its row is read, '
            'then it shows the command running, as code (S426).',
            () {
              final row = rowOf(world, agent.chatId);
              expect(
                (row.runningCommand, row.runningCommandCode),
                ('sleep 20; echo probe-done', true),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent has begun its turn, before its Bash call (the probe up to line 37),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, path) = await withTranscript(
              world,
              AgentKind.claude,
              lines(tasks, 1, 37),
            );
          });

          test(
            'when the agent runs `sleep 20` in the background and ends its turn (lines 38 to 56), '
            'then the row shows it running since its call.',
            () async {
              await appendLines(path, lines(tasks, 38, 56));
              await untilRunning(
                world,
                agent.chatId,
                'Run a 20-second background sleep probe',
              );

              expect(runningIn(world, agent.chatId), (
                'Run a 20-second background sleep probe',
                DateTime.parse('2026-11-10T20:59:38.954Z'),
              ));
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent left `sleep 3` running in the background mid-turn (the probe up to line 74),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, path) = await withTranscript(
              world,
              AgentKind.claude,
              lines(tasks, 1, 74),
            );
            await untilRunning(
              world,
              agent.chatId,
              'Run a 3-second background sleep',
            );
          });

          test(
            'when it runs `sleep 5` in its turn (lines 75 to 87), '
            'then the newest, `sleep 5`, shows running since its call.',
            () async {
              await appendLines(path, lines(tasks, 75, 87));
              await untilRunning(
                world,
                agent.chatId,
                'Run a 5-second sleep (first)',
              );

              expect(runningIn(world, agent.chatId), (
                'Run a 5-second sleep (first)',
                DateTime.parse('2026-11-10T21:00:08.143Z'),
              ));
            },
          );

          test(
            'when its `sleep 5` runs and ends before the notice is taken (lines 75 to 87, then 88 and 89), '
            'then the background command shows again.',
            () async {
              await appendLines(path, lines(tasks, 75, 87));
              await untilRunning(
                world,
                agent.chatId,
                'Run a 5-second sleep (first)',
              );
              await appendLines(path, lines(tasks, 88, 89));
              await untilRunning(
                world,
                agent.chatId,
                'Run a 3-second background sleep',
              );

              expect(runningIn(world, agent.chatId), (
                'Run a 3-second background sleep',
                DateTime.parse('2026-11-10T21:00:06.260Z'),
              ));
            },
          );

          test(
            'when the agent takes the task\'s notice mid-turn, after its `sleep 5` (lines 75 to 93), '
            'then nothing shows running.',
            () async {
              await appendLines(path, lines(tasks, 75, 93));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null));
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent left `sleep 300` running in the background over two turns (the TaskStop probe up to line 83),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, path) = await withTranscript(
              world,
              AgentKind.claude,
              lines(stopped, 1, 83),
            );
            await untilRunning(
              world,
              agent.chatId,
              'Run a 300-second background sleep probe',
            );
          });

          test(
            'when the agent stops it with TaskStop (lines 84 to 110), '
            'then nothing shows running.',
            () async {
              await appendLines(path, lines(stopped, 84, 110));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null));
            },
          );
        },
      );

      group(
        'Given a Codex chat whose agent left `sleep 15` running past its turn\'s end (the probe up to line 28),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, path) = await withTranscript(
              world,
              AgentKind.codex,
              lines(commands, 1, 28),
            );
            await untilRunning(
              world,
              agent.chatId,
              'sleep 15; echo probe-done',
            );
          });

          test(
            'when its row is read, '
            'then it shows the command as running since its exec call.',
            () {
              expect(runningIn(world, agent.chatId), (
                'sleep 15; echo probe-done',
                DateTime.parse('2026-11-10T21:06:19.486Z'),
              ));
            },
          );

          test(
            'when its row is read, '
            'then the command it shows running is code (S426).',
            () {
              expect(rowOf(world, agent.chatId).runningCommandCode, isTrue);
            },
          );

          test(
            'when its CommandExecution comes (line 29), '
            'then nothing shows running.',
            () async {
              await appendLines(path, lines(commands, 29, 29));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null));
            },
          );
        },
      );

      group(
        'Given a Codex chat whose agent left `sleep 10; echo waited` running in session 9292 past its exec call (the probe up to line 41),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, path) = await withTranscript(
              world,
              AgentKind.codex,
              lines(commands, 1, 41),
            );
            await untilRunning(world, agent.chatId, 'sleep 10; echo waited');
          });

          test(
            'when the agent polls it with write_stdin (lines 42 to 45), '
            'then the row still shows `sleep 10; echo waited` running since its exec call.',
            () async {
              await appendRead(
                world,
                agent.chatId,
                path,
                lines(commands, 42, 45),
              );

              expect(runningIn(world, agent.chatId), (
                'sleep 10; echo waited',
                DateTime.parse('2026-11-10T21:06:49.846Z'),
              ));
            },
          );

          test(
            'when the agent polls it with write_stdin (lines 42 to 45), '
            'then the command the row shows running is code, as its exec call marks it (S426).',
            () async {
              await appendRead(
                world,
                agent.chatId,
                path,
                lines(commands, 42, 45),
              );

              expect(rowOf(world, agent.chatId).runningCommandCode, isTrue);
            },
          );

          test(
            'when the agent polls it and the command ends, the poll\'s output following (lines 42 to 48), '
            'then nothing shows running.',
            () async {
              await appendLines(path, lines(commands, 42, 48));
              await untilRunning(world, agent.chatId, null);

              expect(runningIn(world, agent.chatId), (null, null));
            },
          );
        },
      );

      group(
        'Given a Codex chat whose agent has begun its second turn, before its exec call (the probe up to line 38),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, path) = await withTranscript(
              world,
              AgentKind.codex,
              lines(commands, 1, 38),
            );
            await untilRead(world, agent.chatId, path);
          });

          test(
            'when its exec call runs `sleep 10; echo waited` with its cmd in single quotes (line 39 so written), '
            'then the row shows `sleep 10; echo waited` running since the call.',
            () async {
              await appendRead(world, agent.chatId, path, [
                lines(commands, 39, 39).single.replaceAll(
                  r'\"sleep 10; echo waited\"',
                  "'sleep 10; echo waited'",
                ),
              ]);

              expect(runningIn(world, agent.chatId), (
                'sleep 10; echo waited',
                DateTime.parse('2026-11-10T21:06:49.846Z'),
              ));
            },
          );

          test(
            'when its exec call names its cmd through a variable (line 39 so written), '
            'then the row shows nothing running, never the script\'s source (S336; chat.md, *One machine decides it*, 5).',
            () async {
              await appendRead(world, agent.chatId, path, [
                lines(commands, 39, 39).single.replaceAll(
                  r'const r = await tools.exec_command({cmd: \"sleep 10; echo waited\"',
                  r'const command = \"sleep 10; echo waited\";\n'
                      r'const r = await tools.exec_command({cmd: command',
                ),
              ]);

              expect(runningIn(world, agent.chatId), (null, null));
            },
          );

          test(
            'when its exec call names its cmd through a variable, its output names session 9292, and its turn ends (line 39 so written, 40 to 42, and 56), '
            'then the row names nothing running, while its record counts that command running in the background (S336; shell.md, *Quiet marks, never calls*).',
            () async {
              await appendRead(world, agent.chatId, path, [
                lines(commands, 39, 39).single.replaceAll(
                  r'const r = await tools.exec_command({cmd: \"sleep 10; echo waited\"',
                  r'const command = \"sleep 10; echo waited\";\n'
                      r'const r = await tools.exec_command({cmd: command',
                ),
                ...lines(commands, 40, 42),
                ...lines(commands, 56, 56),
              ]);
              await until(
                () => world.agents.backgroundRunning(agent.chatId).isNotEmpty,
              );

              expect(
                (
                  runningIn(world, agent.chatId),
                  world.agents.backgroundRunning(agent.chatId).length,
                ),
                ((null, null), 1),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
