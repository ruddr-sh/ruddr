import 'dart:async';

import 'package:ruddr_server/src/machine/late_start.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart' show FakeHcError;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/boots.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// Auto resume over a sleep of the computer's (S866; agents.md, Auto resume):
/// time asleep isn't time spent trying. An agent whose connection went before
/// the lid closed is tried as it opens, its waits begun again, and is given up
/// only once its hours awake are over, on Linux, whose timers stand still
/// asleep, and on a Mac, whose timers run out in it.
void main() {
  // The evening the connection goes, and the morning after.
  DateTime evening(int hour, int minute) =>
      DateTime.utc(2026, 11, 20, hour, minute);
  DateTime morning(int hour, int minute) =>
      DateTime.utc(2026, 11, 21, hour, minute);

  /// Claude's line for a turn that a lost connection ended [at], by its [id]
  /// (mechanics only).
  String lost(String id, DateTime at) => claudeApiError(
    id,
    'API Error: Connection refused',
    at,
    error: 'server_error',
    apiError: 'connection_failed',
  );

  /// A Claude agent in [world] whose turn ended on a lost connection [at], on
  /// [session] (mechanics only).
  Future<_Agent> lostIn(
    ResumeWorld world,
    String session,
    DateTime at,
  ) async {
    final agent = await world.idleAgent(session);
    await world.writes(agent.path, [lost('e0', at)]);
    await world.status(agent.agentId, 'error');
    await until(
      () => world.interruptionOf(agent.chatId) != null,
      what: 'its interruption',
    );
    return agent;
  }

  /// Has each of [agent]'s tries that comes by [to] go in and fail at once,
  /// and the clock come to [to] (mechanics only).
  Future<void> triesFail(
    ResumeWorld world,
    _Agent agent, {
    required DateTime to,
  }) async {
    while (true) {
      final stop = world.interruptionOf(agent.chatId)!;
      final next = stop.nextTryAt;
      if (next == null || next.isAfter(to)) break;
      final attempt = (stop.attempt ?? 0) + 1;
      world.clock.moveTo(next);
      await until(
        () =>
            world.interruptionOf(agent.chatId)?.attempt == attempt &&
            world.typedInto(agent.agentId).length == attempt,
        what: 'try $attempt typed',
      );
      final at = world.clock.now();
      await world.writes(agent.path, [
        claudePrompt('n$attempt', resumeNote, at),
        lost('e$attempt', at),
      ]);
      await until(
        () => world.interruptionOf(agent.chatId)?.lastAt == at,
        what: 'try $attempt failed',
      );
    }
    world.clock.moveTo(to);
  }

  /// The record of [boots] as a server that starts now reads it (mechanics
  /// only).
  Future<LateStart> readNow(Boots boots) async {
    final start = boots.start();
    await start.begin();
    return start;
  }

  /// Waits until [agent] is in a new terminal in [world], or given up;
  /// returns whether it's in one (mechanics only).
  Future<bool> comesBack(ResumeWorld world, _Agent agent) async {
    bool isBack() =>
        world.chats.agents.recordOf(agent.chatId)?.liveTerminal != null;
    await until(
      () =>
          isBack() ||
          world.interruptionOf(agent.chatId)?.waitsForYouSince != null,
      what: 'its try at the start, or its giving up',
    );
    return isBack();
  }

  withServerpod(
    'Auto resume over a sleep',
    (builder, _) {
      group(
        'Given a Claude agent on Linux whose turn ended on a lost connection at 23:50, each of its four tries by 00:10 failing, the next due at 00:23,',
        () {
          late SleepingClock clock;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            clock = SleepingClock.linux(evening(23, 50));
            world = await ResumeWorld.start(builder, clock: clock);
            agent = await lostIn(world, 's866-linux', evening(23, 50));
            await triesFail(world, agent, to: morning(0, 10));
          });

          group(
            'when the computer sleeps from 00:10 to 08:02,',
            () {
              setUpAll(() async {
                await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
                await clock.runsFor(const Duration(minutes: 1));
                await until(
                  () => world.typedInto(agent.agentId).length == 5,
                  what: 'its fifth try',
                );
              });

              test(
                'then it is tried again at once, not given up, though six hours went by on the wall (S866).',
                () {
                  final told = world.interruptionOf(agent.chatId);

                  expect(
                    [told?.attempt, told?.waitsForYouSince],
                    [5, null],
                  );
                },
              );

              test(
                'then its row tells how long it slept, 7 hours and 52 minutes (S866).',
                () {
                  expect(
                    world.interruptionOf(agent.chatId)?.asleepMs,
                    const Duration(hours: 7, minutes: 52).inMilliseconds,
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent on Linux whose turn ended on a lost connection at 23:50, each of its four tries by 00:10 failing, and the computer asleep from 00:10 to 08:02,',
        () {
          late SleepingClock clock;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            clock = SleepingClock.linux(evening(23, 50));
            world = await ResumeWorld.start(builder, clock: clock);
            agent = await lostIn(world, 's866-waits', evening(23, 50));
            await triesFail(world, agent, to: morning(0, 10));
            await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
            await clock.runsFor(const Duration(minutes: 1));
          });

          test(
            'when its try at 08:03 fails too, the network not back yet, '
            'then the next comes a minute later, at 08:04, as after a first try (S866).',
            () async {
              await until(
                () => world.typedInto(agent.agentId).length == 5,
                what: 'its try at 08:03',
              );
              final at = clock.now();
              await world.writes(agent.path, [
                claudePrompt('n5', resumeNote, at),
                lost('e5', at),
              ]);
              await until(
                () => world.interruptionOf(agent.chatId)?.lastAt == at,
                what: 'its try failed',
              );

              expect(
                world.interruptionOf(agent.chatId)?.nextTryAt,
                morning(8, 4),
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent on a Mac whose turn ended on a lost connection at 23:50, each of its four tries by 00:10 failing, the next due at 00:23,',
        () {
          late SleepingClock clock;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            clock = SleepingClock.mac(evening(23, 50));
            world = await ResumeWorld.start(builder, clock: clock);
            agent = await lostIn(world, 's866-mac', evening(23, 50));
            await triesFail(world, agent, to: morning(0, 10));
          });

          test(
            'when the computer sleeps from 00:10 to 08:02, its timers running out meanwhile, '
            'then as it wakes the agent is tried again, not given up (S866).',
            () async {
              await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
              await until(
                () => world.typedInto(agent.agentId).length == 5,
                what: 'its fifth try',
              );

              expect(
                world.interruptionOf(agent.chatId)?.waitsForYouSince,
                isNull,
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent on Linux whose turn ended on a lost connection at 23:50, given up after 30 minutes, each of its tries failing,',
        () {
          late SleepingClock clock;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            clock = SleepingClock.linux(evening(23, 50));
            world = await ResumeWorld.start(
              builder,
              clock: clock,
              giveUpAfter: const Duration(minutes: 30),
            );
            agent = await lostIn(world, 's866-over', evening(23, 50));
            await triesFail(world, agent, to: morning(0, 10));
          });

          test(
            'when the computer sleeps from 00:10 to 08:02, and runs on, '
            'then it waits for you from 08:12, its 30 minutes awake over (S866).',
            () async {
              await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
              await clock.runsFor(const Duration(minutes: 1));
              await until(
                () => world.typedInto(agent.agentId).length == 5,
                what: 'its try as it woke',
              );
              final at = clock.now();
              await world.writes(agent.path, [
                claudePrompt('n5', resumeNote, at),
                lost('e5', at),
              ]);
              await until(
                () => world.interruptionOf(agent.chatId)?.lastAt == at,
                what: 'that try failed',
              );
              await triesFail(world, agent, to: morning(8, 12));
              await until(
                () =>
                    world.interruptionOf(agent.chatId)?.waitsForYouSince !=
                    null,
                what: 'its giving up',
              );

              expect(
                world.interruptionOf(agent.chatId)?.waitsForYouSince,
                morning(8, 12),
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent on Linux whose turn ended at 23:50 on its usage limit, which Claude says resets at 03:00,',
        () {
          late SleepingClock clock;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            clock = SleepingClock.linux(evening(23, 50));
            world = await ResumeWorld.start(builder, clock: clock);
            agent = await world.idleAgent('s866-limit');
            await world.writes(agent.path, [
              claudeApiError(
                'e0',
                'You\'ve hit your limit · resets 3am',
                evening(23, 50),
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: morning(3, 0),
              ),
            ]);
            await world.status(agent.agentId, 'error');
            await until(
              () => world.interruptionOf(agent.chatId)?.resetsAt != null,
              what: 'its limit told',
            );
          });

          test(
            'when the computer sleeps from 00:10 to 08:02, and runs a minute, '
            'then "Continue where you stopped." goes into its agent, once (S866).',
            () async {
              await clock.runsFor(const Duration(minutes: 20));
              await clock.sleepsFor(const Duration(hours: 7, minutes: 52));
              await clock.runsFor(const Duration(minutes: 1));
              await until(
                () => world.typedInto(agent.agentId).isNotEmpty,
                what: 'its try after the reset',
              );

              expect(world.typedInto(agent.agentId), [resumeNote]);
            },
          );
        },
      );

      group(
        'Given a Claude agent whose turn ended on a lost connection at 23:50, each of its four tries by 00:10 failing, the next due at 00:23, and its server stopped with the computer at 00:10,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(evening(23, 50)),
            );
            agent = await lostIn(world, 's866-off', evening(23, 50));
            await triesFail(world, agent, to: morning(0, 10));
            await world.close();
          });

          test(
            'when the server starts at 08:00, '
            'then the agent is tried again, not given up (S866).',
            () async {
              final after = await ResumeWorld.start(
                builder,
                clock: FakeClock(morning(8, 0)),
                core: world.chats.core,
                terminals: world.chats.terminals,
              );
              await until(
                () => after.typedInto(agent.agentId).length == 5,
                what: 'its try at the start',
              );

              expect(
                after.interruptionOf(agent.chatId)?.waitsForYouSince,
                isNull,
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent given up after 30 minutes, whose turn ended on a lost connection at 23:50, each of its four tries by 00:10 failing, the next due at 00:23, past those 30 minutes, and its server stopped with the computer at 00:10,',
        () {
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(evening(23, 50)),
              giveUpAfter: const Duration(minutes: 30),
            );
            agent = await lostIn(world, 's866-off-late', evening(23, 50));
            await triesFail(world, agent, to: morning(0, 10));
            await world.close();
          });

          test(
            'when the server starts at 08:00, and its first try fails, '
            'then the next comes a minute later, at 08:01, not given up (S866).',
            () async {
              final after = await ResumeWorld.start(
                builder,
                clock: FakeClock(morning(8, 0)),
                giveUpAfter: const Duration(minutes: 30),
                core: world.chats.core,
                terminals: world.chats.terminals,
              );
              await until(
                () => after.typedInto(agent.agentId).length == 5,
                what: 'its try at the start',
              );
              await after.writes(agent.path, [
                claudePrompt('n5', resumeNote, morning(8, 0)),
                lost('e5', morning(8, 0)),
              ]);
              await until(
                () =>
                    after.interruptionOf(agent.chatId)?.lastAt == morning(8, 0),
                what: 'that try failed',
              );

              expect(
                after.interruptionOf(agent.chatId)?.nextTryAt,
                morning(8, 1),
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent given up after 30 minutes, whose turn ended on a lost connection at 23:50, and whose fourth try was under way as its computer went off at 00:09,',
        () {
          late FakeClock clock;
          late Boots boots;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            clock = FakeClock(evening(23, 50));
            boots = await Boots.on(clock);
            world = await ResumeWorld.start(
              builder,
              clock: clock,
              giveUpAfter: const Duration(minutes: 30),
              restart: await readNow(boots),
            );
            agent = await lostIn(world, 's866-off-trying', evening(23, 50));
            await triesFail(world, agent, to: morning(0, 7));
            clock.moveTo(morning(0, 8));
            await until(
              () => world.typedInto(agent.agentId).length == 4,
              what: 'its fourth try',
            );
            clock.moveTo(morning(0, 9));
            await world.close();
            world.chats.terminals.restartedPc();
          });

          test(
            'when the computer boots at 07:58, and its server starts at 08:00, '
            'then the agent comes back in a new terminal, not given up (S866).',
            () async {
              boots.restarted(at: morning(7, 58));
              clock.moveTo(morning(8, 0));
              final after = await ResumeWorld.start(
                builder,
                clock: clock,
                giveUpAfter: const Duration(minutes: 30),
                core: world.chats.core,
                terminals: world.chats.terminals,
                restart: await readNow(boots),
              );

              expect(await comesBack(after, agent), isTrue);
            },
          );
        },
      );

      group(
        'Given a Claude agent given up after 30 minutes, whose turn ended on a lost connection at 23:50, each of its four tries by 00:10 failing, the next due at 00:23, and its computer off since 00:10,',
        () {
          late FakeClock clock;
          late Boots boots;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            clock = FakeClock(evening(23, 50));
            boots = await Boots.on(clock);
            world = await ResumeWorld.start(
              builder,
              clock: clock,
              giveUpAfter: const Duration(minutes: 30),
              restart: await readNow(boots),
            );
            agent = await lostIn(world, 's866-off-just-due', evening(23, 50));
            await triesFail(world, agent, to: morning(0, 10));
            await world.close();
            world.chats.terminals.restartedPc();
          });

          test(
            'when the computer boots at 00:23:10, and its server starts at 00:23:30, half a minute past that try, '
            'then the agent comes back in a new terminal, not given up (S866).',
            () async {
              boots.restarted(
                at: morning(0, 23).add(const Duration(seconds: 10)),
              );
              clock.moveTo(morning(0, 23).add(const Duration(seconds: 30)));
              final after = await ResumeWorld.start(
                builder,
                clock: clock,
                giveUpAfter: const Duration(minutes: 30),
                core: world.chats.core,
                terminals: world.chats.terminals,
                restart: await readNow(boots),
              );

              expect(await comesBack(after, agent), isTrue);
            },
          );
        },
      );

      group(
        'Given a Claude agent given up after 30 minutes, whose turn ended on a lost connection at 23:50, each of its four tries by 00:10 failing, the next due at 00:23, and its server alone stopped at 00:19,',
        () {
          late FakeClock clock;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            clock = FakeClock(evening(23, 50));
            world = await ResumeWorld.start(
              builder,
              clock: clock,
              giveUpAfter: const Duration(minutes: 30),
            );
            agent = await lostIn(world, 's866-server-alone', evening(23, 50));
            await triesFail(world, agent, to: morning(0, 19));
            await world.close();
          });

          test(
            'when the server starts at 00:21, its 30 minutes over and its try still to come, and the clock comes to 00:23, '
            'then it\'s tried once more before it\'s given up (S866).',
            () async {
              clock.moveTo(morning(0, 21));
              final after = await ResumeWorld.start(
                builder,
                clock: clock,
                giveUpAfter: const Duration(minutes: 30),
                core: world.chats.core,
                terminals: world.chats.terminals,
              );
              clock.moveTo(morning(0, 23));
              await until(
                () =>
                    after.typedInto(agent.agentId).length == 5 ||
                    after.interruptionOf(agent.chatId)?.waitsForYouSince !=
                        null,
                what: 'its fifth try, or its giving up',
              );

              expect(after.typedInto(agent.agentId), hasLength(5));
            },
          );
        },
      );

      group(
        'Given a Claude agent on Linux given up after 30 minutes, whose turn ended on a lost connection at 23:50, each of its four tries by 00:10 failing, awake until 00:19:30,',
        () {
          late SleepingClock clock;
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            clock = SleepingClock.linux(evening(23, 50));
            world = await ResumeWorld.start(
              builder,
              clock: clock,
              giveUpAfter: const Duration(minutes: 30),
            );
            agent = await lostIn(world, 's866-half-minute', evening(23, 50));
            await triesFail(world, agent, to: morning(0, 10));
            await clock.runsFor(const Duration(minutes: 9, seconds: 30));
          });

          test(
            'when the computer sleeps until 08:02, half a minute of its 30 left, and runs a minute, '
            'then it\'s tried once more before it\'s given up (S866).',
            () async {
              await clock.sleepsFor(
                const Duration(hours: 7, minutes: 42, seconds: 30),
              );
              await clock.runsFor(const Duration(minutes: 1));
              await until(
                () =>
                    world.typedInto(agent.agentId).length == 5 ||
                    world.interruptionOf(agent.chatId)?.waitsForYouSince !=
                        null,
                what: 'its fifth try, or its giving up',
              );

              expect(world.typedInto(agent.agentId), hasLength(5));
            },
          );
        },
      );

      group(
        'Given a Claude agent on Linux whose turn ended on a lost connection at 23:50, its resume typed at 23:51, and hc not answering it yet as the computer sleeps from then to 08:02,',
        () {
          late SleepingClock clock;
          late ResumeWorld world;
          late _Agent agent;
          late Completer<void> answer;

          setUpAll(() async {
            clock = SleepingClock.linux(evening(23, 50));
            world = await ResumeWorld.start(builder, clock: clock);
            agent = await lostIn(world, 's866-refused', evening(23, 50));
            answer = Completer<void>();
            world.chats.terminals.answeringSend = (_, text) =>
                text == resumeNote ? answer.future : null;
            await clock.runsFor(const Duration(minutes: 1));
            await until(
              () => world.typedInto(agent.agentId).isNotEmpty,
              what: 'its first try typed',
            );
            await clock.sleepsFor(const Duration(hours: 8, minutes: 11));
            await clock.runsFor(const Duration(minutes: 1));
            await until(
              () => world.interruptionOf(agent.chatId)?.asleepMs != null,
              what: 'its sleep left out',
            );
          });

          test(
            'when hc refuses that resume then, and auto resume stops, after what it was doing, '
            'then its try counts for nothing and is due again, its 8 hours and 11 minutes asleep still left out (S866).',
            () async {
              answer.completeError(FakeHcError('blocked', 'input refused'));
              await world.resume.close();
              final told = world.interruptionOf(agent.chatId);

              expect(
                [told?.attempt, told?.nextTryAt, told?.asleepMs],
                [
                  0,
                  evening(23, 51),
                  const Duration(hours: 8, minutes: 11).inMilliseconds,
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
