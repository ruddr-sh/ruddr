import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart' show FakeHcError;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/held_sessions.dart';
import 'support/resume_world.dart';

/// A resume going in (S146; agents.md, Auto resume): its try counts as it
/// goes in, before hc answers its typing, so what its turn tells meanwhile,
/// a failure or its end, stands once hc answers, and across a restart; its
/// agent is looked at again right before it's typed, so one that started
/// working or waits on an Allow? meanwhile gets nothing; and a try hc
/// refuses counts for nothing, its chat changed meanwhile or not.
void main() {
  withServerpod('Auto resume, hc answering late', (builder, _) {
    /// [world]'s Claude agent of [session], whose turn ended on a lost
    /// connection at 17:00, hc saying error, its resume typed at 17:01 and
    /// hc's answer to it held until [answer] completes.
    Future<({String agentId, int chatId, String path})> resumedAt1701(
      ResumeWorld world,
      String session,
      Completer<void> answer,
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
      world.chats.terminals.answeringSend = (_, text) =>
          text == resumeNote ? answer.future : null;
      addTearDown(() {
        if (!answer.isCompleted) answer.complete();
      });
      world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
      await until(() => world.typedInto(agent.agentId).isNotEmpty);
      return agent;
    }

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, its resume typed at 17:01, and hc not answering it yet,',
      () {
        late Completer<void> answer;
        late ResumeWorld first;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          answer = Completer<void>();
          first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await resumedAt1701(first, 'fails-first', answer);
        });

        group(
          'when its resumed turn fails at once, on a lost connection at 17:01, hc answers after it, and the server starts again at 17:02,',
          () {
            late ResumeWorld world;

            setUpAll(() async {
              await first.writes(agent.path, [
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
                    first.interruptionOf(agent.chatId)?.lastAt ==
                    DateTime.utc(2026, 11, 20, 17, 1),
              );
              answer.complete();
              first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
              await first.close();
              world = await ResumeWorld.start(
                builder,
                clock: first.clock,
                core: first.chats.core,
                terminals: first.chats.terminals,
              );
            });

            test(
              'then its row tells its next try at 17:03, two minutes after the failed try.',
              () {
                expect(
                  world.interruptionOf(agent.chatId)?.nextTryAt,
                  DateTime.utc(2026, 11, 20, 17, 3),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, its resume typed at 17:01, and hc not answering it yet,',
      () {
        late Completer<void> answer;
        late ResumeWorld first;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          answer = Completer<void>();
          first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await resumedAt1701(first, 'ends-first', answer);
        });

        group(
          'when its resumed turn ends with its words at 17:01, hc answers after it, and the server starts again at 17:02,',
          () {
            late ResumeWorld world;

            setUpAll(() async {
              await first.status(agent.agentId, 'working');
              await first.writes(agent.path, [
                claudeReply(
                  'r1',
                  'second',
                  DateTime.utc(2026, 11, 20, 17, 1, 5),
                  tokens: 2000,
                ),
                claudeTurnEnd('end', DateTime.utc(2026, 11, 20, 17, 1, 6)),
              ]);
              await first.status(agent.agentId, 'idle');
              await until(() => first.interruptionOf(agent.chatId) == null);
              answer.complete();
              first.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
              await first.close();
              world = await ResumeWorld.start(
                builder,
                clock: first.clock,
                core: first.chats.core,
                terminals: first.chats.terminals,
              );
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
          agent = await world.dueBehindLogin(sessions, 'starts-working');
        });

        group(
          'when its agent starts working before the check\'s write goes through, and auto resume stops, after what it was doing,',
          () {
            setUpAll(() async {
              await world.status(agent.agentId, 'working');
              sessions.release();
              await world.resume.close();
            });

            test('then nothing is typed into it while it works.', () {
              expect(world.typedInto(agent.agentId), isEmpty);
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
          agent = await world.dueBehindLogin(sessions, 'asks-allow');
        });

        group(
          'when an Allow? of its agent\'s comes before the check\'s write goes through, and auto resume stops, after what it was doing,',
          () {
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
                    world.chats.agents
                        .agentOf(agent.chatId)
                        ?.pendingApprovals
                        .length ==
                    1,
              );
              sessions.release();
              await world.resume.close();
            });

            test('then nothing is typed into it while its Allow? waits.', () {
              expect(world.typedInto(agent.agentId), isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn ended on a lost connection at 17:00, its resume typed at 17:01, and hc not answering it yet,',
      () {
        late Completer<void> answer;
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUpAll(() async {
          answer = Completer<void>();
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
          );
          agent = await resumedAt1701(world, 'refused-renamed', answer);
        });

        group(
          'when its chat is renamed, hc refuses the resume after it, and auto resume stops, after what it was doing,',
          () {
            late Interruption? told;

            setUpAll(() async {
              await world.chats.agents.rename(agent.chatId, 'Parser');
              answer.completeError(FakeHcError('blocked', 'input refused'));
              await world.resume.close();
              told = world.interruptionOf(agent.chatId);
            });

            test(
              'then its try counts for nothing, and is due again: no try yet, its next at 17:01.',
              () {
                expect(
                  [told?.attempt, told?.nextTryAt],
                  [0, DateTime.utc(2026, 11, 20, 17, 1)],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
