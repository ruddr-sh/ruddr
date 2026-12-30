import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/fake_accounts.dart';
import '../machine/support/machine_world.dart';
import 'support/compaction_world.dart' show codexPrompt;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// Reset now resumes the chats its agent's usage limit holds (S394;
/// agents.md, Auto resume: a usage limit is tried again at its window's
/// reset, and Reset now is that reset): once it resets an agent's windows,
/// its account's read of them again shows them with room, which ends its
/// limit's wait as Ruddr's own read of them after the limit does (S539,
/// round 6's rule), so each chat of that
/// agent its limit holds is tried at once, as its row's Resume tries it,
/// the earliest try first, a minute apart. A reset that fails or finds
/// none left tries none; another agent's chats, and a chat you paused,
/// stay as they were.
void main() {
  withServerpod('Reset now\'s resumes', (builder, _) {
    /// The machine reading Codex's account from [accounts] on [clock]: its
    /// room, Reset now's read among its readings, is what a [ResumeWorld]
    /// follows, by its `rooms`.
    Future<MachineWorld> machineOn(FakeAccounts accounts, FakeClock clock) =>
        MachineWorld.start(
          accounts: ProviderAccounts(
            reads: {AgentKind.codex: accounts.codex},
            now: clock.now,
          ),
          now: clock.now,
        );

    /// A Codex chat of [session] in [world], idle, whose turn ended at [at]
    /// on [info], Codex's `codex_error_info`, held as its interruption.
    Future<({String agentId, int chatId, String path})> codexStopped(
      ResumeWorld world,
      String session, {
      required DateTime at,
      required String info,
    }) async {
      final agent = await world.idleAgent(session, kind: AgentKind.codex);
      await world.writes(agent.path, [codexFailedEnd(at, info)]);
      await until(() => world.interruptionOf(agent.chatId) != null);
      return agent;
    }

    group(
      'Given two Codex chats its usage limit stopped at 00:38 and 01:01, their next tries at 04:51 and 04:52 on Dec 10, a minute past the reset the Providers panel reads, and Codex\'s account holding 2 resets, its week used up,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) first;
        late ({String agentId, int chatId, String path}) second;
        late MachineWorld machine;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          final accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: {
              'primary': codexWindow(
                used: 100,
                minutes: 10080,
                resetsAt: DateTime.utc(2026, 12, 10, 4, 50),
              ),
            },
            resetsLeft: 2,
          );
          machine = await machineOn(accounts, clock);
          world = await ResumeWorld.start(
            builder,
            clock: clock,
            rooms: machine.machine,
          );
          await machine.machine.readProviders();
          first = await codexStopped(
            world,
            'reset-first',
            at: DateTime.utc(2026, 12, 8, 0, 38),
            info: 'usage_limit_exceeded',
          );
          second = await codexStopped(
            world,
            'reset-second',
            at: DateTime.utc(2026, 12, 8, 1, 1),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(first.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 10, 4, 51) &&
                world.interruptionOf(second.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 10, 4, 52),
          );
        });

        group(
          'when you reset Codex\'s usage at 09:00, the clock comes to 09:01, and at 09:02 the first\'s turn stops on its usage limit again,',
          () {
            late List<List<String>> at0900;
            late DateTime? secondNext;
            late Interruption? firstAgain;
            late List<ChatItem> firstLines;

            setUpAll(() async {
              await machine.machine.resetUsage(AgentKind.codex);
              await until(() => world.typedInto(first.agentId).isNotEmpty);
              at0900 = [
                world.typedInto(first.agentId),
                world.typedInto(second.agentId),
              ];
              secondNext = world.interruptionOf(second.chatId)?.nextTryAt;
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 1));
              await until(() => world.typedInto(second.agentId).isNotEmpty);
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 2));
              // Codex records a turn's prompt before its model call
              // (codex-rs core/src/session/turn_recording.rs, 0.180): the
              // try's turn begins in its rollout before its limit stops it.
              await world.writes(first.path, [
                codexPrompt('again', resumeNote, DateTime.utc(2026, 12, 8, 9)),
                codexFailedEnd(
                  DateTime.utc(2026, 12, 8, 9, 2),
                  'usage_limit_exceeded',
                ),
              ]);
              await until(
                () =>
                    world.interruptionOf(first.chatId)?.lastAt ==
                    DateTime.utc(2026, 12, 8, 9, 2),
                what: 'the first\'s limit met again',
              );
              firstAgain = world.interruptionOf(first.chatId);
              firstLines = (await world.chats.transcripts.page(
                first.chatId,
              )).items;
            });

            test(
              'then at 09:00 the first gets "Continue where you stopped." alone.',
              () {
                expect(at0900, [
                  [resumeNote],
                  <String>[],
                ]);
              },
            );

            test('then at 09:00 the second\'s next try reads 09:01.', () {
              expect(secondNext, DateTime.utc(2026, 12, 8, 9, 1));
            });

            test(
              'then at 09:01 the second gets "Continue where you stopped." too.',
              () {
                expect(world.typedInto(second.agentId), [resumeNote]);
              },
            );

            test(
              'then at 09:02 the first waits for its limit again, its next try at 09:17, as no reset of Codex\'s is known since its reset (S640).',
              () {
                expect(
                  (firstAgain?.cause, firstAgain?.nextTryAt),
                  (
                    InterruptionCause.usageLimit,
                    DateTime.utc(2026, 12, 8, 9, 17),
                  ),
                );
              },
            );

            test(
              'then the first\'s chat says that limit once, with no reset, and its one wait, until 09:17 (S855).',
              () {
                expect(
                  [
                    for (final line in firstLines)
                      if (line.subscriptionLine case final said?)
                        (line.kind, said.resetsAt, said.goesOnAt),
                  ],
                  [
                    (ChatItemKind.limitReached, null, null),
                    (
                      ChatItemKind.limitWait,
                      null,
                      DateTime.utc(2026, 12, 8, 9, 17),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given two Codex chats its usage limit stopped at 00:38 and 01:01, their next tries at 04:51 and 04:52 on Dec 10, a minute past the week\'s reset a Codex session\'s file reads, a third whose connection Codex lost at 09:00, its next try at 09:01, and Codex\'s app server ending before it answers,',
      () {
        late ResumeWorld world;
        late List<({String agentId, int chatId, String path})> held;
        late ({String agentId, int chatId, String path}) lost;
        late MachineWorld machine;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          final accounts = await FakeAccounts.start();
          await accounts.codexFails('exit');
          machine = await machineOn(accounts, clock);
          final readAt = DateTime.utc(2026, 12, 8, 0, 30);
          await machine.rollout(
            '2026/12/08',
            'rollout-2026-12-08T00-30-00-harbor.jsonl',
            [
              tokenCount(
                readAt,
                used: 100,
                resetsAt: DateTime.utc(2026, 12, 10, 4, 50),
              ),
            ],
            modified: readAt,
          );
          await until(
            () => machine.machine.machine.remaining!.any(
              (window) =>
                  window.vendor == AgentKind.codex && window.readAt == readAt,
            ),
            what: 'the week the file reads',
          );
          world = await ResumeWorld.start(
            builder,
            clock: clock,
            rooms: machine.machine,
          );
          held = [
            await codexStopped(
              world,
              'failed-first',
              at: DateTime.utc(2026, 12, 8, 0, 38),
              info: 'usage_limit_exceeded',
            ),
            await codexStopped(
              world,
              'failed-second',
              at: DateTime.utc(2026, 12, 8, 1, 1),
              info: 'usage_limit_exceeded',
            ),
          ];
          lost = await codexStopped(
            world,
            'failed-lost',
            at: DateTime.utc(2026, 12, 8, 9),
            info: 'http_connection_failed',
          );
          await until(
            () =>
                world.interruptionOf(held.last.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 10, 4, 52) &&
                world.interruptionOf(lost.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 8, 9, 1),
          );
        });

        group(
          'when you reset Codex\'s usage at 09:00, and the clock comes to 09:01, the third tried then,',
          () {
            Object? refusal;

            setUpAll(() async {
              try {
                await machine.machine.resetUsage(AgentKind.codex);
              } on AgentException catch (error) {
                refusal = error;
              }
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 1));
              await until(() => world.typedInto(lost.agentId).isNotEmpty);
            });

            test('then the reset is refused as unavailable.', () {
              expect(
                refusal,
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.unavailable,
                ),
              );
            });

            test(
              'then neither of the limit\'s chats gets "Continue where you stopped.".',
              () {
                expect(
                  [for (final agent in held) world.typedInto(agent.agentId)],
                  [<String>[], <String>[]],
                );
              },
            );

            test(
              'then their next tries still read 04:51 and 04:52 on Dec 10.',
              () {
                expect(
                  [
                    for (final agent in held)
                      world.interruptionOf(agent.chatId)?.nextTryAt,
                  ],
                  [
                    DateTime.utc(2026, 12, 10, 4, 51),
                    DateTime.utc(2026, 12, 10, 4, 52),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given two Codex chats its usage limit stopped at 00:38 and 01:01, their next tries at 04:51 and 04:52 on Dec 10, a third whose connection Codex lost at 09:00, its next try at 09:01, and Codex\'s account holding no reset, its week used up,',
      () {
        late ResumeWorld world;
        late List<({String agentId, int chatId, String path})> held;
        late ({String agentId, int chatId, String path}) lost;
        late MachineWorld machine;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          final accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: {
              'primary': codexWindow(
                used: 100,
                minutes: 10080,
                resetsAt: DateTime.utc(2026, 12, 10, 4, 50),
              ),
            },
            resetsLeft: 0,
          );
          machine = await machineOn(accounts, clock);
          world = await ResumeWorld.start(
            builder,
            clock: clock,
            rooms: machine.machine,
          );
          await machine.machine.readProviders();
          held = [
            await codexStopped(
              world,
              'none-first',
              at: DateTime.utc(2026, 12, 8, 0, 38),
              info: 'usage_limit_exceeded',
            ),
            await codexStopped(
              world,
              'none-second',
              at: DateTime.utc(2026, 12, 8, 1, 1),
              info: 'usage_limit_exceeded',
            ),
          ];
          lost = await codexStopped(
            world,
            'none-lost',
            at: DateTime.utc(2026, 12, 8, 9),
            info: 'http_connection_failed',
          );
          await until(
            () =>
                world.interruptionOf(held.last.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 10, 4, 52) &&
                world.interruptionOf(lost.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 8, 9, 1),
          );
        });

        group(
          'when you reset Codex\'s usage at 09:00, and the clock comes to 09:01, the third tried then,',
          () {
            Object? refusal;

            setUpAll(() async {
              try {
                await machine.machine.resetUsage(AgentKind.codex);
              } on AgentException catch (error) {
                refusal = error;
              }
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 1));
              await until(() => world.typedInto(lost.agentId).isNotEmpty);
            });

            test(
              'then the reset is refused as invalid: Codex\'s account has no resets left.',
              () {
                expect(
                  refusal,
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.invalid,
                      )
                      .having(
                        (error) => error.message,
                        'message',
                        'Codex\'s account has no resets left',
                      ),
                );
              },
            );

            test(
              'then their next tries still read 04:51 and 04:52 on Dec 10, neither tried.',
              () {
                expect(
                  [
                    for (final agent in held)
                      world.interruptionOf(agent.chatId)?.nextTryAt,
                  ],
                  [
                    DateTime.utc(2026, 12, 10, 4, 51),
                    DateTime.utc(2026, 12, 10, 4, 52),
                  ],
                );
                expect(
                  [for (final agent in held) world.typedInto(agent.agentId)],
                  [<String>[], <String>[]],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given two Codex chats its usage limit stopped at 08:56 and 08:45:30, no reset of Codex\'s known then, their next tries at 09:11 and 09:00:30, as capacity waits, and Codex\'s account holding 2 resets, its week used up,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) first;
        late ({String agentId, int chatId, String path}) second;
        late MachineWorld machine;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          final accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: {
              'primary': codexWindow(
                used: 100,
                minutes: 10080,
                resetsAt: DateTime.utc(2026, 12, 10, 4, 50),
              ),
            },
            resetsLeft: 2,
          );
          machine = await machineOn(accounts, clock);
          world = await ResumeWorld.start(
            builder,
            clock: clock,
            rooms: machine.machine,
          );
          first = await codexStopped(
            world,
            'spaced-first',
            at: DateTime.utc(2026, 12, 8, 8, 56),
            info: 'usage_limit_exceeded',
          );
          second = await codexStopped(
            world,
            'spaced-second',
            at: DateTime.utc(2026, 12, 8, 8, 45, 30),
            info: 'usage_limit_exceeded',
          );
          await until(
            () =>
                world.interruptionOf(first.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 8, 9, 11) &&
                world.interruptionOf(second.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 8, 9, 0, 30),
          );
        });

        group('when you reset Codex\'s usage at 09:00,', () {
          late List<List<String>> at0900;
          late DateTime? firstNext;

          setUpAll(() async {
            await machine.machine.resetUsage(AgentKind.codex);
            await until(
              () =>
                  world.typedInto(first.agentId).isNotEmpty ||
                  world.typedInto(second.agentId).isNotEmpty,
            );
            at0900 = [
              world.typedInto(first.agentId),
              world.typedInto(second.agentId),
            ];
            firstNext = world.interruptionOf(first.chatId)?.nextTryAt;
          });

          test(
            'then at 09:00 the second, its try the earlier, gets "Continue where you stopped." alone (S539\'s answer 2: a start\'s order).',
            () {
              expect(at0900, [
                <String>[],
                [resumeNote],
              ]);
            },
          );

          test('then the first\'s next try reads 09:01.', () {
            expect(firstNext, DateTime.utc(2026, 12, 8, 9, 1));
          });
        });
      },
    );

    group(
      'Given two Codex chats its usage limit stopped at 00:38 and 01:01, their next tries at 04:51 and 04:52 on Dec 10, a third whose connection Codex lost at 09:00, its next try at 09:01, and Codex\'s account holding 2 resets, none of its windows one it can reset now,',
      () {
        late ResumeWorld world;
        late List<({String agentId, int chatId, String path})> held;
        late ({String agentId, int chatId, String path}) lost;
        late MachineWorld machine;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          final accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: {
              'primary': codexWindow(
                used: 100,
                minutes: 10080,
                resetsAt: DateTime.utc(2026, 12, 10, 4, 50),
              ),
            },
            resetsLeft: 2,
            consume: 'nothingToReset',
          );
          machine = await machineOn(accounts, clock);
          world = await ResumeWorld.start(
            builder,
            clock: clock,
            rooms: machine.machine,
          );
          await machine.machine.readProviders();
          held = [
            await codexStopped(
              world,
              'nothing-first',
              at: DateTime.utc(2026, 12, 8, 0, 38),
              info: 'usage_limit_exceeded',
            ),
            await codexStopped(
              world,
              'nothing-second',
              at: DateTime.utc(2026, 12, 8, 1, 1),
              info: 'usage_limit_exceeded',
            ),
          ];
          lost = await codexStopped(
            world,
            'nothing-lost',
            at: DateTime.utc(2026, 12, 8, 9),
            info: 'http_connection_failed',
          );
          await until(
            () =>
                world.interruptionOf(held.last.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 10, 4, 52) &&
                world.interruptionOf(lost.chatId)?.nextTryAt ==
                    DateTime.utc(2026, 12, 8, 9, 1),
          );
        });

        group(
          'when you reset Codex\'s usage at 09:00, and the clock comes to 09:01, the third tried then,',
          () {
            Object? refusal;

            setUpAll(() async {
              try {
                await machine.machine.resetUsage(AgentKind.codex);
              } on AgentException catch (error) {
                refusal = error;
              }
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 9, 1));
              await until(() => world.typedInto(lost.agentId).isNotEmpty);
            });

            test(
              'then the reset is refused as invalid: Codex has no window to reset now, no reset used.',
              () {
                expect(
                  refusal,
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.invalid,
                      )
                      .having(
                        (error) => error.message,
                        'message',
                        'Codex has no window to reset now: no reset was used',
                      ),
                );
              },
            );

            test(
              'then their next tries still read 04:51 and 04:52 on Dec 10, neither tried.',
              () {
                expect(
                  [
                    for (final agent in held)
                      [
                        world.interruptionOf(agent.chatId)?.nextTryAt,
                        world.typedInto(agent.agentId),
                      ],
                  ],
                  [
                    [DateTime.utc(2026, 12, 10, 4, 51), <String>[]],
                    [DateTime.utc(2026, 12, 10, 4, 52), <String>[]],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat its usage limit stopped at 01:01, a Claude chat Claude\'s usage limit stopped at 02:00, its next try at 10:01 on Dec 11, a minute past the reset Claude named, a Codex chat its usage limit stopped at 00:38 which you then paused, and Codex\'s account holding 2 resets, its week used up,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) codex;
        late ({String agentId, int chatId, String path}) claude;
        late ({String agentId, int chatId, String path}) paused;
        late MachineWorld machine;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
          final accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: {
              'primary': codexWindow(
                used: 100,
                minutes: 10080,
                resetsAt: DateTime.utc(2026, 12, 10, 4, 50),
              ),
            },
            resetsLeft: 2,
          );
          machine = await machineOn(accounts, clock);
          world = await ResumeWorld.start(
            builder,
            clock: clock,
            rooms: machine.machine,
          );
          await machine.machine.readProviders();
          paused = await codexStopped(
            world,
            'others-paused',
            at: DateTime.utc(2026, 12, 8, 0, 38),
            info: 'usage_limit_exceeded',
          );
          await world.chats.pause(paused.chatId, session: 'others-paused');
          await until(() => world.interruptionOf(paused.chatId) == null);
          codex = await codexStopped(
            world,
            'others-codex',
            at: DateTime.utc(2026, 12, 8, 1, 1),
            info: 'usage_limit_exceeded',
          );
          claude = await world.idleAgent('others-claude');
          await world.writes(claude.path, [
            claudeApiError(
              'limit',
              'You\'ve hit your limit · resets Dec 11, 10am',
              DateTime.utc(2026, 12, 8, 2),
              error: 'rate_limit',
              apiError: 'usage_limit_reached',
              resetsAt: DateTime.utc(2026, 12, 11, 10),
            ),
          ]);
          await world.status(claude.agentId, 'error');
          await until(
            () =>
                world.interruptionOf(claude.chatId)?.nextTryAt ==
                DateTime.utc(2026, 12, 11, 10, 1),
          );
        });

        group(
          'when you reset Codex\'s usage at 09:00, and its chat its limit holds gets "Continue where you stopped.",',
          () {
            setUpAll(() async {
              await machine.machine.resetUsage(AgentKind.codex);
              await until(() => world.typedInto(codex.agentId).isNotEmpty);
            });

            test(
              'then the Claude chat gets nothing, its next try still at 10:01 on Dec 11.',
              () {
                expect(world.typedInto(claude.agentId), isEmpty);
                expect(
                  world.interruptionOf(claude.chatId)?.nextTryAt,
                  DateTime.utc(2026, 12, 11, 10, 1),
                );
              },
            );

            test(
              'then the paused chat stays paused, nothing typed into it and never launched again.',
              () {
                expect(
                  world.chats.agents.recordOf(paused.chatId)?.stand,
                  isA<m.Paused>(),
                );
                expect(world.typedInto(paused.agentId), isEmpty);
                expect(world.chats.runsOf(paused.chatId), hasLength(1));
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
