import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:ruddr_server/src/transcripts/chat_tail.dart'
    show TailTurnFailed;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// Auto resume across a restart, and yours (S146; agents.md, Auto resume):
/// a pending try is kept and taken up after the server starts, those whose
/// time passed meanwhile now, a minute apart by cause; Resume and Resume
/// all now try at once, a minute apart by cause.
void main() {
  withServerpod(
    'Auto resume across a restart, and yours',
    (builder, _) {
      /// [world]'s Claude agent of session [session], whose turn ended on a
      /// lost connection at 17:00, hc saying error.
      Future<({String agentId, int chatId, String path})> lostAt1700(
        ResumeWorld world,
        String session,
      ) async {
        final agent = await world.idleAgent(session);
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
        return agent;
      }

      group(
        'Given a Claude agent whose turn ended on a lost connection at 17:00, its next try at 17:01, and the server stopped at 17:00:30,',
        () {
          late ResumeWorld first;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            first = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            );
            agent = await lostAt1700(first, 'restart');
            first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
            await first.close();
          });

          group(
            'when it starts again, on the same hc and rows, and the clock comes to 17:01,',
            () {
              late ResumeWorld world;
              late Interruption? told;

              setUpAll(() async {
                world = await ResumeWorld.start(
                  builder,
                  clock: first.clock,
                  core: first.chats.core,
                  terminals: first.chats.terminals,
                );
                told = world.interruptionOf(agent.chatId);
                world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
                await until(() => world.typedInto(agent.agentId).isNotEmpty);
              });

              test(
                'then as it started, the chat\'s row still told a lost connection, its next try at 17:01.',
                () {
                  expect(
                    [told?.cause, told?.nextTryAt],
                    [
                      InterruptionCause.connection,
                      DateTime.utc(2026, 11, 20, 17, 1),
                    ],
                  );
                },
              );

              test(
                'then at 17:01 "Continue where you stopped." goes into its agent.',
                () {
                  expect(world.typedInto(agent.agentId), [resumeNote]);
                },
              );
            },
          );
        },
      );

      group(
        'Given two Claude agents whose turns ended on Claude at capacity at 17:00, their tries at 17:01 and 17:02, and the server stopped at 17:00:30,',
        () {
          late ResumeWorld first;
          late ({String agentId, int chatId, String path}) one;
          late ({String agentId, int chatId, String path}) two;

          setUpAll(() async {
            first = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            );
            for (final session in ['overdue-one', 'overdue-two']) {
              final agent = await first.idleAgent(session);
              await first.writes(agent.path, [
                claudeApiError(
                  'e1',
                  'API Error: 529 Overloaded. The API is at capacity',
                  DateTime.utc(2026, 11, 20, 17),
                  error: 'server_error',
                ),
              ]);
              await first.status(agent.agentId, 'error');
              await until(() => first.interruptionOf(agent.chatId) != null);
              if (session == 'overdue-one') {
                one = agent;
              } else {
                two = agent;
              }
            }
            first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
            await first.close();
          });

          group(
            'when it starts again at 17:10, on the same hc and rows, hc\'s first snapshot coming once its auto resume has started, '
            'and the clock comes to 17:11,',
            () {
              late ResumeWorld world;
              late List<List<String>> at1710;
              late DateTime? secondNext;

              setUpAll(() async {
                first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 10));
                final core = first.chats.core..holdSubscribeReply = true;
                world = await ResumeWorld.start(
                  builder,
                  clock: first.clock,
                  core: core,
                  terminals: first.chats.terminals,
                  waitsForHc: false,
                );
                await until(() => core.subscribers.isNotEmpty);
                core.holdSubscribeReply = false;
                for (final client in core.subscribers) {
                  client.drop();
                }
                await until(() => world.typedInto(one.agentId).isNotEmpty);
                await until(
                  () =>
                      world.interruptionOf(two.chatId)?.nextTryAt !=
                      DateTime.utc(2026, 11, 20, 17, 2),
                );
                secondNext = world.interruptionOf(two.chatId)?.nextTryAt;
                at1710 = [
                  world.typedInto(one.agentId),
                  world.typedInto(two.agentId),
                ];
                world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 11));
                await until(() => world.typedInto(two.agentId).isNotEmpty);
              });

              test(
                'then at 17:10 the first gets "Continue where you stopped." alone.',
                () {
                  expect(at1710, [
                    [resumeNote],
                    <String>[],
                  ]);
                },
              );

              test('then the second is tried a minute after it, at 17:11.', () {
                expect(secondNext, DateTime.utc(2026, 11, 20, 17, 11));
              });

              test(
                'then at 17:11 the second gets "Continue where you stopped." too.',
                () {
                  expect(world.typedInto(two.agentId), [resumeNote]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent whose turn ended on a lost connection at 17:00, its tries given up after 3 minutes, its try at 17:01 failing at once,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
              giveUpAfter: const Duration(minutes: 3),
            );
            agent = await lostAt1700(world, 'resume-yours');
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
            await until(() => world.interruptionOf(agent.chatId)?.attempt == 1);
            await until(() => world.typedInto(agent.agentId).isNotEmpty);
            // Its note's line, then its failure (S207).
            await world.writes(agent.path, [
              claudePrompt('n1', resumeNote, DateTime.utc(2026, 11, 20, 17, 1)),
              claudeApiError(
                'e2',
                'API Error: Connection refused',
                DateTime.utc(2026, 11, 20, 17, 1),
                error: 'server_error',
                apiError: 'connection_failed',
              ),
            ]);
            await until(
              () =>
                  world.interruptionOf(agent.chatId)?.lastAt ==
                  DateTime.utc(2026, 11, 20, 17, 1),
            );
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 3));
            await until(
              () =>
                  world.interruptionOf(agent.chatId)?.waitsForYouSince ==
                  DateTime.utc(2026, 11, 20, 17, 3),
            );
          });

          group('when you resume it at 17:10,', () {
            late Interruption? told;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 10));
              await world.resume.resumeNow(agent.chatId);
              told = world.interruptionOf(agent.chatId);
              await until(() => world.typedInto(agent.agentId).length == 2);
            });

            test(
              'then its row told its next try at 17:10, its run counted from 17:10, waiting for you no more.',
              () {
                expect(
                  [told?.nextTryAt, told?.since, told?.waitsForYouSince],
                  [
                    DateTime.utc(2026, 11, 20, 17, 10),
                    DateTime.utc(2026, 11, 20, 17, 10),
                    null,
                  ],
                );
              },
            );

            test(
              'then "Continue where you stopped." goes into its agent again.',
              () {
                expect(world.typedInto(agent.agentId), [
                  resumeNote,
                  resumeNote,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given two Claude agents whose turns ended on a lost connection at 17:00, their next tries at 17:01 and 17:02,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) first;
          late ({String agentId, int chatId, String path}) second;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            );
            first = await lostAt1700(world, 'all-first');
            second = await lostAt1700(world, 'all-second');
          });

          group('when you resume all now, at 17:00:30,', () {
            late List<int> tried;
            late List<DateTime?> next;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
              tried = await world.resume.resumeAll();
              next = [
                world.interruptionOf(first.chatId)?.nextTryAt,
                world.interruptionOf(second.chatId)?.nextTryAt,
              ];
            });

            test('then both chats are tried, the first first.', () {
              expect(tried, [first.chatId, second.chatId]);
            });

            test(
              'then their rows told their tries a minute apart, from now: 17:00:30 and 17:01:30.',
              () {
                expect(next, [
                  DateTime.utc(2026, 11, 20, 17, 0, 30),
                  DateTime.utc(2026, 11, 20, 17, 1, 30),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given two idle Claude agents as the server stopped at 17:00, '
        'and the terminal of one, "restart-lost", gone with that stop,',
        () {
          late ResumeWorld first;
          late ({String agentId, int chatId, String path}) lost;
          late ({String agentId, int chatId, String path}) live;

          setUpAll(() async {
            first = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            );
            lost = await first.idleAgent('restart-lost');
            live = await first.idleAgent('restart-live');
            await first.close();
            first.chats.terminals.finishedAway(
              lost.agentId,
              reason: 'stopped_by_restart',
            );
          });

          group(
            'when it starts again, its read of "restart-lost"\'s choices waiting, '
            'and the other\'s turn ending on Claude at capacity at 17:00 before that read returns, '
            'and the read then returning,',
            () {
              late ResumeWorld world;

              setUpAll(() async {
                final core = first.chats.core..holdSubscribeReply = true;
                world = await ResumeWorld.start(
                  builder,
                  clock: first.clock,
                  core: core,
                  terminals: first.chats.terminals,
                  waitsForHc: false,
                );
                final reading = Completer<void>();
                final returns = Completer<void>();
                addTearDown(() {
                  if (!returns.isCompleted) returns.complete();
                });
                world.chats.agents.launchInTranscript =
                    (chatId, {after, since}) async {
                      if (chatId == lost.chatId) {
                        if (!reading.isCompleted) reading.complete();
                        await untilDone(returns.future, 'that read let go');
                      }
                      return world.chats.transcripts.launchIn(
                        chatId,
                        after: after,
                        since: since,
                      );
                    };
                await until(() => core.subscribers.isNotEmpty);
                core.holdSubscribeReply = false;
                for (final client in core.subscribers) {
                  client.drop();
                }
                await untilDone(
                  reading.future,
                  'the read of "restart-lost"\'s choices',
                );
                await until(
                  () => world.chats.list.transcriptsRead(live.chatId),
                );
                final failed = world.chats.list.tailEvents.firstWhere(
                  (told) =>
                      told.chatId == live.chatId &&
                      told.event is TailTurnFailed,
                );
                await world.writes(live.path, [
                  claudeApiError(
                    'capacity',
                    'API Error: 529 Overloaded. The API is at capacity',
                    DateTime.utc(2026, 11, 20, 17),
                    error: 'server_error',
                  ),
                ]);
                await world.status(live.agentId, 'error');
                await failed;
                returns.complete();
                await until(() => world.interruptionOf(live.chatId) != null);
              });

              test('then the other\'s next try is at 17:01.', () {
                expect(
                  world.interruptionOf(live.chatId)?.nextTryAt,
                  DateTime.utc(2026, 11, 20, 17, 1),
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
