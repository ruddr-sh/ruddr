import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:ruddr_server/src/transcripts/chat_tail.dart'
    show TailTurnFailed;
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart' show grokReply, grokTurn, grokUser;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/held_sessions.dart';
import 'support/resume_world.dart';

/// A login that stops agents (S146; agents.md, Auto resume): the first it
/// stops opens one check, "Log Claude in"; every agent it stopped resumes
/// once a later turn of that vendor gets through, its login's file
/// changes, or you answer the check, which then settles itself.
void main() {
  withServerpod('Auto resume after a login', (builder, _) {
    /// A scratch folder, gone after the test or group that made it.
    Future<String> scratch(String prefix) async {
      final folder = await Directory.systemTemp.createTemp(prefix);
      addTearDown(() => folder.delete(recursive: true));
      return folder.path;
    }

    group(
      'Given two Claude agents of one project whose turns ended on a refused login at 17:00, and a third Claude agent idle there,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) first;
        late ({String agentId, int chatId, String path}) second;
        late ({String agentId, int chatId, String path}) third;
        late int projectId;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
          );
          final folder = await scratch('login-project.');
          first = await world.idleAgent('login-first', cwd: folder);
          second = await world.idleAgent('login-second', cwd: folder);
          third = await world.idleAgent('login-third', cwd: folder);
          projectId = world.chats.agents.chat(first.chatId)!.projectId!;
          for (final stopped in [first, second]) {
            await world.writes(stopped.path, [
              claudeApiError(
                'auth-${stopped.chatId}',
                'Invalid API key · Fix external API key',
                DateTime.utc(2026, 11, 20, 17),
                error: 'authentication_failed',
              ),
            ]);
            await world.status(stopped.agentId, 'error');
            await until(() => world.interruptionOf(stopped.chatId) != null);
          }
        });

        test(
          'when the project\'s checks are read, '
          'then one, "Log Claude in", waits for you, in the first agent\'s chat.',
          () {
            final check = world.decisions!.decisionIn(projectId, 'login/c1');
            expect(
              [
                check?.kind,
                check?.state,
                check?.chatId,
                world.decisions!.decisionIn(projectId, 'login/c2'),
              ],
              [
                DecisionKind.check,
                DecisionState.waiting,
                first.chatId,
                null,
              ],
            );
          },
        );

        test(
          'when their rows are read, '
          'then both tell a login, with no next try.',
          () {
            expect(
              [
                for (final stopped in [first, second])
                  (
                    world.interruptionOf(stopped.chatId)?.cause,
                    world.interruptionOf(stopped.chatId)?.nextTryAt,
                  ),
              ],
              [
                (InterruptionCause.login, null),
                (InterruptionCause.login, null),
              ],
            );
          },
        );

        group('when the third agent\'s turn gets through at 17:05,', () {
          late List<List<String>> atFive;
          late DateTime? secondNext;

          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5));
            await world.status(third.agentId, 'working');
            await world.writes(third.path, [
              claudeReply(
                'r1',
                'Done.',
                DateTime.utc(2026, 11, 20, 17, 5),
                tokens: 2000,
              ),
              claudeTurnEnd('end', DateTime.utc(2026, 11, 20, 17, 5)),
            ]);
            await world.status(third.agentId, 'idle');
            await until(() => world.typedInto(first.agentId).isNotEmpty);
            await until(
              () => world.interruptionOf(second.chatId)?.nextTryAt != null,
            );
            secondNext = world.interruptionOf(second.chatId)?.nextTryAt;
            atFive = [
              world.typedInto(first.agentId),
              world.typedInto(second.agentId),
            ];
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 6));
            await until(() => world.typedInto(second.agentId).isNotEmpty);
            await until(
              () =>
                  world.decisions!.decisionIn(projectId, 'login/c1')?.state ==
                  DecisionState.settled,
            );
          });

          test(
            'then at 17:05 the first gets "Continue where you stopped.", and the second waits.',
            () {
              expect(atFive, [
                [resumeNote],
                <String>[],
              ]);
            },
          );

          test('then the second is tried a minute after, at 17:06.', () {
            expect(secondNext, DateTime.utc(2026, 11, 20, 17, 6));
          });

          test(
            'then at 17:06 the second gets "Continue where you stopped." too.',
            () {
              expect(world.typedInto(second.agentId), [resumeNote]);
            },
          );

          test('then the check is settled.', () {
            expect(
              world.decisions!.decisionIn(projectId, 'login/c1')?.state,
              DecisionState.settled,
            );
          });
        });
      },
    );

    group(
      'Given two Claude agents of one project whose turns ended on a refused login at 17:00, its check in the first\'s chat, the first\'s next turn ending on a lost connection at 17:05, and a third Claude agent idle there,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) first;
        late ({String agentId, int chatId, String path}) second;
        late ({String agentId, int chatId, String path}) third;
        late int projectId;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
          );
          final folder = await scratch('login-handed.');
          first = await world.idleAgent('handed-first', cwd: folder);
          second = await world.idleAgent('handed-second', cwd: folder);
          third = await world.idleAgent('handed-third', cwd: folder);
          projectId = world.chats.agents.chat(first.chatId)!.projectId!;
          for (final stopped in [first, second]) {
            await world.writes(stopped.path, [
              claudeApiError(
                'auth-${stopped.chatId}',
                'Invalid API key · Fix external API key',
                DateTime.utc(2026, 11, 20, 17),
                error: 'authentication_failed',
              ),
            ]);
            await world.status(stopped.agentId, 'error');
            await until(() => world.interruptionOf(stopped.chatId) != null);
          }
          world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5));
          await world.writes(first.path, [
            claudeApiError(
              'lost-${first.chatId}',
              'API Error: Connection refused',
              DateTime.utc(2026, 11, 20, 17, 5),
              error: 'server_error',
              apiError: 'connection_failed',
            ),
          ]);
          await until(
            () =>
                world.interruptionOf(first.chatId)?.cause ==
                InterruptionCause.connection,
          );
        });

        group('when the third agent\'s turn gets through at 17:05:30,', () {
          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5, 30));
            await world.status(third.agentId, 'working');
            await world.writes(third.path, [
              claudeReply(
                'r1',
                'Done.',
                DateTime.utc(2026, 11, 20, 17, 5, 30),
                tokens: 2000,
              ),
              claudeTurnEnd('end', DateTime.utc(2026, 11, 20, 17, 5, 30)),
            ]);
            await world.status(third.agentId, 'idle');
            await until(() => world.typedInto(second.agentId).isNotEmpty);
            await until(
              () =>
                  world.decisions!.decisionIn(projectId, 'login/c1')?.state ==
                  DecisionState.settled,
            );
          });

          test(
            'then the second, which still waited on the login, gets "Continue where you stopped.".',
            () {
              expect(world.typedInto(second.agentId), [resumeNote]);
            },
          );

          test(
            'then the check is settled, the first waiting on its connection alone.',
            () {
              expect(
                [
                  world.decisions!.decisionIn(projectId, 'login/c1')?.state,
                  world.interruptionOf(first.chatId)?.cause,
                ],
                [DecisionState.settled, InterruptionCause.connection],
              );
            },
          );
        });
      },
    );

    group(
      'Given three Claude agents of one project, and the decisions\' writes held,',
      () {
        late ResumeWorld world;
        late HeldSessions sessions;
        late List<({String agentId, int chatId, String path})> agents;
        late int projectId;

        setUpAll(() async {
          sessions = HeldSessions(builder);
          addTearDown(sessions.release);
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
            decisionSessions: sessions.call,
          );
          final folder = await scratch('login-race.');
          agents = [
            for (final session in ['race-a', 'race-b', 'race-c'])
              await world.idleAgent(session, cwd: folder),
          ];
          projectId = world.chats.agents.chat(agents.first.chatId)!.projectId!;
          sessions.hold();
        });

        group(
          'when the first turn ends on a refused login at 17:00, its check held opening, the other two after it, read while it\'s held, and the decisions let go,',
          () {
            setUpAll(() async {
              final failed = <int>{};
              final listening = world.chats.list.tailEvents.listen((told) {
                if (told.event is TailTurnFailed) failed.add(told.chatId);
              });
              addTearDown(listening.cancel);
              String refused(int chatId) => claudeApiError(
                'auth-$chatId',
                'Invalid API key · Fix external API key',
                DateTime.utc(2026, 11, 20, 17),
                error: 'authentication_failed',
              );
              await world.writes(agents[0].path, [refused(agents[0].chatId)]);
              await sessions.held;
              for (final agent in agents.skip(1)) {
                await world.writes(agent.path, [refused(agent.chatId)]);
              }
              await until(
                () => failed.containsAll([
                  for (final agent in agents.skip(1)) agent.chatId,
                ]),
              );
              sessions.release();
              await until(
                () => agents.every(
                  (agent) =>
                      world.interruptionOf(agent.chatId)?.cause ==
                      InterruptionCause.login,
                ),
              );
            });

            test('then one check, "Log Claude in", opens for them.', () {
              expect(
                [
                  world.decisions!.decisionIn(projectId, 'login/c1')?.state,
                  world.decisions!.decisionIn(projectId, 'login/c2'),
                ],
                [DecisionState.waiting, null],
              );
            });
          },
        );
      },
    );

    group(
      'Given a Claude coordinator whose turn ended on a refused login at 17:00, its check "Log Claude in" answered Done, settled, and its agent resumed,',
      () {
        late ResumeWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
          );
          final decisions = world.decisionWorld!;
          coordinator = await decisions.coordinatorOf('login-owned');
          final path = await decisions.recordFor(
            coordinator,
            [],
            session: 'login-owned',
          );
          await world.status(coordinator.agent.id, 'idle');
          await world.writes(path, [
            claudeApiError(
              'auth',
              'Invalid API key · Fix external API key',
              DateTime.utc(2026, 11, 20, 17),
              error: 'authentication_failed',
            ),
          ]);
          await world.status(coordinator.agent.id, 'error');
          await until(
            () => world.interruptionOf(coordinator.chatId)?.checkId != null,
          );
          final check = world.interruptionOf(coordinator.chatId)!.checkId!;
          world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5));
          await world.decisions!.answer(check, version: 1, options: []);
          await until(
            () => world.typedInto(coordinator.agent.id).contains(resumeNote),
          );
        });

        group(
          'when the decisions start again, and you note A "Docked." on a decision its agent opens then,',
          () {
            late String given;

            setUpAll(() async {
              final decisions = world.decisionWorld!;
              await decisions.restart();
              await decisions.decisions.open(
                coordinator.token,
                topic: 'layout',
                kind: DecisionKind.one,
                waits: true,
                markdown: '# Which layout?\n## A. Docked',
              );
              final row = (await decisions.rowsOf(
                coordinator,
              )).singleWhere((row) => row.topic == 'layout');
              await decisions.decisions.note(
                row.id!,
                version: 1,
                pin: 'A',
                text: 'Docked.',
              );
              given = await decisions.nextWatch(coordinator);
            });

            test(
              'then what is typed into it is that note alone: the check was never its.',
              () {
                expect(given, 'layout/p1 note n1 on A · “Docked.”');
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude coordinator whose turn ended on a refused login at 17:00, and its check "Log Claude in" open in its chat,',
      () {
        late ResumeWorld world;
        late Teammate coordinator;
        late int check;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
          );
          final decisions = world.decisionWorld!;
          coordinator = await decisions.coordinatorOf('login-noted');
          final path = await decisions.recordFor(
            coordinator,
            [],
            session: 'login-noted',
          );
          await world.status(coordinator.agent.id, 'idle');
          await world.writes(path, [
            claudeApiError(
              'auth',
              'Invalid API key · Fix external API key',
              DateTime.utc(2026, 11, 20, 17),
              error: 'authentication_failed',
            ),
          ]);
          await world.status(coordinator.agent.id, 'error');
          await until(
            () => world.interruptionOf(coordinator.chatId)?.checkId != null,
          );
          check = world.interruptionOf(coordinator.chatId)!.checkId!;
        });

        group(
          'when you note "Logged in again" on its check at 17:02, answer it Done at 17:05, its agent, resumed, works, you note "The login is confirmed" at 17:06 as it works, and it then rests,',
          () {
            late List<String> asItWorked;
            late List<String> atItsRest;

            setUpAll(() async {
              final decisions = world.decisions!;
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 2));
              await decisions.note(
                check,
                version: 1,
                pin: 'q',
                text: 'Logged in again',
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5));
              await decisions.answer(check, version: 1, options: []);
              await until(
                () =>
                    world.typedInto(coordinator.agent.id).contains(resumeNote),
              );
              await world.status(coordinator.agent.id, 'working');
              await world.chats.agents.until(
                coordinator.chatId,
                (record) =>
                    record.openMove == null && record.liveTurns.isNotEmpty,
              );
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 6));
              await decisions.note(
                check,
                version: 1,
                pin: 'q',
                text: 'The login is confirmed',
              );
              // The note's own typing, were it to go in now, began before
              // its decision's next read, and ends with hc's answer.
              await untilDone(
                decisions.get(check).first,
                'a read of its check',
              );
              await until(() => !decisions.typingInto(coordinator.chatId));
              asItWorked = world.typedInto(coordinator.agent.id);
              await world.status(coordinator.agent.id, 'idle');
              await until(
                () => world
                    .typedInto(coordinator.agent.id)
                    .any((text) => text.startsWith('<ruddr-watch>')),
              );
              await until(() => !decisions.typingInto(coordinator.chatId));
              atItsRest = world.typedInto(coordinator.agent.id);
            });

            test(
              'then only "Continue where you stopped." goes in as it works.',
              () {
                expect(asItWorked, [resumeNote]);
              },
            );

            test(
              'then at its rest your two notes\' lines follow it, in one message, its Done never.',
              () {
                expect(atItsRest, [
                  resumeNote,
                  '<ruddr-watch>\n'
                      'login/c1 note n1 on the question · “Logged in again”\n'
                      'login/c1 note n3 on the question · “The login is confirmed”\n'
                      '</ruddr-watch>',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent whose turn ended on a refused login at 17:00, and Claude\'s login file not there,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late String login;

        setUpAll(() async {
          login = '${await scratch('claude-home.')}/.credentials.json';
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
            loginFiles: {AgentKind.claude: login},
          );
          agent = await world.idleAgent('login-file');
          await world.writes(agent.path, [
            claudeApiError(
              'auth',
              'Invalid API key · Fix external API key',
              DateTime.utc(2026, 11, 20, 17),
              error: 'authentication_failed',
            ),
          ]);
          await world.status(agent.agentId, 'error');
          await until(() => world.interruptionOf(agent.chatId) != null);
        });

        group(
          'when you log in at 17:05, its file written, and the clock comes to 17:05:30,',
          () {
            late int projectId;

            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5));
              await File(login).writeAsString('{"claudeAiOauth": {}}');
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5, 30));
              await until(() => world.typedInto(agent.agentId).isNotEmpty);
              projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
              await until(
                () =>
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state ==
                    DecisionState.settled,
              );
            });

            test(
              'then "Continue where you stopped." goes into its agent.',
              () {
                expect(world.typedInto(agent.agentId), [resumeNote]);
              },
            );

            test('then its check is settled.', () {
              expect(
                world.decisions!.decisionIn(projectId, 'login/c1')?.state,
                DecisionState.settled,
              );
            });
          },
        );
      },
    );

    group(
      'Given a Codex agent whose turn ended on a login its API refused, at 17:00,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
          );
          agent = await world.idleAgent('codex-login', kind: AgentKind.codex);
          await world.writes(agent.path, [
            codexFailedEnd(DateTime.utc(2026, 11, 20, 17), {
              'http_connection_failed': {'http_status_code': 401},
            }),
          ]);
          await until(() => world.interruptionOf(agent.chatId) != null);
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
        });

        test(
          'when its project\'s checks are read, '
          'then "Log Codex in" waits for you, in its chat.',
          () {
            final check = world.decisions!.decisionIn(projectId, 'login/c1');
            expect(
              [check?.state, check?.chatId],
              [
                DecisionState.waiting,
                agent.chatId,
              ],
            );
          },
        );

        group('when you answer its check Done at 17:05,', () {
          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5));
            final check = world.decisions!.decisionIn(projectId, 'login/c1')!;
            await world.decisions!.answer(check.id!, version: 1, options: []);
            await until(() => world.typedInto(agent.agentId).isNotEmpty);
          });

          test(
            'then "Continue where you stopped." goes into its agent, and nothing else.',
            () {
              expect(world.typedInto(agent.agentId), [resumeNote]);
            },
          );

          test('then the check is settled.', () {
            expect(
              world.decisions!.decisionIn(projectId, 'login/c1')?.state,
              DecisionState.settled,
            );
          });
        });
      },
    );

    group(
      'Given a Grok agent whose turn on your message of 17:00:03 stopped on its login at 17:00:05, the end of its turn before, at 17:00:02, not read yet,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUp(() async {
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17, 0, 5)),
            checks: true,
          );
          agent = await world.idleAgent('grok-login', kind: AgentKind.grok);
          await world.writes(agent.path, [
            grokUser(
              'grok-login',
              1,
              'Look at the parser.',
              DateTime.utc(2026, 11, 20, 17, 0, 1),
            ),
            grokReply(
              'grok-login',
              2,
              'It holds.',
              DateTime.utc(2026, 11, 20, 17, 0, 2),
            ),
            grokUser(
              'grok-login',
              3,
              'Look at the tests.',
              DateTime.utc(2026, 11, 20, 17, 0, 3),
            ),
            jsonEncode({
              'grok': 'stop',
              'id': 'grok:grok-login:stop:1',
              'cause': 'login',
              'at': '2026-11-20T17:00:05.000Z',
            }),
          ]);
          await until(
            () => world.interruptionOf(agent.chatId) != null,
            what: 'its login\'s stop',
          );
        });

        test(
          'when the end of the turn before comes, '
          'then its login still stops it, with no try timed, and its check waits for you (S873).',
          () async {
            final other = await world.idleAgent('claude-after');
            await world.writes(agent.path, [
              jsonEncode({
                ...jsonDecode(
                      grokTurn(
                        'grok-login',
                        1,
                        DateTime.utc(2026, 11, 20, 17, 0, 2),
                      ),
                    )
                    as Map<String, Object?>,
                'before': 1,
              }),
            ]);
            await world.readThrough(agent.chatId, agent.path);
            // Stops are taken in the order they're heard: once this one is,
            // that end was.
            await world.writes(other.path, [
              claudeApiError(
                'lost',
                'API Error: Connection refused',
                DateTime.utc(2026, 11, 20, 17, 0, 6),
                error: 'server_error',
                apiError: 'connection_failed',
              ),
            ]);
            await until(
              () => world.interruptionOf(other.chatId) != null,
              what: 'the other agent\'s stop',
            );

            final stop = world.interruptionOf(agent.chatId);
            final projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
            expect(
              (
                stop?.cause,
                stop?.nextTryAt,
                world.decisions!.decisionIn(projectId, 'login/c1')?.state,
              ),
              (InterruptionCause.login, null, DecisionState.waiting),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
