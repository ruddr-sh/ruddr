import 'dart:convert';

import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_clock.dart';
import 'support/held_sessions.dart';
import 'support/resume_world.dart';

/// What auto resume never does (S146; agents.md, Auto resume): resume an
/// agent you paused, archived or Pause all holds, whose interruption goes,
/// a try waiting its turn then too; or type into one that works, or that
/// waits on an Allow?.
void main() {
  withServerpod('Auto resume never', (builder, _) {
    /// [world]'s Claude agent, of session [session], whose turn ended on a
    /// lost connection at 17:00, hc saying error, its next try at 17:01.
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
      await until(
        () =>
            world.interruptionOf(agent.chatId)?.nextTryAt ==
            DateTime.utc(2026, 11, 20, 17, 1),
      );
      return agent;
    }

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
          agent = await lostAt1700(world, 'paused');
        });

        group('when you pause it at 17:00:30,', () {
          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
            await world.chats.pause(agent.chatId, session: 'paused');
            await until(() => world.interruptionOf(agent.chatId) == null);
          });

          test('then its row tells no interruption.', () {
            expect(world.interruptionOf(agent.chatId), isNull);
          });

          test('then no try waits on the clock.', () {
            expect(world.clock.waiting, isEmpty);
          });
        });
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
          agent = await lostAt1700(world, 'archived');
        });

        group('when you archive its chat at 17:00:30,', () {
          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
            await world.chats.agents.markArchived([
              agent.chatId,
            ], at: DateTime.utc(2026, 11, 20, 17, 0, 30));
            await until(() => world.interruptionOf(agent.chatId) == null);
          });

          test('then its row tells no interruption.', () {
            expect(world.interruptionOf(agent.chatId), isNull);
          });

          test('then no try waits on the clock.', () {
            expect(world.clock.waiting, isEmpty);
          });
        });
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
          agent = await lostAt1700(world, 'pause-all');
        });

        group('when Pause all holds it at 17:00:30,', () {
          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 0, 30));
            await world.chats.agents.takePauseMarks(
              [agent.chatId],
              by: world.chats.agents.newPauseOperation('pause-all'),
              held: true,
            );
            await until(() => world.interruptionOf(agent.chatId) == null);
          });

          test('then its row tells no interruption.', () {
            expect(world.interruptionOf(agent.chatId), isNull);
          });

          test('then no try waits on the clock.', () {
            expect(world.clock.waiting, isEmpty);
          });
        });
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
          agent = await lostAt1700(world, 'working');
        });

        group('when it works at 17:01,', () {
          late List<Object> atTheTry;

          setUpAll(() async {
            await world.status(agent.agentId, 'working');
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
            atTheTry = [
              world.chats.agents.unansweredIn(agent.agentId),
              world.typedInto(agent.agentId),
            ];
          });

          test(
            'then nothing goes into it as its try comes: no typing under way, none typed.',
            () {
              expect(atTheTry, [0, isEmpty]);
            },
          );
        });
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
          agent = await lostAt1700(world, 'allow');
        });

        group(
          'when an Allow? of its waits at 17:01, and is answered at 17:02,',
          () {
            late List<Object> atTheTry;

            setUpAll(() async {
              final ask =
                  'ruddr.ask.a${DateTime.now().microsecondsSinceEpoch}000';
              world.chats.terminals.label(agent.agentId, {
                ask: jsonEncode({
                  'tool': 'Bash',
                  'what': 'git push origin fix',
                }),
              });
              await until(
                () =>
                    world
                        .chats
                        .agents
                        .agents[agent.agentId]
                        ?.pendingApprovals
                        .length ==
                    1,
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
              atTheTry = [
                world.chats.agents.unansweredIn(agent.agentId),
                world.typedInto(agent.agentId),
              ];
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
              world.chats.terminals.label(agent.agentId, {ask: ''});
              await until(() => world.typedInto(agent.agentId).isNotEmpty);
            });

            test(
              'then nothing goes into it while the Allow? waits: no typing under way, none typed.',
              () {
                expect(atTheTry, [0, isEmpty]);
              },
            );

            test(
              'then "Continue where you stopped." goes in once it is answered.',
              () {
                expect(world.typedInto(agent.agentId), [resumeNote]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, whose try comes at 17:01 while another agent\'s refused login has its check held opening,',
      () {
        late ResumeWorld world;
        late HeldSessions sessions;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          sessions = HeldSessions(builder);
          addTearDown(sessions.release);
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
            decisionSessions: sessions.call,
          );
          agent = await world.dueBehindLogin(sessions, 'archived-behind');
        });

        group(
          'when you archive its chat before the check\'s write goes through, and auto resume stops, after what it was doing,',
          () {
            setUpAll(() async {
              await world.chats.agents.markArchived([
                agent.chatId,
              ], at: DateTime.utc(2026, 11, 20, 17, 1));
              sessions.release();
              await world.resume.close();
            });

            test('then nothing is typed into it.', () {
              expect(world.typedInto(agent.agentId), isEmpty);
            });

            test('then its row tells no interruption.', () {
              expect(world.interruptionOf(agent.chatId), isNull);
            });
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, whose try comes at 17:01 while another agent\'s refused login has its check held opening,',
      () {
        late ResumeWorld world;
        late HeldSessions sessions;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          sessions = HeldSessions(builder);
          addTearDown(sessions.release);
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
            decisionSessions: sessions.call,
          );
          agent = await world.dueBehindLogin(sessions, 'pause-all-behind');
        });

        group(
          'when Pause all holds it before the check\'s write goes through, and auto resume stops, after what it was doing,',
          () {
            setUpAll(() async {
              await world.chats.agents.takePauseMarks(
                [agent.chatId],
                by: world.chats.agents.newPauseOperation('pause-all'),
                held: true,
              );
              sessions.release();
              await world.resume.close();
            });

            test('then nothing is typed into it.', () {
              expect(world.typedInto(agent.agentId), isEmpty);
            });

            test('then its row tells no interruption.', () {
              expect(world.interruptionOf(agent.chatId), isNull);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
