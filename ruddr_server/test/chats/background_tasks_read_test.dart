import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart' show RunsNow;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/held_reads.dart';
import 'support/compaction_world.dart'
    show
        claudeLoopFired,
        claudePrompt,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd,
        claudeWakeSet;
import 'support/installed_programs.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';
import 'support/version_moves.dart';

/// An agent's background tasks are what its transcript shows running now
/// (S239): each read of them tells its record all its terminal's process
/// runs, and a task the record held that the read doesn't show has ended,
/// whatever end it missed, a restart's or a session switch's; one an
/// earlier process left, its end never written, is none. The record's
/// tasks alone hold a fresh start, a relaunch and a version move, with the
/// wakes its agent set that haven't come (S452), and none goes after a
/// restart before this server read them; a read overtaken by a newer one,
/// or by a switch of its terminal or transcript, tells nothing.
void main() {
  withServerpod(
    'An agent\'s background tasks as its transcript shows them now',
    (builder, _) {
      /// The background tasks chat [chatId]'s record holds on its live
      /// terminal.
      Set<String> tasksOf(PauseWorld world, int chatId) =>
          world.agents.recordOf(chatId)?.liveTerminal?.tasks ?? const {};

      /// The task Claude's [claudeTaskStarted] line at [at] starts, as the
      /// record knows it: a Bash call's, with no call line before it.
      String taskAt(DateTime at) => AgentService.taskOf((
        command: 'Bash',
        code: false,
        since: at.toUtc(),
      ));

      /// Has [agent]'s process start task [id] in the background now, its
      /// transcript writing it, and waits for its record to hold it.
      Future<void> startsTask(
        PauseWorld world,
        AgentView agent,
        String id,
      ) async {
        await appendLines(transcriptOf(world, agent), [
          claudeTaskStarted(id, DateTime.now().toUtc()),
        ]);
        await until(
          () => tasksOf(world, agent.chatId).isNotEmpty,
          what: 'its record to hold its task',
        );
      }

      /// Has [agent]'s process set a wake with ScheduleWakeup, its call
      /// [id], due as it sets it, its transcript writing it, and waits for
      /// its record to hold it (S452).
      Future<void> setsWake(
        PauseWorld world,
        AgentView agent,
        String id,
      ) async {
        final at = DateTime.now().toUtc();
        await appendLines(transcriptOf(world, agent), [
          claudeWakeSet(id, at, at),
        ]);
        await until(
          () =>
              world.agents
                  .recordOf(agent.chatId)
                  ?.liveTerminal
                  ?.wakes
                  .isNotEmpty ??
              false,
          what: 'its record to hold its wake',
        );
      }

      /// Has [agent]'s Claude, the server of [before] stopped, start a
      /// background task in a turn it ends, hc saying it rests; starts the
      /// server again on the same hc, with [versions], and runs [whileHeld]
      /// once its first read of the transcript waits. Returns the restarted
      /// world, and when the task started, once that read lands: its record
      /// holding the task, its row showing it.
      Future<({PauseWorld world, DateTime startedAt})> restartsOverTask(
        PauseWorld before,
        AgentView agent, {
        AgentVersions? versions,
        Future<void> Function(PauseWorld after)? whileHeld,
      }) async {
        final at = DateTime.now().toUtc();
        final path = transcriptOf(before, agent);
        await appendLines(path, [
          claudePrompt('down-turn-${agent.id}', 'Run the check.', at),
          claudeTaskStarted('down-${agent.id}', at),
          claudeTurnEnd('down-end-${agent.id}', at),
        ]);
        before.terminals.status(agent.id, 'idle');
        final held = HeldTranscript(path)..holdLengths();
        try {
          final after = await held.run(
            () => PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              versions: versions,
            ),
          );
          await held.held.timeout(hangAfter);
          await whileHeld?.call(after);
          held.release();
          await until(
            () =>
                tasksOf(after, agent.chatId).contains(taskAt(at)) &&
                after.list.rowOf(agent.chatId)?.runningSince != null,
            what:
                'its record to hold the task its transcript shows, and its row to show it',
          );
          return (world: after, startedAt: at);
        } finally {
          held.release();
        }
      }

      group(
        'Given a Claude chat resting on session "s239-down" with a background task it started, its role\'s fresh start owed meanwhile, and the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            agent = await claudeIn(
              before,
              session: 's239-down',
              state: 'idle',
            );
            await startsTask(before, agent, 'down');
            await before.agents.startFreshByRole(agent.chatId);
            await before.close();
          });

          group(
            'when the task ends while the server is down, its notice taken and that turn ended, and the server starts again on the same hc,',
            () {
              late PauseWorld after;
              late m.AgentRecord record;

              setUpAll(() async {
                final noticeAt = DateTime.now().toUtc();
                await appendLines(transcriptOf(before, agent), [
                  claudeTaskNotice('down', 'Sleep completed', noticeAt),
                  claudeTurnEnd(
                    's239-down-notice-end',
                    noticeAt.add(const Duration(seconds: 1)),
                  ),
                ]);
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                record = (await after.agents.until(
                  agent.chatId,
                  (record) => record.openMove?.kind == m.MoveKind.fresh,
                  timeout: hangAfter,
                ))!;
              });

              test(
                'then its terminal holds no task: the first read closed it.',
                () {
                  expect(record.terminalAt(agent.id)!.tasks, isEmpty);
                },
              );

              test('then its role\'s fresh start goes in at its rest.', () {
                expect(
                  record.cause,
                  const m.Cause(m.Asker.server, 'its role starts fresh'),
                );
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat working on session "s239-working", its role\'s fresh start owed at its rest, and the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            agent = await claudeIn(
              before,
              session: 's239-working',
              state: 'working',
            );
            await before.agents.startFreshByRole(agent.chatId);
            await before.close();
          });

          group(
            'when Claude starts a background task and rests while the server is down, and the server starts again on the same hc, its first read of the transcript landing after its recovery,',
            () {
              late DateTime startedAt;
              late m.AgentRecord record;
              late DateTime? showsSince;

              setUpAll(() async {
                final (:world, startedAt: at) = await restartsOverTask(
                  before,
                  agent,
                );
                startedAt = at;
                record = world.agents.recordOf(agent.chatId)!;
                showsSince = world.list.rowOf(agent.chatId)!.runningSince;
              });

              test(
                'then its record opens no move: the running task holds its fresh start.',
                () {
                  expect(record.openMove, isNull);
                },
              );

              test(
                'then its row shows the task running, since it started.',
                () {
                  expect(showsSince, startedAt);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat resting on session "s239-old" with a background task it started, its record holding it,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await claudeIn(world, session: 's239-old', state: 'idle');
            path = transcriptOf(world, agent);
            await startsTask(world, agent, 'old');
          });

          group(
            'when its session switches to "s239-new", which starts a task of its own, and the old task\'s notice lands in the old transcript,',
            () {
              late String started;
              late Set<String> tasks;

              setUpAll(() async {
                final at = DateTime.now().toUtc();
                started = taskAt(at);
                final next = '${(await scratchFolder()).path}/s239-new.jsonl';
                await writeLines(next, [claudeTaskStarted('new', at)]);
                await world.labelSession(
                  agent.id,
                  sessionId: 's239-new',
                  path: next,
                  source: 'clear',
                );
                await appendLines(path, [
                  claudeTaskNotice(
                    'old',
                    'Sleep completed',
                    at.add(const Duration(seconds: 1)),
                  ),
                ]);
                await until(
                  () => tasksOf(world, agent.chatId).contains(started),
                  what: 'its record to hold the new session\'s task',
                );
                tasks = tasksOf(world, agent.chatId);
              });

              test(
                'then its record holds the new session\'s task alone: the old one closed with the switch.',
                () {
                  expect(tasks, {started});
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat resting on session "s239-before", a read of its background tasks waiting on that transcript,',
        () {
          late HeldTranscript held;
          late PauseWorld world;
          late AgentView agent;
          late Future<Object?> waiting;

          setUpAll(() async {
            final path = '${(await scratchFolder()).path}/s239-before.jsonl';
            held = HeldTranscript(path);
            addTearDown(held.release);
            world = await held.run(() => PauseWorld.start(builder));
            agent = await world.launch();
            await writeLines(path, [
              claudePrompt(
                's239-before',
                'Start here.',
                DateTime.now().toUtc(),
              ),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 's239-before',
              path: path,
            );
            await world.status(agent.id, 'idle');
            await world.agents.readBackground(agent.chatId);
            held.holdLengths();
            waiting = held.run(() => world.agents.readBackground(agent.chatId));
            await held.held.timeout(hangAfter);
          });

          group(
            'when its session switches to "s239-after", which starts a task, and the waiting read ends once the switch\'s read shows that task,',
            () {
              late String started;
              late Set<String> tasks;

              setUpAll(() async {
                final at = DateTime.now().toUtc();
                started = taskAt(at);
                final next = '${(await scratchFolder()).path}/s239-after.jsonl';
                await writeLines(next, [claudeTaskStarted('after', at)]);
                await world.labelSession(
                  agent.id,
                  sessionId: 's239-after',
                  path: next,
                  source: 'clear',
                );
                await until(
                  () => tasksOf(world, agent.chatId).contains(started),
                  what: 'its record to hold the new session\'s task',
                );
                held.release();
                await waiting;
                tasks = tasksOf(world, agent.chatId);
              });

              test(
                'then its record still holds that task alone: the overtaken read told it nothing.',
                () {
                  expect(tasks, {started});
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat resting on session "s274-before", its chat list\'s own read of its background tasks waiting on that transcript,',
        () {
          late HeldTranscript held;
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final path = '${(await scratchFolder()).path}/s274-before.jsonl';
            held = HeldTranscript(path);
            addTearDown(held.release);
            world = await held.run(() => PauseWorld.start(builder));
            agent = await world.launch();
            await writeLines(path, [
              claudePrompt(
                's274-before',
                'Start here.',
                DateTime.now().toUtc(),
              ),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 's274-before',
              path: path,
            );
            await world.status(agent.id, 'idle');
            await world.agents.readBackground(agent.chatId);
            held.holdLengths();
            // A line its tail reads has its chat list read its tasks again,
            // the one read of that transcript asked from now on.
            await appendLines(path, [
              claudePrompt('s274-before', 'Go on.', DateTime.now().toUtc()),
            ]);
            await held.held.timeout(hangAfter);
          });

          group(
            'when its session switches to "s274-after", which starts a task,',
            () {
              late String started;
              late Set<String> tasks;

              setUpAll(() async {
                final at = DateTime.now().toUtc();
                started = taskAt(at);
                final next = '${(await scratchFolder()).path}/s274-after.jsonl';
                await writeLines(next, [claudeTaskStarted('after', at)]);
                await world.labelSession(
                  agent.id,
                  sessionId: 's274-after',
                  path: next,
                  source: 'clear',
                );
                await until(
                  () => tasksOf(world, agent.chatId).contains(started),
                  what: 'its record to hold the new session\'s task',
                );
                tasks = tasksOf(world, agent.chatId);
              });

              test(
                'then its record holds that task alone, as the read the switch dropped still waits.',
                () {
                  expect(tasks, {started});
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat resting on session "s274-fresh", its chat list\'s own read of its background tasks waiting on that transcript,',
        () {
          late HeldTranscript held;
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final path = '${(await scratchFolder()).path}/s274-fresh.jsonl';
            held = HeldTranscript(path);
            addTearDown(held.release);
            world = await held.run(() => PauseWorld.start(builder));
            agent = await world.launch();
            final at = DateTime.now().toUtc();
            await writeLines(path, [
              claudePrompt('s274-fresh', 'Start here.', at),
              claudeTurnEnd('s274-fresh-end', at),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 's274-fresh',
              path: path,
            );
            await world.status(agent.id, 'idle');
            await world.untilTailReads(agent.chatId, path);
            held.holdLengths();
            // A line its tail reads has its chat list read its tasks again,
            // the one read of that transcript asked from now on.
            await appendLines(path, [
              claudePrompt('s274-fresh', 'Go on.', DateTime.now().toUtc()),
            ]);
            await held.held.timeout(hangAfter);
          });

          group(
            'when Start fresh replaces its terminal with one on session "s274-fresh-after", which starts a task,',
            () {
              late String started;
              late Set<String> tasks;

              setUpAll(() async {
                final next =
                    '${(await scratchFolder()).path}/s274-fresh-after.jsonl';
                world.terminals.onRun = (address) {
                  world.reportSession(
                    address,
                    sessionId: 's274-fresh-after',
                    path: next,
                  );
                };
                final fresh = await world.agents.startFresh(agent.chatId);
                await hcHolds(
                  world.agents.gateway,
                  address: fresh.id,
                  shows: (terminal) =>
                      terminal.labels['ruddr.transcript'] == next,
                );
                // Its task starts once its terminal is made: one from
                // before it would be an earlier process's.
                final at = DateTime.now().toUtc();
                started = taskAt(at);
                await writeLines(next, [claudeTaskStarted('after', at)]);
                await until(
                  () => tasksOf(world, agent.chatId).contains(started),
                  what: 'its record to hold the new session\'s task',
                );
                tasks = tasksOf(world, agent.chatId);
              });

              test(
                'then its record holds that task alone, as the read its old tail left still waits.',
                () {
                  expect(tasks, {started});
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat resting on session "s239-twice" with a background task it started, its record holding it, and a read of its background tasks waiting on that transcript,',
        () {
          late HeldTranscript held;
          late PauseWorld world;
          late AgentView agent;
          late String started;
          late Future<RunsNow?> first;

          setUpAll(() async {
            final path = '${(await scratchFolder()).path}/s239-twice.jsonl';
            held = HeldTranscript(path);
            addTearDown(held.release);
            world = await held.run(() => PauseWorld.start(builder));
            agent = await world.launch();
            final at = DateTime.now().toUtc();
            started = taskAt(at);
            await writeLines(path, [claudeTaskStarted('twice', at)]);
            await world.labelSession(
              agent.id,
              sessionId: 's239-twice',
              path: path,
            );
            await world.status(agent.id, 'idle');
            await until(
              () => tasksOf(world, agent.chatId).contains(started),
              what: 'its record to hold its task',
            );
            held.holdLengths();
            first = held.run(() => world.agents.readBackground(agent.chatId));
            await held.held.timeout(hangAfter);
          });

          group('when another read begins, and both end,', () {
            List<String>? tasksIn(RunsNow? read) => read?.runs
                .map((run) => AgentService.taskOf(run.command))
                .toList();
            late List<String>? firstReturned;
            late List<String>? secondReturned;

            setUpAll(() async {
              final second = held.run(
                () => world.agents.readBackground(agent.chatId),
              );
              held.release();
              firstReturned = tasksIn(await first);
              secondReturned = tasksIn(await second);
            });

            test(
              'then the first returns the task as the second does: the read that overtook it answers for it, as the row\'s read needs.',
              () {
                expect(
                  [firstReturned, secondReturned],
                  [
                    [started],
                    [started],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat on session "s239-resumed" whose transcript holds a task its earlier process started on 2026-11-01, before hc made its terminal, and never ended,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await claudeIn(
              world,
              session: 's239-resumed',
              state: 'idle',
              lines: [
                claudeTaskStarted('earlier', DateTime.utc(2026, 11, 1, 9)),
              ],
            );
          });

          group('when its process starts a task of its own,', () {
            late String started;
            late Set<String> tasks;
            late DateTime? showsSince;

            setUpAll(() async {
              final at = DateTime.now().toUtc();
              started = taskAt(at);
              await appendLines(transcriptOf(world, agent), [
                claudeTaskStarted('own', at),
              ]);
              await until(
                () => tasksOf(world, agent.chatId).contains(started),
                what: 'its record to hold its process\'s task',
              );
              tasks = tasksOf(world, agent.chatId);
              showsSince = world.list.rowOf(agent.chatId)!.runningSince;
            });

            test(
              'then its record holds that task alone, none of its earlier process\'s.',
              () {
                expect(tasks, {started});
              },
            );

            test(
              'then its row shows that task running, since it started.',
              () {
                expect(showsSince, DateTime.parse(started.split(' ').first));
              },
            );
          });
        },
      );

      group(
        'Given Claude resting on Claude Code 2.1.300, reporting session "s239-move", with a background task it started, and Claude Code 2.1.330 found installed since,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late InstalledPrograms programs;

          setUpAll(() async {
            programs = InstalledPrograms(
              claude: '2.1.300 (Claude Code)',
              codex: 'codex-cli 0.169.0',
            );
            final versions = await versionsOf(programs);
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              versions: versions,
            );
            agent = await claudeIn(world, session: 's239-move', state: 'idle');
            await startsTask(world, agent, 'move');
            programs.claude = '2.1.330 (Claude Code)';
            await versions.read();
          });

          group(
            'when its next turn ends, you Update all now, and after it the task\'s notice comes and the turn it begins ends,',
            () {
              late DateTime noticeAt;
              late List<VersionMove> moves;

              setUpAll(() async {
                await turnEnds(world, agent, replyModel: 'claude-haiku-5-5');
                await world.versionMoves!.updateAll();
                noticeAt = DateTime.now().toUtc();
                await world.status(agent.id, 'working');
                await appendLines(transcriptOf(world, agent), [
                  claudeTaskNotice('move', 'Sleep completed', noticeAt),
                  claudeTurnEnd(
                    's239-move-notice-end',
                    noticeAt.add(const Duration(milliseconds: 1)),
                  ),
                ]);
                world.terminals.status(agent.id, 'idle');
                await until(
                  () => stopped(world, agent.id),
                  what: 'its move to stop its agent',
                );
                moves = await VersionMove.db.find(
                  builder.build(),
                  where: (t) => t.chatId.equals(agent.chatId),
                );
              });

              test(
                'then it moved once onto 2.1.330, not while its task ran, once it had ended.',
                () {
                  expect(
                    [
                      for (final move in moves)
                        (move.version, !move.startedAt.isBefore(noticeAt)),
                    ],
                    [('2.1.330', true)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Claude working on Claude Code 2.1.300, reporting session "s239-owed", its move onto 2.1.330 owed at its rest, and the server stopped,',
        () {
          late AgentVersions versions;
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            final programs = InstalledPrograms(
              claude: '2.1.300 (Claude Code)',
              codex: 'codex-cli 0.169.0',
            );
            versions = await versionsOf(programs);
            before = await PauseWorld.start(builder, versions: versions);
            agent = await claudeIn(
              before,
              session: 's239-owed',
              state: 'working',
            );
            programs.claude = '2.1.330 (Claude Code)';
            await versions.read();
            await before.versionMoves!.updateAll();
            await before.close();
          });

          group(
            'when Claude starts a background task and rests while the server is down, and the server starts again on the same hc, its version moves updated before its first read of the transcript lands,',
            () {
              late m.AgentRecord record;

              setUpAll(() async {
                final (:world, startedAt: _) = await restartsOverTask(
                  before,
                  agent,
                  versions: versions,
                  whileHeld: (after) => after.versionMoves!.updateAll(),
                );
                record = world.agents.recordOf(agent.chatId)!;
              });

              test(
                'then its record opens no move: the running task holds its version move.',
                () {
                  expect(record.openMove, isNull);
                },
              );
            },
          );
        },
      );

      group(
        'Given Claude resting on Claude Code 2.1.300, reporting session "s452-move", with a wake it set with ScheduleWakeup pending, and Claude Code 2.1.330 found installed since,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late InstalledPrograms programs;

          setUpAll(() async {
            programs = InstalledPrograms(
              claude: '2.1.300 (Claude Code)',
              codex: 'codex-cli 0.169.0',
            );
            final versions = await versionsOf(programs);
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              versions: versions,
            );
            agent = await claudeIn(world, session: 's452-move', state: 'idle');
            await setsWake(world, agent, 'move');
            programs.claude = '2.1.330 (Claude Code)';
            await versions.read();
          });

          group(
            'when its next turn ends, you Update all now, and after it the wake comes and the turn it begins ends,',
            () {
              late DateTime cameAt;
              late List<VersionMove> moves;

              setUpAll(() async {
                await turnEnds(world, agent, replyModel: 'claude-haiku-5-5');
                await world.versionMoves!.updateAll();
                cameAt = DateTime.now().toUtc();
                await world.status(agent.id, 'working');
                await appendLines(transcriptOf(world, agent), [
                  claudeLoopFired('move', 'Check the parser.', cameAt),
                  claudeTurnEnd(
                    's452-move-wake-end',
                    cameAt.add(const Duration(milliseconds: 1)),
                  ),
                ]);
                world.terminals.status(agent.id, 'idle');
                await until(
                  () => stopped(world, agent.id),
                  what: 'its move to stop its agent',
                );
                moves = await VersionMove.db.find(
                  builder.build(),
                  where: (t) => t.chatId.equals(agent.chatId),
                );
              });

              test(
                'then it moved once onto 2.1.330, not while its wake was pending, once it had come.',
                () {
                  expect(
                    [
                      for (final move in moves)
                        (move.version, !move.startedAt.isBefore(cameAt)),
                    ],
                    [('2.1.330', true)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat resting on session "s452-fresh" with a wake it set with ScheduleWakeup pending,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await claudeIn(world, session: 's452-fresh', state: 'idle');
            await setsWake(world, agent, 'fresh');
          });

          group(
            'when its role\'s fresh start is owed, and after it the wake comes and the turn it begins ends,',
            () {
              late m.MoveRec? whilePending;
              late m.AgentRecord record;

              setUpAll(() async {
                await world.agents.startFreshByRole(agent.chatId);
                whilePending = world.agents.recordOf(agent.chatId)!.openMove;
                final cameAt = DateTime.now().toUtc();
                await world.status(agent.id, 'working');
                await appendLines(transcriptOf(world, agent), [
                  claudeLoopFired('fresh', 'Check the parser.', cameAt),
                  claudeTurnEnd(
                    's452-fresh-wake-end',
                    cameAt.add(const Duration(milliseconds: 1)),
                  ),
                ]);
                world.terminals.status(agent.id, 'idle');
                record = (await world.agents.until(
                  agent.chatId,
                  (record) => record.openMove?.kind == m.MoveKind.fresh,
                  timeout: hangAfter,
                ))!;
              });

              test(
                'then its fresh start waits while its wake is pending.',
                () {
                  expect(whilePending, isNull);
                },
              );

              test(
                'then its role\'s fresh start goes in at its rest once the wake came.',
                () {
                  expect(
                    record.cause,
                    const m.Cause(m.Asker.server, 'its role starts fresh'),
                  );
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
