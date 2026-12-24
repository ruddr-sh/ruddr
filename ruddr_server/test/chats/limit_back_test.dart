import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/status_lines.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/fake_accounts.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import 'support/fake_clock.dart';
import 'support/limit_screens.dart';
import 'support/limit_world.dart';
import 'support/pick_fixtures.dart' show listing;
import 'support/resume_world.dart';

/// A usage limit's wait ends once the window that ran out reads back,
/// whatever brought it back (S539, round 6's rule; agents.md, Auto
/// resume), on the one reading that can't be stale: Ruddr's own read of
/// its account after the limit, each window that holds it out below
/// 100%, at once, whatever session file the machine keeps its windows
/// from. It sends each chat it holds on at once, in the order a start
/// takes them up, the earliest try first, a minute apart; the limit's
/// forecast, the reset it named or the fallback's time, is when Ruddr
/// tries if no such read comes first, with no minute past the hold a
/// limit of no reset known is given (S640). A share a chat's status line
/// or a session file carries never ends a wait, however new its line:
/// given again, as Codex sends its last figures again, drawn by another
/// chat's terminal, changed back to room, or a new week; nor does it hold
/// one once Ruddr's own read after the limit has room (S640). A reading
/// that still shows the window out leaves the wait. Codex reads its
/// windows from its account, Claude's Main from its own, another
/// subscription from its read with no message; a held chat's agent is
/// read on the machine's timer though none of its processes runs. Every
/// agent's limit goes by the one path, Main's alone for Codex with no
/// other login (S640). A chat started fresh under the limit waits on it as
/// before, and runs at once once its window has read room again (S539,
/// the coordinator's case of 2026-12-20: two members started fresh after
/// Codex's account read room stayed interrupted till nudged).
void main() {
  withServerpod('A limit\'s window read back', (builder, _) {
    final weekBack = DateTime.utc(2026, 12, 10, 4, 50);
    final newWeekBack = DateTime.utc(2026, 12, 15, 9);

    /// Codex's account holding its week [used]% used until [resetsAt].
    Map<String, Object?> codexWeek({
      required int used,
      required DateTime resetsAt,
    }) => {
      'primary': codexWindow(used: used, minutes: 10080, resetsAt: resetsAt),
    };

    /// The machine reading Codex's account from [accounts] on [clock],
    /// every [accountsEvery] while one of its chats runs or its limit
    /// holds one.
    Future<MachineWorld> machineOn(
      FakeAccounts accounts,
      FakeClock clock, {
      Duration accountsEvery = const Duration(hours: 1),
    }) => MachineWorld.start(
      accounts: ProviderAccounts(
        reads: {AgentKind.codex: accounts.codex},
        now: clock.now,
      ),
      accountsEvery: accountsEvery,
      now: clock.now,
    );

    /// The chats on [clock] following [machine]'s room, a Codex limit's
    /// reset read from its windows, as the server reads it (S640).
    Future<ResumeWorld> chatsOn(MachineWorld machine, FakeClock clock) =>
        ResumeWorld.start(builder, clock: clock, rooms: machine.machine);

    /// [agent]'s turn in [world] ending at [at] on [info], Codex's
    /// `codex_error_info`, held as its interruption.
    Future<void> codexStops(
      ResumeWorld world,
      ({String agentId, int chatId, String path}) agent, {
      required DateTime at,
      required String info,
    }) async {
      await world.writes(agent.path, [codexFailedEnd(at, info)]);
      await until(
        () => world.interruptionOf(agent.chatId)?.lastAt == at,
        what: 'its stop held',
      );
    }

    /// [held]'s chat in [world] started fresh, its fresh agent reporting
    /// idle: returns that agent's id.
    Future<String> startedFresh(
      ResumeWorld world,
      ({String agentId, int chatId, String path}) held,
    ) async {
      final fresh = await world.chats.agents.startFresh(held.chatId);
      await world.status(fresh.id, 'idle');
      return fresh.id;
    }

    /// An idle Codex chat of [session] in [world].
    Future<({String agentId, int chatId, String path})> codexChat(
      ResumeWorld world,
      String session,
    ) => world.idleAgent(session, kind: AgentKind.codex);

    /// [lead]'s idle Codex member named [name] in [world], of [session].
    Future<({String agentId, int chatId, String path})> codexMember(
      ResumeWorld world,
      ({String agentId, int chatId, String path}) lead, {
      required String name,
      required String session,
    }) async {
      final folder = await Directory.systemTemp.createTemp('work.');
      addTearDown(() => folder.delete(recursive: true));
      final view = await world.chats.agents.launchMember(
        LaunchRequest(kind: AgentKind.codex, cwd: folder.path),
        coordinatorChatId: lead.chatId,
        name: name,
        parent: lead.agentId,
      );
      await until(
        () => world.chats.agents.agents.containsKey(view.id),
        what: 'its agent',
      );
      final path = await world.chats.recordFor(
        view,
        const [],
        session: session,
      );
      await world.status(view.id, 'idle');
      return (agentId: view.id, chatId: view.chatId, path: path);
    }

    group(
      'Given a Codex chat its usage limit stopped at 00:38 on Dec 8, its next try at 04:51 on Dec 10, a minute past the week\'s reset, and Codex\'s account reading its week used up until then,',
      () {
        late FakeAccounts accounts;
        late MachineWorld machine;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 100, resetsAt: weekBack),
            resetsLeft: 0,
          );
          machine = await machineOn(accounts, clock);
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          held = await codexChat(world, 's539-codex');
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 0, 38),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 10, 4, 51),
            what: 'its wait for the week\'s reset',
          );
        });

        group(
          'when Providers opens at 09:00 and Codex\'s account reads its week 0% used, a new week to Dec 15,',
          () {
            setUpAll(() async {
              await accounts.codexHolds(
                rateLimits: codexWeek(used: 0, resetsAt: newWeekBack),
                resetsLeft: 0,
              );
              await machine.machine.readProviders();
              await until(
                () => world.typedInto(held.agentId).isNotEmpty,
                what: 'its resume',
              );
            });

            test(
              'then the chat gets "Continue where you stopped." at 09:00, before the reset its limit named.',
              () {
                expect(world.typedInto(held.agentId), [resumeNote]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat its usage limit stopped at 00:38 on Dec 8, its next try at 04:51 on Dec 10, a minute past the week\'s reset, a Codex chat whose connection Codex lost at 09:00, its next try at 09:01, and Codex\'s account reading its week used up until Dec 10 at 04:50,',
      () {
        late FakeAccounts accounts;
        late MachineWorld machine;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;
        late ({String agentId, int chatId, String path}) lost;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 100, resetsAt: weekBack),
            resetsLeft: 0,
          );
          machine = await machineOn(accounts, clock);
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          held = await codexChat(world, 's539-still-out');
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 0, 38),
            info: 'usage_limit_exceeded',
          );
          lost = await codexChat(world, 's539-still-lost');
          await codexStops(
            world,
            lost,
            at: DateTime.utc(2026, 12, 8, 9),
            info: 'http_connection_failed',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 10, 4, 51) &&
                world.interruptionOf(lost.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 8, 9, 1),
            what: 'their next tries',
          );
        });

        group(
          'when Providers opens at 09:00 and Codex\'s account still reads its week used up until Dec 10 at 04:50, and the clock comes to 09:01, the lost one tried then,',
          () {
            setUpAll(() async {
              await accounts.codexHolds(
                rateLimits: codexWeek(used: 100, resetsAt: weekBack),
                resetsLeft: 0,
              );
              await machine.machine.readProviders();
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 1));
              await until(
                () => world.typedInto(lost.agentId).isNotEmpty,
                what: 'the lost one\'s try',
              );
            });

            test(
              'then nothing is typed into the chat its limit holds.',
              () {
                expect(world.typedInto(held.agentId), isEmpty);
              },
            );

            test('then its next try still reads 04:51 on Dec 10.', () {
              expect(
                world.interruptionOf(held.chatId)?.nextTryAt,
                DateTime.utc(2026, 12, 10, 4, 51),
              );
            });
          },
        );
      },
    );

    group(
      'Given a Codex chat its usage limit stopped at 09:00 on Dec 8, and none of Codex\'s windows read yet, so no reset is known, its next try at 09:15, as capacity\'s last wait is (S640),',
      () {
        late MachineWorld machine;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9, 2));
          machine = await MachineWorld.start(now: clock.now);
          world = await chatsOn(machine, clock);
          held = await codexChat(world, 's539-cached-codex');
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 9),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 8, 9, 15),
            what: 'its wait for the hold\'s end',
          );
        });

        group(
          'when a Codex session\'s file the machine reads gives its week 95% used at 08:59, before the limit, and auto resume stops after what it does then,',
          () {
            setUpAll(() async {
              await machine.rollout(
                '2026/12/08',
                'rollout-2026-12-08T08-00-00-s539.jsonl',
                [
                  tokenCount(
                    DateTime.utc(2026, 12, 8, 8, 59),
                    used: 95,
                    resetsAt: weekBack,
                  ),
                ],
                modified: DateTime.utc(2026, 12, 8, 8, 59),
              );
              await until(
                () =>
                    machine.machine.machine.remaining?.any(
                      (window) =>
                          window.vendor == AgentKind.codex &&
                          window.usedPercent == 95,
                    ) ??
                    false,
                what: 'Codex\'s week read at 95%',
              );
              await world.resume.close();
            });

            test(
              'then its next try still reads 09:15: a session file\'s share never ends a wait (S539 answer 1 B).',
              () {
                expect(
                  world.interruptionOf(held.chatId)?.nextTryAt,
                  DateTime.utc(2026, 12, 8, 9, 15),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Codex\'s rollout giving its week 95% used at 08:59, and a Codex chat its usage limit stopped at 09:00 on Dec 8, no reset known then, its next try at 09:15 (S640),',
      () {
        const day = '2026/12/08';
        const file = 'rollout-2026-12-08T08-00-00-atlas.jsonl';
        late FakeClock clock;
        late MachineWorld machine;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        setUp(() async {
          final firstAt = DateTime.utc(2026, 12, 8, 8, 59);
          clock = FakeClock(firstAt);
          machine = await MachineWorld.start(now: clock.now);
          await machine.rollout(day, file, [
            tokenCount(firstAt, used: 95, resetsAt: weekBack),
          ], modified: firstAt);
          await until(
            () => machine.machine.machine.remaining!.any(
              (window) =>
                  window.vendor == AgentKind.codex && window.readAt == firstAt,
            ),
            what: 'the 08:59 reading',
          );
          world = await chatsOn(machine, clock);
          held = await codexChat(world, 's539-repeated-count');
          clock.moveTo(DateTime.utc(2026, 12, 8, 9));
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 9),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 8, 9, 15),
            what: 'its wait for the hold\'s end',
          );
        });

        test(
          'when another token count of the rollout repeats the 95% and its reset at 09:01, as Codex sends its last figures again with a count of a turn\'s tokens, and auto resume stops after what it does then, '
          'then its next try still reads 09:15, and nothing is typed into it: a session file\'s share never ends a wait (S539 answer 1 B).',
          () async {
            final repeatedAt = DateTime.utc(2026, 12, 8, 9, 1);
            clock.moveTo(repeatedAt);
            final count = tokenCount(repeatedAt, used: 95, resetsAt: weekBack);
            (count['payload']! as Map<String, Object?>)['info'] = {
              'total_token_usage': {'total_tokens': 125},
            };
            await machine.rolloutGoesOn(
              day,
              file,
              '${jsonEncode(count)}\n',
              modified: repeatedAt,
            );
            await machine.machine.readProviders();
            await world.resume.close();

            expect(
              [
                world.interruptionOf(held.chatId)?.nextTryAt,
                world.typedInto(held.agentId),
              ],
              [DateTime.utc(2026, 12, 8, 9, 15), <String>[]],
            );
          },
        );

        test(
          'when a token count of the rollout at 09:01 gives its week 0% used, a new week to Dec 15, and auto resume stops after what it does then, '
          'then its next try still reads 09:15, and nothing is typed into it: a session file\'s share never ends a wait, a new week\'s included (S539 round 6).',
          () async {
            final countAt = DateTime.utc(2026, 12, 8, 9, 1);
            clock.moveTo(countAt);
            await machine.rolloutGoesOn(
              day,
              file,
              '${jsonEncode(tokenCount(countAt, used: 0, resetsAt: newWeekBack))}\n',
              modified: countAt,
            );
            await machine.machine.readProviders();
            await until(
              () => machine.machine.machine.remaining!.any(
                (window) =>
                    window.vendor == AgentKind.codex &&
                    window.resetsAt == newWeekBack,
              ),
              what: 'the new week read',
            );
            await world.resume.close();

            expect(
              [
                world.interruptionOf(held.chatId)?.nextTryAt,
                world.typedInto(held.agentId),
              ],
              [DateTime.utc(2026, 12, 8, 9, 15), <String>[]],
            );
          },
        );

        test(
          'when another session\'s rollout, first read at 09:01, gives its week 100% used at 09:01 and 95% at 09:01:01, its reset the same, as a change of plan gives back room, and auto resume stops after what it does then, '
          'then its next try still reads 09:15, and nothing is typed into it: a session file\'s share never ends a wait (S539 answer 1 B).',
          () async {
            final outAt = DateTime.utc(2026, 12, 8, 9, 1);
            final backAt = DateTime.utc(2026, 12, 8, 9, 1, 1);
            clock.moveTo(backAt);
            await machine.rollout(
              day,
              'rollout-2026-12-08T09-00-00-harbor.jsonl',
              [
                tokenCount(outAt, used: 100, resetsAt: weekBack),
                tokenCount(backAt, used: 95, resetsAt: weekBack),
              ],
              modified: backAt,
            );
            await machine.machine.readProviders();
            await until(
              () => machine.machine.machine.remaining!.any(
                (window) =>
                    window.vendor == AgentKind.codex && window.readAt == backAt,
              ),
              what: 'the 09:01:01 reading',
            );
            await world.resume.close();

            expect(
              [
                world.interruptionOf(held.chatId)?.nextTryAt,
                world.typedInto(held.agentId),
              ],
              [DateTime.utc(2026, 12, 8, 9, 15), <String>[]],
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat its usage limit stopped at 00:38 on Dec 8, its next try at 04:51 on Dec 10, and Codex\'s account reading its week used up until 04:50 on Dec 10,',
      () {
        late FakeAccounts accounts;
        late MachineWorld machine;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 100, resetsAt: weekBack),
            resetsLeft: 0,
          );
          machine = await machineOn(accounts, clock);
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          held = await codexChat(world, 's539-account-95');
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 0, 38),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 10, 4, 51),
            what: 'its wait for the week\'s reset',
          );
        });

        group(
          'when Providers opens at 09:00 and Codex\'s account reads its week 95% used, its reset the same,',
          () {
            setUpAll(() async {
              await accounts.codexHolds(
                rateLimits: codexWeek(used: 95, resetsAt: weekBack),
                resetsLeft: 0,
              );
              await machine.machine.readProviders();
              await until(
                () => world.typedInto(held.agentId).isNotEmpty,
                what: 'its resume',
              );
            });

            test(
              'then the chat gets "Continue where you stopped.": Ruddr\'s own read of the account after its limit shows room (S539 answer 1 B).',
              () {
                expect(world.typedInto(held.agentId), [resumeNote]);
              },
            );
          },
        );
      },
    );

    group(
      'Given Codex\'s account read at 08:55 with its week 95% used, and a Codex chat its usage limit stopped at 09:00 on Dec 8, no reset known then, its next try at 09:15 (S640),',
      () {
        const day = '2026/12/08';
        late FakeClock clock;
        late MachineWorld machine;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        setUpAll(() async {
          clock = FakeClock(DateTime.utc(2026, 12, 8, 8, 55));
          final accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 95, resetsAt: weekBack),
            resetsLeft: 0,
          );
          machine = await machineOn(accounts, clock);
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          held = await codexChat(world, 's539-read-before');
          clock.moveTo(DateTime.utc(2026, 12, 8, 9));
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 9),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 8, 9, 15),
            what: 'its wait for the hold\'s end',
          );
        });

        test(
          'when a Codex session\'s file the machine reads gives its week used up at 09:01, its reset the same, and auto resume stops after what it does then, '
          'then nothing is typed into it, and its next try reads 04:51 on Dec 10, a minute past the reset that file reads: an account read before its limit never ends its wait (S539 answer 1 B).',
          () async {
            final countAt = DateTime.utc(2026, 12, 8, 9, 1);
            clock.moveTo(countAt);
            await machine.rollout(
              day,
              'rollout-2026-12-08T09-00-00-tide.jsonl',
              [tokenCount(countAt, used: 100, resetsAt: weekBack)],
              modified: countAt,
            );
            await until(
              () => machine.machine.machine.remaining!.any(
                (window) =>
                    window.vendor == AgentKind.codex &&
                    window.readAt == countAt,
              ),
              what: 'the 09:01 reading',
            );
            await world.resume.close();

            expect(
              [
                world.interruptionOf(held.chatId)?.nextTryAt,
                world.typedInto(held.agentId),
              ],
              [DateTime.utc(2026, 12, 10, 4, 51), <String>[]],
            );
          },
        );
      },
    );

    group(
      'Given Codex\'s account reading its week used up until 04:50 on Dec 10, a Codex chat its usage limit stopped at 09:00 on Dec 8, its next try at 04:51 on Dec 10, and a Codex session\'s file the machine reads giving its week still used up at 09:06,',
      () {
        late FakeClock clock;
        late FakeAccounts accounts;
        late MachineWorld machine;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        setUpAll(() async {
          clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 100, resetsAt: weekBack),
            resetsLeft: 0,
          );
          machine = await machineOn(accounts, clock);
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          held = await codexChat(world, 's539-read-under-way');
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 9),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 10, 4, 51),
            what: 'its wait for the week\'s reset',
          );
          clock.moveTo(DateTime.utc(2026, 12, 8, 9, 5));
          final lineAt = DateTime.utc(2026, 12, 8, 9, 6);
          await machine.rollout(
            '2026/12/08',
            'rollout-2026-12-08T09-00-00-tide.jsonl',
            [tokenCount(lineAt, used: 100, resetsAt: weekBack)],
            modified: lineAt,
          );
          await until(
            () => machine.machine.machine.remaining!.any(
              (window) =>
                  window.vendor == AgentKind.codex && window.readAt == lineAt,
            ),
            what: 'the 09:06 reading',
          );
        });

        test(
          'when Providers opens at 09:05, its read of Codex\'s account begun before that file\'s line, and the account reads its week 95% used, its reset the same, '
          'then the chat gets "Continue where you stopped." at once, the file\'s windows still the ones the machine shows: Ruddr\'s own read after its limit ends its wait (S539 round 6).',
          () async {
            await accounts.codexHolds(
              rateLimits: codexWeek(used: 95, resetsAt: weekBack),
              resetsLeft: 0,
            );
            await machine.machine.readProviders();
            await until(
              () => world.typedInto(held.agentId).isNotEmpty,
              what: 'its resume',
            );

            expect(world.typedInto(held.agentId), [resumeNote]);
          },
        );
      },
    );

    group(
      'Given Codex\'s rollout giving its week used up until 04:50 on Dec 10 and its five hours 20% used until 13:00 at 08:59, Codex\'s account reading the same, and a Codex chat its usage limit stopped at 09:00 on Dec 8, its next try at 04:51 on Dec 10, a minute past the week\'s reset,',
      () {
        const day = '2026/12/08';
        const file = 'rollout-2026-12-08T08-00-00-atlas.jsonl';
        final hoursBack = DateTime.utc(2026, 12, 8, 13);
        late FakeClock clock;
        late FakeAccounts accounts;
        late MachineWorld machine;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        /// A token count of the rollout at [at]: its week [weekUsed]% used
        /// until [weekResetsAt], its five hours [hoursUsed]% until 13:00.
        Map<String, Object?> twoWindows(
          DateTime at, {
          required double weekUsed,
          required DateTime weekResetsAt,
          required int hoursUsed,
        }) {
          final count = tokenCount(at, used: weekUsed, resetsAt: weekResetsAt);
          final payload = count['payload']! as Map<String, Object?>;
          (payload['rate_limits']! as Map<String, Object?>)['secondary'] = {
            'used_percent': hoursUsed,
            'window_minutes': 300,
            'resets_at': secondsOf(hoursBack),
          };
          return count;
        }

        /// Codex's account with its week [weekUsed]% used until
        /// [weekResetsAt], its five hours [hoursUsed]% until 13:00.
        Map<String, Object?> accountWindows({
          required int weekUsed,
          required DateTime weekResetsAt,
          required int hoursUsed,
        }) => {
          'primary': codexWindow(
            used: weekUsed,
            minutes: 10080,
            resetsAt: weekResetsAt,
          ),
          'secondary': codexWindow(
            used: hoursUsed,
            minutes: 300,
            resetsAt: hoursBack,
          ),
        };

        setUp(() async {
          final firstAt = DateTime.utc(2026, 12, 8, 8, 59);
          clock = FakeClock(firstAt);
          accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: accountWindows(
              weekUsed: 100,
              weekResetsAt: weekBack,
              hoursUsed: 20,
            ),
            resetsLeft: 0,
          );
          machine = await machineOn(accounts, clock);
          await machine.rollout(day, file, [
            twoWindows(
              firstAt,
              weekUsed: 100,
              weekResetsAt: weekBack,
              hoursUsed: 20,
            ),
          ], modified: firstAt);
          await until(
            () => machine.machine.machine.remaining!.any(
              (window) =>
                  window.vendor == AgentKind.codex && window.readAt == firstAt,
            ),
            what: 'the 08:59 reading',
          );
          world = await chatsOn(machine, clock);
          held = await codexChat(world, 's539-two-windows');
          clock.moveTo(DateTime.utc(2026, 12, 8, 9));
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 9),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 10, 4, 51),
            what: 'its wait for the week\'s reset',
          );
        });

        test(
          'when a token count of the rollout at 09:10 gives a new week to Dec 15, 0% used, its five hours the same, and auto resume stops after what it does then, '
          'then its next try still reads 04:51 on Dec 10, and nothing is typed into it: a session file\'s new week never ends a wait (S539 round 6).',
          () async {
            final countAt = DateTime.utc(2026, 12, 8, 9, 10);
            clock.moveTo(countAt);
            await machine.rolloutGoesOn(
              day,
              file,
              '${jsonEncode(twoWindows(countAt, weekUsed: 0, weekResetsAt: newWeekBack, hoursUsed: 20))}\n',
              modified: countAt,
            );
            await until(
              () => machine.machine.machine.remaining!.any(
                (window) =>
                    window.vendor == AgentKind.codex &&
                    window.resetsAt == newWeekBack,
              ),
              what: 'the new week read',
            );
            await world.resume.close();

            expect(
              [
                world.interruptionOf(held.chatId)?.nextTryAt,
                world.typedInto(held.agentId),
              ],
              [DateTime.utc(2026, 12, 10, 4, 51), <String>[]],
            );
          },
        );

        test(
          'when a token count of the rollout at 09:10 gives a new week to Dec 15, 0% used, its five hours the same, and at 09:15 Providers opens and Codex\'s account reads the same, '
          'then the chat gets "Continue where you stopped.": Ruddr\'s own read after its limit, each of its windows below 100% (S539 round 6).',
          () async {
            final countAt = DateTime.utc(2026, 12, 8, 9, 10);
            clock.moveTo(countAt);
            await machine.rolloutGoesOn(
              day,
              file,
              '${jsonEncode(twoWindows(countAt, weekUsed: 0, weekResetsAt: newWeekBack, hoursUsed: 20))}\n',
              modified: countAt,
            );
            await until(
              () => machine.machine.machine.remaining!.any(
                (window) =>
                    window.vendor == AgentKind.codex &&
                    window.resetsAt == newWeekBack,
              ),
              what: 'the new week read',
            );
            clock.moveTo(DateTime.utc(2026, 12, 8, 9, 15));
            await accounts.codexHolds(
              rateLimits: accountWindows(
                weekUsed: 0,
                weekResetsAt: newWeekBack,
                hoursUsed: 20,
              ),
              resetsLeft: 0,
            );
            await machine.machine.readProviders();
            await until(
              () => world.typedInto(held.agentId).isNotEmpty,
              what: 'its resume',
            );

            expect(world.typedInto(held.agentId), [resumeNote]);
          },
        );
      },
    );

    group(
      'Given a Codex chat its usage limit stopped at 00:38 on Dec 8, its next try at 04:51 on Dec 10, no process of Codex\'s among those the machine reads, and the machine reading Codex\'s account on its timer, its week used up until then,',
      () {
        late FakeAccounts accounts;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 100, resetsAt: weekBack),
            resetsLeft: 0,
          );
          final machine = await machineOn(
            accounts,
            clock,
            accountsEvery: const Duration(milliseconds: 100),
          );
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          // As `run` wires it: the agent its limit holds counts.
          machine.machine.holdsLimit = world.resume.holdsLimit;
          held = await codexChat(world, 's539-timer');
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 0, 38),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 10, 4, 51),
            what: 'its wait for the week\'s reset',
          );
        });

        group(
          'when Codex\'s account comes to read its week 0% used, a new week to Dec 15, and the timer\'s next read comes,',
          () {
            setUpAll(() async {
              await accounts.codexHolds(
                rateLimits: codexWeek(used: 0, resetsAt: newWeekBack),
                resetsLeft: 0,
              );
              await until(
                () => world.typedInto(held.agentId).isNotEmpty,
                what: 'its resume',
              );
            });

            test(
              'then the chat gets "Continue where you stopped.", the timer having read Codex for it.',
              () {
                expect(world.typedInto(held.agentId), [resumeNote]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex coordinator at rest, its Codex member "reviewer", and a second Codex coordinator made after that member, the second coordinator\'s usage limit stopping it at 00:38 on Dec 8, its next try at 04:51 on Dec 10, and the member\'s at 01:01, its next try at 04:52, Codex\'s account reading its week used up until 04:50,',
      () {
        late FakeAccounts accounts;
        late MachineWorld machine;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) member;
        late ({String agentId, int chatId, String path}) second;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 100, resetsAt: weekBack),
            resetsLeft: 0,
          );
          machine = await machineOn(accounts, clock);
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          final lead = await codexChat(world, 's539-lead');
          member = await codexMember(
            world,
            lead,
            name: 'reviewer',
            session: 's539-reviewer',
          );
          second = await codexChat(world, 's539-second');
          await codexStops(
            world,
            second,
            at: DateTime.utc(2026, 12, 8, 0, 38),
            info: 'usage_limit_exceeded',
          );
          await codexStops(
            world,
            member,
            at: DateTime.utc(2026, 12, 8, 1, 1),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(second.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 10, 4, 51) &&
                world.interruptionOf(member.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 10, 4, 52),
            what: 'their waits for the week\'s reset',
          );
        });

        group(
          'when Providers opens at 09:00 and Codex\'s account reads its week 0% used, a new week to Dec 15, and the clock comes to 09:01,',
          () {
            late List<List<String>> at0900;

            setUpAll(() async {
              await accounts.codexHolds(
                rateLimits: codexWeek(used: 0, resetsAt: newWeekBack),
                resetsLeft: 0,
              );
              await machine.machine.readProviders();
              await until(
                () => world.typedInto(second.agentId).isNotEmpty,
                what: 'the second coordinator\'s resume',
              );
              at0900 = [
                world.typedInto(second.agentId),
                world.typedInto(member.agentId),
              ];
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 1));
              await until(
                () => world.typedInto(member.agentId).isNotEmpty,
                what: 'the member\'s resume',
              );
            });

            test(
              'then at 09:00 the second coordinator, its try the earlier, gets "Continue where you stopped." alone, its member not yet (S539\'s answer 2: a start\'s order).',
              () {
                expect(at0900, [
                  [resumeNote],
                  <String>[],
                ]);
              },
            );

            test(
              'then at 09:01 the member gets "Continue where you stopped." too, a minute apart.',
              () {
                expect(world.typedInto(member.agentId), [resumeNote]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat its usage limit stopped at 00:38 on Dec 8, its next try at 04:51 on Dec 10, and Codex\'s account read at 09:00 with its week 0% used, a new week to Dec 15, its resume typed into the chat then,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          final accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 100, resetsAt: weekBack),
            resetsLeft: 0,
          );
          final machine = await machineOn(accounts, clock);
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          held = await codexChat(world, 's539-fresh-after-room');
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 0, 38),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 10, 4, 51),
            what: 'its wait for the week\'s reset',
          );
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 0, resetsAt: newWeekBack),
            resetsLeft: 0,
          );
          await machine.machine.readProviders();
          await until(
            () => world.typedInto(held.agentId).isNotEmpty,
            what: 'its resume',
          );
        });

        group(
          'when its coordinator starts it fresh at 09:05, its fresh agent reporting idle,',
          () {
            late String fresh;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 5));
              fresh = await startedFresh(world, held);
              await until(
                () => world.typedInto(fresh).isNotEmpty,
                what: 'its fresh agent\'s try',
              );
            });

            test(
              'then its fresh agent gets "Continue where you stopped." at once, never left interrupted.',
              () {
                expect(world.typedInto(fresh), [resumeNote]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat its usage limit stopped at 00:38 on Dec 8, its next try at 04:51 on Dec 10, and Codex\'s account reading its week used up until then,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          final accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 100, resetsAt: weekBack),
            resetsLeft: 0,
          );
          final machine = await machineOn(accounts, clock);
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          held = await codexChat(world, 's539-fresh-while-out');
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 0, 38),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 10, 4, 51),
            what: 'its wait for the week\'s reset',
          );
        });

        group(
          'when its coordinator starts it fresh at 09:05, its fresh agent reporting idle, and the coordinator\'s brief is typed for it,',
          () {
            late String fresh;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 5));
              fresh = await startedFresh(world, held);
              await world.resume.close();
              await world.chats.agents.typeFor(held.chatId, 'Review S539.');
            });

            test(
              'then nothing goes into its fresh agent, the brief included: the week still reads out.',
              () {
                expect(world.typedInto(fresh), isEmpty);
              },
            );

            test('then its next try still reads 04:51 on Dec 10.', () {
              expect(
                world.interruptionOf(held.chatId)?.nextTryAt,
                DateTime.utc(2026, 12, 10, 4, 51),
              );
            });
          },
        );
      },
    );

    group(
      'Given a Codex chat its usage limit stopped at 00:38 on Dec 8, its next try at 04:51 on Dec 10, started fresh at 09:05 while Codex\'s account read its week used up, its fresh agent idle,',
      () {
        late FakeAccounts accounts;
        late MachineWorld machine;
        late ResumeWorld world;
        late String fresh;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: codexWeek(used: 100, resetsAt: weekBack),
            resetsLeft: 0,
          );
          machine = await machineOn(accounts, clock);
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          final held = await codexChat(world, 's539-fresh-then-room');
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 0, 38),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(held.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 10, 4, 51),
            what: 'its wait for the week\'s reset',
          );
          world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 5));
          fresh = await startedFresh(world, held);
        });

        group(
          'when Providers opens at 09:10 and Codex\'s account reads its week 0% used, a new week to Dec 15,',
          () {
            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 10));
              await accounts.codexHolds(
                rateLimits: codexWeek(used: 0, resetsAt: newWeekBack),
                resetsLeft: 0,
              );
              await machine.machine.readProviders();
              await until(
                () => world.typedInto(fresh).isNotEmpty,
                what: 'its resume',
              );
            });

            test(
              'then its fresh agent gets "Continue where you stopped." then, before the reset its limit named.',
              () {
                expect(world.typedInto(fresh), [resumeNote]);
              },
            );
          },
        );
      },
    );

    group(
      'Given Second\'s status line drawing its week 97% used at 08:55, its five hours 10%, Second\'s turn stopping at 09:00 on its week, waiting for its reset on Dec 10 at 14:00, while Main is out of its week,',
      () {
        final reset = DateTime.utc(2026, 12, 10, 14);
        final fiveHoursReset = DateTime.utc(2026, 12, 8, 14);
        final stoppedAt = DateTime.utc(2026, 12, 8, 9);
        late FakeClock clock;
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) chat;
        late StatusLines lines;

        /// Claude's status line with Second's week 97% used and its five
        /// hours [fiveHours]%.
        String statusLine(int fiveHours) => jsonEncode({
          'rate_limits': {
            'seven_day': {'used_percentage': 97, 'resets_at': secondsOf(reset)},
            'five_hour': {
              'used_percentage': fiveHours,
              'resets_at': secondsOf(fiveHoursReset),
            },
          },
        });

        setUpAll(() async {
          clock = FakeClock(DateTime.utc(2026, 12, 8, 8, 55));
          world = await LimitWorld.start(
            builder,
            clock: clock,
            main: [weekWindow(used: 100, resetsAt: reset)],
            others: {
              'Second': [
                weekWindow(used: 97, resetsAt: reset),
                fiveHoursWindow(used: 10, resetsAt: fiveHoursReset),
              ],
            },
          );
          chat = await world.chatOn('Second', 's539-second-week');
          lines = StatusLines(
            labelsOf: (id) => world.machine.gateway.terminals[id]?.labels,
            label: world.machine.gateway.label,
            now: clock.now,
          );
          await lines.take(chat.agentId, statusLine(10));
          clock.moveTo(stoppedAt);
          await world.limitOf(
            chat,
            id: 'week-limit',
            at: stoppedAt,
            resetsAt: reset,
            rateLimitType: 'seven_day',
          );
          await world.chats.status(chat.agentId, 'idle');
          await until(
            () => world.chats.interruptionOf(chat.chatId)?.goesOnAt == reset,
            what: 'the wait on Second\'s week',
          );
        });

        group(
          'when its status line at 09:10 draws its five hours at 11%, its week still 97%, and auto resume stops after what it does then,',
          () {
            setUpAll(() async {
              final readAt = DateTime.utc(2026, 12, 8, 9, 10);
              clock.moveTo(readAt);
              await lines.take(chat.agentId, statusLine(11));
              await until(
                () =>
                    world.machine.machine.machine.providers!
                        .singleWhere(
                          (provider) => provider.vendor == AgentKind.claude,
                        )
                        .subscriptions!
                        .singleWhere(
                          (subscription) => subscription.name == 'Second',
                        )
                        .readAt ==
                    readAt,
                what: 'the new status line in Providers',
              );
              await world.chats.resume.close();
            });

            test(
              'then its next try still reads 14:01 on Dec 10: a chat\'s status line never ends a wait (S539 answer 1 B).',
              () {
                expect(
                  world.chats.interruptionOf(chat.chatId)?.nextTryAt,
                  reset.add(const Duration(minutes: 1)),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Second read with no message at 08:55, its week 97% used, a Claude chat on Second whose status line draws the same, its turn stopping at 09:00 on Second\'s week, waiting for its reset on Dec 10 at 14:00, while Main is out of its week,',
      () {
        final reset = DateTime.utc(2026, 12, 10, 14);
        late FakeClock clock;
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) chat;
        late StatusLines lines;

        /// Claude's status line with Second's week 97% used.
        String statusLine() => jsonEncode({
          'rate_limits': {
            'seven_day': {'used_percentage': 97, 'resets_at': secondsOf(reset)},
          },
        });

        setUp(() async {
          clock = FakeClock(DateTime.utc(2026, 12, 8, 8, 55));
          world = await LimitWorld.start(
            builder,
            clock: clock,
            main: [weekWindow(used: 100, resetsAt: reset)],
            others: {
              'Second': [weekWindow(used: 97, resetsAt: reset)],
            },
          );
          chat = await world.chatOn('Second', 's539-second-held');
          lines = StatusLines(
            labelsOf: (id) => world.machine.gateway.terminals[id]?.labels,
            label: world.machine.gateway.label,
            now: clock.now,
          );
          await lines.take(chat.agentId, statusLine());
          clock.moveTo(DateTime.utc(2026, 12, 8, 9));
          await world.limitOf(
            chat,
            id: 'week-limit',
            at: DateTime.utc(2026, 12, 8, 9),
            resetsAt: reset,
            rateLimitType: 'seven_day',
          );
          await world.chats.status(chat.agentId, 'idle');
          await until(
            () => world.chats.interruptionOf(chat.chatId)?.goesOnAt == reset,
            what: 'the wait on Second\'s week',
          );
        });

        test(
          'when another chat\'s terminal on Second draws the same 97% and reset at 09:10, as a chat started on it does, and auto resume stops after what it does then, '
          'then its next try still reads 14:01 on Dec 10, and nothing is typed into it: a chat\'s status line never ends a wait (S539 answer 1 B).',
          () async {
            final drawnAt = DateTime.utc(2026, 12, 8, 9, 10);
            clock.moveTo(drawnAt);
            final other = await world.chatOn('Second', 's539-second-other');
            await lines.take(other.agentId, statusLine());
            // Taken as the machine takes any status line, with Providers
            // closed: opening it reads Second anew, as out (S663), and that
            // read of Ruddr's own is the one that may end the wait.
            await until(
              () =>
                  world.machine.machine.machine.providers!
                      .singleWhere(
                        (provider) => provider.vendor == AgentKind.claude,
                      )
                      .subscriptions!
                      .singleWhere(
                        (subscription) => subscription.name == 'Second',
                      )
                      .readAt ==
                  drawnAt,
              what: "the other chat's status line in Providers",
            );
            await world.chats.resume.close();

            expect(
              [
                world.chats.interruptionOf(chat.chatId)?.nextTryAt,
                world.chats.typedInto(chat.agentId),
              ],
              [reset.add(const Duration(minutes: 1)), <String>[]],
            );
          },
        );

        test(
          'when Providers opens at 09:30 and Second\'s read with no message, its chat running on it, reads its week 60% used, '
          'then the chat gets "Continue where you stopped.": Ruddr\'s own read of Second after its limit shows room (S539 answer 1 B).',
          () async {
            clock.moveTo(DateTime.utc(2026, 12, 8, 9, 30));
            world.readsOf('Second', [weekWindow(used: 60, resetsAt: reset)]);
            await world.machine.machine.readProviders();
            await until(
              () => world.chats.typedInto(chat.agentId).isNotEmpty,
              what: 'its resume',
            );

            expect(world.chats.typedInto(chat.agentId), [resumeNote]);
          },
        );

        test(
          'when Providers opens at 09:30 and Second\'s read with no message reads its week 60% used, its read begun before its chat\'s status line drew its week 100% used at 09:31, as at its limit, '
          'then the chat gets "Continue where you stopped.": Ruddr\'s own read after its limit ends its wait, whatever a status line shows after it (S640).',
          () async {
            clock.moveTo(DateTime.utc(2026, 12, 8, 9, 30));
            final drawnAt = DateTime.utc(2026, 12, 8, 9, 31);
            world.machine.limits(chat.agentId, {
              'at': secondsOf(drawnAt),
              'seven_day': {
                'used_percentage': 100,
                'resets_at': secondsOf(reset),
              },
            });
            await until(
              () => world.machine.machine.machine.providers!
                  .singleWhere((row) => row.vendor == AgentKind.claude)
                  .subscriptions!
                  .any(
                    (row) =>
                        row.name == 'Second' &&
                        row.windows!.any(
                          (window) =>
                              window.usedPercent == 100 &&
                              window.readAt == drawnAt,
                        ),
                  ),
              what: 'its status line\'s 100% shown',
            );
            world.readsOf('Second', [weekWindow(used: 60, resetsAt: reset)]);
            await world.machine.machine.readProviders();
            await until(
              () => world.chats.typedInto(chat.agentId).isNotEmpty,
              what: 'its resume',
            );

            expect(world.chats.typedInto(chat.agentId), [resumeNote]);
          },
        );
      },
    );

    group(
      'Given Second\'s status line drawing its week 97% used until Dec 10 at 14:00 and its five hours 20% until 13:00 at 08:55, a Claude chat on Second its turn stopping at 09:00 on a limit that names no reset, another chat on Second, and Main out of its week,',
      () {
        final weekReset = DateTime.utc(2026, 12, 10, 14);
        final hoursReset = DateTime.utc(2026, 12, 8, 13);
        final figures = jsonEncode({
          'rate_limits': {
            'seven_day': {
              'used_percentage': 97,
              'resets_at': secondsOf(weekReset),
            },
            'five_hour': {
              'used_percentage': 20,
              'resets_at': secondsOf(hoursReset),
            },
          },
        });
        late FakeClock clock;
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) held;
        late ({String agentId, int chatId, String path}) other;
        late StatusLines lines;
        late DateTime? limitTry;

        setUpAll(() async {
          clock = FakeClock(DateTime.utc(2026, 12, 8, 8, 55));
          world = await LimitWorld.start(
            builder,
            clock: clock,
            main: [weekWindow(used: 100, resetsAt: weekReset)],
            others: {
              'Second': [
                weekWindow(used: 97, resetsAt: weekReset),
                fiveHoursWindow(used: 20, resetsAt: hoursReset),
              ],
            },
          );
          held = await world.chatOn('Second', 's539-no-reset');
          other = await world.chatOn('Second', 's539-no-reset-other');
          lines = StatusLines(
            labelsOf: (id) => world.machine.gateway.terminals[id]?.labels,
            label: world.machine.gateway.label,
            now: clock.now,
          );
          await lines.take(held.agentId, figures);
          clock.moveTo(DateTime.utc(2026, 12, 8, 9));
          final limit = await world.limitOf(
            held,
            id: 'no-reset-limit',
            at: DateTime.utc(2026, 12, 8, 9),
            resetsAt: null,
            rateLimitType: null,
          );
          limitTry = limit.nextTryAt;
          await world.chats.status(held.agentId, 'idle');
        });

        test(
          'when the other chat\'s terminal draws the same figures at 09:01, and auto resume stops after what it does then, '
          'then nothing is typed into the held chat, and its next try stays where its limit put it: a snapshot given again moves nothing (S539 round 6).',
          () async {
            final drawnAt = DateTime.utc(2026, 12, 8, 9, 1);
            clock.moveTo(drawnAt);
            await lines.take(other.agentId, figures);
            await until(
              () =>
                  world.machine.machine.machine.providers!
                      .singleWhere(
                        (provider) => provider.vendor == AgentKind.claude,
                      )
                      .subscriptions!
                      .singleWhere(
                        (subscription) => subscription.name == 'Second',
                      )
                      .readAt ==
                  drawnAt,
              what: 'Second\'s figures drawn again in Providers',
            );
            await world.chats.resume.close();

            expect(
              [
                world.chats.typedInto(held.agentId),
                world.chats.interruptionOf(held.chatId)?.nextTryAt,
              ],
              [<String>[], allOf(isNotNull, limitTry)],
            );
          },
        );
      },
    );

    group(
      'Given Second read with no message at 08:55, its week 97% used, a Claude chat on Second its turn stopping at 09:00 on Second\'s week, waiting for its reset on Dec 10 at 14:00, while Main is out of its week, and the machine\'s account timer coming each 200 ms,',
      () {
        final reset = DateTime.utc(2026, 12, 10, 14);
        late FakeClock clock;
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) chat;

        setUp(() async {
          clock = FakeClock(DateTime.utc(2026, 12, 8, 8, 55));
          world = await LimitWorld.start(
            builder,
            clock: clock,
            main: [weekWindow(used: 100, resetsAt: reset)],
            others: {
              'Second': [weekWindow(used: 97, resetsAt: reset)],
            },
            accountsEvery: const Duration(milliseconds: 200),
          );
          chat = await world.chatOn('Second', 's539-second-timer');
          clock.moveTo(DateTime.utc(2026, 12, 8, 9));
          await world.limitOf(
            chat,
            id: 'week-limit',
            at: DateTime.utc(2026, 12, 8, 9),
            resetsAt: reset,
            rateLimitType: 'seven_day',
          );
          await world.chats.status(chat.agentId, 'idle');
          await until(
            () => world.chats.interruptionOf(chat.chatId)?.goesOnAt == reset,
            what: 'the wait on Second\'s week',
          );
        });

        test(
          'when the clock comes to 09:30, a half hour past Second\'s last read, and its read with no message would read its week 60% used, '
          'then the timer reads it, and the chat gets "Continue where you stopped.".',
          () async {
            world.readsOf('Second', [weekWindow(used: 60, resetsAt: reset)]);
            clock.moveTo(DateTime.utc(2026, 12, 8, 9, 30));
            await until(
              () => world.chats.typedInto(chat.agentId).isNotEmpty,
              what: 'its resume',
            );

            expect(world.chats.typedInto(chat.agentId), [resumeNote]);
          },
        );
      },
    );

    group(
      'Given Main reading its five hours used up until 14:00 and its week half used, and a Claude chat on Main whose turn stopped at 09:00 on Main\'s five hours, waiting for them to reset at 14:00,',
      () {
        final at = DateTime.utc(2026, 11, 27, 9);
        final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
        final mainWeekBack = DateTime.utc(2026, 11, 30, 14);
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await LimitWorld.start(
            builder,
            clock: FakeClock(at),
            main: [
              fiveHoursWindow(used: 100, resetsAt: fiveHoursBack),
              weekWindow(used: 50, resetsAt: mainWeekBack),
            ],
          );
          agent = await world.chatOn('Main', 's539-main');
          await world.limitOf(
            agent,
            id: 'limit',
            at: at,
            resetsAt: fiveHoursBack,
            rateLimitType: 'five_hour',
          );
          await world.chats.status(agent.agentId, 'idle');
          await until(
            () => switch (world.chats.interruptionOf(agent.chatId)) {
              Interruption(
                waitsFor: LimitWait.itsReset,
                :final goesOnAt,
              ) =>
                goesOnAt == fiveHoursBack,
              _ => false,
            },
            what: 'its wait for Main\'s five hours, going on at 14:00',
          );
        });

        group(
          'when at 10:00 Providers reads Main\'s five hours 20% used,',
          () {
            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 27, 10));
              await world.readMain([
                fiveHoursWindow(used: 20, resetsAt: fiveHoursBack),
                weekWindow(used: 50, resetsAt: mainWeekBack),
              ]);
              await until(
                () => world.chats.typedInto(agent.agentId).isNotEmpty,
                what: 'its resume',
              );
            });

            test(
              'then at 10:00 it gets "Continue where you stopped.", before the reset its limit named.',
              () {
                expect(world.chats.typedInto(agent.agentId), [resumeNote]);
              },
            );
          },
        );
      },
    );

    group(
      'Given Main\'s account read at 08:55 with its five hours 97% used until 14:00 and its week half used, and a Claude chat on Main,',
      () {
        final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
        final mainWeekBack = DateTime.utc(2026, 11, 30, 14);
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await LimitWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 27, 8, 55)),
            main: [
              fiveHoursWindow(used: 97, resetsAt: fiveHoursBack),
              weekWindow(used: 50, resetsAt: mainWeekBack),
            ],
          );
          agent = await world.chatOn('Main', 's539-cached');
        });

        test(
          'when its turn stops at 09:00 on Main\'s five hours, resetting at 14:00, '
          'then it waits for them until 14:00, the 97% read before its limit no room again.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 27, 9));
            final told = await world.limitOf(
              agent,
              id: 'limit',
              at: DateTime.utc(2026, 11, 27, 9),
              resetsAt: fiveHoursBack,
              rateLimitType: 'five_hour',
            );

            expect(
              [told.waitsFor, told.goesOnAt],
              [LimitWait.itsReset, fiveHoursBack],
            );
          },
        );
      },
    );

    group(
      'Given Main reading its five hours used up until 14:00 and its week half used, and a Claude chat on Main whose turn stopped at 09:00 on Main\'s five hours, resetting at 14:00, its question answered with Wait here, Ruddr\'s own try at 14:05,',
      () {
        final at = DateTime.utc(2026, 11, 27, 9);
        final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
        final mainWeekBack = DateTime.utc(2026, 11, 30, 14);
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await LimitWorld.start(
            builder,
            clock: FakeClock(at),
            main: [
              fiveHoursWindow(used: 100, resetsAt: fiveHoursBack),
              weekWindow(used: 50, resetsAt: mainWeekBack),
            ],
          );
          agent = await world.chatOn('Main', 's539-forecast');
          final terminals = world.chats.chats.terminals;
          terminals.screens[agent.agentId] = claudeLimitScreen([
            stopAndWait,
            waitHere,
          ]);
          terminals.onKeys = (terminal, keys) async {
            if (terminal == agent.agentId) {
              terminals.screens[terminal] = claudeHeldScreen();
            }
          };
          await world.limitOf(
            agent,
            id: 'limit',
            at: at,
            resetsAt: fiveHoursBack,
            rateLimitType: 'five_hour',
          );
          await until(
            () => switch (world.chats.interruptionOf(agent.chatId)) {
              Interruption(answeredAt: _?, :final nextTryAt) =>
                nextTryAt == DateTime.utc(2026, 11, 27, 14, 5),
              _ => false,
            },
            what: 'its answer, Ruddr\'s own try at 14:05',
          );
        });

        group(
          'when at 14:01 Main\'s five hours read back as they reset, and auto resume stops after what it does then,',
          () {
            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 27, 14, 1));
              await until(
                () =>
                    world.machine.machine.machine.providers
                        ?.singleWhere(
                          (provider) => provider.vendor == AgentKind.claude,
                        )
                        .subscriptions
                        ?.any(
                          (row) => row.id == null && row.outUntil == null,
                        ) ??
                    false,
                what: 'Main\'s room back',
              );
              await world.chats.resume.close();
            });

            test(
              'then its next try still reads 14:05, the reset a forecast its own reading never came before, as Claude goes on by itself then (S182).',
              () {
                expect(
                  world.chats.interruptionOf(agent.chatId)?.nextTryAt,
                  DateTime.utc(2026, 11, 27, 14, 5),
                );
              },
            );

            test('then nothing is typed into it.', () {
              expect(world.chats.typedInto(agent.agentId), isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given Main\'s week used up, a Fable chat on Second, Second\'s week 30% used and Fable\'s 97%, and the chat\'s usage limit at 09:00 on Dec 8 on Fable\'s week, resetting Dec 10 at 14:00, its next try a minute past it,',
      () {
        final fableBack = DateTime.utc(2026, 12, 10, 14);
        final weekReset = DateTime.utc(2026, 12, 12, 9);
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) chat;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 8, 55));
          world = await LimitWorld.start(
            builder,
            clock: clock,
            main: [weekWindow(used: 100, resetsAt: weekReset)],
            others: {
              'Second': [
                weekWindow(used: 30, resetsAt: weekReset),
                modelWindow('Fable', used: 97, resetsAt: fableBack),
              ],
            },
            models: await listing(
              'claude:\n  models:\n    Opus: claude-opus-5-5\n    Fable: claude-fable-5-2\n',
            ),
          );
          chat = await world.chatOn('Second', 's640-fable', model: 'Fable');
          clock.moveTo(DateTime.utc(2026, 12, 8, 9));
          await world.limitOf(
            chat,
            id: 'fable-limit',
            at: DateTime.utc(2026, 12, 8, 9),
            resetsAt: fableBack,
            rateLimitType: null,
          );
          await world.chats.status(chat.agentId, 'idle');
          await until(
            () =>
                world.chats.interruptionOf(chat.chatId)?.nextTryAt ==
                fableBack.add(const Duration(minutes: 1)),
            what: 'its wait for Fable\'s week',
          );
        });

        test(
          'when Second\'s read with no message at 09:30 gives its week alone, 31% used, and auto resume stops after what it does then, '
          'then its next try still reads 14:01 on Dec 10, and nothing is typed into it: a read without Fable\'s week says nothing of it (S500; S640\'s round 1).',
          () async {
            final readAt = DateTime.utc(2026, 12, 8, 9, 30);
            world.clock.moveTo(readAt);
            world.readsOf('Second', [
              weekWindow(used: 31, resetsAt: weekReset),
            ]);
            final second = world.idOf('Second');
            await world.machine.machine.readProviders();
            await until(
              () =>
                  world.machine.machine.machine.providers
                      ?.singleWhere(
                        (provider) => provider.vendor == AgentKind.claude,
                      )
                      .subscriptions
                      ?.any(
                        (row) => row.id == second && row.readAt == readAt,
                      ) ??
                  false,
              what: 'Second\'s read at 09:30',
            );
            await world.chats.resume.close();

            expect(
              [
                world.chats.interruptionOf(chat.chatId)?.nextTryAt,
                world.chats.typedInto(chat.agentId),
              ],
              [fableBack.add(const Duration(minutes: 1)), <String>[]],
            );
          },
        );
      },
    );

    group(
      'Given Main\'s week used up and Second\'s 97% used, both resetting Dec 10 at 14:00, and a chat on Second whose usage limit at 09:00 on Dec 8 named that reset,',
      () {
        final reset = DateTime.utc(2026, 12, 10, 14);
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) other;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 8, 55));
          world = await LimitWorld.start(
            builder,
            clock: clock,
            main: [weekWindow(used: 100, resetsAt: reset)],
            others: {
              'Second': [weekWindow(used: 97, resetsAt: reset)],
            },
          );
          final named = await world.chatOn('Second', 's640-named');
          other = await world.chatOn('Second', 's640-unnamed');
          clock.moveTo(DateTime.utc(2026, 12, 8, 9));
          await world.limitOf(
            named,
            id: 'named-limit',
            at: DateTime.utc(2026, 12, 8, 9),
            resetsAt: reset,
            rateLimitType: 'seven_day',
          );
        });

        test(
          'when another chat on Second meets a usage limit at 09:02 that names no reset, '
          'then it goes on at 14:00 on Dec 10, its next try at 14:02, a minute after the other\'s: a reset another chat\'s limit named holds Second, and only another chat\'s guess is that chat\'s own (S640\'s round 1).',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 2));
            final held = await world.limitOf(
              other,
              id: 'unnamed-limit',
              at: DateTime.utc(2026, 12, 8, 9, 2),
              resetsAt: null,
              rateLimitType: null,
            );

            expect(
              [held.goesOnAt, held.nextTryAt],
              [reset, reset.add(const Duration(minutes: 2))],
            );
          },
        );
      },
    );

    group(
      'Given Codex\'s account read at 08:55 with one window of 30 days, used up until Dec 28 at 09:00, and a Codex chat its usage limit stopped at 09:00 on Dec 8, naming no reset,',
      () {
        final monthBack = DateTime.utc(2026, 12, 28, 9);
        late FakeAccounts accounts;
        late MachineWorld machine;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) held;

        setUp(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 8, 55));
          accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: {
              'primary': codexWindow(
                used: 100,
                minutes: 43200,
                resetsAt: monthBack,
              ),
            },
            resetsLeft: 0,
          );
          machine = await machineOn(accounts, clock);
          world = await chatsOn(machine, clock);
          await machine.machine.readProviders();
          held = await codexChat(world, 's640-month');
          clock.moveTo(DateTime.utc(2026, 12, 8, 9));
          await codexStops(
            world,
            held,
            at: DateTime.utc(2026, 12, 8, 9),
            info: 'usage_limit_exceeded',
          );
        });

        test(
          'when its row is read, '
          'then its limit resets at 09:00 on Dec 28, as that window reads, its next try a minute past it: a window of another length used up holds all of Codex\'s account out (S640\'s round 1).',
          () {
            final told = world.interruptionOf(held.chatId);

            expect(
              [told?.resetsAt, told?.nextTryAt],
              [monthBack, monthBack.add(const Duration(minutes: 1))],
            );
          },
        );

        test(
          'when Codex\'s account reads that window 40% used at 09:10, '
          'then the chat gets "Continue where you stopped." then: Ruddr\'s own read has that window back (S640\'s round 1).',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 10));
            await accounts.codexHolds(
              rateLimits: {
                'primary': codexWindow(
                  used: 40,
                  minutes: 43200,
                  resetsAt: monthBack,
                ),
              },
              resetsLeft: 0,
            );
            await machine.machine.readProviders();
            await until(
              () => world.typedInto(held.agentId).isNotEmpty,
              what: 'its resume',
            );

            expect(world.typedInto(held.agentId), [resumeNote]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
