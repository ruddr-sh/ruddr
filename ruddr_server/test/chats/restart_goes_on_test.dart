import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show isResumeNote, resumeNote, resumeNoteOf, typedNote;
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart' show grokTurn, grokUser;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart'
    show fixtureLines, scratchFolder, writeLines;
import '../transcripts/support/held_reads.dart' show HeldReads;
import 'support/compaction_world.dart'
    show
        claudeAgentCall,
        claudeAgentStarted,
        claudeBackgroundCall,
        claudeCronDeleteCall,
        claudeCronDeleted,
        claudeCronSet,
        claudeDequeue,
        claudeEnqueue,
        claudeLoopFired,
        claudeMonitorCall,
        claudeMonitorEvent,
        claudeMonitorStarted,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd,
        claudeWakeSet;
import 'support/fake_clock.dart';
import 'support/link_lines.dart' show claudeOutput, claudeToolUse;
import 'support/resume_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// The chats' rows among what a write gave: one's, as a move of its record
/// stored by itself gives, or several's, as a start's recovery gives (S713).
List<Chat> _chatsIn(Object? written) => switch (written) {
  final Chat row => [row],
  final List<Chat> rows => rows,
  _ => const [],
};

/// Whether [row] stores its chat's record with its latest terminal lost,
/// its restart waiting on a read of its transcript (S452;
/// m.TerminalRec.lossUnread).
bool _storesLossUnread(Chat row) => switch (row.agentRecord) {
  final json? =>
    m.AgentRecord.fromJson(
          (jsonDecode(json) as Map).cast(),
        ).latestTerminal?.lossUnread ??
        false,
  null => false,
};

