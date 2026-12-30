import 'dart:async';
import 'dart:convert';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/agents/agent_rows.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../chats/support/held_sessions.dart';
import '../chats/support/pause_chats.dart';
import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';

/// An agent's record on its chat's row (S167, S170): every move of it
/// writes its record and a row of its log, in one transaction, and the
/// server's start gives each row from before it, whose state columns went,
/// an Ended record on its session.
void main() {
  withServerpod(
    'An agent\'s record on its chat\'s row',
    (builder, _) {
      late FakeHcCore core;

      setUpAll(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
      });

      /// The server's agents on the fake core, started: its rows read; its
      /// clock [now] when given.
      Future<AgentService> started({DateTime Function()? now}) async {
        final agents = AgentService(
          gateway: HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          ),
          hooksDirectory: '/scratch/hooks',
          withSession: <T>(action) => action(builder.build()),
          now: now,
        );
        addTearDown(agents.close);
        await agents.start();
        return agents;
      }

      var sessions = 0;

      /// A chat's row in [folder] with a session of its own and no record,
      /// as before its record (S167), its state columns gone (S170).
      Future<Chat> recordlessRow(String folder) => Chat.db.insertRow(
        builder.build(),
        Chat(
          agentKind: AgentKind.claude,
          cwd: '/scratch/$folder',
          createdAt: DateTime.utc(2026, 11, 23, 8),
          sessionId:
              '0b0e5d9c-1670-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}',
        ),
      );

      /// A chat's row in [folder], paused at [pausedAt] on a session of its
      /// own, with the record of it.
      Future<Chat> pausedRow(
        String folder,
        DateTime pausedAt,
      ) => Chat.db.insertRow(
        builder.build(),
        withState(
          Chat(
            agentKind: AgentKind.claude,
            cwd: '/scratch/$folder',
            createdAt: DateTime.utc(2026, 11, 23, 8),
            sessionId:
                '0b0e5d9c-1670-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}',
          ),
          AgentColumns(
            pausedAt: pausedAt,
          ),
        ),
      );

      Future<Chat> stored(int chatId) async =>
          (await Chat.db.findById(builder.build(), chatId))!;

      /// Chat [chatId]'s log's rows, once [agents] wrote those it owes.
      Future<List<AgentLog>> logOf(AgentService agents, int chatId) async {
        await agents.keepLog();
        return AgentLog.db.find(
          builder.build(),
          where: (t) => t.chatId.equals(chatId),
          orderBy: (t) => t.id,
        );
      }

      /// The database refusing chat [chatId]'s record, with "the row refuses
      /// its record", until [lift], at the group's end at the latest.
      Future<({Future<void> Function() lift})> refuseRecord(int chatId) async {
        final trigger = 'refuse_record_$chatId';
        await builder.build().db.unsafeExecute('''
          CREATE TRIGGER $trigger BEFORE UPDATE OF "agentRecord" ON "chat"
          WHEN NEW.id = $chatId
          BEGIN SELECT RAISE(ABORT, 'the row refuses its record'); END;
        ''');
        Future<void> lift() async {
          await builder.build().db.unsafeExecute(
            'DROP TRIGGER IF EXISTS $trigger',
          );
        }

        addTearDown(lift);
        return (lift: lift);
      }

      /// The database refusing chat [chatId]'s log's rows, until [lift], at
      /// the group's end at the latest.
      Future<({Future<void> Function() lift})> refuseLog(int chatId) async {
        final trigger = 'refuse_log_$chatId';
        await builder.build().db.unsafeExecute('''
          CREATE TRIGGER $trigger BEFORE INSERT ON "agent_log"
          WHEN NEW."chatId" = $chatId
          BEGIN SELECT RAISE(ABORT, 'the log refuses its row'); END;
        ''');
        Future<void> lift() async {
          await builder.build().db.unsafeExecute(
            'DROP TRIGGER IF EXISTS $trigger',
          );
        }

        addTearDown(lift);
        return (lift: lift);
      }

      /// The database refusing every chat row's write of session [session],
      /// with "the row refuses [session]", until [lift], at the group's end
      /// at the latest.
      Future<({Future<void> Function() lift})> refuseSession(
        String session,
      ) async {
        final trigger = 'refuse_session_${session.replaceAll('-', '_')}';
        await builder.build().db.unsafeExecute('''
          CREATE TRIGGER $trigger BEFORE UPDATE OF "sessionId" ON "chat"
          WHEN NEW."sessionId" = '$session'
          BEGIN SELECT RAISE(ABORT, 'the row refuses $session'); END;
        ''');
        Future<void> lift() async {
          await builder.build().db.unsafeExecute(
            'DROP TRIGGER IF EXISTS $trigger',
          );
        }

        addTearDown(lift);
        return (lift: lift);
      }

      group(
        'Given a chat\'s row from before its record, with its session,',
        () {
          late Chat before;

          setUpAll(() async {
            before = await recordlessRow('s170-migrated');
          });

          group('when the server starts,', () {
            late Chat after;
            late List<AgentLog> log;

            setUpAll(() async {
              final agents = await started();
              after = await stored(before.id!);
              log = await logOf(agents, before.id!);
            });

            test('then its row holds an Ended record, its session kept.', () {
              expect(
                (AgentRows.storedOf(after)!.stand, after.sessionId),
                (const Ended(), before.sessionId),
              );
            });

            test('then its log holds the migration\'s one row, to ended.', () {
              expect(
                [for (final it in log) (it.move, it.fromState, it.toState)],
                [('migrated', null, 'ended')],
              );
            });
          });
        },
      );

      group('Given a chat paused at 9:00 that the server has,', () {
        late Chat before;
        late AgentService agents;

        setUpAll(() async {
          before = await pausedRow(
            's167-archived',
            DateTime.utc(2026, 11, 23, 9),
          );
          agents = await started(now: () => DateTime.utc(2026, 11, 23, 11));
        });

        group('when you archive it at 11:00,', () {
          late Chat after;
          late List<AgentLog> log;

          setUpAll(() async {
            await agents.ask(before.id!, const Archive());
            after = await stored(before.id!);
            log = await logOf(agents, before.id!);
          });

          test('then its row holds its mark.', () {
            expect(after.agentState.archivedAt, DateTime.utc(2026, 11, 23, 11));
          });

          test(
            'then its record, written with it, reads paused under the archived mark.',
            () {
              final record = AgentRows.storedOf(after)!;
              expect(record.stand, const Paused(PauseCause.archive));
            },
          );

          test(
            'then its log\'s latest row is the archive\'s, yours, from paused to paused.',
            () {
              final last = log.last;
              expect(
                (last.move, last.who, last.why, last.fromState, last.toState),
                ('archive', 'you', 'Archive', 'paused', 'paused'),
              );
            },
          );
        });
      });

      group('Given a chat paused at 9:00 that the server has,', () {
        late Chat before;
        late AgentService agents;
        late Chat atStart;
        late int logged;

        setUpAll(() async {
          before = await pausedRow(
            's167-renamed',
            DateTime.utc(2026, 11, 23, 9),
          );
          agents = await started();
          atStart = await stored(before.id!);
          logged = (await logOf(agents, before.id!)).length;
        });

        group('when you rename it "Sled",', () {
          late Chat after;
          late List<AgentLog> log;

          setUpAll(() async {
            await agents.rename(before.id!, 'Sled');
            after = await stored(before.id!);
            log = await logOf(agents, before.id!);
          });

          test('then its row has its name.', () {
            expect(after.name, 'Sled');
          });

          test('then its record is the one its start wrote.', () {
            expect(after.agentRecord, atStart.agentRecord);
          });

          test('then its log has no row of it.', () {
            expect(log, hasLength(logged));
          });
        });
      });

      group(
        'Given a chat paused at 9:00 that the server has, which you archived at 11:00,',
        () {
          late Chat before;
          late AgentService agents;

          setUpAll(() async {
            before = await pausedRow(
              's167-deleted',
              DateTime.utc(2026, 11, 23, 9),
            );
            agents = await started(now: () => DateTime.utc(2026, 11, 23, 11));
            await agents.ask(before.id!, const Archive());
          });

          group('when you delete it,', () {
            late Chat after;
            late List<AgentLog> log;

            setUpAll(() async {
              await agents.forget([before.id!]);
              after = await stored(before.id!);
              log = await logOf(agents, before.id!);
            });

            test('then its row keeps no record.', () {
              expect(after.deletedAt, isNotNull);
              expect(after.agentRecord, isNull);
            });

            test('then its log\'s rows go with it.', () {
              expect(log, isEmpty);
            });
          });
        },
      );

      group(
        'Given a chat paused at 9:00 that the server has, whose archived record the database refuses,',
        () {
          late Chat before;
          late AgentService agents;

          setUpAll(() async {
            final row = await pausedRow(
              's167-refused',
              DateTime.utc(2026, 11, 23, 9),
            );
            agents = await started(now: () => DateTime.utc(2026, 11, 23, 11));
            before = await stored(row.id!);
            await refuseRecord(row.id!);
          });

          group('when you archive it at 11:00,', () {
            late Object? error;
            late Chat after;

            setUpAll(() async {
              error = await agents
                  .ask(before.id!, const Archive())
                  .then<Object?>((_) => null, onError: (Object e) => e);
              after = await stored(before.id!);
            });

            test('then the archive fails with the database\'s refusal.', () {
              expect('$error', contains('the row refuses its record'));
            });

            test(
              'then its row stays as it was, unarchived, its record as it was.',
              () {
                expect(
                  (after.agentState.archivedAt, after.agentRecord),
                  (null, before.agentRecord),
                );
              },
            );

            test('then the server keeps it unarchived.', () {
              expect(agents.rowOf(before.id!)!.archivedAt, isNull);
            });
          });
        },
      );

      group(
        'Given a chat paused at 9:00 that the server has, whose log\'s rows the database refuses,',
        () {
          late Chat before;
          late AgentService agents;
          late Future<void> Function() takesLog;

          setUp(() async {
            before = await pausedRow(
              's811-log-refused',
              DateTime.utc(2026, 11, 23, 9),
            );
            agents = await started(now: () => DateTime.utc(2026, 11, 23, 11));
            await agents.keepLog();
            takesLog = (await refuseLog(before.id!)).lift;
          });

          test(
            'when you archive it at 11:00, '
            'then its row holds its mark.',
            () async {
              await agents.ask(before.id!, const Archive());
              await agents.keepLog();

              expect(
                (await stored(before.id!)).agentState.archivedAt,
                DateTime.utc(2026, 11, 23, 11),
              );
            },
          );

          test(
            'when you archive it at 11:00, and reopen it once the database takes its log again, '
            'then its log holds both, in that order.',
            () async {
              await agents.ask(before.id!, const Archive());
              await agents.keepLog();
              await takesLog();
              await agents.ask(before.id!, const Reopen());

              final moves = [
                for (final it in await logOf(agents, before.id!)) it.move,
              ];
              expect(
                moves.where({'archive', 'reopen'}.contains),
                ['archive', 'reopen'],
              );
            },
          );

          test(
            'when you archive it at 11:00, and the server stops once the database takes its log again, nothing moved since, '
            'then its log holds the archive.',
            () async {
              await agents.ask(before.id!, const Archive());
              await agents.keepLog();
              await takesLog();
              await agents.close();

              final kept = await AgentLog.db.find(
                builder.build(),
                where: (t) =>
                    t.chatId.equals(before.id) & t.move.equals('archive'),
              );
              expect(kept, hasLength(1));
            },
          );
        },
      );

      group(
        'Given a chat\'s row from before its record, with its session, whose migrated record the database refuses,',
        () {
          late Chat before;

          setUpAll(() async {
            before = await recordlessRow('s170-unmigrated');
            await refuseRecord(before.id!);
          });

          group('when the server starts,', () {
            late AgentService agents;
            late Chat after;
            late List<AgentLog> log;

            setUpAll(() async {
              agents = await started();
              after = await stored(before.id!);
              log = await logOf(agents, before.id!);
            });

            test('then its row keeps no record.', () {
              expect(after.agentRecord, isNull);
            });

            test('then the server keeps it ended, its record in memory.', () {
              expect(agents.recordOf(before.id!)?.stand, const Ended());
            });

            test('then its log has no row.', () {
              expect(log, isEmpty);
            });
          });
        },
      );

      group(
        'Given a chat\'s row from before its record, with its session, whose migrated record the database refused at the server\'s first start and takes since,',
        () {
          late Chat before;

          setUpAll(() async {
            before = await recordlessRow('s170-migrated-late');
            final refused = await refuseRecord(before.id!);
            await started();
            await refused.lift();
          });

          group('when the server starts again,', () {
            late Chat after;
            late List<AgentLog> log;

            setUpAll(() async {
              final agents = await started();
              after = await stored(before.id!);
              log = await logOf(agents, before.id!);
            });

            test('then its row holds an Ended record, its session kept.', () {
              expect(
                (AgentRows.storedOf(after)!.stand, after.sessionId),
                (const Ended(), before.sessionId),
              );
            });

            test('then its log holds the migration\'s one row, to ended.', () {
              expect(
                [for (final it in log) (it.move, it.fromState, it.toState)],
                [('migrated', null, 'ended')],
              );
            });
          });
        },
      );

      group(
        'Given a working chat whose report of its turn\'s end the database refused to store, its record idle in memory alone,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Chat before;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await idleChat(world, 's170-unsaved');
            await world.status(agent.id, 'working');
            final trigger = 'refuse_record_${agent.chatId}';
            await builder.build().db.unsafeExecute('''
              CREATE TRIGGER $trigger BEFORE UPDATE OF "agentRecord" ON "chat"
              WHEN NEW.id = ${agent.chatId}
              BEGIN SELECT RAISE(ABORT, 'the row refuses its record'); END;
            ''');
            addTearDown(
              () => builder.build().db.unsafeExecute(
                'DROP TRIGGER IF EXISTS $trigger',
              ),
            );
            await world.status(agent.id, 'idle');
            before = await stored(agent.chatId);
            await builder.build().db.unsafeExecute('DROP TRIGGER $trigger');
          });

          group(
            'when the database stores again and hc tells it idle again,',
            () {
              late Chat after;
              late String inMemory;

              setUpAll(() async {
                final told = world.agents.moved.firstWhere(
                  (event) =>
                      event.chatId == agent.chatId && event.move is Reported,
                );
                world.terminals.status(agent.id, 'idle');
                await told.timeout(hangAfter);
                after = await stored(agent.chatId);
                inMemory = jsonEncode(
                  world.agents.recordOf(agent.chatId)!.toJson(),
                );
              });

              test(
                'then its row holds its record as memory has it, stored at last.',
                () {
                  expect(before.agentRecord, isNot(inMemory));
                  expect(after.agentRecord, inMemory);
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat on session "s170-last-session" whose terminal hc lost, paused on it in memory alone, the database having refused its row\'s write of that session and that pause\'s store,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Chat before;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final refusedSession = await refuseSession('s170-last-session');
            (agent, _) = await idleChat(world, 's170-last-session');
            final refused = await refuseRecord(agent.chatId);
            world.terminals.finish(agent.id, reason: 'holder_lost');
            await until(
              () =>
                  world.stateOf(agent.chatId).pausedAt != null &&
                  world.callsTo(agent.id).contains('terminal.rm'),
            );
            before = await stored(agent.chatId);
            await refusedSession.lift();
            await refused.lift();
          });

          group('when you archive it once the database stores again,', () {
            late Chat after;
            late List<AgentLog> log;

            setUpAll(() async {
              await world.pauses.archive(agent.chatId);
              after = await stored(agent.chatId);
              log = await logOf(world.agents, agent.chatId);
            });

            test('then its row holds it paused and archived.', () {
              expect(
                (
                  before.agentState.pausedAt,
                  after.agentState.pausedAt != null,
                  after.agentState.archivedAt != null,
                ),
                (null, true, true),
              );
            });

            test(
              'then its row holds the session it paused on, which it held none of before.',
              () {
                expect(
                  (before.sessionId, after.sessionId),
                  (null, 's170-last-session'),
                );
              },
            );

            test('then its log holds the lost terminal\'s row.', () {
              expect(
                [for (final it in log) it.move],
                contains('terminalLost'),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat whose terminal named session "s170-only-label" before hc lost it, paused on it in memory alone, the database having refused its transcript\'s row, its row\'s write of that session and that pause\'s store,',
        () {
          const session = 's170-only-label';
          late PauseWorld world;
          late AgentView agent;
          late Chat before;
          late List<ChatTranscript> transcripts;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await world.launch(kind: AgentKind.claude);
            await world.status(agent.id, 'idle');
            final pointer = 'refuse_pointer_${agent.chatId}';
            await builder.build().db.unsafeExecute('''
              CREATE TRIGGER $pointer BEFORE INSERT ON "chat_transcript"
              WHEN NEW."chatId" = ${agent.chatId}
              BEGIN SELECT RAISE(ABORT, 'the database refuses its transcript'); END;
            ''');
            addTearDown(
              () => builder.build().db.unsafeExecute(
                'DROP TRIGGER IF EXISTS $pointer',
              ),
            );
            final refused = await refuseRecord(agent.chatId);
            final refusedSession = await refuseSession(session);
            final path = '${(await scratchFolder()).path}/$session.jsonl';
            await writeLines(path, []);
            await world.labelSession(agent.id, sessionId: session, path: path);
            await until(
              () =>
                  world.agents.recordOf(agent.chatId)?.liveTerminal?.named ??
                  false,
            );
            world.terminals.finish(agent.id, reason: 'holder_lost');
            await until(
              () =>
                  world.stateOf(agent.chatId).pausedAt != null &&
                  !world.agents.gateway.terminals.containsKey(agent.id),
            );
            transcripts = await world.transcripts.transcriptsOf(agent.chatId);
            before = await stored(agent.chatId);
            await builder.build().db.unsafeExecute('DROP TRIGGER $pointer');
            await refusedSession.lift();
            await refused.lift();
          });

          group(
            'when you archive it once the database stores again, and reopen it after the server restarts,',
            () {
              late Chat after;
              late List<List<String>> runs;

              setUpAll(() async {
                await world.pauses.archive(agent.chatId);
                after = await stored(agent.chatId);
                await world.close();
                final restarted = await PauseWorld.start(
                  builder,
                  core: world.core,
                  terminals: world.terminals,
                );
                await restarted.pauses.reopen(agent.chatId);
                runs = restarted.runsOf(agent.chatId);
              });

              test(
                'then its row holds the session it paused on, which neither its row nor its transcripts held before.',
                () {
                  expect(
                    [before.sessionId, transcripts.length, after.sessionId],
                    [null, 0, session],
                  );
                },
              );

              test('then Reopen resumes that session.', () {
                expect(runs, hasLength(2));
                expect(runs.last, containsAllInOrder(['--resume', session]));
              });
            },
          );
        },
      );

      group(
        'Given an idle chat whose Start fresh waits for hc to end its old terminal,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await idleChat(world, 's167-fresh-pause-all');
            final killAsked = Completer<void>();
            final killLets = Completer<void>();
            final answer = world.core.onCall;
            world.core.onCall = (method, params) {
              if (method != 'terminal.kill' || params['terminal'] != agent.id) {
                return answer(method, params);
              }
              if (!killAsked.isCompleted) killAsked.complete();
              return killLets.future.then((_) => answer(method, params));
            };
            final fresh = world.agents
                .startFresh(agent.chatId)
                .then<void>((_) {}, onError: (Object _) {});
            addTearDown(() async {
              killLets.complete();
              await fresh;
            });
            await untilDone(
              killAsked.future,
              'hc asked to end its old terminal',
            );
          });

          group('when you pull Pause all,', () {
            late Chat after;

            setUpAll(() async {
              await world.pauses.pauseAll();
              after = await stored(agent.chatId);
            });

            test('then the server keeps it held by Pause all.', () {
              expect(world.stateOf(agent.chatId).inPauseAll, isTrue);
            });

            test('then its stored record is held by Pause all.', () {
              expect(after.agentState.inPauseAll, isTrue);
            });
          });
        },
      );

      group(
        'Given a chat paused at 9:00 that a server archived at 11:00, its record stored,',
        () {
          late Chat before;
          late Chat archived;

          setUpAll(() async {
            before = await pausedRow(
              's170-restarted',
              DateTime.utc(2026, 11, 23, 9),
            );
            final first = await started(
              now: () => DateTime.utc(2026, 11, 23, 11),
            );
            await first.ask(before.id!, const Archive());
            archived = await stored(before.id!);
          });

          group('when a server starts on its row,', () {
            late AgentService agents;
            late Chat after;

            setUpAll(() async {
              agents = await started(
                now: () => DateTime.utc(2026, 11, 23, 12),
              );
              after = await stored(before.id!);
            });

            test(
              'then it keeps its record as stored: paused under the archived mark since 11:00.',
              () {
                final record = agents.recordOf(before.id!)!;
                expect(
                  (jsonEncode(record.toJson()), record.stand),
                  (archived.agentRecord, const Paused(PauseCause.archive)),
                );
              },
            );

            test('then its row keeps that record, written no more.', () {
              expect(after.agentRecord, archived.agentRecord);
            });
          });
        },
      );

      group(
        'Given a chat paused at 9:00 that a server has whose clock reads 17:36 local time,',
        () {
          late Chat before;
          late AgentService agents;
          final clock = DateTime(2026, 11, 23, 17, 36);

          setUpAll(() async {
            before = await pausedRow(
              's167-clock',
              DateTime.utc(2026, 11, 23, 9),
            );
            agents = await started(now: () => clock);
          });

          group('when you archive it at 11:00,', () {
            late Map<String, Object?> record;

            setUpAll(() async {
              await agents.ask(before.id!, const Archive());
              record =
                  (jsonDecode((await stored(before.id!)).agentRecord!) as Map)
                      .cast();
            });

            test(
              'then its record dates its stand by that moment in UTC, as any process reads it back.',
              () {
                expect(record['since'], clock.toUtc().toIso8601String());
              },
            );
          });
        },
      );

      group(
        'Given a paused Claude chat on a server listing Claude\'s Haiku and Opus at low and high, whose two picks\' writes the database holds, each until it\'s let go,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late HeldSessions first;
          late HeldSessions second;
          const writing = #writing;

          setUpAll(() async {
            first = HeldSessions(builder)..hold();
            second = HeldSessions(builder)..hold();
            addTearDown(first.release);
            addTearDown(second.release);
            world = await PauseWorld.start(
              builder,
              models: await listing('''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high]
'''),
              picking: picking,
              // A pick's writes go through the sessions its zone names.
              agentSessions: <T>(Future<T> Function(Session) action) =>
                  switch (Zone.current[writing]) {
                    final HeldSessions held => held.call(action),
                    _ => action(builder.build()),
                  },
            );
            (agent, _) = await world.pausedChat('s167-newer-pick');
          });

          // Its record's moves go one at a time, each stored before it
          // holds (S168; S156, A2): the second pick's write starts once the
          // first's landed, and shows once it lands.
          group(
            'when you pick Opus at low, then at high, the first write lands, and you resume it while the second still waits,',
            () {
              late ({String model, String effort})? waiting;
              late List<String> resumed;

              setUpAll(() async {
                Future<void> pick(String effort, HeldSessions sessions) =>
                    runZoned(
                      () => world.picks!.pick(
                        agent.chatId,
                        model: 'Opus',
                        effort: effort,
                      ),
                      zoneValues: {writing: sessions},
                    );
                final low = pick('low', first);
                await first.held;
                final high = pick('high', second);
                Future<void>? resume;
                try {
                  first.release();
                  await low;
                  await second.held;
                  waiting = world.agents.pickWaiting(agent.chatId);
                  resume = world.agents.resume(agent.chatId);
                } finally {
                  second.release();
                  await high;
                  await resume;
                }
                resumed = world.runsOf(agent.chatId).last;
              });

              test(
                'then its pick waiting is Opus at low while the second\'s write waits.',
                () {
                  expect(waiting, (model: 'claude-opus-5-5', effort: 'low'));
                },
              );

              test('then it resumes on Opus at high.', () {
                expect(
                  resumed,
                  containsAllInOrder([
                    '--model',
                    'claude-opus-5-5',
                    '--effort',
                    'high',
                  ]),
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
