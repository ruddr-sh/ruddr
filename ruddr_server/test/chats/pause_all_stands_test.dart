import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import 'support/compaction_world.dart'
    show claudeCommandCall, claudeCommandEnded, claudePrompt;
import 'support/fake_clock.dart';
import 'support/pause_chats.dart' show holdNoChat;
import 'support/resume_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// Pause all as one state, from its pull until Resume all (S696; SPEC §21):
/// every way an agent gets to run tried meanwhile, in one script with the
/// server restarting in the middle, runs nobody, and the count of those
/// stopped, as the app's sheet counts them, never goes down. Resume all
/// brings each back. The machine's own cases, one for each way, are
/// agent_machine_all_paused_test's; a member's start and a session's
/// bring-in are start_waits_test's, and a routine's routine_pauses_test's.
void main() {
  final cutAt = DateTime.utc(2026, 12, 24, 14, 33);
  final backAt = DateTime.utc(2026, 12, 24, 14, 35);
  final pulledAt = DateTime.utc(2026, 12, 24, 14, 35, 30);
  final triedAt = DateTime.utc(2026, 12, 24, 14, 36, 15);

  withServerpod(
    'Pause all stands',
    (builder, _) {
      /// How many agents [world]'s rows count as stopped by Pause all.
      int stoppedIn(ResumeWorld world) => world.chats.list.rows
          .where((row) => (row.inPauseAll ?? false) && row.pausedAt != null)
          .length;

      /// Adds [stoppedIn] of [world] to [counts], now and at each of its
      /// rows' changes, until the subscription it gives is cancelled.
      StreamSubscription<ChatListEvent> counting(
        ResumeWorld world,
        List<int> counts,
      ) {
        counts.add(stoppedIn(world));
        return world.chats.list.changes.listen(
          (_) => counts.add(stoppedIn(world)),
        );
      }

      /// The chats [world]'s hc was asked to run an agent for after its
      /// first [calls] calls, in order.
      List<int> ranAfter(ResumeWorld world, int calls) => [
        for (final (method, params) in world.chats.core.calls.skip(calls))
          if (method == 'terminal.run')
            int.parse((params['labels']! as Map)['ruddr.chat']! as String),
      ];

      /// Waits until chat [chatId] is paused in [world].
      Future<void> untilPaused(ResumeWorld world, int chatId) =>
          world.chats.agents.until(
            chatId,
            (record) => record.stand is m.Paused,
            timeout: hangAfter,
          );

      /// Waits until [agent] is in a turn its transcript began in [world].
      Future<void> untilInTurn(ResumeWorld world, _Agent agent) =>
          world.chats.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.inTurn ?? false,
            timeout: hangAfter,
          );

      /// [world]'s Claude agent of [session] in its turn on [prompt].
      Future<_Agent> inTurn(
        ResumeWorld world,
        String session,
        String prompt,
      ) async {
        final agent = await world.idleAgent(session);
        await world.writes(agent.path, [
          claudePrompt('u1-$session', prompt, world.clock.now()),
        ]);
        await world.status(agent.agentId, 'working');
        await untilInTurn(world, agent);
        return agent;
      }

      /// [agent]'s new terminal in [world], once a restart's try launched it
      /// again and its agent took that try's note into a turn.
      Future<String> goesOn(ResumeWorld world, _Agent agent) async {
        await until(
          () => world.runsFor(agent.chatId).length == 2,
          what: 'its try',
        );
        final back = world.latestTerminalOf(agent.chatId);
        await world.chats.labelSession(
          back,
          sessionId: 's696-lead',
          path: agent.path,
        );
        await world.status(back, 'idle');
        await until(
          () => world.typedInto(back).isNotEmpty,
          what: 'its try\'s note',
        );
        await world.writes(agent.path, [
          claudePrompt('u2', resumeNote, world.clock.now()),
        ]);
        await world.status(back, 'working');
        await untilInTurn(world, agent);
        return back;
      }

      group(
        'Given a coordinator running `dart test` in its turn, back from a restart of this PC, another chat that restart cut short, to go on at 14:36, a chat at rest, one you had paused and one hc has yet to launch, as you pull Pause all,',
        () {
          final counts = <int>[];
          late FakeClock clock;
          late Roles roles;
          late ResumeWorld first;
          late FakeHcCore core;
          late _Agent lead;
          late _Agent other;
          late _Agent resting;
          late _Agent yours;
          late String leads;
          late Completer<void> letRun;
          late Future<AgentView> launching;
          late int starting;
          late int pull;
          late StreamSubscription<ChatListEvent> rows;

          setUpAll(() async {
            await holdNoChat(builder);
            roles = await teamRoles();
            clock = FakeClock(cutAt);
            final cut = await ResumeWorld.start(builder, clock: clock);
            lead = await inTurn(cut, 's696-lead', 'Build the team.');
            other = await inTurn(cut, 's696-cut', 'Fix the header.');
            await cut.close();
            for (final agent in [lead, other]) {
              cut.chats.terminals.finishedAway(
                agent.agentId,
                reason: 'stopped_by_restart',
              );
            }
            clock.moveTo(backAt);
            first = await ResumeWorld.start(
              builder,
              clock: clock,
              core: cut.chats.core,
              terminals: cut.chats.terminals,
              roles: roles,
            );
            await first.pauses.start();
            leads = await goesOn(first, lead);
            await first.writes(lead.path, [
              claudeCommandCall('c1', 'dart test', clock.now()),
            ]);
            await first.readThrough(lead.chatId, lead.path);
            resting = await first.idleAgent('s696-rests');
            yours = await first.idleAgent('s696-yours');
            await first.pauses.pause(yours.chatId);
            core = first.chats.core;
            letRun = Completer<void>();
            addTearDown(() {
              if (!letRun.isCompleted) letRun.complete();
            });
            final answer = core.onCall;
            core.onCall = (method, params) =>
                method == 'terminal.run' && !letRun.isCompleted
                ? letRun.future.then((_) => answer(method, params))
                : answer(method, params);
            launching = first.chats.agents.launch(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: first.chats.agents.chat(lead.chatId)!.cwd,
                task: 'Read the notes.',
              ),
            );
            await until(
              () => core.calls.last.$1 == 'terminal.run',
              what: 'its launch asked of hc',
            );
            starting = ranAfter(first, 0).last;
            clock.moveTo(pulledAt);
            pull = core.calls.length;
            rows = counting(first, counts);

            await first.pauses.pauseAll();
          });

          group(
            'when the coordinator\'s agent starts a member and writes to the one you had paused, hc launches the last, 14:36 goes by, the server restarts, the coordinator\'s command ends, and you pull Resume all,',
            () {
              late Map<String, int> chats;
              late List<int> ranMeanwhile;
              late List<AgentView> liveAtLast;
              late List<int> ranAfterwards;
              late DateTime? yoursPausedAt;

              setUpAll(() async {
                await first.chats.team.start(
                  tokenOf(core, lead.chatId),
                  role: 'implementer',
                  task: 'Fix the parser',
                );
                await first.chats.agents.sendToChat(
                  yours.chatId,
                  'Wake up',
                  caller: leads,
                );
                letRun.complete();
                await launching;
                await untilPaused(first, starting);
                await untilPaused(first, resting.chatId);
                clock.moveTo(triedAt);
                await rows.cancel();
                await first.close();
                final second = await ResumeWorld.start(
                  builder,
                  clock: clock,
                  core: core,
                  terminals: first.chats.terminals,
                  roles: roles,
                );
                await second.pauses.start();
                final after = counting(second, counts);
                await second.writes(lead.path, [
                  claudeCommandEnded('c1', 'All tests passed!', clock.now()),
                ]);
                await untilPaused(second, lead.chatId);
                await until(
                  () => stoppedIn(second) == 5,
                  what: 'all five stopped',
                );
                await after.cancel();
                liveAtLast = [
                  for (final agent in second.chats.agents.agents.values)
                    if (agent.live) agent,
                ];
                ranMeanwhile = ranAfter(second, pull);
                final member = second.chats.agents.chats.values
                    .singleWhere((it) => it.coordinatorChatId == lead.chatId)
                    .id!;
                chats = {
                  'coordinator': lead.chatId,
                  'cut short': other.chatId,
                  'at rest': resting.chatId,
                  'launching': starting,
                  'member': member,
                };
                final resumed = core.calls.length;

                await second.pauses.resumeAll();
                await until(
                  () => ranAfter(second, resumed).length == 4,
                  what: 'all four launched',
                );
                ranAfterwards = ranAfter(second, resumed);
                yoursPausedAt = second.chats.list.rowOf(yours.chatId)?.pausedAt;
              });

              test('then the count of those stopped only grew, to 5.', () {
                expect(
                  [counts, counts.last],
                  [
                    [...counts]..sort(),
                    5,
                  ],
                );
              });

              test('then hc was asked to run nobody till Resume all.', () {
                expect(ranMeanwhile, isEmpty);
              });

              test('then nobody ran at the last.', () {
                expect(liveAtLast, isEmpty);
              });

              test(
                'then Resume all brings back each but the one at rest, once.',
                () {
                  expect(
                    ranAfterwards,
                    unorderedEquals([
                      chats['coordinator'],
                      chats['cut short'],
                      chats['launching'],
                      chats['member'],
                    ]),
                  );
                },
              );

              test(
                'then the member starts after its coordinator is back.',
                () {
                  expect(
                    ranAfterwards.indexOf(chats['member']!),
                    greaterThan(ranAfterwards.indexOf(chats['coordinator']!)),
                  );
                },
              );

              test('then the one you had paused stays so.', () {
                expect(yoursPausedAt, isNotNull);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