/// The agents after a restart (S233; startup/p2 A; startup.md, The agents
/// after a restart): a restart pauses every agent with a session, its line
/// saying what stopped it. One it stopped in its turn goes on from that
/// pause by itself, on its session, model and effort, with Ruddr's
/// "Continue where you stopped.", the next a minute later, coordinators
/// before members; what an interruption held then goes on at its time. One
/// at rest, one you paused, one archived and one blocked on an Allow? stay
/// paused, and so does one whose turn ended while the server was down.
/// One that rested with its own commands running, which the restart ended,
/// goes on as one it stopped in its turn does, Claude's, Codex's and Grok's
/// (S453), told what the restart ended and to look at what that had done
/// (S452); one whose commands had ended, or a paused team's member, stays
/// paused. What went on is what a read of each one's transcript since
/// tells, every one a restart lost read before any goes on; one whose read
/// gives no answer, it failing, it unable to tell its turn, or it taking
/// past 10 seconds, goes by what its record last heard.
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

      /// Waits until [agent]'s record in [world] holds what its agent left
      /// running past its turn, its background tasks or its wakes, as its
      /// transcript's read tells it.
      Future<void> untilLeftRunning(ResumeWorld world, _Agent agent) =>
          world.chats.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.leftRunning ?? false,
            timeout: hangAfter,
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
      /// given; with [keepsReads] and [keepsScans], reading its rows' reads
      /// and its transcripts' scans where the server before kept them; with
      /// [waitsForHc] false, given before hc's first snapshot is in, as
      /// ResumeWorld.start gives it.
      Future<ResumeWorld> startedAgain(
        ResumeWorld before,
        List<_Agent> lost, {
        required String reason,
        required DateTime at,
        bool onWsl = false,
        WithSession? agentSessions,
        bool keepsReads = false,
        bool keepsScans = false,
        bool waitsForHc = true,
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
          keepsReads: keepsReads,
          keepsScans: keepsScans,
          waitsForHc: waitsForHc,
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

      /// An empty transcript of its own for [session], whose reads a world
      /// started in the [HeldReads] it gives makes as that says.
      Future<HeldReads> heldTranscript(String session) async {
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, const []);
        final reads = HeldReads(path);
        addTearDown(reads.release);
        return reads;
      }

      /// A world started at [at] in [reads], and its Claude chat of
      /// [session] on [reads]' transcript, idle, its tail following it.
      /// Its terminals are made as the clock reads, before their lines, so
      /// a task its agent starts after is its process's own (S239;
      /// mechanics only).
      Future<(ResumeWorld, _Agent)> heldWorld(
        HeldReads reads,
        String session, {
        required DateTime at,
      }) async {
        final world = await reads.run(
          () => ResumeWorld.start(builder, clock: FakeClock(at)),
        );
        world.chats.terminals.createdAt = at;
        final view = await world.chats.launch();
        await world.chats.labelSession(
          view.id,
          sessionId: session,
          path: reads.path,
        );
        await world.status(view.id, 'idle');
        await until(
          () => world.chats.list.follows(view.chatId),
          what: 'its tail to follow its transcript',
        );
        return (
          world,
          (agentId: view.id, chatId: view.chatId, path: reads.path),
        );
      }

      /// [world]'s hc goes down: the server's connection to it drops.
      Future<void> hcGoesDown(ResumeWorld world) async {
        await world.chats.core.down();
        await until(
          () => !world.chats.agents.gateway.connected,
          what: 'hc\'s connection to drop',
        );
      }

      /// [world]'s hc comes back at [at] while the server runs, its
      /// snapshot keeping the terminals of [lost] finished for [reason],
      /// as a restarted core keeps one nothing runs any more; done once
      /// the records squared with it, each of [lost] lost, followed from
      /// before hc came back, as a resume may take its place in its record
      /// at once (S623). [beforeLook] runs once hc is back, before that
      /// wait first looks. Gives each of [lost]'s records as its end left
      /// it.
      Future<List<m.AgentRecord>> hcComesBack(
        ResumeWorld world,
        List<_Agent> lost, {
        required String reason,
        required DateTime at,
        Future<void> Function()? beforeLook,
      }) async {
        final ends = [
          for (final agent in lost)
            terminalEnds(world.chats.agents, agent.chatId, agent.agentId),
        ];
        for (final agent in lost) {
          world.chats.terminals.finishedAway(agent.agentId, reason: reason);
        }
        world.clock.moveTo(at);
        await world.chats.core.restart(
          seq: 0,
          terminals: world.chats.terminals.records.values.toList(),
        );
        await beforeLook?.call();
        final ended = [for (final end in ends) await end()];
        await until(
          () =>
              world.chats.agents.gateway.connected &&
              !world.chats.agents.resyncing,
          what: 'hc\'s restart squared',
        );
        return ended;
      }

      /// The chats [world]'s hc was asked to run a terminal for after its
      /// first [calls] calls, in order.
      List<int> launchedAfter(ResumeWorld world, int calls) => [
        for (final (method, params) in world.chats.core.calls.skip(calls))
          if (method == 'terminal.run')
            int.parse((params['labels']! as Map)['ruddr.chat'] as String),
      ];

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
        'Given a Claude chat of session "s452-kept" in its turn on your prompt "Check the parser." at 14:32, '
        'and its Read call\'s output after it, 8 KiB long, at 14:33 as the server stopped, '
        'and its row having read that output, the server keeping its rows\' reads and its transcripts\' scans,',
        () {
          late ResumeWorld before;
          late _Agent agent;
          late int readTo;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
              keepsReads: true,
              keepsScans: true,
            );
            agent = await inTurn(
              before,
              's452-kept',
              prompt: 'Check the parser.',
              at: stoppedAt.subtract(const Duration(minutes: 1)),
            );
            await before.writes(agent.path, [
              claudeToolUse(
                'c1',
                'Read',
                {'file_path': 'notes.md'},
                stoppedAt.subtract(const Duration(seconds: 30)),
              ),
              claudeOutput('o1', 'c1', 'x' * (8 << 10), stoppedAt),
            ]);
            // Its row read that output: each of its lines told, through its
            // bytes, the date alone matching a read earlier in that second.
            await before.readThrough(agent.chatId, agent.path);
            await before.close();
            readTo = await File(agent.path).length();
            // A server started again reads its files afresh.
            await FileTail.forget([agent.path]);
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its agent is launched again,',
            () {
              late CountedReads reads;
              late List<String> resume;

              setUpAll(() async {
                reads = CountedReads(only: (read) => read == agent.path);
                final world = await reads.run(() async {
                  final world = await startedAgain(
                    before,
                    [agent],
                    reason: 'stopped_by_restart',
                    at: backAt,
                    keepsReads: true,
                    keepsScans: true,
                  );
                  await until(
                    () => runsFor(world, agent.chatId).length == 2,
                    what: 'its resume',
                  );
                  return world;
                });
                resume = runsFor(world, agent.chatId).last;
              });

              test(
                'then the server read none of its transcript below where its row\'s last read reached, '
                'but the bytes its kept scan\'s mark checks there (S328, S354).',
                () {
                  expect([
                    for (final range in reads.ranges)
                      if (range.start < readTo - FileTail.checked) range,
                  ], isEmpty);
                },
              );

              test(
                'then its agent is launched again, resuming its session.',
                () {
                  expect(resumedOn(resume).first, 's452-kept');
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-kept-held" in its turn on your prompt "Check the parser." at 14:32, '
        'and its Read call\'s output after it, 8 KiB long, at 14:33 as the server stopped, '
        'and its row having read that output, the server keeping its rows\' reads and its transcripts\' scans, '
        'and a Claude chat of session "s452-unkept" at rest, whose row\'s read the server didn\'t keep, as after a crash,',
        () {
          late ResumeWorld before;
          late _Agent agent;
          late int readTo;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
              keepsReads: true,
              keepsScans: true,
            );
            agent = await inTurn(
              before,
              's452-kept-held',
              prompt: 'Check the parser.',
              at: stoppedAt.subtract(const Duration(minutes: 1)),
            );
            await before.writes(agent.path, [
              claudeToolUse(
                'c1',
                'Read',
                {'file_path': 'notes.md'},
                stoppedAt.subtract(const Duration(seconds: 30)),
              ),
              claudeOutput('o1', 'c1', 'x' * (8 << 10), stoppedAt),
            ]);
            // Its row read that output: each of its lines told, through its
            // bytes, the date alone matching a read earlier in that second.
            await before.readThrough(agent.chatId, agent.path);
            final unkept = await before.idleAgent('s452-unkept');
            await before.close();
            // Its row's read gone, as a crash before the server kept it
            // leaves none: the one start where the list's first read can
            // still come before a loss's store, since with every row's
            // read kept it waits for the rows to be ready (S545), which
            // wait for that store.
            await ChatRowRead.db.deleteWhere(
              builder.build(),
              where: (read) => read.chatId.equals(unkept.chatId),
            );
            readTo = await File(agent.path).length();
            // A server started again reads its files afresh.
            await FileTail.forget([agent.path, unkept.path]);
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its record\'s store of that loss is held until the list\'s first read of its transcripts is in, '
            'and its agent is launched again,',
            () {
              late CountedReads reads;
              late List<String> resume;

              setUpAll(() async {
                final lossStoring = Completer<void>();
                final firstRead = Completer<void>();
                addTearDown(() {
                  if (!firstRead.isCompleted) firstRead.complete();
                });
                reads = CountedReads(only: (read) => read == agent.path);
                final world = await reads.run(
                  () => startedAgain(
                    before,
                    [agent],
                    reason: 'stopped_by_restart',
                    at: backAt,
                    keepsReads: true,
                    keepsScans: true,
                    // Given before its state is whole, which waits on that
                    // store (mechanics only).
                    waitsForHc: false,
                    agentSessions:
                        <T>(Future<T> Function(Session) action) async {
                          final written = await action(builder.build());
                          if (!lossStoring.isCompleted &&
                              _chatsIn(written).any(
                                (row) =>
                                    row.id == agent.chatId &&
                                    _storesLossUnread(row),
                              )) {
                            lossStoring.complete();
                            await untilDone(
                              firstRead.future,
                              'the list\'s first read of its transcripts',
                            );
                          }
                          return written;
                        },
                  ),
                );
                await untilDone(lossStoring.future, 'its loss\'s store');
                await until(
                  () => world.chats.list.transcriptsRead(agent.chatId),
                  what: 'the list\'s first read of its transcripts',
                );
                firstRead.complete();
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                resume = runsFor(world, agent.chatId).last;
              });

              test(
                'then the server read none of its transcript below where its row\'s last read reached, '
                'but the bytes its kept scan\'s mark checks there (S328, S354).',
                () {
                  expect([
                    for (final range in reads.ranges)
                      if (range.start < readTo - FileTail.checked) range,
                  ], isEmpty);
                },
              );

              test(
                'then its agent is launched again, resuming its session.',
                () {
                  expect(resumedOn(resume).first, 's452-kept-held');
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
            await before.chats.agents.sendToChat(
              agent.chatId,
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
                // The member's loss stored, its transcript still to read
                // (S452): its restart opens only once that read is in.
                await world.chats.agents.until(
                  member.chatId,
                  (record) =>
                      record.stand is m.Paused &&
                      (record.latestTerminal?.lossUnread ?? false),
                  timeout: hangAfter,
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

      group(
        'Given a Claude chat of session "s452-rest" on opus at high effort, at rest with `sleep 300` it left running in the background, as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent(
              's452-rest',
              model: 'opus',
              effort: 'high',
            );
            await before.writes(agent.path, [
              claudePrompt('u1', 'Start the probe.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 300', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.close();
          });

          group(
            'when the server starts again in WSL at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest at 14:35:01, its transcript taking Ruddr\'s line a second later,',
            () {
              const line =
                  'WSL restarted at 14:35, ending the command you had '
                  'running, `sleep 300`: look at what it had done before you '
                  'run it again, and go on from there.';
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
                  () => world.typedInto(back).contains(resumeNoteOf(line)),
                  what: 'its line',
                );
                typed = world.typedInto(back);
                world.clock.moveTo(takenAt);
                await world.writes(agent.path, [
                  claudePrompt('u2', resumeNoteOf(line), takenAt),
                ]);
                await until(
                  () => world.chats.agents.lastResumedAt(agent.chatId) != null,
                  what: 'its resume line',
                );
                thread = await threadOf(world, agent.chatId);
              });

              test(
                'then its agent is launched again, resuming its session on opus at high effort.',
                () {
                  expect(resumedOn(resume), ['s452-rest', 'opus', 'high']);
                },
              );

              test(
                'then "WSL restarted at 14:35, ending the command you had running, `sleep 300`: look at what it had done before you run it again, and go on from there." goes into its new terminal once, as Ruddr\'s.',
                () {
                  expect(typed.where(isResumeNote), [resumeNoteOf(line)]);
                },
              );

              test(
                'then its thread holds the restart\'s pause line, saying WSL restarted, its resume line, then Ruddr\'s line of the commands the restart ended.',
                () {
                  expect(thread, [
                    (ChatItemKind.paused, 'WSL restarted'),
                    (ChatItemKind.resumed, null),
                    (ChatItemKind.notice, line),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-mid", in its turn on your prompt "Check the parser." with `sleep 300` it left running in the background, as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await inTurn(
              before,
              's452-mid',
              prompt: 'Check the parser.',
              at: stoppedAt,
            );
            await before.writes(agent.path, [
              claudeBackgroundCall('b1', 'sleep 300', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.close();
          });

          group(
            'when the server starts again in WSL at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest at 14:35:01, its transcript taking Ruddr\'s line a second later, and the clock then comes to 14:40,',
            () {
              const line =
                  'WSL restarted at 14:35, ending your turn and the command '
                  'you had running, `sleep 300`: look at what it had done '
                  'before you run it again, then continue where you stopped.';
              final reportsAt = backAt.add(const Duration(seconds: 1));
              final takenAt = backAt.add(const Duration(seconds: 2));
              late ResumeWorld world;
              late List<List<String>> runs;
              late List<String> notes;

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
                final back = latestTerminalOf(world, agent.chatId);
                world.clock.moveTo(reportsAt);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).any(isResumeNote),
                  what: 'its line',
                );
                world.clock.moveTo(takenAt);
                await world.writes(agent.path, [
                  claudePrompt('u2', resumeNoteOf(line), takenAt),
                ]);
                await until(
                  () => world.chats.agents.lastResumedAt(agent.chatId) != null,
                  what: 'its resume line',
                );
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 40));
                // A move of the rules alone, through the same queue: a
                // second try owed by then is asked by its end.
                await world.chats.agents.ask(agent.chatId, const m.TeamMoved());
                runs = runsFor(world, agent.chatId);
                notes = [
                  for (final (method, params) in world.chats.core.calls)
                    if (method == 'terminal.send' &&
                        isResumeNote(params['text']! as String))
                      params['text']! as String,
                ];
              });

              test(
                'then its agent is launched again once, resuming its session.',
                () {
                  expect(
                    [
                      for (final argv in runs.skip(1))
                        argv[argv.indexOf('--resume') + 1],
                    ],
                    ['s452-mid'],
                  );
                },
              );

              test(
                'then Ruddr\'s one line typed is "WSL restarted at 14:35, ending your turn and the command you had running, `sleep 300`: look at what it had done before you run it again, then continue where you stopped.".',
                () {
                  expect(notes, [resumeNoteOf(line)]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat of thread "s452-codex", at rest with `sleep 15; echo probe-done` it left running past its turn (the probe up to line 28), as the server stopped at 21:07,',
        () {
          final codexStopped = DateTime.utc(2026, 11, 10, 21, 7);
          final codexBack = DateTime.utc(2026, 11, 10, 21, 9);
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            // Its terminal made before the probe's lines, so its process
            // left their command running (S239; mechanics only).
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 11, 10, 21)),
            );
            before.chats.terminals.createdAt = DateTime.utc(2026, 11, 10, 21);
            agent = await before.idleAgent(
              's452-codex',
              kind: AgentKind.codex,
            );
            await before.writes(
              agent.path,
              fixtureLines('codex/background_commands.jsonl').sublist(0, 28),
            );
            await untilLeftRunning(before, agent);
            before.clock.moveTo(codexStopped);
            await before.close();
          });

          group(
            'when the server starts again in WSL at 21:09 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest a second later,',
            () {
              const line =
                  'WSL restarted at 21:09, ending the command you had '
                  'running, `sleep 15; echo probe-done`: look at what it had '
                  'done before you run it again, and go on from there.';
              late ResumeWorld world;
              late List<String> resume;
              late List<String> typed;

              setUpAll(() async {
                world = await startedAgain(
                  before,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: codexBack,
                  onWsl: true,
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                resume = runsFor(world, agent.chatId).last;
                final back = latestTerminalOf(world, agent.chatId);
                world.clock.moveTo(codexBack.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNoteOf(line)),
                  what: 'its line',
                );
                typed = world.typedInto(back);
              });

              test(
                'then its agent is launched again, resuming its thread.',
                () {
                  expect(resume[resume.indexOf('resume') + 1], 's452-codex');
                },
              );

              test(
                'then "WSL restarted at 21:09, ending the command you had running, `sleep 15; echo probe-done`: look at what it had done before you run it again, and go on from there." goes into its new terminal once, as Ruddr\'s.',
                () {
                  expect(typed.where(isResumeNote), [resumeNoteOf(line)]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Grok chat of session "s453-grok" on grok-4.7 at low effort, at rest with `sleep 600; echo foxtrot` it left running in the background (S453\'s probe up to line 54, then the server\'s line of its fifth turn\'s end at 05:16:53), as the server stopped at 05:17,',
        () {
          final grokRested = DateTime.utc(2026, 12, 14, 5, 16, 53);
          final grokStopped = DateTime.utc(2026, 12, 14, 5, 17);
          final grokBack = DateTime.utc(2026, 12, 14, 5, 18);
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            // Its terminal made before the probe's lines, so its process
            // left their command running (S239; mechanics only).
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 12, 14, 5)),
            );
            before.chats.terminals.createdAt = DateTime.utc(2026, 12, 14, 5);
            agent = await before.idleAgent(
              's453-grok',
              kind: AgentKind.grok,
              model: 'grok-4.7',
              effort: 'low',
            );
            // Grok's reader marks no turn's end: the server's own line at
            // its rest does (GrokMirror), here the fifth message's turn's.
            await before.writes(agent.path, [
              ...fixtureLines('grok/background.jsonl').sublist(0, 54),
              grokTurn('s453-grok', 5, grokRested),
            ]);
            await before.chats.agents.until(
              agent.chatId,
              (record) => switch (record.liveTerminal) {
                final terminal? => terminal.leftRunning && !terminal.inTurn,
                null => false,
              },
              timeout: hangAfter,
            );
            before.clock.moveTo(grokStopped);
            await before.close();
          });

          group(
            'when the server starts again in WSL at 05:18 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest at 05:18:01, its transcript taking Ruddr\'s line a second later,',
            () {
              const line =
                  'WSL restarted at 05:18, ending the command you had '
                  'running, `sleep 600; echo foxtrot`: look at what it had '
                  'done before you run it again, and go on from there.';
              final reportsAt = grokBack.add(const Duration(seconds: 1));
              final takenAt = grokBack.add(const Duration(seconds: 2));
              late ResumeWorld world;
              late List<String> resume;
              late List<String> typed;
              late List<(ChatItemKind, String?)> thread;

              setUpAll(() async {
                world = await startedAgain(
                  before,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: grokBack,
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
                  () => world.typedInto(back).contains(resumeNoteOf(line)),
                  what: 'its line',
                );
                typed = world.typedInto(back);
                world.clock.moveTo(takenAt);
                await world.writes(agent.path, [
                  grokUser('s453-grok', 1, resumeNoteOf(line), takenAt),
                ]);
                await until(
                  () => world.chats.agents.lastResumedAt(agent.chatId) != null,
                  what: 'its resume line',
                );
                thread = await threadOf(world, agent.chatId);
              });

              test(
                'then its agent is launched again, resuming its session, which keeps its model and effort, naming neither.',
                () {
                  expect(
                    (
                      resume[resume.indexOf('--resume') + 1],
                      resume.contains('-m'),
                      resume.contains('--effort'),
                    ),
                    ('s453-grok', false, false),
                  );
                },
              );

              test(
                'then "WSL restarted at 05:18, ending the command you had running, `sleep 600; echo foxtrot`: look at what it had done before you run it again, and go on from there." goes into its new terminal once, as Ruddr\'s.',
                () {
                  expect(typed.where(isResumeNote), [resumeNoteOf(line)]);
                },
              );

              test(
                'then its thread holds the restart\'s pause line, saying WSL restarted, its resume line, then Ruddr\'s line of the commands the restart ended.',
                () {
                  expect(thread, [
                    (ChatItemKind.paused, 'WSL restarted'),
                    (ChatItemKind.resumed, null),
                    (ChatItemKind.notice, line),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-ended" at rest, whose `sleep 3` it left running in the background ended, its notice taken, as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('s452-ended');
            await before.writes(agent.path, [
              claudePrompt('u1', 'Start the probe.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 3', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.writes(agent.path, [
              claudeTaskNotice(
                'b1',
                'Background command "sleep 3" completed',
                stoppedAt,
              ),
              claudeTurnEnd('e2', stoppedAt),
            ]);
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.tasks.isEmpty ?? false,
              timeout: hangAfter,
            );
            await before.close();
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and once its transcript is read, the clock comes to 14:45,',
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
                  timeout: hangAfter,
                );
                await world.chats.list.summarized;
                // A move of the rules alone, through the same queue: what
                // the reads told its record is taken by then.
                await world.chats.agents.ask(agent.chatId, const m.TeamMoved());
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
        'Given a Claude chat of session "s452-down-wake" in its turn on your prompt "Check back at 14:40." as the server stopped at 14:33, '
        'and it set a wake with ScheduleWakeup due at 14:40 and ended its turn at 14:34, while the server was down,',
        () {
          final downAt = DateTime.utc(2026, 11, 28, 14, 34);
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process set their wake (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await inTurn(
              before,
              's452-down-wake',
              prompt: 'Check back at 14:40.',
              at: stoppedAt,
            );
            await before.close();
            await before.writes(agent.path, [
              claudeWakeSet('w1', DateTime.utc(2026, 11, 28, 14, 40), downAt),
              claudeTurnEnd('e1', downAt),
            ]);
          });

          group(
            'when the server starts again in WSL at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest at 14:35:01,',
            () {
              late ResumeWorld world;
              late List<String> typed;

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
                final back = latestTerminalOf(world, agent.chatId);
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () =>
                      world.interruptionOf(agent.chatId) == null ||
                      world.typedInto(back).any(isResumeNote),
                  what: 'its try through, or its line',
                );
                typed = world.typedInto(back);
              });

              test(
                'then no restart line goes into its new terminal: the restart ended nothing but the wake its transcript tells, its loop\'s, which Ruddr sets again itself (goals/p1 A), and its turn had ended.',
                () {
                  expect(typed.where(isResumeNote), isEmpty);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-down-done" at rest with `sleep 30` it left running in the background as the server stopped at 14:33, '
        'and it took that command\'s notice at 14:34, ending the turn the notice began, while the server was down,',
        () {
          final downAt = DateTime.utc(2026, 11, 28, 14, 34);
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('s452-down-done');
            await before.writes(agent.path, [
              claudePrompt('u1', 'Run the check.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 30', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.close();
            await before.writes(agent.path, [
              claudeTaskNotice(
                'b1',
                'Background command "sleep 30" completed',
                downAt,
              ),
              claudeTurnEnd('e2', downAt),
            ]);
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and once its transcript is read, the clock comes to 14:45,',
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
                  timeout: hangAfter,
                );
                await world.chats.list.summarized;
                // A move of the rules alone, through the same queue: what
                // the reads told its record is taken by then.
                await world.chats.agents.ask(agent.chatId, const m.TeamMoved());
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 45));
                after = (
                  world.chats.agents.rowOf(agent.chatId)?.pausedAt != null,
                  world.interruptionOf(agent.chatId),
                  runsFor(world, agent.chatId).length,
                );
              });

              test(
                'then it stays paused, with nothing to go on with: the command its record held had ended.',
                () {
                  expect(after, (true, null, 1));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-earlier" at rest with nothing of its own left running as the server stopped at 14:33, '
        'and its transcript holds a wake due at 14:50 that an earlier process set at 14:20, before hc made its terminal, which never came,',
        () {
          final earlier = DateTime.utc(2026, 11, 28, 14, 20);
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, after the earlier
            // process's lines (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('s452-earlier');
            await before.writes(agent.path, [
              claudePrompt('u0', 'Check back at 14:50.', earlier),
              claudeWakeSet('w0', DateTime.utc(2026, 11, 28, 14, 50), earlier),
              claudeTurnEnd('e0', earlier),
              claudePrompt('u1', 'Check the parser.', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            // Its record has read its terminal's work, none of it its own
            // (mechanics only).
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.createdAt != null,
              timeout: hangAfter,
            );
            await before.close();
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and once its transcript is read, the clock comes to 14:45,',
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
                  timeout: hangAfter,
                );
                await world.chats.list.summarized;
                // A move of the rules alone, through the same queue: what
                // the reads told its record is taken by then.
                await world.chats.agents.ask(agent.chatId, const m.TeamMoved());
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 45));
                after = (
                  world.chats.agents.rowOf(agent.chatId)?.pausedAt != null,
                  world.interruptionOf(agent.chatId),
                  runsFor(world, agent.chatId).length,
                );
              });

              test(
                'then it stays paused, with nothing to go on with: the earlier process\'s wake was never its own.',
                () {
                  expect(after, (true, null, 1));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-lag" at rest with `sleep 30` it left running in the background, its record holding it, at 14:33, '
        'and its tail following its transcript,',
        () {
          late ResumeWorld world;
          late HeldReads reads;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            path = '${(await scratchFolder()).path}/s452-lag.jsonl';
            await writeLines(path, const []);
            reads = HeldReads(path);
            addTearDown(reads.release);
            world = await reads.run(
              () => ResumeWorld.start(builder, clock: FakeClock(stoppedAt)),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            world.chats.terminals.createdAt = stoppedAt;
            agent = await world.chats.launch();
            await world.chats.labelSession(
              agent.id,
              sessionId: 's452-lag',
              path: path,
            );
            await world.status(agent.id, 'idle');
            await until(
              () => world.chats.list.follows(agent.chatId),
              what: 'its tail to follow its transcript',
            );
            await world.writes(path, [
              claudePrompt('u1', 'Run the check.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 30', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.leftRunning ?? false,
              timeout: hangAfter,
            );
          });

          group(
            'when hc goes down, every read of its transcript held from then, the command\'s notice comes at 14:34, ending the turn it began, '
            'and hc comes back at 14:35 while the server runs, its snapshot keeping the terminal finished for the reason stopped_by_restart, '
            'and once hc\'s restart is squared, the reads go on,',
            () {
              final noticeAt = DateTime.utc(2026, 11, 28, 14, 34);
              late (Interruption?, int) unread;
              late (bool, Interruption?, int) read;

              setUpAll(() async {
                await world.chats.core.down();
                await until(
                  () => !world.chats.agents.gateway.connected,
                  what: 'hc\'s connection to drop',
                );
                reads.hold();
                await world.writes(path, [
                  claudeTaskNotice(
                    'b1',
                    'Background command "sleep 30" completed',
                    noticeAt,
                  ),
                  claudeTurnEnd('e2', noticeAt),
                ]);
                await untilDone(reads.held, 'the tail\'s read of the notice');
                world.chats.terminals.finishedAway(
                  agent.id,
                  reason: 'stopped_by_restart',
                );
                world.clock.moveTo(backAt);
                await world.chats.core.restart(
                  seq: 0,
                  terminals: world.chats.terminals.records.values.toList(),
                );
                await until(
                  () =>
                      world.chats.agents.gateway.connected &&
                      !world.chats.agents.resyncing &&
                      world.chats.agents.recordOf(agent.chatId)?.stand
                          is m.Paused,
                  what: 'hc\'s restart squared, the chat paused',
                );
                // A move of the rules alone, through the same queue: what
                // the loss told its record is taken by then.
                await world.chats.agents.ask(agent.chatId, const m.TeamMoved());
                unread = (
                  world.interruptionOf(agent.chatId),
                  runsFor(world, agent.chatId).length,
                );
                reads.release();
                // Its loss decided by that read (mechanics only).
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => !(record.latestTerminal?.lossUnread ?? true),
                  timeout: hangAfter,
                );
                await world.chats.agents.ask(agent.chatId, const m.TeamMoved());
                read = (
                  world.chats.agents.rowOf(agent.chatId)?.pausedAt != null,
                  world.interruptionOf(agent.chatId),
                  runsFor(world, agent.chatId).length,
                );
              });

              test(
                'then no restart opens while its transcript goes unread: none on the command its record last heard.',
                () {
                  expect(unread, (null, 1));
                },
              );

              test(
                'then it stays paused once its transcript is read, launched no more: the command had ended.',
                () {
                  expect(read, (true, null, 1));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s761-passed" at rest with `sleep 30` it left running in the background, its record holding it, at 14:33, and its tail following its transcript,',
        () {
          late HeldReads reads;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            reads = await heldTranscript('s761-passed');
            (world, agent) = await heldWorld(
              reads,
              's761-passed',
              at: stoppedAt,
            );
            await world.writes(agent.path, [
              claudePrompt('u1', 'Run the check.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 30', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(world, agent);
          });

          group(
            'when hc goes down, the command\'s notice comes at 14:34, ending the turn it began, hc comes back at 14:35 while the server runs, its snapshot keeping the terminal finished for the reason stopped_by_restart, '
            'and the read made for that loss ends after a read begun later, which is still finding what was left running,',
            () {
              final noticeAt = DateTime.utc(2026, 11, 28, 14, 34);
              late (bool, Interruption?, int) read;

              setUpAll(() async {
                await hcGoesDown(world);
                reads.hold();
                await world.writes(agent.path, [
                  claudeTaskNotice(
                    'b1',
                    'Background command "sleep 30" completed',
                    noticeAt,
                  ),
                  claudeTurnEnd('e2', noticeAt),
                ]);
                await untilDone(reads.held, 'the tail\'s read of the notice');
                // The reads begun from here go on, the tail's still held.
                reads.holdNoMore();
                // Its row's reads begun as hc comes back, the one that looks
                // whether it changed and the loss's own, wait as they begin.
                final begun = <Completer<void>>[];
                var holds = true;
                world.chats.list.catchUp = (_, _) async {
                  if (!holds) return;
                  final goesOn = Completer<void>();
                  begun.add(goesOn);
                  await untilDone(goesOn.future, 'its row\'s reads let go');
                };
                // The first look for what was left running, the later
                // read's, waits for longer than all of this.
                final finding = Completer<void>();
                final found = Completer<void>();
                addTearDown(found.complete);
                final finds = world.chats.agents.leftRunning!;
                world.chats.agents.leftRunning =
                    (chatId, terminal, {on}) async {
                      if (!finding.isCompleted) {
                        finding.complete();
                        await untilDone(found.future, 'the later look let go');
                      }
                      return finds(chatId, terminal, on: on);
                    };
                await hcComesBack(
                  world,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                await until(
                  () => begun.length == 2,
                  what: 'its row\'s read and the loss\'s',
                );
                holds = false;
                unawaited(world.chats.list.readLoss(agent.chatId));
                await untilDone(finding.future, 'the later read');
                for (final goesOn in begun) {
                  goesOn.complete();
                }
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => !(record.latestTerminal?.lossUnread ?? true),
                  timeout: hangAfter,
                );
                await world.chats.agents.ask(agent.chatId, const m.TeamMoved());
                read = (
                  world.chats.agents.rowOf(agent.chatId)?.pausedAt != null,
                  world.interruptionOf(agent.chatId),
                  runsFor(world, agent.chatId).length,
                );
              });

              test(
                'then it stays paused, launched no more: the command had ended.',
                () {
                  expect(read, (true, null, 1));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-cut" in its next turn on your prompt "Work on the next step." at 14:33, '
        'and `sleep 30` its turn before left running in the background, its record holding it, and its tail following its transcript,',
        () {
          late HeldReads reads;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            reads = await heldTranscript('s452-cut');
            (world, agent) = await heldWorld(reads, 's452-cut', at: stoppedAt);
            await world.writes(agent.path, [
              claudePrompt('u1', 'Run the check.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 30', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(world, agent);
            await world.writes(agent.path, [
              // A second after the turn before ended: a turn begins
              // after the one before it (mechanics only).
              claudePrompt(
                'u2',
                'Work on the next step.',
                stoppedAt.add(const Duration(seconds: 1)),
              ),
            ]);
            await world.status(agent.agentId, 'working');
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.inTurn ?? false,
              timeout: hangAfter,
            );
          });

          group(
            'when hc goes down, every read of its transcript held from then, the command\'s notice comes at 14:34 in that turn, '
            'and hc comes back at 14:35 while the server runs, its snapshot keeping the terminal finished for the reason stopped_by_restart, '
            'and once hc\'s restart is squared, the reads go on, and its new terminal reports in at rest at 14:35:01,',
            () {
              late (Interruption?, int) unread;
              late List<String> typed;

              setUpAll(() async {
                await hcGoesDown(world);
                reads.hold();
                await world.writes(agent.path, [
                  claudeTaskNotice(
                    'b1',
                    'Background command "sleep 30" completed',
                    DateTime.utc(2026, 11, 28, 14, 34),
                  ),
                ]);
                await untilDone(reads.held, 'the tail\'s read of the notice');
                await hcComesBack(
                  world,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                // A move of the rules alone, through the same queue: what
                // the loss told its record is taken by then.
                await world.chats.agents.ask(agent.chatId, const m.TeamMoved());
                unread = (
                  world.interruptionOf(agent.chatId),
                  runsFor(world, agent.chatId).length,
                );
                reads.release();
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                final back = latestTerminalOf(world, agent.chatId);
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).any(isResumeNote),
                  what: 'its line',
                );
                typed = world.typedInto(back);
              });

              test(
                'then no restart opens while its transcript goes unread, none from what its record last heard.',
                () {
                  expect(unread, (null, 1));
                },
              );

              test(
                'then Ruddr\'s one line typed into its new terminal is "Continue where you stopped.", the command having ended.',
                () {
                  expect(typed.where(isResumeNote), [resumeNote]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-cut-start" in its next turn on your prompt "Work on the next step." as the server stopped at 14:33, '
        'and `sleep 30` its turn before left running in the background, whose notice came at 14:34 in that turn while the server was down,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('s452-cut-start');
            await before.writes(agent.path, [
              claudePrompt('u1', 'Run the check.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 30', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.writes(agent.path, [
              // A second after the turn before ended: a turn begins
              // after the one before it (mechanics only).
              claudePrompt(
                'u2',
                'Work on the next step.',
                stoppedAt.add(const Duration(seconds: 1)),
              ),
            ]);
            await before.status(agent.agentId, 'working');
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.inTurn ?? false,
              timeout: hangAfter,
            );
            await before.close();
            await before.writes(agent.path, [
              claudeTaskNotice(
                'b1',
                'Background command "sleep 30" completed',
                DateTime.utc(2026, 11, 28, 14, 34),
              ),
            ]);
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest at 14:35:01,',
            () {
              late List<String> typed;

              setUpAll(() async {
                final world = await startedAgain(
                  before,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                final back = latestTerminalOf(world, agent.chatId);
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).any(isResumeNote),
                  what: 'its line',
                );
                typed = world.typedInto(back);
              });

              test(
                'then Ruddr\'s one line typed into its new terminal is "Continue where you stopped.", the command having ended.',
                () {
                  expect(typed.where(isResumeNote), [resumeNote]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-cut-held" in its next turn on your prompt "Work on the next step." as the server stopped at 14:33, '
        'and `sleep 30` its turn before left running in the background, whose notice came at 14:34 in that turn while the server was down,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('s452-cut-held');
            await before.writes(agent.path, [
              claudePrompt('u1', 'Run the check.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 30', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.writes(agent.path, [
              // A second after the turn before ended: a turn begins
              // after the one before it (mechanics only).
              claudePrompt(
                'u2',
                'Work on the next step.',
                stoppedAt.add(const Duration(seconds: 1)),
              ),
            ]);
            await before.status(agent.agentId, 'working');
            await before.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.inTurn ?? false,
              timeout: hangAfter,
            );
            await before.close();
            await before.writes(agent.path, [
              claudeTaskNotice(
                'b1',
                'Background command "sleep 30" completed',
                DateTime.utc(2026, 11, 28, 14, 34),
              ),
            ]);
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its record\'s store of that loss is held until the list\'s first read of its transcripts is in, '
            'and its new terminal reports in at rest at 14:35:01,',
            () {
              late List<String> typed;

              setUpAll(() async {
                final lossStoring = Completer<void>();
                final firstRead = Completer<void>();
                addTearDown(() {
                  if (!firstRead.isCompleted) firstRead.complete();
                });
                final world = await startedAgain(
                  before,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: backAt,
                  // Given before its state is whole, which waits on that
                  // store (mechanics only).
                  waitsForHc: false,
                  agentSessions: <T>(Future<T> Function(Session) action) async {
                    final written = await action(builder.build());
                    if (!lossStoring.isCompleted &&
                        _chatsIn(written).any(
                          (row) =>
                              row.id == agent.chatId && _storesLossUnread(row),
                        )) {
                      lossStoring.complete();
                      await untilDone(
                        firstRead.future,
                        'the list\'s first read of its transcripts',
                      );
                    }
                    return written;
                  },
                );
                await untilDone(lossStoring.future, 'its loss\'s store');
                await until(
                  () => world.chats.list.transcriptsRead(agent.chatId),
                  what: 'the list\'s first read of its transcripts',
                );
                firstRead.complete();
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                final back = latestTerminalOf(world, agent.chatId);
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).any(isResumeNote),
                  what: 'its line',
                );
                typed = world.typedInto(back);
              });

              test(
                'then Ruddr\'s one line typed into its new terminal is "Continue where you stopped.", the command having ended.',
                () {
                  expect(typed.where(isResumeNote), [resumeNote]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator of session "s452-slow-lead" at rest with `sleep 30` it left running in the background, its record holding it, '
        'and its member "reviewer" in its turn on your prompt "Review the check.", at 14:33,',
        () {
          late HeldReads reads;
          late ResumeWorld world;
          late _Agent lead;
          late _Agent member;

          setUpAll(() async {
            reads = await heldTranscript('s452-slow-lead');
            (world, lead) = await heldWorld(
              reads,
              's452-slow-lead',
              at: stoppedAt,
            );
            await world.writes(lead.path, [
              claudePrompt('u1', 'Run the check.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 30', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(world, lead);
            member = await memberInTurn(
              world,
              lead,
              name: 'reviewer',
              session: 's452-slow-reviewer',
              prompt: 'Review the check.',
              at: stoppedAt,
            );
          });

          group(
            'when hc goes down, every read of the coordinator\'s transcript held from then, '
            'and hc comes back at 14:35 while the server runs, its snapshot keeping both terminals finished for the reason stopped_by_restart, '
            'and once the reviewer\'s transcript is read, the coordinator\'s reads go on, and the clock comes to 14:36,',
            () {
              late List<int> launched;

              setUpAll(() async {
                final calls = world.chats.core.calls.length;
                await hcGoesDown(world);
                reads.hold();
                await hcComesBack(
                  world,
                  [lead, member],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                // Its loss decided by that read (mechanics only).
                await world.chats.agents.until(
                  member.chatId,
                  (record) => !(record.latestTerminal?.lossUnread ?? true),
                  timeout: hangAfter,
                );
                await world.chats.agents.ask(
                  member.chatId,
                  const m.TeamMoved(),
                );
                reads.release();
                await until(
                  () => runsFor(world, lead.chatId).length == 2,
                  what: 'the coordinator\'s resume',
                );
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 36));
                await until(
                  () => runsFor(world, member.chatId).length == 2,
                  what: 'the reviewer\'s resume',
                );
                launched = launchedAfter(world, calls);
              });

              test(
                'then the coordinator is launched again first, and the reviewer after it.',
                () {
                  expect(launched, [lead.chatId, member.chatId]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator of session "s452-stuck-lead" at rest with `sleep 30` it left running in the background, its record holding it, '
        'and its member "reviewer" in its turn on your prompt "Review the check.", at 14:33,',
        () {
          late HeldReads reads;
          late ResumeWorld world;
          late _Agent lead;
          late _Agent member;

          setUpAll(() async {
            reads = await heldTranscript('s452-stuck-lead');
            (world, lead) = await heldWorld(
              reads,
              's452-stuck-lead',
              at: stoppedAt,
            );
            await world.writes(lead.path, [
              claudePrompt('u1', 'Run the check.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 30', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(world, lead);
            member = await memberInTurn(
              world,
              lead,
              name: 'reviewer',
              session: 's452-stuck-reviewer',
              prompt: 'Review the check.',
              at: stoppedAt,
            );
          });

          group(
            'when hc goes down, every read of the coordinator\'s transcript held from then and never let go, '
            'and hc comes back at 14:35 while the server runs, its snapshot keeping both terminals finished for the reason stopped_by_restart, '
            'and once the reviewer\'s transcript is read, the clock comes to 14:35:10, then to 14:36:10,',
            () {
              final boundAt = DateTime.utc(2026, 11, 28, 14, 35, 10);
              late List<int> waiting;
              late List<int> launched;

              setUpAll(() async {
                final calls = world.chats.core.calls.length;
                await hcGoesDown(world);
                reads.hold();
                await hcComesBack(
                  world,
                  [lead, member],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                // Its loss decided by that read (mechanics only).
                await world.chats.agents.until(
                  member.chatId,
                  (record) => !(record.latestTerminal?.lossUnread ?? true),
                  timeout: hangAfter,
                );
                await world.chats.agents.ask(
                  member.chatId,
                  const m.TeamMoved(),
                );
                waiting = launchedAfter(world, calls);
                world.clock.moveTo(boundAt);
                await until(
                  () => runsFor(world, lead.chatId).length == 2,
                  what: 'the coordinator\'s resume',
                );
                world.clock.moveTo(boundAt.add(const Duration(minutes: 1)));
                await until(
                  () => runsFor(world, member.chatId).length == 2,
                  what: 'the reviewer\'s resume',
                );
                launched = launchedAfter(world, calls);
              });

              test(
                'then neither is launched before 14:35:10, while the coordinator\'s read is under way.',
                () {
                  expect(waiting, isEmpty);
                },
              );

              test(
                'then the coordinator is launched again first, by what its record last heard, and the reviewer after it.',
                () {
                  expect(launched, [lead.chatId, member.chatId]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-failed" at rest with `sleep 30` it left running in the background, its record holding it, at 14:33, '
        'and its tail following its transcript,',
        () {
          late HeldReads reads;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            reads = await heldTranscript('s452-failed');
            (world, agent) = await heldWorld(
              reads,
              's452-failed',
              at: stoppedAt,
            );
            await world.writes(agent.path, [
              claudePrompt('u1', 'Run the check.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 30', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(world, agent);
          });

          group(
            'when hc goes down, every read of its transcript failing from then, the command\'s notice comes at 14:34, ending the turn it began, '
            'and hc comes back at 14:35 while the server runs, its snapshot keeping the terminal finished for the reason stopped_by_restart,',
            () {
              late List<String> resume;

              setUpAll(() async {
                final noticeAt = DateTime.utc(2026, 11, 28, 14, 34);
                await hcGoesDown(world);
                reads.fail();
                await world.writes(agent.path, [
                  claudeTaskNotice(
                    'b1',
                    'Background command "sleep 30" completed',
                    noticeAt,
                  ),
                  claudeTurnEnd('e2', noticeAt),
                ]);
                await hcComesBack(
                  world,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                resume = runsFor(world, agent.chatId).last;
              });

              test(
                'then it is launched again at 14:35, resuming its session, by what its record last heard.',
                () {
                  expect(
                    resume.sublist(
                      resume.indexOf('--resume'),
                      resume.indexOf('--resume') + 2,
                    ),
                    ['--resume', 's452-failed'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-undecided" in its turn on your prompt "Read the log." at 14:33, '
        'and its Read call\'s output after it, 5 MiB long, more than a read of its transcript\'s end takes in,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await inTurn(
              world,
              's452-undecided',
              prompt: 'Read the log.',
              at: stoppedAt,
            );
            await world.writes(agent.path, [
              claudeToolUse('c1', 'Read', {'file_path': 'big.log'}, stoppedAt),
              claudeOutput('o1', 'c1', 'x' * (5 << 20), stoppedAt),
            ]);
            await world.readThrough(agent.chatId, agent.path);
          });

          group(
            'when hc goes down, and comes back at 14:35 while the server runs, its snapshot keeping the terminal finished for the reason stopped_by_restart,',
            () {
              late List<String> resume;

              setUpAll(() async {
                await hcGoesDown(world);
                await hcComesBack(
                  world,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'its resume',
                );
                resume = runsFor(world, agent.chatId).last;
              });

              test(
                'then it is launched again at 14:35, resuming its session, its turn open as its record last heard it.',
                () {
                  expect(
                    resume.sublist(
                      resume.indexOf('--resume'),
                      resume.indexOf('--resume') + 2,
                    ),
                    ['--resume', 's452-undecided'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s623-held" in its turn on your prompt "Read the log." at 14:33,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await inTurn(
              world,
              's623-held',
              prompt: 'Read the log.',
              at: stoppedAt,
            );
          });

          group(
            'when hc goes down, and comes back at 14:35 while the server runs, its snapshot keeping the terminal finished for the reason stopped_by_restart, '
            'and the wait for that terminal\'s end first looks once its record took its resume\'s terminal,',
            () {
              late List<String> looked;
              late m.AgentRecord ended;

              setUpAll(() async {
                await hcGoesDown(world);
                [ended] = await hcComesBack(
                  world,
                  [agent],
                  reason: 'stopped_by_restart',
                  at: backAt,
                  beforeLook: () async {
                    await world.chats.agents.until(
                      agent.chatId,
                      (record) => record.terminals.any(
                        (terminal) => terminal.address != agent.agentId,
                      ),
                      timeout: hangAfter,
                    );
                    looked = [
                      for (final terminal
                          in world.chats.agents
                              .recordOf(agent.chatId)!
                              .terminals)
                        terminal.address,
                    ];
                  },
                );
              });

              test(
                'then its record holds its resume\'s terminal alone as the wait looks, its lost one gone from it.',
                () {
                  expect(
                    [looked.length, looked.contains(agent.agentId)],
                    [1, isFalse],
                  );
                },
              );

              test(
                'then the wait sees its lost terminal, in its record as the loss left it.',
                () {
                  expect(
                    [
                      for (final terminal in ended.terminals)
                        if (terminal.address == agent.agentId) terminal.phase,
                    ],
                    [m.TerminalPhase.lost],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-monitor", at rest with a Monitor of `tail -f deploy.log` it left running, one of its lines taken, as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('s452-monitor');
            await before.writes(agent.path, [
              claudePrompt('u1', 'Watch the deploy log.', stoppedAt),
              claudeMonitorCall(
                'm1',
                'tail -f deploy.log',
                stoppedAt,
                description: 'errors in deploy.log',
              ),
              claudeMonitorStarted('m1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
              claudeMonitorEvent('m1', 'ERROR: retrying', stoppedAt),
              claudeTurnEnd('e2', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.close();
          });

          group(
            'when the server starts again in WSL at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest at 14:35:01,',
            () {
              const line =
                  'WSL restarted at 14:35, ending the command you had '
                  'running, `tail -f deploy.log`: look at what it had done '
                  'before you run it again, and go on from there.';
              late ResumeWorld world;
              late List<String> resume;
              late List<String> typed;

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
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNoteOf(line)),
                  what: 'its line',
                );
                typed = world.typedInto(back);
              });

              test(
                'then its agent is launched again, resuming its session "s452-monitor".',
                () {
                  expect(resumedOn(resume).first, 's452-monitor');
                },
              );

              test(
                'then "WSL restarted at 14:35, ending the command you had running, `tail -f deploy.log`: look at what it had done before you run it again, and go on from there." goes into its new terminal once, as Ruddr\'s.',
                () {
                  expect(typed.where(isResumeNote), [resumeNoteOf(line)]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-agent", at rest with the background Agent "Check the parser" it left running, as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('s452-agent');
            await before.writes(agent.path, [
              claudePrompt('u1', 'Have an agent check the parser.', stoppedAt),
              claudeAgentCall('a1', 'Check the parser', stoppedAt),
              claudeAgentStarted('a1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.close();
          });

          group(
            'when the server starts again in WSL at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest at 14:35:01,',
            () {
              const line =
                  'WSL restarted at 14:35, ending the command you had '
                  'running, `Check the parser`: look at what it had done '
                  'before you run it again, and go on from there.';
              late ResumeWorld world;
              late List<String> resume;
              late List<String> typed;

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
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNoteOf(line)),
                  what: 'its line',
                );
                typed = world.typedInto(back);
              });

              test(
                'then its agent is launched again, resuming its session "s452-agent".',
                () {
                  expect(resumedOn(resume).first, 's452-agent');
                },
              );

              test(
                'then "WSL restarted at 14:35, ending the command you had running, `Check the parser`: look at what it had done before you run it again, and go on from there." goes into its new terminal once, as Ruddr\'s.',
                () {
                  expect(typed.where(isResumeNote), [resumeNoteOf(line)]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-watched" at rest, whose Monitor of `tail -f deploy.log` reported its end, as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('s452-watched');
            await before.writes(agent.path, [
              claudePrompt('u1', 'Watch the deploy log.', stoppedAt),
              claudeMonitorCall(
                'm1',
                'tail -f deploy.log',
                stoppedAt,
                description: 'errors in deploy.log',
              ),
              claudeMonitorStarted('m1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.writes(agent.path, [
              claudeTaskNotice(
                'm1',
                'Monitor "errors in deploy.log" stream ended',
                stoppedAt,
                call: 'toolu_m1',
              ),
              claudeTurnEnd('e2', stoppedAt),
            ]);
            await before.chats.agents.until(
              agent.chatId,
              (record) => !(record.liveTerminal?.leftRunning ?? true),
              timeout: hangAfter,
            );
            await before.close();
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and once its transcript is read, the clock comes to 14:45,',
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
                  timeout: hangAfter,
                );
                await world.chats.list.summarized;
                // A move of the rules alone, through the same queue: what
                // the reads told its record is taken by then.
                await world.chats.agents.ask(agent.chatId, const m.TeamMoved());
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
        'Given a Claude chat of session "s452-wake" on opus at high effort, at rest with a wake it set with ScheduleWakeup due at 14:40, as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process set their wake (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent(
              's452-wake',
              model: 'opus',
              effort: 'high',
            );
            await before.writes(agent.path, [
              claudePrompt('u1', 'Check back at 14:40.', stoppedAt),
              claudeWakeSet(
                'w1',
                DateTime.utc(2026, 11, 28, 14, 40),
                stoppedAt,
              ),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.close();
          });

          group(
            'when the server starts again in WSL at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest at 14:35:01,',
            () {
              late ResumeWorld world;
              late List<String> resume;
              late List<String> typed;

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
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () =>
                      world.interruptionOf(agent.chatId) == null ||
                      world.typedInto(back).any(isResumeNote),
                  what: 'its try through, or its line',
                );
                typed = world.typedInto(back);
              });

              test(
                'then its agent is launched again, resuming its session on opus at high effort.',
                () {
                  expect(resumedOn(resume), ['s452-wake', 'opus', 'high']);
                },
              );

              test(
                'then no restart line goes into its new terminal: the restart ended nothing but its wake, its loop\'s, which Ruddr sets again itself (goals/p1 A).',
                () {
                  expect(typed.where(isResumeNote), isEmpty);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-cron", at rest with the cron "bf38a3fb" it set with CronCreate, every minute, as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await before.idleAgent('s452-cron');
            await before.writes(agent.path, [
              claudePrompt('u1', 'Check the queue every minute.', stoppedAt),
              claudeCronSet('c1', 'bf38a3fb', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.close();
          });

          group(
            'when the server starts again in WSL at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and its new terminal reports in at rest at 14:35:01,',
            () {
              const line =
                  'WSL restarted at 14:35. '
                  'Your cron jobs came back with your session.';
              late ResumeWorld world;
              late List<String> resume;
              late List<String> typed;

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
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNoteOf(line)),
                  what: 'its line',
                );
                typed = world.typedInto(back);
              });

              test(
                'then its agent is launched again, resuming its session "s452-cron".',
                () {
                  expect(resumedOn(resume).first, 's452-cron');
                },
              );

              test(
                'then "WSL restarted at 14:35. Your cron jobs came back with your session." goes into its new terminal once, as Ruddr\'s.',
                () {
                  expect(typed.where(isResumeNote), [resumeNoteOf(line)]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "s452-gone" at rest, whose wake due at 14:33 came and whose cron "bf38a3fb" it deleted, as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent agent;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process set their wake (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            agent = await before.idleAgent('s452-gone');
            await before.writes(agent.path, [
              claudePrompt('u1', 'Check back in a while.', stoppedAt),
              claudeWakeSet('w1', stoppedAt, stoppedAt),
              claudeCronSet('c1', 'bf38a3fb', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, agent);
            await before.writes(agent.path, [
              claudeLoopFired('f1', 'Check back in a while.', stoppedAt),
              claudeCronDeleteCall('d1', 'bf38a3fb', stoppedAt),
              claudeCronDeleted('d1', 'bf38a3fb', stoppedAt),
              claudeTurnEnd('e2', stoppedAt),
            ]);
            await before.chats.agents.until(
              agent.chatId,
              (record) => !(record.liveTerminal?.leftRunning ?? true),
              timeout: hangAfter,
            );
            await before.close();
          });

          group(
            'when the server starts again at 14:35 on an hc that keeps its terminal finished for the reason stopped_by_restart, '
            'and once its transcript is read, the clock comes to 14:45,',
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
                  timeout: hangAfter,
                );
                await world.chats.list.summarized;
                // A move of the rules alone, through the same queue: what
                // the reads told its record is taken by then.
                await world.chats.agents.ask(agent.chatId, const m.TeamMoved());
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
        'Given a coordinator at rest with `sleep 300` it left running in the background, '
        'and its member "reviewer" at rest, its team not paused, at 14:33,',
        () {
          late ResumeWorld world;
          late _Agent lead;
          late _Agent member;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            world.chats.terminals.createdAt = stoppedAt;
            lead = await world.idleAgent('s452-live-lead');
            member = await memberInTurn(
              world,
              lead,
              name: 'reviewer',
              session: 's452-live-reviewer',
              prompt: 'Review the parser.',
              at: stoppedAt,
            );
            await world.writes(member.path, [claudeTurnEnd('e1', stoppedAt)]);
            await world.status(member.agentId, 'idle');
            await world.writes(lead.path, [
              claudePrompt('u1', 'Run the tests in the background.', stoppedAt),
              claudeBackgroundCall('b1', 'sleep 300', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(world, lead);
          });

          group(
            'when hc comes back at 14:35 while the server runs, its snapshot keeping both terminals finished for the reason stopped_by_restart, '
            'and the coordinator\'s new terminal reports in at rest at 14:35:01,',
            () {
              const line =
                  'hc restarted at 14:35, ending the command you had running, '
                  '`sleep 300`: look at what it had done before you run it '
                  'again, and go on from there.';
              late List<String> resume;
              late List<String> typed;
              late (bool, Interruption?, int) reviewer;

              setUpAll(() async {
                await world.chats.core.down();
                await until(
                  () => !world.chats.agents.gateway.connected,
                  what: 'hc\'s connection to drop',
                );
                for (final agent in [lead, member]) {
                  world.chats.terminals.finishedAway(
                    agent.agentId,
                    reason: 'stopped_by_restart',
                  );
                }
                world.clock.moveTo(backAt);
                await world.chats.core.restart(
                  seq: 0,
                  terminals: world.chats.terminals.records.values.toList(),
                );
                await until(
                  () => runsFor(world, lead.chatId).length == 2,
                  what: 'the coordinator\'s resume',
                );
                resume = runsFor(world, lead.chatId).last;
                final back = latestTerminalOf(world, lead.chatId);
                world.clock.moveTo(backAt.add(const Duration(seconds: 1)));
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNoteOf(line)),
                  what: 'its line',
                );
                typed = world.typedInto(back);
                // A move of the rules alone, through the same queue: what
                // the loss told the member's record is taken by then.
                await world.chats.agents.ask(
                  member.chatId,
                  const m.TeamMoved(),
                );
                reviewer = (
                  world.chats.agents.rowOf(member.chatId)?.pausedAt != null,
                  world.interruptionOf(member.chatId),
                  runsFor(world, member.chatId).length,
                );
              });

              test(
                'then the coordinator is launched again, resuming its session.',
                () {
                  expect(
                    resume.sublist(
                      resume.indexOf('--resume'),
                      resume.indexOf('--resume') + 2,
                    ),
                    ['--resume', 's452-live-lead'],
                  );
                },
              );

              test(
                'then "hc restarted at 14:35, ending the command you had running, `sleep 300`: look at what it had done before you run it again, and go on from there." goes into the coordinator\'s new terminal once, as Ruddr\'s.',
                () {
                  expect(typed.where(isResumeNote), [resumeNoteOf(line)]);
                },
              );

              test(
                'then the reviewer, at rest with nothing running, stays paused.',
                () {
                  expect(reviewer, (true, null, 1));
                },
              );
            },
          );
        },
      );

      group(
        'Given a paused team: its member "reviewer", paused at rest with `sleep 300` it left running in the background, '
        'and its coordinator, paused after it, as the server stopped at 14:33,',
        () {
          late ResumeWorld before;
          late _Agent lead;
          late _Agent member;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            // Its terminal made as the clock reads, before its lines, so
            // its process left their task running (S239; mechanics only).
            before.chats.terminals.createdAt = stoppedAt;
            lead = await before.idleAgent('s452-lead');
            member = await memberInTurn(
              before,
              lead,
              name: 'reviewer',
              session: 's452-reviewer',
              prompt: 'Review the parser.',
              at: stoppedAt,
            );
            await before.writes(member.path, [
              claudeBackgroundCall('b1', 'sleep 300', stoppedAt),
              claudeTaskStarted('b1', stoppedAt),
              claudeTurnEnd('e1', stoppedAt),
            ]);
            await untilLeftRunning(before, member);
            await before.status(member.agentId, 'idle');
            await before.chats.pause(member.chatId, session: 's452-reviewer');
            await before.chats.pause(lead.chatId, session: 's452-lead');
            await before.close();
          });

          group(
            'when the server starts again at 14:35, and once its transcripts are read, the clock comes to 14:45,',
            () {
              late ResumeWorld world;
              late (bool, Interruption?, int) after;

              setUpAll(() async {
                world = await startedAgain(
                  before,
                  const [],
                  reason: 'stopped_by_restart',
                  at: backAt,
                );
                await world.chats.agents.until(
                  member.chatId,
                  (record) => record.stand is m.Paused,
                  timeout: hangAfter,
                );
                await world.chats.list.summarized;
                // A move of the rules alone, through the same queue: what
                // the reads told its record is taken by then.
                await world.chats.agents.ask(
                  member.chatId,
                  const m.TeamMoved(),
                );
                world.clock.moveTo(DateTime.utc(2026, 11, 28, 14, 45));
                after = (
                  world.chats.agents.rowOf(member.chatId)?.pausedAt != null,
                  world.interruptionOf(member.chatId),
                  runsFor(world, member.chatId).length,
                );
              });

              test(
                'then the reviewer stays paused, with nothing to go on with, as its team does.',
                () {
                  expect(after, (true, null, 1));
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
