import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// An agent whose turn ended on a lost connection or capacity resumes on
/// its own (S146; agents.md, Auto resume): "Continue where you stopped."
/// 1, 2, 5, 10 and 15 minutes after each failed try, then every 15
/// minutes; past 6 hours, it waits for you.
void main() {
  withServerpod('Auto resume', (builder, _) {
    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, as Claude\'s API error line tells it, hc saying error,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late Interruption? told;

        setUpAll(() async {
          final clock = FakeClock(DateTime.utc(2026, 11, 20, 17));
          world = await ResumeWorld.start(builder, clock: clock);
          agent = await world.idleAgent('lost-connection');
          await world.writes(agent.path, [
            claudePrompt('p1', 'Reply with one word: second.', clock.now()),
            claudeApiError(
              'e1',
              'API Error: Connection refused — a firewall or proxy may be '
                  'blocking it (ECONNREFUSED)',
              DateTime.utc(2026, 11, 20, 17),
              error: 'server_error',
              apiError: 'connection_failed',
            ),
          ]);
          await world.status(agent.agentId, 'error');
          await until(() => world.interruptionOf(agent.chatId) != null);
          told = world.interruptionOf(agent.chatId);
        });

        test(
          'when its row is read, '
          'then it tells a lost connection since 17:00, no try yet, and the next at 17:01.',
          () {
            expect(
              [told?.cause, told?.since, told?.attempt, told?.nextTryAt],
              [
                InterruptionCause.connection,
                DateTime.utc(2026, 11, 20, 17),
                0,
                DateTime.utc(2026, 11, 20, 17, 1),
              ],
            );
          },
        );

        test(
          'when its row is read, '
          'then its agent\'s error is no stop that needs you.',
          () {
            expect(
              world.chats.list.stopNeedingYou(
                world.chats.list.rowOf(agent.chatId)!,
              ),
              isNull,
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, its transcript read before hc said error,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('transcript-first');
          await world.writes(agent.path, [
            claudeApiError(
              'e1',
              'API Error: Connection refused',
              DateTime.utc(2026, 11, 20, 17),
              error: 'server_error',
              apiError: 'connection_failed',
            ),
          ]);
          await until(() => world.interruptionOf(agent.chatId) != null);
          await world.status(agent.agentId, 'error');
        });

        test(
          'when the clock comes to 17:01, '
          'then "Continue where you stopped." goes into its agent.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
            await until(() => world.typedInto(agent.agentId).isNotEmpty);

            expect(world.typedInto(agent.agentId), [resumeNote]);
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, its next try at 17:01,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('first-try');
          await world.writes(agent.path, [
            claudeApiError(
              'e1',
              'API Error: Connection refused',
              DateTime.utc(2026, 11, 20, 17),
              error: 'server_error',
              apiError: 'connection_failed',
            ),
          ]);
          await world.status(agent.agentId, 'error');
          await until(
            () =>
                world.interruptionOf(agent.chatId)?.nextTryAt ==
                DateTime.utc(2026, 11, 20, 17, 1),
          );
        });

        group('when the clock comes to 17:01,', () {
          late Interruption? told;

          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
            await until(() => world.typedInto(agent.agentId).isNotEmpty);
            await until(
              () => world.interruptionOf(agent.chatId)?.attempt == 1,
            );
            told = world.interruptionOf(agent.chatId);
          });

          test(
            'then "Continue where you stopped." goes into its agent, marked as Ruddr\'s, alone.',
            () {
              expect(world.typedInto(agent.agentId), [resumeNote]);
            },
          );

          test(
            'then its row tells one try, with none next until it ends.',
            () {
              expect([told?.attempt, told?.nextTryAt], [1, null]);
            },
          );
        });
      },
    );

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('backoff');
          await world.writes(agent.path, [
            claudeApiError(
              'e0',
              'API Error: Connection refused',
              DateTime.utc(2026, 11, 20, 17),
              error: 'server_error',
              apiError: 'connection_failed',
            ),
          ]);
          await world.status(agent.agentId, 'error');
          await until(() => world.interruptionOf(agent.chatId) != null);
        });

        group(
          'when each try fails as soon as it goes in, seven times,',
          () {
            final tries = <DateTime?>[];

            setUpAll(() async {
              for (var attempt = 1; attempt <= 7; attempt++) {
                final next = world.interruptionOf(agent.chatId)!.nextTryAt!;
                tries.add(next);
                world.clock.moveTo(next);
                await until(
                  () => world.typedInto(agent.agentId).length == attempt,
                );
                await until(
                  () => world.interruptionOf(agent.chatId)?.attempt == attempt,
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
              tries.add(world.interruptionOf(agent.chatId)?.nextTryAt);
            });

            test(
              'then the tries come 1, 2, 5, 10 and 15 minutes after each failure, then every 15 minutes: 17:01, 17:03, 17:08, 17:18, 17:33, 17:48, 18:03, and next 18:18.',
              () {
                expect(tries, [
                  DateTime.utc(2026, 11, 20, 17, 1),
                  DateTime.utc(2026, 11, 20, 17, 3),
                  DateTime.utc(2026, 11, 20, 17, 8),
                  DateTime.utc(2026, 11, 20, 17, 18),
                  DateTime.utc(2026, 11, 20, 17, 33),
                  DateTime.utc(2026, 11, 20, 17, 48),
                  DateTime.utc(2026, 11, 20, 18, 3),
                  DateTime.utc(2026, 11, 20, 18, 18),
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, tried at 17:01,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await world.idleAgent('through');
          await world.writes(agent.path, [
            claudeApiError(
              'e1',
              'API Error: Connection refused',
              DateTime.utc(2026, 11, 20, 17),
              error: 'server_error',
              apiError: 'connection_failed',
            ),
          ]);
          await world.status(agent.agentId, 'error');
          await until(() => world.interruptionOf(agent.chatId) != null);
          world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
          await until(() => world.interruptionOf(agent.chatId)?.attempt == 1);
        });

        test(
          'when its turn ends with its words, as it got through, '
          'then its row tells no interruption.',
          () async {
            await world.status(agent.agentId, 'working');
            await world.writes(agent.path, [
              claudePrompt('n1', resumeNote, DateTime.utc(2026, 11, 20, 17, 1)),
              claudeReply(
                'r1',
                'second',
                DateTime.utc(2026, 11, 20, 17, 1, 5),
                tokens: 2000,
              ),
              claudeTurnEnd('end', DateTime.utc(2026, 11, 20, 17, 1, 6)),
            ]);
            await world.status(agent.agentId, 'idle');
            await until(() => world.interruptionOf(agent.chatId) == null);

            expect(world.interruptionOf(agent.chatId), isNull);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
