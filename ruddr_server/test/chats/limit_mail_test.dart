import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../team/support/team_support.dart' show sends;
import 'support/compaction_world.dart' show claudePrompt, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/limit_screens.dart';
import 'support/limit_world.dart';
import 'support/resume_world.dart';

/// What others send an agent its usage limit holds waits with it (S818), as
/// a paused one's does (S685; SPEC §21): it goes in once its agent goes on,
/// in order, each from its own sender. Yours goes in at once.
void main() {
  final at = DateTime.utc(2026, 12, 27, 9);
  final reset = DateTime.utc(2026, 12, 27, 14);
  final weekBack = DateTime.utc(2026, 12, 30, 14);

  /// Main's account, its week with room, with [fiveHoursUsed] of its five
  /// hours, which reset at 14:00.
  List<UsageWindow> windows({required double fiveHoursUsed}) => [
    fiveHoursWindow(used: fiveHoursUsed, resetsAt: reset),
    weekWindow(used: 20, resetsAt: weekBack),
  ];

  /// Has [agent]'s limit stop its turn at [at], resetting at 14:00.
  Future<void> stops(LimitWorld world, _Agent agent, String id, DateTime at) =>
      world.limitOf(
        agent,
        id: id,
        at: at,
        resetsAt: reset,
        rateLimitType: 'five_hour',
      );

  /// What hc typed into [agentId], in order, each with the terminal it's
  /// from, null for none.
  List<(Object?, Object?)> typed(ResumeWorld chats, String agentId) => [
    for (final (terminal, text, from) in sends(chats.chats.core))
      if (terminal == agentId) (text, from),
  ];

  /// How many messages wait for chat [chatId].
  int waiting(ResumeWorld chats, int chatId) =>
      chats.chats.agents.recordOf(chatId)!.held;

  /// Waits for the agent [agentId] to be typed [count] messages, or more: what
  /// its resume lets go is typed right after it.
  Future<void> untilTyped(ResumeWorld chats, String agentId, int count) =>
      until(
        () => typed(chats, agentId).length >= count,
        what: '$count typed',
      );

  /// Has the Claude agent [agentId] take [text] and end its turn at [at],
  /// its transcript at [path].
  Future<void> getsThrough(
    ResumeWorld chats,
    String agentId,
    String path,
    String text,
    DateTime at,
  ) async {
    await chats.status(agentId, 'working');
    await chats.writes(path, [
      claudePrompt('p-$text', text, at),
      claudeTurnEnd('end-$text', at),
    ]);
    await chats.status(agentId, 'idle');
  }

  /// The terminal [agent] comes back in after a restart, where it rests,
  /// then works on its resume, until four messages are in.
  Future<String> comesBack(ResumeWorld chats, _Agent agent) async {
    await until(
      () => chats.runsFor(agent.chatId).length == 2,
      what: 'its try',
    );
    final back = chats.latestTerminalOf(agent.chatId);
    await chats.status(back, 'idle');
    await untilTyped(chats, back, 1);
    await chats.status(back, 'working');
    await untilTyped(chats, back, 4);
    return back;
  }

  withServerpod(
    'Mail while a usage limit holds an agent',
    (builder, _) {
      group(
        'Given a Claude chat whose five hours ran out until 14:00, and "One" and "Two" sent to it by another chat,',
        () {
          late LimitWorld world;
          late _Agent agent;
          late _Agent sender;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: windows(fiveHoursUsed: 100),
            );
            sender = await world.chatOn('Main', 'sender');
            agent = await world.chatOn('Main', 'held-by-limit');
            await stops(world, agent, 'limit', at);
            for (final text in ['One', 'Two']) {
              await world.chats.chats.agents.sendToChat(
                agent.chatId,
                text,
                caller: sender.agentId,
              );
            }
          });

          test(
            'when its limit resets and it works on its resume, '
            'then "One" and "Two" go in after the resume, once each, from their sender.',
            () async {
              world.clock.moveTo(reset.add(const Duration(minutes: 1)));
              await untilTyped(world.chats, agent.agentId, 1);
              await world.chats.status(agent.agentId, 'working');
              await untilTyped(world.chats, agent.agentId, 3);

              expect(typed(world.chats, agent.agentId), [
                (resumeNote, null),
                ('One', sender.agentId),
                ('Two', sender.agentId),
              ]);
            },
          );

          test(
            'when you send "Any room?" and the limit refuses its turn, '
            'then yours alone was typed, at once, and both still wait.',
            () async {
              await world.chats.chats.agents.sendToChat(
                agent.chatId,
                'Any room?',
              );
              final yours = typed(world.chats, agent.agentId);
              final asked = at.add(const Duration(minutes: 10));
              world.clock.moveTo(asked);
              await world.chats.status(agent.agentId, 'working');
              await world.chats.writes(agent.path, [
                claudePrompt('yours', 'Any room?', asked),
              ]);
              await stops(world, agent, 'limit again', asked);

              expect(
                (
                  yours.single,
                  typed(world.chats, agent.agentId).length,
                  waiting(world.chats, agent.chatId),
                ),
                (('Any room?', null), 1, 2),
              );
            },
          );

          test(
            'when you send "Any room?" and its turn gets through, '
            'then "One" and "Two" go in after it.',
            () async {
              await world.chats.chats.agents.sendToChat(
                agent.chatId,
                'Any room?',
              );
              await getsThrough(
                world.chats,
                agent.agentId,
                agent.path,
                'Any room?',
                at.add(const Duration(minutes: 10)),
              );
              await untilTyped(world.chats, agent.agentId, 3);

              expect(typed(world.chats, agent.agentId), [
                ('Any room?', null),
                ('One', sender.agentId),
                ('Two', sender.agentId),
              ]);
            },
          );

          test(
            'when the server restarts, its limit resets and it works on its resume, '
            'then "One" and "Two" go in after the resume, once each.',
            () async {
              await world.chats.close();
              await world.restartChats();
              await until(
                () => waiting(world.chats, agent.chatId) == 2,
                what: 'both read back',
              );
              world.clock.moveTo(reset.add(const Duration(minutes: 1)));
              await untilTyped(world.chats, agent.agentId, 1);
              await world.chats.status(agent.agentId, 'working');
              await untilTyped(world.chats, agent.agentId, 3);

              expect(typed(world.chats, agent.agentId), [
                (resumeNote, null),
                ('One', sender.agentId),
                ('Two', sender.agentId),
              ]);
            },
          );

          test(
            'when its limit resets, and you send "Go on" before its try, '
            'then "One" and "Two" go in as your turn begins.',
            () async {
              world.clock.moveTo(reset.add(const Duration(seconds: 30)));
              await world.chats.chats.agents.sendToChat(agent.chatId, 'Go on');
              await world.chats.status(agent.agentId, 'working');
              await untilTyped(world.chats, agent.agentId, 3);

              expect(typed(world.chats, agent.agentId), [
                ('Go on', null),
                ('One', sender.agentId),
                ('Two', sender.agentId),
              ]);
            },
          );

          test(
            'when this PC restarts at 10:00, and "Three" is sent to it, '
            'then nothing starts it, and all three go in after its resume at the reset, once each.',
            () async {
              await world.chats.close();
              world.machine.terminals.restartedPc();
              world.clock.moveTo(at.add(const Duration(hours: 1)));
              await world.restartChats();
              final chats = world.chats;
              await chats.pauses.start();
              await chats.chats.agents.sendToChat(
                agent.chatId,
                'Three',
                caller: sender.agentId,
              );
              final waited = (
                chats.runsFor(agent.chatId).length,
                chats.chats.agents.recordOf(agent.chatId)!.stand is m.Paused,
              );
              world.clock.moveTo(reset.add(const Duration(minutes: 1)));
              final back = await comesBack(chats, agent);

              expect(
                (waited, typed(chats, back).map((each) => each.$1).join(', ')),
                (
                  (1, true),
                  [
                    resumeNote,
                    'One',
                    'Two',
                    'Three',
                  ].join(', '),
                ),
              );
            },
          );

          test(
            'when hc restarts under the server, and "Three" is sent to it, '
            'then nothing starts it before its reset.',
            () async {
              final chats = world.chats;
              world.machine.terminals.stoppedByRestart(agent.agentId);
              await until(
                () =>
                    chats.chats.agents.recordOf(agent.chatId)?.stand
                        is m.Paused,
                what: 'its terminal gone',
              );
              await chats.chats.agents.sendToChat(
                agent.chatId,
                'Three',
                caller: sender.agentId,
              );

              expect(
                (
                  chats.runsFor(agent.chatId).length,
                  chats.chats.agents.recordOf(agent.chatId)!.stand is m.Paused,
                  waiting(chats, agent.chatId),
                ),
                (1, true, 3),
              );
            },
          );

          test(
            'when you pause it, then resume it, '
            'then "One" and "Two" go into the agent that came back, once each, and none into the one that left.',
            () async {
              final agents = world.chats.chats.agents;
              await world.chats.pauses.pause(agent.chatId);
              await until(
                () => agents.rowOf(agent.chatId)?.pausedAt != null,
                what: 'its pause',
              );
              final paused = agents.theirsWaitFor(agent.chatId);
              await agents.resume(agent.chatId);
              final back = world.chats.latestTerminalOf(agent.chatId);
              await world.chats.status(back, 'idle');
              await until(
                () =>
                    typed(
                      world.chats,
                      back,
                    ).where((each) => each.$2 == sender.agentId).length ==
                    2,
                what: 'both typed',
              );

              expect(
                (
                  paused,
                  typed(world.chats, agent.agentId).length,
                  typed(world.chats, back)
                      .where((each) => each.$2 == sender.agentId)
                      .map((each) => each.$1)
                      .join(', '),
                ),
                ('its resume', 0, 'One, Two'),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose five hours ran out until 14:00,',
        () {
          late LimitWorld world;
          late _Agent agent;
          late _Agent sender;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: windows(fiveHoursUsed: 100),
            );
            sender = await world.chatOn('Main', 'sender');
            agent = await world.chatOn('Main', 'at-its-limit');
            await stops(world, agent, 'limit', at);
          });

          group('when another chat sends it "One",', () {
            late bool waits;
            late String? told;

            setUpAll(() async {
              final agents = world.chats.chats.agents;
              waits = await agents.sendToChat(
                agent.chatId,
                'One',
                caller: sender.agentId,
              );
              told = agents.theirsWaitFor(agent.chatId);
            });

            test('then it waits, and nothing is typed.', () {
              expect(
                (waits, typed(world.chats, agent.agentId).length),
                (true, 0),
              );
            });

            test(
              'then its sender is told it waits for the usage limit, until the minute the agent goes on.',
              () {
                expect(told, 'its usage limit, until 14:01');
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat whose five hours ran out until 14:00, its question answered to wait there, and "One" sent to it by another chat,',
        () {
          late LimitWorld world;
          late _Agent agent;
          late _Agent sender;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: windows(fiveHoursUsed: 100),
            );
            sender = await world.chatOn('Main', 'sender');
            agent = await world.chatOn('Main', 'answered');
            final terminals = world.chats.chats.terminals;
            terminals.screens[agent.agentId] = claudeLimitScreen([
              stopAndWait,
              waitHere,
            ]);
            terminals.onKeys = (terminal, _) {
              terminals.screens[terminal] = claudeHeldScreen();
            };
            await stops(world, agent, 'limit', at);
            await until(
              () =>
                  world.chats.interruptionOf(agent.chatId)?.answeredAt != null,
              what: 'its question\'s answer',
            );
            await world.chats.chats.agents.sendToChat(
              agent.chatId,
              'One',
              caller: sender.agentId,
            );
          });

          test(
            'when its limit resets and Claude goes on by itself, '
            'then "One" goes in while that turn works, with no resume of Ruddr\'s.',
            () async {
              world.clock.moveTo(reset);
              await world.chats.status(agent.agentId, 'working');
              await untilTyped(world.chats, agent.agentId, 1);

              expect(typed(world.chats, agent.agentId), [
                ('One', sender.agentId),
              ]);
            },
          );

          test(
            'when Claude begins a turn by itself before the reset, '
            'then "One" still waits.',
            () async {
              world.clock.moveTo(at.add(const Duration(hours: 1)));
              await world.chats.status(agent.agentId, 'working');
              await world.chats.chats.agents.sendToChat(
                agent.chatId,
                'Any room?',
              );

              expect(
                (
                  typed(world.chats, agent.agentId).join(', '),
                  waiting(world.chats, agent.chatId),
                ),
                ([('Any room?', null)].join(', '), 1),
              );
            },
          );
        },
      );

      group(
        'Given two Claude chats whose five hours ran out until 14:00, and "One" sent to the second by another chat,',
        () {
          late LimitWorld world;
          late _Agent first;
          late _Agent second;
          late _Agent sender;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: windows(fiveHoursUsed: 100),
            );
            sender = await world.chatOn('Main', 'sender');
            first = await world.chatOn('Main', 'first');
            second = await world.chatOn('Main', 'second');
            await stops(world, first, 'first limit', at);
            await stops(world, second, 'second limit', at);
            await world.chats.chats.agents.sendToChat(
              second.chatId,
              'One',
              caller: sender.agentId,
            );
          });

          test(
            'when its room is read again at 10:00, the first is tried, and you send "Go on" to the second before its own try, '
            'then "One" goes in as your turn begins.',
            () async {
              world.clock.moveTo(at.add(const Duration(hours: 1)));
              await world.readMain(windows(fiveHoursUsed: 0));
              await untilTyped(world.chats, first.agentId, 1);
              await world.chats.chats.agents.sendToChat(
                second.chatId,
                'Go on',
              );
              await world.chats.status(second.agentId, 'working');
              await untilTyped(world.chats, second.agentId, 2);

              expect(typed(world.chats, second.agentId), [
                ('Go on', null),
                ('One', sender.agentId),
              ]);
            },
          );
        },
      );

      group(
        'Given a Codex chat its usage limit stopped, and "One" and "Two" sent to it by another chat,',
        () {
          late ResumeWorld world;
          late _Agent agent;
          late _Agent sender;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(at));
            sender = await world.idleAgent('sender');
            agent = await world.idleAgent(
              'codex-held-by-limit',
              kind: AgentKind.codex,
            );
            await world.writes(agent.path, [
              codexFailedEnd(at, 'usage_limit_exceeded'),
            ]);
            await world.status(agent.agentId, 'error');
            await until(
              () => world.interruptionOf(agent.chatId)?.nextTryAt != null,
              what: 'its limit',
            );
            for (final text in ['One', 'Two']) {
              await world.chats.agents.sendToChat(
                agent.chatId,
                text,
                caller: sender.agentId,
              );
            }
          });

          test(
            'when its next try goes in and it works, '
            'then "One" and "Two" go in after the resume, once each, from their sender.',
            () async {
              final tried = world.interruptionOf(agent.chatId)!.nextTryAt!;
              world.clock.moveTo(tried);
              await untilTyped(world, agent.agentId, 1);
              await world.status(agent.agentId, 'working');
              await untilTyped(world, agent.agentId, 3);

              expect(typed(world, agent.agentId), [
                (resumeNote, null),
                ('One', sender.agentId),
                ('Two', sender.agentId),
              ]);
            },
          );
        },
      );

      group(
        'Given Second with room, and a Claude chat on Main whose week ran out,',
        () {
          late LimitWorld world;
          late _Agent agent;
          late _Agent sender;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: windows(fiveHoursUsed: 30),
              others: {'Second': windows(fiveHoursUsed: 30)},
            );
            sender = await world.chatOn('Second', 'sender');
            agent = await world.chatOn('Main', 'moves');
            await world.limitOf(
              agent,
              id: 'limit',
              at: at,
              resetsAt: weekBack,
              rateLimitType: 'seven_day',
            );
          });

          test(
            'when "One" is sent as it moves, and it works on its resume there, '
            'then "One" goes in after the resume, there alone.',
            () async {
              await world.chats.chats.agents.sendToChat(
                agent.chatId,
                'One',
                caller: sender.agentId,
              );
              await world.movedBy(agent.chatId, launches: 2);
              final moved = world.chats.latestTerminalOf(agent.chatId);
              await untilTyped(world.chats, moved, 1);
              await world.chats.status(moved, 'working');
              await untilTyped(world.chats, moved, 2);

              expect(
                (
                  typed(world.chats, agent.agentId).length,
                  typed(world.chats, moved).join(', '),
                ),
                (
                  0,
                  [(resumeNote, null), ('One', sender.agentId)].join(', '),
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

typedef _Agent = ({String agentId, int chatId, String path});
