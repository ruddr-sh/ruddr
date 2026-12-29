import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/row_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/subscriptions.dart';
import '../state/support/state_world.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines, scratchFolder;
import '../units/support/unit_world.dart' show HeldTimers;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd, claudeWork, codexPrompt;
import 'support/fake_clock.dart';
import 'support/held_reads.dart';
import 'support/limit_world.dart';
import 'support/link_lines.dart' show claudeToolUse;
import 'support/resume_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// How long Ruddr looks for Claude's limit question at a limit here: a
/// second, as no scenario of this file shows it after its limit, where the
/// server looks 10 s (S447).
const _questionWithin = Duration(seconds: 1);

/// A chat's row names its newest line at rest (S380; shell.md, *Changed by
/// Quiet chats*), as the server decides it: the newest of your words and
/// its agent's, never a failure's, Ruddr's lines of a usage limit, its wait
/// and its switch, and of a lost connection's run, which its thread draws
/// in a failure's place, and its headline. A limit's notice never stands
/// over what came after it.
void main() {
  final answeredAt = DateTime.utc(2026, 11, 25, 16, 50);
  final limitAt = DateTime.utc(2026, 11, 25, 17);
  final goesOnAt = DateTime.utc(2026, 11, 25, 17, 1);
  final mainReset = DateTime.utc(2026, 11, 27, 9);
  const secondToken = 'sk-ant-oat01-second-made-up';

  withServerpod(
    'A chat row\'s line',
    (builder, _) {
      /// A Claude chat of [session] on Main, its account reading its week
      /// all used until [weekResetsAt], and the subscription [second] kept,
      /// which no chat ran on yet, its agent having answered your [prompt]
      /// with [answer] at [answeredAt], read by its row: its world and its
      /// agent.
      Future<({ResumeWorld world, _Agent agent})> onMainWeekOut(
        String session, {
        required DateTime weekResetsAt,
        required String second,
        required String prompt,
        required String answer,
        required DateTime answeredAt,
      }) async {
        final clock = FakeClock(limitAt);
        final subscriptions = await keptSubscriptions(builder);
        await subscriptions.add(second, secondToken);
        final accounts = GivenAccounts(at: () => limitAt);
        final machine = await MachineWorld.start(
          now: clock.now,
          subscriptions: subscriptions,
          accounts: accounts,
        );
        final world = await ResumeWorld.start(
          builder,
          questionWithin: _questionWithin,
          clock: clock,
          core: machine.core,
          terminals: machine.terminals,
          subscriptions: subscriptions,
          credentials: '${(await scratchFolder()).path}/credentials',
          rooms: machine.machine,
        );
        final agent = await world.idleAgent(session);
        accounts.claude = [weekWindow(used: 100, resetsAt: weekResetsAt)];
        await machine.machine.readProviders();
        await world.writes(agent.path, [
          claudePrompt('p1', prompt, answeredAt),
          claudeReply('r1', answer, answeredAt, tokens: 5000),
          claudeTurnEnd('e1', answeredAt),
        ]);
        await world.readThrough(agent.chatId, agent.path);
        return (world: world, agent: agent);
      }

      /// The `terminal.run`s [world]'s hc was asked for [agent]'s chat.
      int runsOf(ResumeWorld world, _Agent agent) => [
        for (final (method, params) in world.chats.core.calls)
          if (method == 'terminal.run' &&
              (params['labels'] as Map?)?['ruddr.chat'] == '${agent.chatId}')
            params,
      ].length;

      /// Ends [agent]'s turn at [at] on Main's week, resetting at
      /// [resetsAt], as Claude Code 2.1.332 writes it, then hc says error,
      /// and waits for its process's restart on another subscription.
      Future<void> stopsOnWeek(
        ResumeWorld world,
        _Agent agent, {
        required String words,
        required DateTime at,
        required DateTime resetsAt,
      }) async {
        await world.writes(agent.path, [
          claudeApiError(
            'limit',
            words,
            at,
            error: 'rate_limit',
            apiError: 'usage_limit_reached',
            resetsAt: resetsAt,
            rateLimitType: 'seven_day',
          ),
        ]);
        await world.status(agent.agentId, 'error');
        await until(
          () => runsOf(world, agent) == 2,
          what: 'its process\'s restart',
        );
      }

      /// [agent]'s new process reports in on its [session], its
      /// SessionStart hook naming its transcript as a resume's does, so its
      /// tail follows what its agent writes there, Ruddr's "Continue where
      /// you stopped." goes into it, and its switch's line is kept.
      Future<void> comesBack(
        ResumeWorld world,
        _Agent agent, {
        required String session,
      }) async {
        final back = world.chats.terminals.records.entries
            .lastWhere(
              (entry) =>
                  (entry.value['labels'] as Map)['ruddr.chat'] ==
                  '${agent.chatId}',
            )
            .key;
        await world.chats.labelSession(
          back,
          sessionId: session,
          path: agent.path,
          source: 'resume',
        );
        await until(
          () => world.chats.list.follows(agent.chatId),
          what: 'its tail on its new process',
        );
        await world.status(back, 'idle');
        await until(
          () => world.typedInto(back).contains(resumeNote),
          what: 'the resume note on its new process',
        );
        await until(
          () => world.chats.agents
              .switchLinesOf(agent.chatId)
              .any(
                (line) => line.kind == ChatItemKind.switchedSubscription,
              ),
          what: 'its switch\'s line',
        );
      }

      group(
        'Given a Claude chat on Main, whose week is all used until Nov 27 at 09:00, and Second kept, its agent having answered "Write the landing copy." with "On it." at 16:50,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            (:world, :agent) = await onMainWeekOut(
              's380-calls-after',
              weekResetsAt: mainReset,
              second: 'Second',
              prompt: 'Write the landing copy.',
              answer: 'On it.',
              answeredAt: answeredAt,
            );
          });

          group(
            'when its turn stops at 17:00 on Main\'s week, saying "You\'ve hit your weekly limit · resets 11am", it moves to Second, and its agent goes on at 17:01 with a call to its turn\'s end, no words,',
            () {
              late ChatListRow row;

              setUpAll(() async {
                await stopsOnWeek(
                  world,
                  agent,
                  words: 'You\'ve hit your weekly limit · resets 11am',
                  at: limitAt,
                  resetsAt: mainReset,
                );
                await comesBack(world, agent, session: 's380-calls-after');
                await world.writes(agent.path, [
                  claudePrompt('resume', resumeNote, goesOnAt),
                  claudeToolUse('call-1', 'Read', {
                    'file_path': 'landing.md',
                  }, goesOnAt.add(const Duration(seconds: 20))),
                  claudeTurnEnd(
                    'e2',
                    goesOnAt.add(const Duration(seconds: 30)),
                  ),
                ]);
                await world.readThrough(agent.chatId, agent.path);
                row = world.chats.list.rowOf(agent.chatId)!;
              });

              test('then its row\'s line is its switch to Second.', () {
                expect(
                  [row.line?.kind, row.line?.subscriptionLine?.subscription],
                  [ChatItemKind.switchedSubscription, 'Second'],
                );
              });

              test(
                'then its row\'s latest message stays the limit\'s words, for an app before its line.',
                () {
                  expect(
                    row.latestMessage,
                    'You\'ve hit your weekly limit · resets 11am',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat on Main, whose week is all used until Nov 27 at 09:00, and Second kept, its agent having answered "Write the landing copy." with "On it." at 16:50,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            (:world, :agent) = await onMainWeekOut(
              's380-words-after',
              weekResetsAt: mainReset,
              second: 'Second',
              prompt: 'Write the landing copy.',
              answer: 'On it.',
              answeredAt: answeredAt,
            );
          });

          test(
            'when its turn stops at 17:00 on Main\'s week, it moves to Second, and its agent goes on at 17:01, answering "The copy is written.", '
            'then its row\'s line is those words.',
            () async {
              await stopsOnWeek(
                world,
                agent,
                words: 'You\'ve hit your weekly limit · resets 11am',
                at: limitAt,
                resetsAt: mainReset,
              );
              await comesBack(world, agent, session: 's380-words-after');
              await world.writes(agent.path, [
                claudePrompt('resume', resumeNote, goesOnAt),
                claudeReply(
                  'r2',
                  'The copy is written.',
                  goesOnAt.add(const Duration(seconds: 20)),
                  tokens: 6000,
                ),
                claudeTurnEnd('e2', goesOnAt.add(const Duration(seconds: 30))),
              ]);
              await world.readThrough(agent.chatId, agent.path);

              final line = world.chats.list.rowOf(agent.chatId)?.line;
              expect(
                [line?.kind, line?.text],
                [ChatItemKind.assistantText, 'The copy is written.'],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat on Main, whose week is all used until Nov 27 at 09:00, and Second kept, its agent having answered "Write the landing copy." with "On it." at 16:50,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            (:world, :agent) = await onMainWeekOut(
              's380-nothing-after',
              weekResetsAt: mainReset,
              second: 'Second',
              prompt: 'Write the landing copy.',
              answer: 'On it.',
              answeredAt: answeredAt,
            );
          });

          test(
            'when its turn stops at 17:00 on Main\'s week, and its process restarts on Second, not reported in yet, '
            'then its row\'s line is Main\'s limit, its week, resetting Nov 27 at 09:00.',
            () async {
              await stopsOnWeek(
                world,
                agent,
                words: 'You\'ve hit your weekly limit · resets 11am',
                at: limitAt,
                resetsAt: mainReset,
              );

              final line = world.chats.list.rowOf(agent.chatId)?.line;
              expect(
                [
                  line?.kind,
                  line?.subscriptionLine?.subscription,
                  line?.subscriptionLine?.window,
                  line?.subscriptionLine?.resetsAt,
                ],
                [
                  ChatItemKind.limitReached,
                  Subscriptions.main,
                  UsageWindowKind.week,
                  mainReset,
                ],
              );
            },
          );
        },
      );

      group(
        'Given Main with room and a five-hour window of its own, and a Claude chat on Second, its agent having answered "Write the landing copy." with "On it." at 08:50,',
        () {
          final at = DateTime.utc(2026, 11, 27, 9);
          final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
          late LimitWorld world;
          late _Agent agent;

          setUpAll(() async {
            final bothWithRoom = [
              fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
              weekWindow(used: 20, resetsAt: DateTime.utc(2026, 11, 29, 4)),
            ];
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {'Second': bothWithRoom},
            );
            agent = await world.chatOn('Second', 's380-waits');
            final answered = DateTime.utc(2026, 11, 27, 8, 50);
            await world.chats.writes(agent.path, [
              claudePrompt('p1', 'Write the landing copy.', answered),
              claudeReply('r1', 'On it.', answered, tokens: 5000),
              claudeTurnEnd('e1', answered),
            ]);
            await world.chats.readThrough(agent.chatId, agent.path);
          });

          test(
            'when its turn stops at 09:00 on Second\'s five hours, resetting at 14:00, '
            'then its row\'s line is its wait for Second\'s 5 hours, resuming at 14:01.',
            () async {
              await world.limitOf(
                agent,
                id: 'limit',
                at: at,
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );
              await until(
                () => world.chats.chats.agents
                    .switchLinesOf(agent.chatId)
                    .any((line) => line.kind == ChatItemKind.limitWait),
                what: 'its wait\'s line',
              );

              final line = world.chats.chats.list.rowOf(agent.chatId)?.line;
              expect(
                [
                  line?.kind,
                  line?.subscriptionLine?.subscription,
                  line?.subscriptionLine?.waitsFor,
                  line?.subscriptionLine?.window,
                  line?.subscriptionLine?.goesOnAt,
                ],
                [
                  ChatItemKind.limitWait,
                  'Second',
                  LimitWait.itsReset,
                  UsageWindowKind.fiveHours,
                  fiveHoursBack.add(const Duration(minutes: 1)),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose turn, begun with "Run the server\'s suite." at 17:00, a lost connection stopped then, after its agent said "Running the suite.",',
        () {
          final stoppedAt = DateTime.utc(2026, 11, 20, 17);
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(stoppedAt),
            );
            agent = await world.idleAgent('s380-lost');
            await world.writes(agent.path, [
              claudePrompt('p1', 'Run the server\'s suite.', stoppedAt),
            ]);
            await until(
              () =>
                  world.chats.agents
                      .recordOf(agent.chatId)
                      ?.liveTerminal
                      ?.begunAt ==
                  stoppedAt,
            );
            await world.status(agent.agentId, 'error');
            await world.writes(agent.path, [
              claudeReply('w0', 'Running the suite.', stoppedAt, tokens: 2000),
            ]);
            await world.readThrough(agent.chatId, agent.path);
            await world.writes(agent.path, [
              claudeApiError(
                'e0',
                'API Error: Can\'t reach the API server (EAI_AGAIN)',
                stoppedAt,
                error: 'server_error',
                apiError: 'connection_failed',
              ),
            ]);
            await until(() => world.interruptionOf(agent.chatId) != null);
          });

          test(
            'when Ruddr\'s first try fails too, saying "API Error: Connection refused (ECONNREFUSED)", '
            'then its row\'s line is the lost connection\'s run, since 17:00, never the try\'s error.',
            () async {
              final next = world.interruptionOf(agent.chatId)!.nextTryAt!;
              world.clock.moveTo(next);
              await until(
                () => world.typedInto(agent.agentId).contains(resumeNote),
                what: 'its first try',
              );
              await until(
                () => world.interruptionOf(agent.chatId)?.attempt == 1,
              );
              await world.writes(agent.path, [
                claudePrompt('n1', resumeNote, next),
                claudeApiError(
                  'e1',
                  'API Error: Connection refused (ECONNREFUSED)',
                  next,
                  error: 'server_error',
                  apiError: 'connection_failed',
                ),
              ]);
              await until(
                () => world.interruptionOf(agent.chatId)?.lastAt == next,
              );
              await world.readThrough(agent.chatId, agent.path);

              final line = world.chats.list.rowOf(agent.chatId)?.line;
              expect(
                [line?.kind, line?.lostConnection?.since],
                [ChatItemKind.lostConnection, stoppedAt],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent answered "Write the landing copy." with "On it." at 16:50,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(limitAt));
            agent = await world.idleAgent('s549-too-large');
            await world.writes(agent.path, [
              claudePrompt('p1', 'Write the landing copy.', answeredAt),
              claudeReply('r1', 'On it.', answeredAt, tokens: 5000),
              claudeTurnEnd('e1', answeredAt),
            ]);
            await world.readThrough(agent.chatId, agent.path);
          });

          test(
            'when you write "Shorten it." at 17:00, and Claude\'s request fails as too large, saying "API Error: Request is too large", '
            'then its row\'s line is your "Shorten it.", never the error\'s words.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('p2', 'Shorten it.', limitAt),
                claudeApiError(
                  'e2',
                  'API Error: Request is too large',
                  limitAt,
                  error: 'invalid_request',
                  apiError: 'prompt_too_long',
                ),
              ]);
              await world.readThrough(agent.chatId, agent.path);

              final line = world.chats.list.rowOf(agent.chatId)?.line;
              expect(
                [line?.kind, line?.text],
                [ChatItemKind.userText, 'Shorten it.'],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose agent answered "Plan round 3." with "Landing round 2 is under way." at 17:00, its row on the rail,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late ChatList rail;

          setUpAll(() async {
            world = await StateWorld.start(
              builder,
              clock: DateTime(2026, 11, 9, 17, 5),
            );
            coordinator = await world.coordinatorOf('s380-newer-headline');
            rail = world.rail();
            final answered = DateTime(2026, 11, 9, 17);
            await world.chats.recordFor(coordinator.agent, [
              claudePrompt('p1', 'Plan round 3.', answered),
              claudeReply(
                'r1',
                'Landing round 2 is under way.',
                answered,
                tokens: 5000,
              ),
              claudeTurnEnd('e1', answered),
            ], session: 's380-newer-headline');
            await until(
              () =>
                  rail.rowOf(coordinator.chatId)?.latestMessage ==
                  'Landing round 2 is under way.',
              what: 'its words on its row',
            );
          });

          test(
            'when its agent sets its headline "Review round 3" at 17:05, '
            'then its row\'s line is its headline, as its `now` block\'s line, written at 17:05.',
            () async {
              await world.state.set(
                coordinator.token,
                'now',
                markdown: 'Review round 3',
              );

              final line = rail.rowOf(coordinator.chatId)?.line;
              expect(
                [line?.kind, line?.stateBlock, line?.text, line?.at],
                [
                  ChatItemKind.stateUpdated,
                  'now',
                  'Review round 3',
                  DateTime(2026, 11, 9, 17, 5).toUtc(),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose headline "Review round 3" was set at 17:05, its row on the rail reading its agent\'s transcript,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late ChatList rail;
          late String path;

          setUpAll(() async {
            world = await StateWorld.start(
              builder,
              clock: DateTime(2026, 11, 9, 17, 5),
            );
            coordinator = await world.coordinatorOf('s380-older-headline');
            rail = world.rail();
            path = await world.chats.recordFor(
              coordinator.agent,
              const [],
              session: 's380-older-headline',
            );
            await world.state.set(
              coordinator.token,
              'now',
              markdown: 'Review round 3',
            );
            await until(
              () =>
                  rail.rowOf(coordinator.chatId)?.headline == 'Review round 3',
              what: 'its headline on its row',
            );
          });

          test(
            'when its agent answers "Ship it." with "Round 3 is in." at 17:10, '
            'then its row\'s line is those words.',
            () async {
              final answered = DateTime(2026, 11, 9, 17, 10);
              await appendLines(path, [
                claudePrompt('p1', 'Ship it.', answered),
                claudeReply('r1', 'Round 3 is in.', answered, tokens: 5000),
                claudeTurnEnd('e1', answered),
              ]);
              await until(
                () =>
                    rail.rowOf(coordinator.chatId)?.latestMessage ==
                    'Round 3 is in.',
                what: 'its words on its row',
              );

              final line = rail.rowOf(coordinator.chatId)?.line;
              expect(
                [line?.kind, line?.text],
                [ChatItemKind.assistantText, 'Round 3 is in.'],
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat whose row read its agent\'s "Done with the parser." at 09:03, '
        'and the server stopped, its transcript gone since,',
        () {
          final parsed = DateTime.utc(2026, 12, 2, 9, 3);
          late ChatWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsReads: true);
            agent = await before.launch();
            final path = await before.recordFor(agent, [
              claudePrompt('p1', 'Fix the parser.', parsed),
              claudeReply('r1', 'Done with the parser.', parsed, tokens: 1000),
              claudeTurnEnd('e1', parsed),
            ], session: 's380-kept-words');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Done with the parser.',
            );
            await before.close();
            await File(path).delete();
          });

          test(
            'when the server starts again, '
            'then its row\'s first snapshot names "Done with the parser." at 09:03 as its line, as it last read.',
            () async {
              final after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                keepsReads: true,
              );
              final snapshot = await untilDone(
                after.list.watchList().first,
                'the list\'s first snapshot',
              );

              final line = snapshot.rows!
                  .singleWhere((row) => row.chatId == agent.chatId)
                  .line;
              expect([line?.text, line?.at], ['Done with the parser.', parsed]);
            },
          );
        },
      );

      group(
        'Given a Codex chat on Main alone, your "Fix the parser." at 16:50, and the machine reading Codex\'s account, its week full, resetting at 20:00,',
        () {
          final resets = DateTime.utc(2026, 11, 25, 20);
          final tries = DateTime.utc(2026, 11, 25, 20, 1);
          final goOn = DateTime.utc(2026, 11, 25, 17, 5);
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            final clock = FakeClock(limitAt);
            final machine = await MachineWorld.start(
              now: clock.now,
              accounts: GivenAccounts(at: clock.now)
                ..codex = [weekWindow(used: 100, resetsAt: resets)],
            );
            await machine.machine.readProviders();
            world = await ResumeWorld.start(
              builder,
              clock: clock,
              rooms: machine.machine,
            );
            agent = await world.idleAgent('s380-codex', kind: AgentKind.codex);
            await world.writes(agent.path, [
              codexPrompt('p1', 'Fix the parser.', answeredAt),
            ]);
            await world.readThrough(agent.chatId, agent.path);
          });

          group(
            'when its turn stops at 17:00 on its usage limit, and at 17:05 you write "Go on.",',
            () {
              late List<ChatItem> lines;
              late ChatItem? atLimit;
              late ChatItem? afterWords;

              setUpAll(() async {
                // Ruddr reads Codex's failure a second after Codex writes
                // it, its clock running on.
                world.clock.moveTo(limitAt.add(const Duration(seconds: 1)));
                await world.writes(agent.path, [
                  codexFailedEnd(limitAt, 'usage_limit_exceeded'),
                ]);
                await until(
                  () =>
                      world.chats.list.rowOf(agent.chatId)?.line?.kind ==
                      ChatItemKind.limitWait,
                  what: 'its wait\'s line on its row',
                );
                lines = world.chats.agents.switchLinesOf(agent.chatId);
                atLimit = world.chats.list.rowOf(agent.chatId)?.line;
                world.clock.moveTo(goOn);
                await world.writes(agent.path, [
                  codexPrompt('p2', 'Go on.', goOn),
                ]);
                await world.readThrough(agent.chatId, agent.path);
                afterWords = world.chats.list.rowOf(agent.chatId)?.line;
              });

              test(
                'then its chat keeps Ruddr\'s line of its limit once, on Main, met at 17:00, resetting at 20:00, then its wait\'s line, as a Claude chat\'s on Main alone (S640).',
                () {
                  expect(
                    [
                      for (final line in lines)
                        (
                          line.kind,
                          line.subscriptionLine?.subscription,
                          line.subscriptionLine?.resetsAt,
                          line.subscriptionLine?.goesOnAt,
                        ),
                    ],
                    [
                      (
                        ChatItemKind.limitReached,
                        Subscriptions.main,
                        resets,
                        null,
                      ),
                      (
                        ChatItemKind.limitWait,
                        Subscriptions.main,
                        null,
                        tries,
                      ),
                    ],
                  );
                },
              );

              test(
                'then at 17:00 its row\'s line is its wait for room, resuming at 20:01, as a Claude chat\'s row is (S380; S640).',
                () {
                  expect(
                    [
                      atLimit?.kind,
                      atLimit?.subscriptionLine?.waitsFor,
                      atLimit?.subscriptionLine?.goesOnAt,
                    ],
                    [ChatItemKind.limitWait, LimitWait.room, tries],
                  );
                },
              );

              test('then after 17:05 its row\'s line is "Go on.".', () {
                expect(
                  [afterWords?.kind, afterWords?.text],
                  [ChatItemKind.userText, 'Go on.'],
                );
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat whose row read its agent\'s "Done with the parser." at 09:03, its turn\'s end told while the server\'s stop kept the rows\' reads, its agent gone and the server stopped, '
        'and its row\'s read kept as a server before S380 kept it, its migration having taken its words and its marks, before what the stopped server had left to keep was let go, '
        'and a switch of its to Second at 09:01,',
        () {
          final parsed = DateTime.utc(2026, 12, 2, 9, 3);
          late ChatWorld before;
          late AgentView agent;

          setUpAll(() async {
            final keeps = HeldTimers();
            final reads = HeldRowReads(
              DatabaseRowReads(<T>(action) => action(builder.build())),
            );
            before = await ChatWorld.start(
              builder,
              keepsReads: true,
              reads: reads,
              keepTimer: keeps.create,
            );
            agent = await before.launch();
            final path = await before.recordFor(agent, [
              claudePrompt('p1', 'Fix the parser.', parsed),
              claudeReply('r1', 'Done with the parser.', parsed, tokens: 1000),
            ], session: 's380-upgrade');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Done with the parser.',
            );
            // Its stop's keep held, as a loaded machine is slow to make it,
            // while its tail tells its turn's end (S461).
            reads.hold();
            final asked = reads.asked;
            final stopping = before.close();
            // Its world's own close returns at once once this one began.
            addTearDown(() async {
              reads.letGo();
              await stopping;
            });
            await until(() => reads.asked > asked, what: 'the stop\'s keep');
            await appendLines(path, [claudeTurnEnd('e1', parsed)]);
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == parsed,
              what: 'its turn\'s end told',
            );
            before.terminals.exit(agent.id);
            await until(() => !before.list.follows(agent.chatId));
            reads.letGo();
            await stopping;
            final session = builder.build();
            final kept = await ChatRowRead.db.findFirstRow(
              session,
              where: (t) => t.chatId.equals(agent.chatId),
            );
            await ChatRowRead.db.updateRow(
              session,
              kept!.copyWith(latestWords: null, readFrom: []),
            );
            // What a keep timer set as it stopped would write comes now.
            keeps.fireAll();
            await reads.settled();
            await ChatSwitch.db.insertRow(
              session,
              ChatSwitch(
                chatId: agent.chatId,
                at: DateTime.utc(2026, 12, 2, 9, 1),
                ranOut: false,
                subscription: 'Second',
              ),
            );
          });

          group(
            'when the server starts again, its transcripts\' read held, then let go,',
            () {
              late ChatListRow first;
              late ChatItem? caughtUp;

              setUpAll(() async {
                final reading = Completer<void>();
                final letGo = Completer<void>();
                addTearDown(() {
                  if (!letGo.isCompleted) letGo.complete();
                });
                final after = await ChatWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  keepsReads: true,
                  beforeRows: (world) async {
                    world.list.catchUp = (_, _) {
                      if (!reading.isCompleted) reading.complete();
                      return letGo.future;
                    };
                  },
                );
                await untilDone(reading.future, 'its transcripts\' read');
                first = (await untilDone(
                  after.list.watchList().first,
                  'the list\'s first snapshot',
                )).rows!.singleWhere((row) => row.chatId == agent.chatId);
                letGo.complete();
                await until(
                  () => after.list.rowOf(agent.chatId)?.line != null,
                  what: 'its row\'s line once read',
                );
                caughtUp = after.list.rowOf(agent.chatId)?.line;
              });

              test(
                'then its row\'s first snapshot names no line, never the older switch, and keeps "Done with the parser." as its latest message, as the last server showed it.',
                () {
                  expect(
                    [first.line, first.latestMessage],
                    [isNull, 'Done with the parser.'],
                  );
                },
              );

              test(
                'then once read its row\'s line is "Done with the parser.", newer than the switch.',
                () {
                  expect(
                    [caughtUp?.kind, caughtUp?.text],
                    [ChatItemKind.assistantText, 'Done with the parser.'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat whose row read its agent\'s "Done with the parser." at 09:03, kept as a server before S380 kept it, its migration having taken its words and its marks, '
        'and a switch of its to Second at 09:01, and, written while the server was stopped, 5 MiB of its agent\'s calls at 09:04, no words among them, more than a read of its transcript\'s end reads,',
        () {
          final parsed = DateTime.utc(2026, 12, 2, 9, 3);
          late ChatWorld before;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsReads: true);
            agent = await before.launch();
            path = await before.recordFor(agent, [
              claudePrompt('p1', 'Fix the parser.', parsed),
              claudeReply('r1', 'Done with the parser.', parsed, tokens: 1000),
              claudeTurnEnd('e1', parsed),
            ], session: 's380-bounded');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Done with the parser.',
            );
            await before.close();
            await appendLines(path, [
              for (var call = 0; call < 160; call++)
                ...claudeWork(
                  'bounded-$call',
                  DateTime.utc(2026, 12, 2, 9, 4),
                  size: 32 * 1024,
                ),
            ]);
            final session = builder.build();
            final kept = await ChatRowRead.db.findFirstRow(
              session,
              where: (t) => t.chatId.equals(agent.chatId),
            );
            await ChatRowRead.db.updateRow(
              session,
              kept!.copyWith(latestWords: null, readFrom: []),
            );
            await ChatSwitch.db.insertRow(
              session,
              ChatSwitch(
                chatId: agent.chatId,
                at: DateTime.utc(2026, 12, 2, 9, 1),
                ranOut: false,
                subscription: 'Second',
              ),
            );
          });

          group(
            'when the server starts again and reads its transcripts\' end, and at 09:06 its agent answers "Round 2 is in.",',
            () {
              late ChatListRow read;
              late ChatRowRead? kept;
              late ChatItem? answered;

              setUpAll(() async {
                final after = await ChatWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  keepsReads: true,
                );
                await untilDone(
                  after.list.summarized,
                  'its transcripts\' end read',
                );
                read = after.list.rowOf(agent.chatId)!;
                await after.list.keepNow();
                kept = await ChatRowRead.db.findFirstRow(
                  builder.build(),
                  where: (t) => t.chatId.equals(agent.chatId),
                );
                await appendLines(path, [
                  claudeReply(
                    'r2',
                    'Round 2 is in.',
                    DateTime.utc(2026, 12, 2, 9, 6),
                    tokens: 1000,
                  ),
                ]);
                await until(
                  () =>
                      after.list.rowOf(agent.chatId)?.latestMessage ==
                      'Round 2 is in.',
                  what: 'its row reading its answer',
                );
                answered = after.list.rowOf(agent.chatId)?.line;
              });

              test(
                'then once its end is read, its row names no line, never the older switch, and keeps "Done with the parser." as its latest message.',
                () {
                  expect(
                    [read.line, read.latestMessage],
                    [isNull, 'Done with the parser.'],
                  );
                },
              );

              test(
                'then once its end is read, its kept read holds neither words nor a cursor, so the next start reads it again.',
                () {
                  expect(
                    [kept?.latestWords, kept?.readFrom],
                    [isNull, isEmpty],
                  );
                },
              );

              test(
                'then once it answers, its row\'s line is "Round 2 is in.".',
                () {
                  expect(
                    [answered?.kind, answered?.text],
                    [ChatItemKind.assistantText, 'Round 2 is in.'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat whose row read its agent\'s "Done with the parser." at 09:03, kept with those words and where its read reached, '
        'and, written while the server was stopped, your "Go on with round 2." and its answer "Round 2 is in." at 09:04, then 5 MiB of its calls at 09:05, no words among them, more than a read of its transcript\'s end reads,',
        () {
          final parsed = DateTime.utc(2026, 12, 2, 9, 3);
          final round2 = DateTime.utc(2026, 12, 2, 9, 4);
          late ChatWorld before;
          late AgentView agent;
          late String path;
          late int stoppedEnd;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsReads: true);
            agent = await before.launch();
            path = await before.recordFor(agent, [
              claudePrompt('p1', 'Fix the parser.', parsed),
              claudeReply('r1', 'Done with the parser.', parsed, tokens: 1000),
              claudeTurnEnd('e1', parsed),
            ], session: 's401-bounded');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Done with the parser.',
            );
            // Its tail read its transcript through and its read is kept
            // before the server stops, which then changes nothing of it.
            await before.list.readToEnd(agent.chatId);
            await before.list.keepNow();
            await before.close();
            stoppedEnd = await File(path).length();
            await appendLines(path, [
              claudePrompt('p2', 'Go on with round 2.', round2),
              claudeReply('r2', 'Round 2 is in.', round2, tokens: 1000),
              for (var call = 0; call < 160; call++)
                ...claudeWork(
                  'bounded-$call',
                  DateTime.utc(2026, 12, 2, 9, 5),
                  size: 32 * 1024,
                ),
            ]);
          });

          group(
            'when the server starts again and reads its transcripts\' end, finding no words,',
            () {
              late ChatRowRead? kept;

              setUpAll(() async {
                final after = await ChatWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  keepsReads: true,
                );
                await untilDone(
                  after.list.summarized,
                  'its transcripts\' end read',
                );
                await after.list.keepNow();
                kept = await ChatRowRead.db.findFirstRow(
                  builder.build(),
                  where: (t) => t.chatId.equals(agent.chatId),
                );
              });

              test(
                'then its kept read keeps "Done with the parser." as its words, and its cursor at its transcript\'s end as the last server left it, so the next start reads what came after again (S401).',
                () {
                  expect(
                    [
                      kept?.latestWords?.text,
                      [
                        for (final mark in kept!.readFrom)
                          (mark.path, mark.size, mark.readTo),
                      ],
                    ],
                    [
                      'Done with the parser.',
                      [(path, stoppedEnd, stoppedEnd)],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose row read its agent\'s "Done with the parser." at 09:03, after 32 KiB of its calls, kept with those words and where its read reached, its agent gone and the server stopped, '
        'and its transcript emptied while it was stopped, then read empty by a start of the server, stopped again,',
        () {
          final parsed = DateTime.utc(2026, 12, 2, 9, 3);
          late ChatWorld emptied;
          late AgentView agent;
          late String path;
          late int stoppedEnd;

          setUpAll(() async {
            final before = await ChatWorld.start(builder, keepsReads: true);
            agent = await before.launch();
            path = await before.recordFor(agent, [
              claudePrompt('p1', 'Fix the parser.', parsed),
              ...claudeWork('old-call', parsed, size: 32 * 1024),
              claudeReply('r1', 'Done with the parser.', parsed, tokens: 1000),
              claudeTurnEnd('e1', parsed),
            ], session: 's401-emptied');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Done with the parser.',
            );
            await before.list.readToEnd(agent.chatId);
            await before.list.keepNow();
            before.terminals.exit(agent.id);
            await until(() => !before.list.follows(agent.chatId));
            await before.close();
            stoppedEnd = await File(path).length();
            await File(path).writeAsString('');
            emptied = await ChatWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              keepsReads: true,
            );
            await untilDone(
              emptied.list.summarized,
              'its emptied transcript\'s read',
            );
            await emptied.list.keepNow();
            await emptied.close();
          });

          group(
            'when your "Go on with round 2." and its answer "Round 2 is in." at 09:04 are written to it, ending before where its old read reached, then 64 KiB of its calls at 09:05, past there, and the server starts again,',
            () {
              late int answerEnd;
              late int grownTo;
              late ChatRowRead? kept;

              setUpAll(() async {
                final round2 = DateTime.utc(2026, 12, 2, 9, 4);
                await appendLines(path, [
                  claudePrompt('p2', 'Go on with round 2.', round2),
                  claudeReply('r2', 'Round 2 is in.', round2, tokens: 1000),
                  claudeTurnEnd('e2', round2),
                ]);
                answerEnd = await File(path).length();
                await appendLines(
                  path,
                  claudeWork(
                    'new-call',
                    DateTime.utc(2026, 12, 2, 9, 5),
                    size: 64 * 1024,
                  ),
                );
                grownTo = await File(path).length();
                final again = await ChatWorld.start(
                  builder,
                  core: emptied.core,
                  terminals: emptied.terminals,
                  keepsReads: true,
                );
                await untilDone(
                  again.list.summarized,
                  'its transcript\'s end read',
                );
                await again.list.keepNow();
                kept = await ChatRowRead.db.findFirstRow(
                  builder.build(),
                  where: (t) => t.chatId.equals(agent.chatId),
                );
              });

              test(
                'then its kept read holds "Round 2 is in.", its old cursor never standing over what the transcript grew back to (S401).',
                () {
                  expect(
                    [
                      answerEnd < stoppedEnd,
                      grownTo > stoppedEnd,
                      kept?.latestWords?.text,
                    ],
                    [true, true, 'Round 2 is in.'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose row read its agent\'s "Done with the parser." at 09:03, kept as a server before S380 kept it, its migration having taken its words and its marks, '
        'and a switch of its to Second at 09:05, newer than that answer, and the server stopped, its transcript gone since,',
        () {
          final parsed = DateTime.utc(2026, 12, 2, 9, 3);
          final switched = DateTime.utc(2026, 12, 2, 9, 5);
          late ChatWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsReads: true);
            agent = await before.launch();
            final path = await before.recordFor(agent, [
              claudePrompt('p1', 'Fix the parser.', parsed),
              claudeReply('r1', 'Done with the parser.', parsed, tokens: 1000),
              claudeTurnEnd('e1', parsed),
            ], session: 's380-newer-switch');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Done with the parser.',
            );
            before.terminals.exit(agent.id);
            await until(() => !before.list.follows(agent.chatId));
            await before.close();
            await File(path).delete();
            final session = builder.build();
            final kept = await ChatRowRead.db.findFirstRow(
              session,
              where: (t) => t.chatId.equals(agent.chatId),
            );
            await ChatRowRead.db.updateRow(
              session,
              kept!.copyWith(latestWords: null, readFrom: []),
            );
            await ChatSwitch.db.insertRow(
              session,
              ChatSwitch(
                chatId: agent.chatId,
                at: switched,
                ranOut: false,
                subscription: 'Second',
              ),
            );
          });

          test(
            'when the server starts again and reads its transcripts\' end, finding no words, '
            'then its row\'s line is the switch at 09:05, over the saved answer, which keeps its latest message.',
            () async {
              final after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                keepsReads: true,
              );
              await untilDone(
                after.list.summarized,
                'its transcripts\' end read',
              );

              final row = after.list.rowOf(agent.chatId)!;
              expect(
                [row.line?.kind, row.line?.at, row.latestMessage],
                [
                  ChatItemKind.switchedSubscription,
                  switched,
                  'Done with the parser.',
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
