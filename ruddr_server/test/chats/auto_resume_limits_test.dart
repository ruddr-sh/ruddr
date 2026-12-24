import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// Auto resume's limits (S146; agents.md, Auto resume): 6 hours of tries,
/// then Needs you; a usage limit at its reset; chats of one cause a minute
/// apart.
void main() {
  withServerpod('Auto resume\'s limits', (builder, _) {
    group(
      'Given a Claude agent whose turn ended on a lost connection at 11:00,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 11)),
          );
          agent = await world.idleAgent('six-hours');
          await world.writes(agent.path, [
            claudeApiError(
              'e0',
              'API Error: Connection refused',
              DateTime.utc(2026, 11, 20, 11),
              error: 'server_error',
              apiError: 'connection_failed',
            ),
          ]);
          await world.status(agent.agentId, 'error');
          await until(() => world.interruptionOf(agent.chatId) != null);
        });

        group(
          'when each try fails as soon as it goes in, and the clock comes to 17:00,',
          () {
            late Interruption? told;
            late ({String item, DateTime? at})? stop;

            setUpAll(() async {
              final sixHours = DateTime.utc(2026, 11, 20, 17);
              var attempt = 0;
              while (true) {
                final next = world.interruptionOf(agent.chatId)!.nextTryAt!;
                if (!next.isBefore(sixHours)) break;
                attempt++;
                world.clock.moveTo(next);
                await until(
                  () => world.interruptionOf(agent.chatId)?.attempt == attempt,
                );
                await until(
                  () => world.typedInto(agent.agentId).length == attempt,
                );
                // Its note's line, then its failure (S207).
                await world.writes(agent.path, [
                  claudePrompt('n$attempt', resumeNote, next),
                  claudeApiError(
                    'e$attempt',
                    'API Error: Connection refused',
                    next,
                    error: 'server_error',
                    apiError: 'connection_failed',
                  ),
                ]);
                await until(
                  () => world.interruptionOf(agent.chatId)?.lastAt == next,
                );
              }
              world.clock.moveTo(sixHours);
              await until(
                () =>
                    world.interruptionOf(agent.chatId)?.waitsForYouSince !=
                    null,
              );
              told = world.interruptionOf(agent.chatId);
              stop = world.chats.list.stopNeedingYou(
                world.chats.list.rowOf(agent.chatId)!,
              );
            });

            test(
              'then its row tells it waits for you since 17:00, with no next try.',
              () {
                expect(
                  [told?.waitsForYouSince, told?.nextTryAt],
                  [
                    DateTime.utc(2026, 11, 20, 17),
                    null,
                  ],
                );
              },
            );

            test(
              'then it is a stop that needs you, from 17:00: the chat goes to Needs you.',
              () {
                expect(stop?.at, DateTime.utc(2026, 11, 20, 17));
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn ended at 17:00 on its usage limit, which Claude says resets at 19:30,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late Interruption? told;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('claude-limit');
          await world.writes(agent.path, [
            claudeApiError(
              'e1',
              'You\'ve hit your limit · resets 7:30pm',
              DateTime.utc(2026, 11, 20, 17),
              error: 'rate_limit',
              apiError: 'usage_limit_reached',
              resetsAt: DateTime.utc(2026, 11, 20, 19, 30),
            ),
          ]);
          await world.status(agent.agentId, 'error');
          await until(() => world.interruptionOf(agent.chatId) != null);
          told = world.interruptionOf(agent.chatId);
        });

        test(
          'when its row is read, '
          'then it tells a usage limit resetting at 19:30, its next try a minute after, at 19:31.',
          () {
            expect(
              [told?.cause, told?.resetsAt, told?.nextTryAt],
              [
                InterruptionCause.usageLimit,
                DateTime.utc(2026, 11, 20, 19, 30),
                DateTime.utc(2026, 11, 20, 19, 31),
              ],
            );
          },
        );

        group('when the clock comes to 19:31,', () {
          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 19, 31));
            await until(() => world.typedInto(agent.agentId).isNotEmpty);
          });

          test(
            'then "Continue where you stopped." goes into its agent.',
            () {
              expect(world.typedInto(agent.agentId), [resumeNote]);
            },
          );
        });
      },
    );

    group(
      'Given a Codex agent whose turn ended at 17:00 on its usage limit, and the machine reading Codex\'s account, its week full, resetting at 20:00,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late Interruption? told;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 11, 20, 17));
          final machine = await MachineWorld.start(
            now: clock.now,
            accounts: GivenAccounts(at: clock.now)
              ..codex = [
                weekWindow(used: 100, resetsAt: DateTime.utc(2026, 11, 20, 20)),
              ],
          );
          await machine.machine.readProviders();
          world = await ResumeWorld.start(
            builder,
            clock: clock,
            rooms: machine.machine,
          );
          agent = await world.idleAgent('codex-limit', kind: AgentKind.codex);
          await world.writes(agent.path, [
            codexFailedEnd(
              DateTime.utc(2026, 11, 20, 17),
              'usage_limit_exceeded',
            ),
          ]);
          await until(() => world.interruptionOf(agent.chatId) != null);
          told = world.interruptionOf(agent.chatId);
        });

        test(
          'when its row is read, '
          'then it tells a usage limit resetting at 20:00, its next try at 20:01.',
          () {
            expect(
              [told?.cause, told?.resetsAt, told?.nextTryAt],
              [
                InterruptionCause.usageLimit,
                DateTime.utc(2026, 11, 20, 20),
                DateTime.utc(2026, 11, 20, 20, 1),
              ],
            );
          },
        );

        group('when hc says its agent is on an error,', () {
          late ChatListRow row;

          setUpAll(() async {
            await world.status(agent.agentId, 'error');
            row = world.chats.list.rowOf(agent.chatId)!;
          });

          test(
            'then its row tells the limit beside that error, and no stop, so its Overview says why it stands still (A480).',
            () {
              expect(
                [
                  row.status?.state,
                  row.interruption?.cause,
                  row.interruption?.resetsAt,
                  row.stopped,
                ],
                [
                  AgentState.error,
                  InterruptionCause.usageLimit,
                  DateTime.utc(2026, 11, 20, 20),
                  null,
                ],
              );
            },
          );

          test(
            'then its row tells that its turn was over at 17:00, when the limit stopped it (A480).',
            () {
              expect(row.turnOverAt, DateTime.utc(2026, 11, 20, 17));
            },
          );
        });
      },
    );

    group(
      'Given three Claude agents whose turns ended on Claude at capacity at 17:00, one after another,',
      () {
        late ResumeWorld world;
        final agents = <({String agentId, int chatId, String path})>[];

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          for (final session in ['first', 'second', 'third']) {
            final agent = await world.idleAgent('capacity-$session');
            agents.add(agent);
            await world.writes(agent.path, [
              claudeApiError(
                'e-$session',
                'API Error: 529 Overloaded. The API is at capacity',
                DateTime.utc(2026, 11, 20, 17),
                error: 'server_error',
              ),
            ]);
            await world.status(agent.agentId, 'error');
            await until(() => world.interruptionOf(agent.chatId) != null);
          }
        });

        test(
          'when their rows are read, '
          'then they tell capacity, tried a minute apart: 17:01, 17:02 and 17:03.',
          () {
            expect(
              [
                for (final agent in agents)
                  (
                    world.interruptionOf(agent.chatId)?.cause,
                    world.interruptionOf(agent.chatId)?.nextTryAt,
                  ),
              ],
              [
                (InterruptionCause.capacity, DateTime.utc(2026, 11, 20, 17, 1)),
                (InterruptionCause.capacity, DateTime.utc(2026, 11, 20, 17, 2)),
                (InterruptionCause.capacity, DateTime.utc(2026, 11, 20, 17, 3)),
              ],
            );
          },
        );

        group(
          'when the clock comes to 17:01, 17:02 and 17:03, a minute at a time,',
          () {
            late List<List<String>> typed;

            setUpAll(() async {
              for (final (index, agent) in agents.indexed) {
                world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, index + 1));
                await until(() => world.typedInto(agent.agentId).isNotEmpty);
              }
              typed = [
                for (final agent in agents) world.typedInto(agent.agentId),
              ];
            });

            test('then each of the three is resumed once, at its minute.', () {
              expect(typed, [
                [resumeNote],
                [resumeNote],
                [resumeNote],
              ]);
            });
          },
        );
      },
    );

    group(
      'Given two Claude agents whose turns ended on Claude at capacity at 17:00, their tries at 17:01 and 17:02, both working again at 17:00:30,',
      () {
        late ResumeWorld world;
        final agents = <({String agentId, int chatId, String path})>[];

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          for (final session in ['busy-one', 'busy-two']) {
            final agent = await world.idleAgent(session);
            agents.add(agent);
            await world.writes(agent.path, [
              claudeApiError(
                'e-$session',
                'API Error: 529 Overloaded. The API is at capacity',
                DateTime.utc(2026, 11, 20, 17),
                error: 'server_error',
              ),
            ]);
            await world.status(agent.agentId, 'error');
            await until(() => world.interruptionOf(agent.chatId) != null);
          }
          world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
          for (final agent in agents) {
            await world.status(agent.agentId, 'working');
          }
        });

        group(
          'when the clock comes to 17:05, both rest, one after the other, and the clock comes to 17:06,',
          () {
            late List<List<String>> at1705;
            late DateTime? secondNext;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5));
              for (final agent in agents) {
                await world.status(agent.agentId, 'idle');
              }
              await until(
                () => world.typedInto(agents.first.agentId).isNotEmpty,
              );
              await until(
                () =>
                    world.interruptionOf(agents.last.chatId)?.nextTryAt !=
                    DateTime.utc(2026, 11, 20, 17, 2),
              );
              secondNext = world.interruptionOf(agents.last.chatId)?.nextTryAt;
              at1705 = [
                for (final agent in agents) world.typedInto(agent.agentId),
              ];
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 6));
              await until(
                () => world.typedInto(agents.last.agentId).isNotEmpty,
              );
            });

            test(
              'then at 17:05 the first gets "Continue where you stopped." alone.',
              () {
                expect(at1705, [
                  [resumeNote],
                  <String>[],
                ]);
              },
            );

            test(
              'then the second is tried a minute after the first went in, at 17:06.',
              () {
                expect(secondNext, DateTime.utc(2026, 11, 20, 17, 6));
              },
            );

            test(
              'then at 17:06 the second gets "Continue where you stopped." too.',
              () {
                expect(world.typedInto(agents.last.agentId), [resumeNote]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
