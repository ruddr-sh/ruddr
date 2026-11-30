import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show resumeNote, typedNote;
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show
        claudeDequeue,
        claudeEnqueue,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// The agents after a restart (S233; startup/p2 A; startup.md, The agents
/// after a restart): a restart pauses every agent with a session, its line
/// saying what stopped it. One it stopped in its turn goes on from that
/// pause by itself, on its session, model and effort, with Ruddr's
/// "Continue where you stopped.", the next a minute later, coordinators
/// before members; what an interruption held then goes on at its time. One
/// at rest, one you paused, one archived and one blocked on an Allow? stay
/// paused, and so does one whose turn ended while the server was down.
void main() {
  final stoppedAt = DateTime.utc(2026, 11, 28, 14, 33);
  final backAt = DateTime.utc(2026, 11, 28, 14, 35);

  withServerpod(
    'The agents after a restart',
    (builder, _) {
      /// The `terminal.run`s [world]'s hc was asked for chat [chatId], in
      /// order: each one's argv.
      List<List<String>> runsFor(ResumeWorld world, int chatId) => [
        for (final (method, params) in world.chats.core.calls)
          if (method == 'terminal.run' &&
              (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
            (params['argv']! as List).cast<String>(),
      ];

      /// The terminal [world]'s hc made for chat [chatId]'s latest run.
      String latestTerminalOf(ResumeWorld world, int chatId) => world
          .chats
          .terminals
          .records
          .entries
          .lastWhere(
            (entry) =>
                (entry.value['labels'] as Map)['ruddr.chat'] == '$chatId',
          )
          .key;

      /// What [argv] runs on: the session it resumes, its model and its
      /// effort.
      List<String> resumedOn(List<String> argv) => [
        for (final flag in ['--resume', '--model', '--effort'])
          argv[argv.indexOf(flag) + 1],
      ];

      /// Waits until [agent]'s record in [world] has read a line that
      /// starts a turn.
      Future<void> untilBegun(ResumeWorld world, _Agent agent) => until(
        () =>
            world.chats.agents.recordOf(agent.chatId)?.liveTerminal?.begunAt !=
            null,
        what: 'its turn begun',
      );

      /// [world]'s Claude agent of [session], on [model] and [effort] when
      /// given, in its turn: its transcript reads your [prompt] at [at],
      /// hc saying it works.
      Future<_Agent> inTurn(
        ResumeWorld world,
        String session, {
        required String prompt,
        required DateTime at,
        String? model,
        String? effort,
      }) async {
        final agent = await world.idleAgent(
          session,
          model: model,
          effort: effort,
        );
        await world.writes(agent.path, [claudePrompt('u1', prompt, at)]);
        await world.status(agent.agentId, 'working');
        await untilBegun(world, agent);
        return agent;
      }

      /// [world]'s Claude member named [name] in [lead]'s team, of
      /// [session], in its turn: its transcript reads your [prompt] at
      /// [at], hc saying it works.
      Future<_Agent> memberInTurn(
        ResumeWorld world,
        _Agent lead, {
        required String name,
        required String session,
        required String prompt,
        required DateTime at,
      }) async {
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        final view = await world.chats.agents.launchMember(
          LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
          coordinatorChatId: lead.chatId,
          name: name,
          parent: lead.agentId,
        );
        await until(() => world.chats.agents.agents.containsKey(view.id));
        final path = await world.chats.recordFor(
          view,
          const [],
          session: session,
        );
        await world.status(view.id, 'idle');
        final agent = (agentId: view.id, chatId: view.chatId, path: path);
        await world.writes(path, [claudePrompt('u1', prompt, at)]);
        await world.status(view.id, 'working');
        await untilBegun(world, agent);
        return agent;
      }

      /// [before]'s server, stopped, started again at [at] on the hc it
      /// left, which keeps each of [lost] finished for [reason], as a
      /// started core keeps one nothing runs any more; in WSL with
      /// [onWsl]; its agents' own writes through [agentSessions] when
      /// given.
      Future<ResumeWorld> startedAgain(
        ResumeWorld before,
        List<_Agent> lost, {
        required String reason,
        required DateTime at,
        bool onWsl = false,
        WithSession? agentSessions,
      }) {
        for (final agent in lost) {
          before.chats.terminals.finishedAway(agent.agentId, reason: reason);
        }
        before.clock.moveTo(at);
        return ResumeWorld.start(
          builder,
          clock: before.clock,
          core: before.chats.core,
          terminals: before.chats.terminals,
          onWsl: onWsl,
          agentSessions: agentSessions,
        );
      }

      /// The pause, resume and Ruddr's resume lines of [world]'s chat
      /// [chatId] as its thread's page holds them, in order: each one's
      /// kind, and its words: a pause's why, Ruddr's text.
      Future<List<(ChatItemKind, String?)>> threadOf(
        ResumeWorld world,
        int chatId,
      ) async => [
        for (final item in (await world.chats.transcripts.page(chatId)).items)
          if (item.kind == ChatItemKind.paused ||
              item.kind == ChatItemKind.resumed)
            (item.kind, item.pauseWhy)
          else if (item.ruddrResume ?? false)
            (item.kind, item.text),
      ];

      /// Writes, at [at], Claude's line of Ruddr's "Continue where you
      /// stopped." into [agent]'s transcript, as it takes it.
      Future<void> takesNote(ResumeWorld world, _Agent agent, DateTime at) =>
          world.writes(agent.path, [claudePrompt('u2', resumeNote, at)]);

      group(
        'Given a Claude chat of session "s233-mid" on opus at high effort, in its turn on your prompt "Check the parser." as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await inTurn(
              before,
              's233-mid',
              prompt: 'Check the parser.',
              at: stoppedAt,
              model: 'opus',
              effort: 'high',
            );
            await before.close();
          });

          group(
            'when the server starts again in WSL at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest at 14:35:01, its transcript taking Ruddr\'s note a second later,',
            () {
              final reportsAt = backAt.add(const Duration(seconds: 1));
              final takenAt = backAt.add(const Duration(seconds: 2));
              late ResumeWorld world;
              late List<String> resume;
              late List<String> typed;
              late List<(ChatItemKind, String?)> thread;

              setUpAll(() async {
                world = await startedAgain(
                  before,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: backAt,
                  onWsl: true,
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                resume = runsFor(world, agent.chatId).last;
                final back = latestTerminalOf(world, agent.chatId);
                world.clock.moveTo(reportsAt);
                await world.status(back, 'idle');
                await until(
                  () => world
                      .typedInto(back)
                      .any(
                        (text) => text.contains(resumeNote),
                      ),
                  what: 'its note',
                );
                typed = world.typedInto(back);
                world.clock.moveTo(takenAt);
                await takesNote(world, agent, takenAt);
                await until(
                  () => world.chats.agents.lastResumedAt(agent.chatId) != null,
                  what: 'its resume line',
                );
                thread = await threadOf(world, agent.chatId);
              });

              test(
                'then its agent is launched again, resuming its session on opus at high effort.',
                () {
                  expect(resumedOn(resume), ['s233-mid', 'opus', 'high']);
                },
              );

              test(
                'then "Continue where you stopped." goes into its new terminal once, as Ruddr\'s.',
                () {
                  expect(
                    typed.where((text) => text.contains(resumeNote)),
                    hasLength(1),
                  );
                },
              );

              test(
                'then its thread holds the restart\'s pause line, saying WSL restarted, its resume line, then Ruddr\'s "Continue where you stopped.".',
                () {
                  expect(thread, [
                    (ChatItemKind.paused, 'WSL restarted'),
                    (ChatItemKind.resumed, null),
                    (ChatItemKind.notice, 'Continue where you stopped.'),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator at rest, its member "reviewer" in its turn on your prompt "Review the parser.", '
        'and a second coordinator, made after that member, in its turn on your prompt "Check the parser.", as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent lead;
          late _Agent member;
          late _Agent second;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            lead = await before.idleAgent('s233-lead');
            member = await memberInTurn(
              before,
              lead,
              name: 'reviewer',
              session: 's233-reviewer',
              prompt: 'Review the parser.',
              at: stoppedAt,
            );
            second = await inTurn(
              before,
              's233-second',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
            await before.close();
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps their terminals finished for the reason stopped_by_restart, '
            'and the clock comes to 14:36,',
            () {
              late ResumeWorld world;
              final resumedAt = <int, DateTime>{};
              late bool leadPaused;
              late Interruption? leadInterruption;

              setUpAll(() async {
                before.chats.terminals.onRun = (address) {
                  final labels =
                      before.chats.terminals.records[address]!['labels'] as Map;
                  final chatId = int.parse(labels['ruddr.chat'] as String);
                  resumedAt[chatId] = before.clock.now();
                };
                world = await startedAgain(
                  before,
                  [lead, member, second],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                await until(
                  () => resumedAt.containsKey(second.chatId),
                  what: 'the second coordinator\'s resume',
                );
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 36));
                await until(
                  () => resumedAt.containsKey(member.chatId),
                  what: 'the member\'s resume',
                );
                leadPaused =
                    world.chats.agents.rowOf(lead.chatId)?.pausedAt != null;
                leadInterruption = world.interruptionOf(lead.chatId);
              });

              test(
                'then the second coordinator goes on at 14:35, and its member a minute later, at 14:36.',
                () {
                  expect(
                    [resumedAt[second.chatId], resumedAt[member.chatId]],
                    [backAt, DateTime.utc(2026, 11, 28, 14, 36)],
                  );
                },
              );

              test(
                'then the coordinator at rest stays paused, with nothing to go on with.',
                () {
                  expect(
                    (
                      leadPaused,
                      leadInterruption,
                      resumedAt.containsKey(lead.chatId),
                    ),
                    (true, null, false),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s233-rest" at rest as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await before.idleAgent('s233-rest');
            await before.close();
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and the clock comes to 14:45, and you then write "Go on." to it,',
            () {
              late ResumeWorld world;
              late bool paused;
              late Interruption? pausedInterruption;
              late int runsWhilePaused;
              late List<String> resume;

              setUpAll(() async {
                world = await startedAgain(
                  before,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.stand is m.Paused,
                );
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 45));
                paused =
                    world.chats.agents.rowOf(agent.chatId)?.pausedAt != null;
                pausedInterruption = world.interruptionOf(agent.chatId);
                runsWhilePaused = runsFor(world, agent.chatId).length;
                await world.chats.agents.sendToChat(agent.chatId, 'Go on.');
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                resume = runsFor(world, agent.chatId).last;
              });

              test(
                'then until you wrote, it stayed paused, with nothing to go on with.',
                () {
                  expect(
                    (
                      paused,
                      pausedInterruption,
                      runsWhilePaused,
                    ),
                    (true, null, 1),
                  );
                },
              );

              test('then your message resumes it on its session.', () {
                expect(resumedOn(resume).first, 's233-rest');
              });
            },
          );
        },
      );

      group(
        'Given three Claude chats as the server stopped at 14:33: "s233-yours", which you paused, '
        'and "s233-archived", archived in its turn on your prompt "Check the parser.", its pause waiting for its turn\'s end, '
        'and "s233-blocked", in its turn on your prompt "Check the parser.", blocked on an Allow?,',
        () {
          late ResumeWorld before;
          late _Agent yours;
          late _Agent archived;
          late _Agent blocked;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            yours = await before.idleAgent('s233-yours');
            await before.chats.pause(yours.chatId, session: 's233-yours');
            archived = await inTurn(
              before,
              's233-archived',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
            await before.chats.agents.ask(archived.chatId, const m.Archive());
            await before.chats.agents.until(
              archived.chatId,
              (record) => record.archived && record.stand is m.Pausing,
            );
            blocked = await inTurn(
              before,
              's233-blocked',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
            before.chats.terminals.label(blocked.agentId, {
              'ruddr.ask.a1': jsonEncode({'tool': 'Bash', 'what': 'dart test'}),
            });
            await before.chats.agents.until(
              blocked.chatId,
              (record) => record.liveTerminal?.asks ?? false,
            );
            await before.status(blocked.agentId, 'blocked');
            await before.close();
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps the terminals of the archived and the blocked finished for the reason stopped_by_restart, '
            'and once their transcripts are read, the clock comes to 14:45,',
            () {
              late ResumeWorld world;
              late List<(bool, Interruption?, int)> after;

              setUpAll(() async {
                world = await startedAgain(
                  before,
                  [archived, blocked],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                for (final agent in [yours, archived, blocked]) {
                  await world.chats.agents.until(
                    agent.chatId,
                    (record) => record.stand is m.Paused,
                  );
                }
                await world.chats.list.summarized;
                // A move of the rules alone, through the same queue: what
                // the reads told each record is taken by then.
                for (final agent in [yours, archived, blocked]) {
                  await world.chats.agents.ask(
                    agent.chatId,
                    const m.TeamMoved(),
                  );
                }
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 45));
                after = [
                  for (final agent in [yours, archived, blocked])
                    (
                      world.chats.agents.rowOf(agent.chatId)?.pausedAt != null,
                      world.interruptionOf(agent.chatId),
                      runsFor(world, agent.chatId).length,
                    ),
                ];
              });

              test(
                'then each of the three stays paused, with nothing to go on with.',
                () {
                  expect(after, [
                    (true, null, 1),
                    (true, null, 1),
                    (true, null, 1),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s233-limit" whose turn on your prompt "Check the parser." stopped at 17:00 on its 5-hour limit, resetting at 22:00, '
        'and its next try at 22:01, as the server stopped at 18:00,',
        () {
          final limitAt = DateTime.utc(2026, 11, 28, 17);
          final resetAt = DateTime.utc(2026, 11, 28, 22);
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(limitAt),
            );
            agent = await inTurn(
              before,
              's233-limit',
              prompt: 'Check the parser.',
              at: limitAt,
            );
            await before.writes(agent.path, [
              claudeApiError(
                'limit',
                'You\'ve hit your limit · resets 10pm',
                limitAt,
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: resetAt,
                rateLimitType: 'five_hour',
              ),
            ]);
            await before.status(agent.agentId, 'error');
            await until(
              () =>
                  before.interruptionOf(agent.chatId)?.nextTryAt ==
                  resetAt.add(const Duration(minutes: 1)),
              what: 'its limit\'s try',
            );
            before.clock.moveTo(DateTime.utc(2026, 11, 28, 18));
            await before.close();
          });

          group(
            'when the server starts again at 18:05 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and the clock comes to 22:01, and its new terminal reports in at rest,',
            () {
              late ResumeWorld world;
              late Interruption? kept;
              late int runsBefore;
              late List<String> resume;
              late List<String> typed;

              setUpAll(() async {
                world = await startedAgain(
                  before,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: DateTime.utc(2026, 11, 28, 18, 5),
                );
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.stand is m.Paused,
                );
                kept = world.interruptionOf(agent.chatId);
                runsBefore = runsFor(world, agent.chatId).length;
                world.clock.moveTo(resetAt.add(const Duration(minutes: 1)));
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                resume = runsFor(world, agent.chatId).last;
                final back = latestTerminalOf(world, agent.chatId);
                await world.status(back, 'idle');
                await until(
                  () => world
                      .typedInto(back)
                      .any(
                        (text) => text.contains(resumeNote),
                      ),
                  what: 'its note',
                );
                typed = world.typedInto(back);
              });

              test(
                'then until 22:01 its limit\'s wait stays as it was, its try at 22:01, with nothing run.',
                () {
                  expect(
                    (kept?.cause, kept?.nextTryAt, runsBefore),
                    (
                      InterruptionCause.usageLimit,
                      resetAt.add(const Duration(minutes: 1)),
                      1,
                    ),
                  );
                },
              );

              test(
                'then at 22:01 its agent is launched again, resuming its session.',
                () {
                  expect(resumedOn(resume).first, 's233-limit');
                },
              );

              test(
                'then "Continue where you stopped." goes into its new terminal once, as Ruddr\'s.',
                () {
                  expect(
                    typed.where((text) => text.contains(resumeNote)),
                    hasLength(1),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s233-late" in its turn on your prompt "Check the parser." as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await inTurn(
              before,
              's233-late',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
            await before.close();
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason host_shutdown, '
            'and the restart\'s pause line is still being written as its new terminal reports in at rest at 14:35:01 and its transcript takes Ruddr\'s note at 14:35:02, '
            'and that line is written at 14:35:03,',
            () {
              final reportsAt = backAt.add(const Duration(seconds: 1));
              final takenAt = backAt.add(const Duration(seconds: 2));
              final writtenAt = backAt.add(const Duration(seconds: 3));
              late ResumeWorld world;
              late List<(ChatItemKind, String?)> thread;

              setUpAll(() async {
                final writing = Completer<void>();
                final written = Completer<void>();
                addTearDown(() {
                  if (!written.isCompleted) written.complete();
                });
                world = await startedAgain(
                  before,
                  [agent],
                  reason: 'host_shutdown',
                  at: backAt,
                  agentSessions: <T>(Future<T> Function(Session) action) async {
                    final row = await action(builder.build());
                    if (row is ChatPause &&
                        row.resumedAt == null &&
                        !writing.isCompleted) {
                      writing.complete();
                      await written.future;
                    }
                    return row;
                  },
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                await untilDone(writing.future, 'its pause line\'s write');
                final back = latestTerminalOf(world, agent.chatId);
                world.clock.moveTo(reportsAt);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNote),
                  what: 'its note',
                );
                world.clock.moveTo(takenAt);
                await takesNote(world, agent, takenAt);
                world.clock.moveTo(writtenAt);
                written.complete();
                await until(
                  () => world.chats.agents.lastResumedAt(agent.chatId) != null,
                  what: 'its resume line',
                );
                thread = await threadOf(world, agent.chatId);
              });

              test(
                'then its thread holds its resume line before Ruddr\'s "Continue where you stopped.".',
                () {
                  expect(thread, [
                    (ChatItemKind.paused, 'logged out or shut down'),
                    (ChatItemKind.resumed, null),
                    (ChatItemKind.notice, 'Continue where you stopped.'),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s233-ended" in its turn on your prompt "Check the parser." as the server stopped at 14:33, '
        'and its transcript ending that turn at 14:33:02, while the server was down,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await inTurn(
              before,
              's233-ended',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
            await before.close();
            final endedAt = stoppedAt.add(const Duration(seconds: 2));
            await before.writes(agent.path, [
              claudeReply('r1', 'The parser is fine.', endedAt, tokens: 3000),
              claudeTurnEnd('e1', endedAt),
            ]);
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and the clock comes to 14:45,',
            () {
              late ResumeWorld world;
              late (bool, Interruption?, int) after;

              setUpAll(() async {
                world = await startedAgain(
                  before,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.stand is m.Paused,
                );
                await until(
                  () => world.chats.list.transcriptsRead(agent.chatId),
                  what: 'its transcripts read',
                );
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 45));
                after = (
                  world.chats.agents.rowOf(agent.chatId)?.pausedAt != null,
                  world.interruptionOf(agent.chatId),
                  runsFor(world, agent.chatId).length,
                );
              });

              test(
                'then it stays paused, with nothing to go on with.',
                () {
                  expect(after, (true, null, 1));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s233-queued" in its turn on your prompt "Check the parser." as the server stopped at 14:33, '
        'and "Check the tests next." you sent it at 14:33:01, queued in Claude,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await inTurn(
              before,
              's233-queued',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
            final queuedAt = stoppedAt.add(const Duration(seconds: 1));
            before.clock.moveTo(queuedAt);
            await before.chats.agents.send(
              agent.agentId,
              'Check the tests next.',
            );
            await until(
              () => before
                  .typedInto(agent.agentId)
                  .contains('Check the tests next.'),
              what: 'your message typed',
            );
            await before.writes(agent.path, [
              claudeEnqueue('Check the tests next.', queuedAt),
            ]);
            await before.close();
          });

          group(
            'when its transcript ends that turn at 14:33:03 and takes "Check the tests next." at 14:33:04, while the server is down, '
            'and the server starts again at 14:35 on an hc that keeps its terminal finished for the reason host_shutdown,',
            () {
              late List<String> resume;
              late Interruption? interruption;

              setUpAll(() async {
                final endedAt = stoppedAt.add(const Duration(seconds: 3));
                final takenAt = stoppedAt.add(const Duration(seconds: 4));
                await before.writes(agent.path, [
                  claudeReply(
                    'r1',
                    'The parser is fine.',
                    endedAt,
                    tokens: 3000,
                  ),
                  claudeTurnEnd('e1', endedAt),
                  claudeDequeue(takenAt),
                  claudePrompt('u2', 'Check the tests next.', takenAt),
                ]);
                final world = await startedAgain(
                  before,
                  [agent],
                  reason: 'host_shutdown',
                  at: backAt,
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                resume = runsFor(world, agent.chatId).last;
                interruption = world.interruptionOf(agent.chatId);
              });

              test(
                'then its agent is launched again on its session, for the restart that cut its turn on "Check the tests next." short.',
                () {
                  expect(
                    [resumedOn(resume).first, interruption?.cause],
                    ['s233-queued', InterruptionCause.restart],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s233-wake" in its turn on your prompt "Check the parser." as the server stopped at 14:33, '
        'and Ruddr\'s watch line "unit S81 is yours" typed into it at 14:33:01, queued in Claude,',
        () {
          final wake = typedNote(['unit S81 is yours']);
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await inTurn(
              before,
              's233-wake',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
            final queuedAt = stoppedAt.add(const Duration(seconds: 1));
            before.clock.moveTo(queuedAt);
            await before.chats.agents.typeFor(agent.chatId, wake);
            await until(
              () => before.typedInto(agent.agentId).contains(wake),
              what: 'its watch line typed',
            );
            await before.writes(agent.path, [claudeEnqueue(wake, queuedAt)]);
            await before.close();
          });

          group(
            'when its transcript ends that turn at 14:33:03 and takes the watch line at 14:33:04, while the server is down, '
            'and the server starts again at 14:35 on an hc that keeps its terminal finished for the reason host_shutdown,',
            () {
              late List<String> resume;
              late Interruption? interruption;

              setUpAll(() async {
                final endedAt = stoppedAt.add(const Duration(seconds: 3));
                final takenAt = stoppedAt.add(const Duration(seconds: 4));
                await before.writes(agent.path, [
                  claudeReply(
                    'r1',
                    'The parser is fine.',
                    endedAt,
                    tokens: 3000,
                  ),
                  claudeTurnEnd('e1', endedAt),
                  claudeDequeue(takenAt),
                  claudePrompt('w1', wake, takenAt),
                ]);
                final world = await startedAgain(
                  before,
                  [agent],
                  reason: 'host_shutdown',
                  at: backAt,
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                resume = runsFor(world, agent.chatId).last;
                interruption = world.interruptionOf(agent.chatId);
              });

              test(
                'then its agent is launched again on its session, for the restart that cut the turn its watch line began short.',
                () {
                  expect(
                    [resumedOn(resume).first, interruption?.cause],
                    ['s233-wake', InterruptionCause.restart],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s233-job" at rest as the server stopped at 14:33:01, its turn on your prompt "Run the tests in the background." ended,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await inTurn(
              before,
              's233-job',
              prompt: 'Run the tests in the background.',
              at: stoppedAt,
            );
            final endedAt = stoppedAt.add(const Duration(seconds: 1));
            before.clock.moveTo(endedAt);
            await before.writes(agent.path, [
              claudeReply(
                'r1',
                'The tests are running in the background.',
                endedAt,
                tokens: 3000,
              ),
              claudeTurnEnd('e1', endedAt),
            ]);
            await before.status(agent.agentId, 'idle');
            await until(
              () =>
                  before.chats.agents
                      .recordOf(agent.chatId)
                      ?.liveTerminal
                      ?.inTurn ==
                  false,
              what: 'its turn ended',
            );
            await before.close();
          });

          group(
            'when its background job\'s completion starts a turn at 14:33:04 while the server is down, '
            'and the server starts again at 14:35 on an hc that keeps its terminal finished for the reason host_shutdown,',
            () {
              late List<String> resume;
              late Interruption? interruption;

              setUpAll(() async {
                await before.writes(agent.path, [
                  claudeTaskNotice(
                    'n1',
                    'Background command "dart test" completed (exit code 0)',
                    stoppedAt.add(const Duration(seconds: 4)),
                  ),
                ]);
                final world = await startedAgain(
                  before,
                  [agent],
                  reason: 'host_shutdown',
                  at: backAt,
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                resume = runsFor(world, agent.chatId).last;
                interruption = world.interruptionOf(agent.chatId);
              });

              test(
                'then its agent is launched again on its session, for the restart that cut the turn its job\'s completion began short.',
                () {
                  expect(
                    [resumedOn(resume).first, interruption?.cause],
                    ['s233-job', InterruptionCause.restart],
                  );
                },
              );
            },
          );
        },
      );
      group(
        'Given a Claude chat of session "s233-retried" whose turn on your prompt "Check the parser." lost its connection at 14:33:01, '
        'then taking up its try, then blocked on an Allow?, as the server stopped,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await inTurn(
              before,
              's233-retried',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
            await before.writes(agent.path, [
              claudeApiError(
                'e1',
                'API Error: Connection refused',
                stoppedAt.add(const Duration(seconds: 1)),
                error: 'server_error',
                apiError: 'connection_failed',
              ),
            ]);
            await before.status(agent.agentId, 'error');
            await until(
              () => before.interruptionOf(agent.chatId)?.nextTryAt != null,
              what: 'its try',
            );
            final tryAt = before.interruptionOf(agent.chatId)!.nextTryAt!;
            before.clock.moveTo(tryAt);
            await until(
              () => before.typedInto(agent.agentId).contains(resumeNote),
              what: 'its note',
            );
            await takesNote(before, agent, tryAt);
            await before.status(agent.agentId, 'working');
            before.chats.terminals.label(agent.agentId, {
              'ruddr.ask.a1': jsonEncode({'tool': 'Bash', 'what': 'dart test'}),
            });
            await before.status(agent.agentId, 'blocked');
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.asks ?? false,
            );
            await before.close();
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason host_shutdown, '
            'and the clock comes to 14:45,',
            () {
              late ResumeWorld world;
              late (bool, Interruption?, int) after;

              setUpAll(() async {
                world = await startedAgain(
                  before,
                  [agent],
                  reason: 'host_shutdown',
                  at: backAt,
                );
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.stand is m.Paused,
                );
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 45));
                after = (
                  world.chats.agents.rowOf(agent.chatId)?.pausedAt != null,
                  world.interruptionOf(agent.chatId),
                  runsFor(world, agent.chatId).length,
                );
              });

              test(
                'then it stays paused, with nothing to go on with.',
                () {
                  expect(after, (true, null, 1));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s233-refused" in its turn on your prompt "Check the parser." as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await inTurn(
              before,
              's233-refused',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
            await before.close();
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason host_shutdown, '
            'and hc refuses Ruddr\'s note as its new terminal reports in at rest,',
            () {
              late ResumeWorld world;
              DateTime? nextTry;

              setUpAll(() async {
                world = await startedAgain(
                  before,
                  [agent],
                  reason: 'host_shutdown',
                  at: backAt,
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                final back = latestTerminalOf(world, agent.chatId);
                world.chats.terminals.refuseSend = 'blocked';
                addTearDown(() => world.chats.terminals.refuseSend = null);
                await world.status(back, 'idle');
                await world.chats.agents.until(
                  agent.chatId,
                  (record) =>
                      record.liveTerminal?.address == back &&
                      record.moves.lastOrNull?.phase == m.MovePhase.failed,
                );
                try {
                  await until(
                    () => world.interruptionOf(agent.chatId)?.nextTryAt != null,
                    within: absentFor,
                  );
                } on TimeoutException {
                  // None came: read as none.
                }
                nextTry = world.interruptionOf(agent.chatId)?.nextTryAt;
              });

              test('then its try comes again a minute later, at 14:36.', () {
                expect(nextTry, DateTime.utc(2026, 11, 28, 14, 36));
              });
            },
          );
        },
      );

      group(
        'Given a coordinator at rest, its member "reviewer" in its turn on your prompt "Review the parser.", '
        'and a second coordinator, made after that member, in its turn on your prompt "Check the parser.", at 14:33,',
        () {
          late ResumeWorld world;
          late _Agent member;
          late _Agent second;
          int? holding;
          final held = Completer<void>();
          final release = Completer<void>();

          setUpAll(() async {
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
              agentSessions: <T>(Future<T> Function(Session) action) async {
                final row = await action(builder.build());
                if (row is Chat && row.id == holding && !held.isCompleted) {
                  held.complete();
                  await release.future;
                }
                return row;
              },
            );
            final lead = await world.idleAgent('s233-live-lead');
            member = await memberInTurn(
              world,
              lead,
              name: 'reviewer',
              session: 's233-live-reviewer',
              prompt: 'Review the parser.',
              at: stoppedAt,
            );
            second = await inTurn(
              world,
              's233-live-second',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
          });

          group(
            'when hc comes back at 14:35 while the server runs, its snapshot keeping the member\'s and the second coordinator\'s terminals finished for the reason holder_lost, '
            'and the second coordinator\'s loss is stored only once the member\'s is, and the clock comes to 14:36,',
            () {
              final resumedAt = <int, DateTime>{};

              setUpAll(() async {
                await world.chats.core.down();
                await until(() => !world.chats.agents.gateway.connected);
                for (final agent in [member, second]) {
                  world.chats.terminals.finishedAway(
                    agent.agentId,
                    reason: 'holder_lost',
                  );
                }
                world.chats.terminals.onRun = (address) {
                  final labels =
                      world.chats.terminals.records[address]!['labels'] as Map;
                  final chatId = int.parse(labels['ruddr.chat'] as String);
                  resumedAt[chatId] = world.clock.now();
                };
                holding = second.chatId;
                world.clock.moveTo(backAt);
                await world.chats.core.restart(
                  seq: 0,
                  terminals: world.chats.terminals.records.values.toList(),
                );
                await untilDone(held.future, 'the second coordinator\'s loss');
                await world.chats.agents.until(
                  member.chatId,
                  (record) =>
                      record.stand is m.Paused &&
                      record.openInterruption != null,
                );
                release.complete();
                await until(
                  () =>
                      resumedAt.length == 1 &&
                      [member, second].every(
                        (agent) =>
                            resumedAt.containsKey(agent.chatId) ||
                            world.interruptionOf(agent.chatId)?.nextTryAt !=
                                null,
                      ),
                  what: 'one gone on, the other timed',
                );
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 36));
                await until(
                  () => resumedAt.length == 2,
                  what: 'both gone on',
                );
              });

              test(
                'then the second coordinator goes on at 14:35, and the member a minute later, at 14:36.',
                () {
                  expect(
                    [resumedAt[second.chatId], resumedAt[member.chatId]],
                    [backAt, DateTime.utc(2026, 11, 28, 14, 36)],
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
