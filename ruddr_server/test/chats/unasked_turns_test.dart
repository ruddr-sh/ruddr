import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' show IdleCompact;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart' show grokReply, grokTurn, grokUser;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show
        claudeCompactCommand,
        claudePrompt,
        claudeReply,
        claudeTakenMidTurn,
        claudeTurnEnd,
        codexPrompt;
import 'support/fake_clock.dart';
import 'support/limit_screens.dart';
import 'support/relaunch_fixtures.dart' show antigravityStep;
import 'support/resume_world.dart';

/// The line an earlier server typed into a Claude at rest as a skill it had
/// loaded changed (S289), which began a turn of its own.
const _skillChanged =
    '<ruddr-watch>\n'
    'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
    'load it again with the Skill tool.\n'
    '</ruddr-watch>';

/// The skills an earlier server typed into a Codex or a Grok at rest (S45),
/// which began a turn of their own.
const _skillsGiven =
    '<ruddr-skills>\n## ruddr: Run your team.\n</ruddr-skills>';

/// A turn that nobody asked for (S782; startup.md, *The agents after a
/// restart*): one that what Ruddr had for its agent is all that began.
/// Whatever cuts it, a usage limit, a lost connection or a restart, its
/// agent rests, and nothing of it is resumed. One with your words in it, or
/// another agent's, goes on as before.
void main() {
  final at1650 = DateTime.utc(2026, 11, 20, 16, 50);
  final at1700 = DateTime.utc(2026, 11, 20, 17);

  withServerpod('A turn nobody asked for', (builder, _) {
    /// The interruption of [agent] once its record holds nothing under way,
    /// a turn or a `/compact`, and by the clock's [then]; and what was typed
    /// into it and run for it by then (mechanics only).
    Future<List<Object?>> restingBy(
      ResumeWorld world,
      ({String agentId, int chatId, String path}) agent,
      DateTime then,
    ) async {
      await world.readThrough(agent.chatId, agent.path);
      await until(
        () => switch (world.chats.agents.recordOf(agent.chatId)) {
          final record? =>
            record.typedCompaction == null &&
                !record.liveTurns.any((turn) => turn.open),
          null => false,
        },
        what: 'nothing under way in its record',
      );
      final interruption = world.interruptionOf(agent.chatId);
      world.clock.moveTo(then);
      await pumpEventQueue();
      return [
        interruption,
        world.interruptionOf(agent.chatId),
        world.typedInto(agent.agentId),
        world.runsFor(agent.chatId).length,
      ];
    }

    /// Has [agentId]'s Claude take the option of its limit's question that it's
    /// told: at its prompt again once it stops there, done then, and holding on
    /// for the reset where it waits (mechanics only).
    Future<void> stopsAsAsked(ResumeWorld world, String agentId) {
      final terminals = world.chats.terminals;
      final stopped = Completer<void>();
      terminals.onKeys = (terminal, keys) {
        final said = terminals.screens[terminal] ?? '';
        if (terminal != agentId || stopped.isCompleted) return;
        if (said.contains('${keys.single}. $stopAndWait')) {
          terminals.screens[terminal] = claudePromptScreen();
          stopped.complete();
        } else if (said.contains('${keys.single}. $waitHere')) {
          terminals.screens[terminal] = claudeHeldScreen();
        }
      };
      return stopped.future;
    }

    /// The keys pressed in [agentId]'s terminal.
    List<String> pressedIn(ResumeWorld world, String agentId) => [
      for (final pressed in world.chats.terminals.pressed)
        if (pressed.startsWith('$agentId '))
          pressed.substring(agentId.length + 1),
    ];

    group(
      'Given Claude at rest at 17:00, its turn on your "Look at the tests." over, told since that a skill of Ruddr\'s changed, in a turn that line began,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUp(() async {
          // Its rows' reads are kept, as the server keeps them: a restart goes
          // by what they told.
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(at1700),
            keepsReads: true,
            keepsScans: true,
          );
          agent = await world.idleAgent('s782-told-${++_runs}');
          await world.writes(agent.path, [
            claudePrompt('u0', 'Look at the tests.', at1650),
            claudeReply('r0', 'They pass.', at1650, tokens: 9),
            claudeTurnEnd('e0', at1650),
            claudePrompt('u1', _skillChanged, at1700),
          ]);
          await world.status(agent.agentId, 'working');
        });

        test(
          'when that turn stops on its usage limit, which resets at 19:30, and the clock comes to 19:36, '
          'then it rests, with no interruption, and nothing goes into it.',
          () async {
            await world.writes(agent.path, [
              claudeApiError(
                'e1',
                'You\'ve hit your limit · resets 7:30pm',
                at1700,
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: DateTime.utc(2026, 11, 20, 19, 30),
              ),
            ]);
            await world.status(agent.agentId, 'error');

            expect(
              await restingBy(world, agent, DateTime.utc(2026, 11, 20, 19, 36)),
              [null, null, <String>[], 1],
            );
          },
        );

        test(
          'when that turn stops on its usage limit, which resets at 19:30, its screen asks what to do, and the clock comes to 19:36, '
          'then it\'s told to stop there, never to go on at the reset, and it rests, with no interruption.',
          () async {
            final answered = stopsAsAsked(world, agent.agentId);
            world.chats.terminals.screens[agent.agentId] = claudeLimitScreen(
              [waitHere, stopAndWait, upgradePlan],
            );
            await world.writes(agent.path, [
              claudeApiError(
                'e1',
                'You\'ve hit your limit · resets 7:30pm',
                at1700,
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: DateTime.utc(2026, 11, 20, 19, 30),
              ),
            ]);
            await world.readThrough(agent.chatId, agent.path);
            await world.status(agent.agentId, 'blocked');
            await untilDone(answered, 'its question answered');
            await until(
              () => world.interruptionOf(agent.chatId) == null,
              what: 'its limit let go',
            );
            await world.status(agent.agentId, 'idle');

            expect(
              [
                pressedIn(world, agent.agentId),
                ...await restingBy(
                  world,
                  agent,
                  DateTime.utc(2026, 11, 20, 19, 36),
                ),
              ],
              [
                ['2'],
                null,
                null,
                <String>[],
                1,
              ],
            );
          },
        );

        test(
          'when that turn stops on a lost connection, and the clock comes to 17:05, '
          'then it rests, with no interruption, and nothing goes into it.',
          () async {
            await world.writes(agent.path, [
              claudeApiError(
                'e1',
                'API Error: Connection refused',
                at1700,
                error: 'server_error',
                apiError: 'connection_failed',
              ),
            ]);
            await world.status(agent.agentId, 'error');

            expect(
              await restingBy(world, agent, DateTime.utc(2026, 11, 20, 17, 5)),
              [null, null, <String>[], 1],
            );
          },
        );

        test(
          'when a restart loses its terminal in that turn, the server starts again at 17:02, and the clock comes to 17:12, '
          'then it stays paused, with nothing to go on with.',
          () async {
            await until(
              () =>
                  world.chats.agents
                      .recordOf(agent.chatId)
                      ?.liveTerminal
                      ?.begunAt !=
                  null,
              what: 'its turn begun',
            );
            await world.readThrough(agent.chatId, agent.path);
            await world.close();
            world.chats.terminals.finishedAway(
              agent.agentId,
              reason: 'stopped_by_restart',
            );
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
            final after = await ResumeWorld.start(
              builder,
              clock: world.clock,
              core: world.chats.core,
              terminals: world.chats.terminals,
              keepsReads: true,
              keepsScans: true,
            );
            await until(
              () => after.chats.agents.rowOf(agent.chatId)?.pausedAt != null,
              what: 'its restart\'s pause',
            );

            expect(
              [
                after.runsFor(agent.chatId).length,
                ...await restingBy(
                  after,
                  agent,
                  DateTime.utc(2026, 11, 20, 17, 12),
                ),
              ],
              [1, null, null, <String>[], 1],
            );
          },
        );

        test(
          'when Claude takes your "Look at the parser." in that turn, a restart loses its terminal in it, the server starts again at 17:02, and its try comes, '
          'then it comes back, and "Continue where you stopped." goes in, as in any turn of yours.',
          () async {
            await world.writes(agent.path, [
              claudeTakenMidTurn('q1', 'Look at the parser.', at1700),
            ]);
            await world.readThrough(agent.chatId, agent.path);
            await world.close();
            world.chats.terminals.finishedAway(
              agent.agentId,
              reason: 'stopped_by_restart',
            );
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
            final after = await ResumeWorld.start(
              builder,
              clock: world.clock,
              core: world.chats.core,
              terminals: world.chats.terminals,
              keepsReads: true,
              keepsScans: true,
            );
            // Its try may be under way as soon as it's timed.
            DateTime? due;
            await until(
              () =>
                  (due ??= after.interruptionOf(agent.chatId)?.nextTryAt) !=
                  null,
              what: 'its try timed',
            );
            after.clock.moveTo(due!);
            // hc's call comes before its answer, which its agent stands by.
            await until(
              () =>
                  after.runsFor(agent.chatId).length == 2 &&
                  after.chats.agents.agentOf(agent.chatId) != null,
              what: 'its agent back',
            );
            final back = after.chats.agents.agentOf(agent.chatId)!;
            await after.status(back.id, 'idle');
            await until(
              () => after.typedInto(back.id).isNotEmpty,
              what: 'its try typed',
            );

            expect(after.typedInto(back.id), [resumeNote]);
          },
        );
      },
    );

    group(
      'Given Claude whose turn, which only the line of a skill that changed began, an earlier server left interrupted at 17:00 by its usage limit, resetting at 19:30, its try at 19:31,',
      () {
        late ResumeWorld before;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          before = await ResumeWorld.start(builder, clock: FakeClock(at1700));
          agent = await before.idleAgent('s782-left');
          await before.writes(agent.path, [
            claudePrompt('u1', _skillChanged, at1700),
            claudeApiError(
              'e1',
              'You\'ve hit your limit · resets 7:30pm',
              at1700,
              error: 'rate_limit',
              apiError: 'usage_limit_reached',
              resetsAt: DateTime.utc(2026, 11, 20, 19, 30),
            ),
          ]);
          await before.status(agent.agentId, 'error');
          await before.readThrough(agent.chatId, agent.path);
          await before.close();
          // As the server before this change kept it (mechanics only).
          await before.chats.agents.turnFailed(
            agent.chatId,
            Interruption(
              cause: InterruptionCause.usageLimit,
              since: at1700,
              lastAt: at1700,
              attempt: 0,
              resetsAt: DateTime.utc(2026, 11, 20, 19, 30),
              nextTryAt: DateTime.utc(2026, 11, 20, 19, 31),
            ),
          );
        });

        group(
          'when this server starts at 17:10 over it, still running, and the clock comes to 19:36,',
          () {
            late List<Object?> resting;

            setUpAll(() async {
              before.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 10));
              final after = await ResumeWorld.start(
                builder,
                clock: before.clock,
                core: before.chats.core,
                terminals: before.chats.terminals,
              );
              await until(
                () => after.interruptionOf(agent.chatId) == null,
                what: 'its interruption gone',
              );
              resting = await restingBy(
                after,
                agent,
                DateTime.utc(2026, 11, 20, 19, 36),
              );
            });

            test(
              'then it rests, and its limit\'s reset does nothing.',
              () {
                expect(resting, [null, null, <String>[], 1]);
              },
            );
          },
        );
      },
    );

    group(
      'Given Codex given its skills in a turn they began at 17:00,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await ResumeWorld.start(builder, clock: FakeClock(at1700));
          agent = await world.idleAgent('s782-codex', kind: AgentKind.codex);
          await world.writes(agent.path, [
            codexPrompt('u1', _skillsGiven, at1700),
          ]);
          await world.status(agent.agentId, 'working');
        });

        test(
          'when that turn stops on its usage limit, and the clock comes to the next day, '
          'then it rests, with no interruption, and nothing goes into it.',
          () async {
            await world.writes(agent.path, [
              codexFailedEnd(at1700, 'usage_limit_exceeded'),
            ]);
            await world.status(agent.agentId, 'error');

            expect(
              await restingBy(world, agent, DateTime.utc(2026, 11, 21, 17)),
              [null, null, <String>[], 1],
            );
          },
        );
      },
    );

    group(
      'Given Grok given its skills in a turn they began at 17:00,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await ResumeWorld.start(builder, clock: FakeClock(at1700));
          agent = await world.idleAgent('s782-grok', kind: AgentKind.grok);
          await world.writes(agent.path, [
            grokUser('s782-grok', 1, _skillsGiven, at1700),
          ]);
          await world.status(agent.agentId, 'working');
          await until(
            () =>
                world.chats.agents
                    .recordOf(agent.chatId)
                    ?.liveTerminal
                    ?.begunAt !=
                null,
            what: 'its turn begun',
          );
          await world.close();
        });

        test(
          'when a restart loses its terminal in that turn, the server starts again at 17:02, and the clock comes to 17:12, '
          'then it stays paused, with nothing to go on with.',
          () async {
            world.chats.terminals.finishedAway(
              agent.agentId,
              reason: 'stopped_by_restart',
            );
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
            final after = await ResumeWorld.start(
              builder,
              clock: world.clock,
              core: world.chats.core,
              terminals: world.chats.terminals,
            );
            await until(
              () => after.chats.agents.rowOf(agent.chatId)?.pausedAt != null,
              what: 'its restart\'s pause',
            );

            expect(
              await restingBy(after, agent, DateTime.utc(2026, 11, 20, 17, 12)),
              [null, null, <String>[], 1],
            );
          },
        );
      },
    );

    group(
      'Given Antigravity given its skills in a turn they began at 17:00,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await ResumeWorld.start(builder, clock: FakeClock(at1700));
          agent = await world.idleAgent(
            's854-antigravity',
            kind: AgentKind.antigravity,
          );
          await world.writes(agent.path, [
            antigravityStep(0, 'USER_INPUT', at1700, content: _skillsGiven),
          ]);
          await world.status(agent.agentId, 'working');
          await world.readThrough(agent.chatId, agent.path);
        });

        test(
          'when that turn stops on its spent quota, which hc tells and no line of its transcript does, and the clock comes to the next day, '
          'then it rests, with no interruption, and nothing goes into it (S854).',
          () async {
            await world.status(
              agent.agentId,
              'error',
              msg: 'You have exhausted your quota on this model.',
            );

            expect(
              await restingBy(world, agent, DateTime.utc(2026, 11, 21, 17)),
              [null, null, <String>[], 1],
            );
          },
        );
      },
    );

    group(
      'Given Grok at work since 17:00 on your "Look at the parser.", the end of its turn before, on your "Look at the tests.", written below it,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          // Its rows' reads are kept, as the server keeps them: a restart goes
          // by what they told.
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(at1700),
            keepsReads: true,
            keepsScans: true,
          );
          agent = await world.idleAgent('s854-grok', kind: AgentKind.grok);
          await world.writes(agent.path, [
            grokUser('s854-grok', 1, 'Look at the tests.', at1650),
            grokReply('s854-grok', 2, 'They pass.', at1650),
            grokUser('s854-grok', 3, 'Look at the parser.', at1700),
            jsonEncode({
              ...jsonDecode(grokTurn('s854-grok', 1, at1650))
                  as Map<String, Object?>,
              'before': 1,
            }),
          ]);
          await world.status(agent.agentId, 'working');
          await world.readThrough(agent.chatId, agent.path);
        });

        test(
          'when a restart loses its terminal in that turn, the server starts again at 17:02, and its try comes, '
          'then it comes back, and "Continue where you stopped." goes in (S854).',
          () async {
            await world.close();
            world.chats.terminals.finishedAway(
              agent.agentId,
              reason: 'stopped_by_restart',
            );
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
            final after = await ResumeWorld.start(
              builder,
              clock: world.clock,
              core: world.chats.core,
              terminals: world.chats.terminals,
              keepsReads: true,
              keepsScans: true,
            );
            // Its try may be under way as soon as it's timed.
            DateTime? due;
            await until(
              () =>
                  (due ??= after.interruptionOf(agent.chatId)?.nextTryAt) !=
                  null,
              what: 'its try timed',
            );
            after.clock.moveTo(due!);
            // hc's call comes before its answer, which its agent stands by.
            await until(
              () =>
                  after.runsFor(agent.chatId).length == 2 &&
                  after.chats.agents.agentOf(agent.chatId) != null,
              what: 'its agent back',
            );
            final back = after.chats.agents.agentOf(agent.chatId)!;
            await after.status(back.id, 'idle');
            await until(
              () => after.typedInto(back.id).isNotEmpty,
              what: 'its try typed',
            );

            expect(after.typedInto(back.id), [resumeNote]);
          },
        );
      },
    );

    group(
      'Given Claude at rest at 17:00, given your "Look at the parser." since, the line of a skill that changed ahead of it,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await ResumeWorld.start(builder, clock: FakeClock(at1700));
          agent = await world.idleAgent('s782-yours');
          await world.writes(agent.path, [
            claudePrompt('u1', '$_skillChanged\nLook at the parser.', at1700),
          ]);
          await world.status(agent.agentId, 'working');
        });

        test(
          'when that turn stops on a lost connection, and its try comes, '
          'then "Continue where you stopped." goes in, as in any turn of yours.',
          () async {
            await world.writes(agent.path, [
              claudeApiError(
                'e1',
                'API Error: Connection refused',
                at1700,
                error: 'server_error',
                apiError: 'connection_failed',
              ),
            ]);
            await world.status(agent.agentId, 'error');
            await until(
              () => world.interruptionOf(agent.chatId) != null,
              what: 'its interruption',
            );
            world.clock.moveTo(
              world.interruptionOf(agent.chatId)!.nextTryAt!,
            );
            await until(
              () => world.typedInto(agent.agentId).isNotEmpty,
              what: 'its try',
            );

            expect(world.typedInto(agent.agentId), [resumeNote]);
          },
        );
      },
    );

    group(
      'Given Claude at rest at 17:00, whose `/compact`, which its idle hour asked, is all that went in since,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await ResumeWorld.start(builder, clock: FakeClock(at1700));
          agent = await world.idleAgent('s782-compact');
          await world.chats.agents.ask(agent.chatId, const IdleCompact());
          await until(
            () => world.typedInto(agent.agentId).isNotEmpty,
            what: 'its /compact typed',
          );
          await world.writes(agent.path, [claudeCompactCommand('c1', at1700)]);
        });

        test(
          'when its screen asks what to do at its usage limit, which resets at 19:30, and the clock comes to 19:36, '
          'then it\'s told to stop there, never to go on at the reset, and it rests, with no interruption, and only its `/compact` went in.',
          () async {
            final answered = stopsAsAsked(world, agent.agentId);
            world.chats.terminals.screens[agent.agentId] = claudeLimitScreen(
              [waitHere, stopAndWait, upgradePlan],
              said:
                  '  ⎿  Error during compaction: You\'ve hit your limit '
                  '· resets 7:30pm',
            );
            await world.status(agent.agentId, 'blocked');
            await untilDone(answered, 'its question answered');
            await until(
              () => world.interruptionOf(agent.chatId) == null,
              what: 'its limit let go',
            );
            await world.status(agent.agentId, 'idle');

            expect(
              [
                pressedIn(world, agent.agentId),
                ...await restingBy(
                  world,
                  agent,
                  DateTime.utc(2026, 11, 20, 19, 36),
                ),
              ],
              [
                ['2'],
                null,
                null,
                ['/compact'],
                1,
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The turns so far, which name each one's own session, as one session runs
/// in one chat alone (§8.5).
var _runs = 0;
