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
import '../integration/test_tools/serverpod_test_tools.dart';

/// An agent's record on its chat's row (S167, stage (a) of S156's wiring):
/// the server's start gives each row from before it the record its columns
/// make, and every write of its state columns writes its record, its
/// projection as them, and a row of its log, in one transaction.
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

      /// A chat's row in [folder], paused at [pausedAt] on a session of its
      /// own, from before its record: inserted as the database has it.
      Future<Chat> pausedRow(String folder, DateTime pausedAt) =>
          Chat.db.insertRow(
            builder.build(),
            Chat(
              agentKind: AgentKind.claude,
              cwd: '/scratch/$folder',
              createdAt: DateTime.utc(2026, 11, 23, 8),
              pausedAt: pausedAt,
              sessionId:
                  '0b0e5d9c-1670-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}',
            ),
          );

      Future<Chat> stored(int chatId) async =>
          (await Chat.db.findById(builder.build(), chatId))!;

      Future<List<AgentLog>> logOf(int chatId) => AgentLog.db.find(
        builder.build(),
        where: (t) => t.chatId.equals(chatId),
        orderBy: (t) => t.id,
      );

      /// The database refusing chat [chatId]'s log rows of [move], with
      /// "the log refuses [move]", until [lift], at the group's end at the
      /// latest.
      Future<({Future<void> Function() lift})> refuse(
        int chatId, {
        required String move,
      }) async {
        final trigger = 'refuse_${chatId}_$move';
        await builder.build().db.unsafeExecute('''
          CREATE TRIGGER $trigger BEFORE INSERT ON "agent_log"
          WHEN NEW."chatId" = $chatId AND NEW.move = '$move'
          BEGIN SELECT RAISE(ABORT, 'the log refuses $move'); END;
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
        'Given a chat\'s row from before its record, paused at 9:00 on its session,',
        () {
          late Chat before;

          setUpAll(() async {
            before = await pausedRow(
              's167-migrated',
              DateTime.utc(2026, 11, 23, 9),
            );
          });

          group('when the server starts,', () {
            late Chat after;
            late List<AgentLog> log;

            setUpAll(() async {
              await started();
              after = await stored(before.id!);
              log = await logOf(before.id!);
            });

            test(
              'then its row holds the record its columns make: paused, by you.',
              () {
                expect(
                  AgentRows.storedOf(after)!.stand,
                  const Paused(PauseCause.you),
                );
              },
            );

            test('then its columns are as they were.', () {
              expect(AgentRows.columnsOf(after), AgentRows.columnsOf(before));
            });

            test('then its log holds the migration\'s one row, to paused.', () {
              expect(
                [for (final it in log) (it.move, it.fromState, it.toState)],
                [('migrated', null, 'paused')],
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
          agents = await started();
        });

        group('when you archive it at 11:00,', () {
          late Chat after;
          late List<AgentLog> log;

          setUpAll(() async {
            await agents.markArchived([
              before.id!,
            ], at: DateTime.utc(2026, 11, 23, 11));
            after = await stored(before.id!);
            log = await logOf(before.id!);
          });

          test('then its row holds its mark.', () {
            expect(after.archivedAt, DateTime.utc(2026, 11, 23, 11));
          });

          test(
            'then its record, written with it, reads paused under the archived mark.',
            () {
              final record = AgentRows.storedOf(after)!;
              expect(record.stand, const Paused(PauseCause.archive));
              expect(AgentMachine.rowOf(record), AgentRows.columnsOf(after));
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

      group(
        'Given a chat paused at 9:00 that the server has, and an interruption on capacity another write gave its row since, which the server doesn\'t hold,',
        () {
          late Chat before;
          late AgentService agents;
          final interruption = Interruption(
            cause: InterruptionCause.capacity,
            since: DateTime.utc(2026, 11, 23, 8),
          );

          setUpAll(() async {
            before = await pausedRow(
              's167-interleaved',
              DateTime.utc(2026, 11, 23, 9),
            );
            agents = await started();
            await Chat.db.updateRow(
              builder.build(),
              (await stored(before.id!)).copyWith(interruption: interruption),
              columns: (t) => [t.interruption],
            );
          });

          group('when you archive it at 11:00,', () {
            late Chat after;

            setUpAll(() async {
              await agents.markArchived([
                before.id!,
              ], at: DateTime.utc(2026, 11, 23, 11));
              after = await stored(before.id!);
            });

            test('then its row keeps that interruption beside its mark.', () {
              expect(after.interruption!.toJson(), interruption.toJson());
              expect(after.archivedAt, DateTime.utc(2026, 11, 23, 11));
            });

            test(
              'then its record holds them both: its projection is its columns.',
              () {
                final record = AgentRows.storedOf(after)!;
                expect(record.interruption!.toJson(), interruption.toJson());
                expect(AgentMachine.rowOf(record), AgentRows.columnsOf(after));
              },
            );
          });
        },
      );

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
          logged = (await logOf(before.id!)).length;
        });

        group('when you rename it "Sled",', () {
          late Chat after;
          late List<AgentLog> log;

          setUpAll(() async {
            await agents.rename(before.id!, 'Sled');
            after = await stored(before.id!);
            log = await logOf(before.id!);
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
            agents = await started();
            await agents.markArchived([
              before.id!,
            ], at: DateTime.utc(2026, 11, 23, 11));
          });

          group('when you delete it,', () {
            late Chat after;
            late List<AgentLog> log;

            setUpAll(() async {
              await agents.forget([before.id!]);
              after = await stored(before.id!);
              log = await logOf(before.id!);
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
        'Given a chat paused at 9:00 that the server has, whose archive\'s log row the database refuses,',
        () {
          late Chat before;
          late AgentService agents;

          setUpAll(() async {
            final row = await pausedRow(
              's167-refused',
              DateTime.utc(2026, 11, 23, 9),
            );
            agents = await started();
            before = await stored(row.id!);
            await refuse(row.id!, move: 'archive');
          });

          group('when you archive it at 11:00,', () {
            late Object? error;
            late Chat after;

            setUpAll(() async {
              error = await agents
                  .markArchived([
                    before.id!,
                  ], at: DateTime.utc(2026, 11, 23, 11))
                  .then<Object?>((_) => null, onError: (Object e) => e);
              after = await stored(before.id!);
            });

            test('then the archive fails with the database\'s refusal.', () {
              expect('$error', contains('the log refuses archive'));
            });

            test(
              'then its row stays as it was, unarchived, its record as it was.',
              () {
                expect(
                  (after.archivedAt, after.agentRecord),
                  (null, before.agentRecord),
                );
              },
            );

            test('then the server keeps it unarchived.', () {
              expect(agents.chat(before.id!)!.archivedAt, isNull);
            });
          });
        },
      );

      group(
        'Given a chat\'s row from before its record, paused at 9:00, whose migration\'s log row the database refuses,',
        () {
          late Chat before;

          setUpAll(() async {
            before = await pausedRow(
              's167-unmigrated',
              DateTime.utc(2026, 11, 23, 9),
            );
            await refuse(before.id!, move: 'migrated');
          });

          group('when the server starts,', () {
            late Chat after;
            late List<AgentLog> log;

            setUpAll(() async {
              await started();
              after = await stored(before.id!);
              log = await logOf(before.id!);
            });

            test('then its row keeps no record, its columns as they were.', () {
              expect(
                (after.agentRecord, AgentRows.columnsOf(after)),
                (null, AgentRows.columnsOf(before)),
              );
            });

            test('then its log has no row.', () {
              expect(log, isEmpty);
            });
          });
        },
      );

      group(
        'Given a chat\'s row from before its record, paused at 9:00, whose migration\'s log row the database refused at the server\'s first start and takes since,',
        () {
          late Chat before;

          setUpAll(() async {
            before = await pausedRow(
              's167-migrated-late',
              DateTime.utc(2026, 11, 23, 9),
            );
            final refused = await refuse(before.id!, move: 'migrated');
            await started();
            await refused.lift();
          });

          group('when the server starts again,', () {
            late Chat after;
            late List<AgentLog> log;

            setUpAll(() async {
              await started();
              after = await stored(before.id!);
              log = await logOf(before.id!);
            });

            test(
              'then its row holds the record its columns make: paused, by you.',
              () {
                expect(
                  AgentRows.storedOf(after)!.stand,
                  const Paused(PauseCause.you),
                );
              },
            );

            test('then its log holds the migration\'s one row, to paused.', () {
              expect(
                [for (final it in log) (it.move, it.fromState, it.toState)],
                [('migrated', null, 'paused')],
              );
            });
          });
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
            await killAsked.future;
          });

          group('when you pull Pause all,', () {
            late Chat after;

            setUpAll(() async {
              await world.pauses.pauseAll();
              after = await stored(agent.chatId);
            });

            test('then the server keeps it held by Pause all.', () {
              expect(world.chatOf(agent.chatId).inPauseAll, isTrue);
            });

            test(
              'then its row is held by Pause all, its columns its record\'s projection.',
              () {
                expect(
                  (
                    after.inPauseAll,
                    AgentMachine.rowOf(AgentRows.storedOf(after)!),
                  ),
                  (true, AgentRows.columnsOf(after)),
                );
              },
            );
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
              await agents.markArchived([
                before.id!,
              ], at: DateTime.utc(2026, 11, 23, 11));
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
        'Given a chat the server keeps paused at 9:00, and its row as a write of its archive stored it, archived at 11:00,',
        () {
          late Chat kept;
          late Chat stored;

          setUpAll(() {
            kept = Chat(
              agentKind: AgentKind.claude,
              cwd: '/scratch/s167-kept',
              createdAt: DateTime.utc(2026, 11, 23, 8),
              pausedAt: DateTime.utc(2026, 11, 23, 9),
            );
            stored = kept.copyWith(
              archivedAt: DateTime.utc(2026, 11, 23, 11),
              name: 'Sled',
            );
          });

          group(
            'when the server keeps what that write of archivedAt stored,',
            () {
              late Chat now;

              setUpAll(() {
                now = AgentRows.withWritten(
                  kept,
                  stored,
                  (t) => [t.archivedAt],
                );
              });

              test('then it keeps it archived at 11:00, as stored.', () {
                expect(now.archivedAt, DateTime.utc(2026, 11, 23, 11));
              });

              test('then it keeps what the write didn\'t name as it was.', () {
                expect((now.name, now.pausedAt), (null, kept.pausedAt));
              });
            },
          );
        },
      );

      group(
        'Given a chat the server keeps paused at 9:00 by its own clock, and its row as a write stored it, at the same moment in UTC,',
        () {
          late Chat kept;
          late Chat stored;

          setUpAll(() {
            kept = Chat(
              agentKind: AgentKind.claude,
              cwd: '/scratch/s167-moment',
              createdAt: DateTime.utc(2026, 11, 23, 8),
              pausedAt: DateTime.utc(2026, 11, 23, 9).toLocal(),
            );
            stored = kept.copyWith(pausedAt: DateTime.utc(2026, 11, 23, 9));
          });

          group(
            'when the server keeps what that write of pausedAt stored,',
            () {
              late Chat now;

              setUpAll(() {
                now = AgentRows.withWritten(kept, stored, (t) => [t.pausedAt]);
              });

              test('then it keeps its own, by its own clock.', () {
                expect(now.pausedAt, DateTime.utc(2026, 11, 23, 9).toLocal());
              });
            },
          );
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
                await second.held;
                try {
                  first.release();
                  await low;
                  waiting = world.agents.pickWaiting(agent.chatId);
                  await world.agents.resume(agent.chatId);
                  resumed = world.runsOf(agent.chatId).last;
                } finally {
                  second.release();
                  await high;
                }
              });

              test('then its pick waiting is Opus at high.', () {
                expect(waiting, (model: 'claude-opus-5-5', effort: 'high'));
              });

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
