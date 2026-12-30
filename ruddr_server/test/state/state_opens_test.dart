import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';
import '../support/sessions.dart';

/// Each time you open a chat's state is counted (S87; the owner,
/// 2026-11-12: "each time I would have to either poke the model and waste
/// tokens or be left in the dark"). The app tells the state seen as it
/// opens (`state.seen`, `opened`), and each such call logs an open: its
/// chat, when, the items it read, and the chat's context then, which a
/// question to its agent would have had it read again; a newer version
/// shown while it stays open is seen, not opened, and what it reads counts
/// in that open (S102). A second open within a minute counts once; the log
/// keeps a year. `ruddr savings` reads it back.
void main() {
  withServerpod(
    'The state\'s opens',
    (sessionBuilder, endpoints) {
      /// [opens] as (chat, when, items, context tokens).
      List<(int, DateTime, int, int?)> logged(List<StateOpen> opens) => [
        for (final open in opens)
          (open.chatId, open.at, open.items, open.contextTokens),
      ];

      /// [opens] as (chat, when, items), where the context isn't told.
      List<(int, DateTime, int)> counted(List<StateOpen> opens) => [
        for (final open in opens) (open.chatId, open.at, open.items),
      ];

      group(
        'Given a coordinator in sync at 120,000 tokens of context, its feature conflict written at 13:30 and its fix retry at 14:00, neither read,',
        () {
          late StateWorld world;
          late Teammate sync;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 12, 13, 30),
            );
            sync = await world.coordinatorOf('sync');
            await world.giveContext(world.rail(), sync, 120000);
            await world.state.item(
              sync.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'Built: last-writer-wins per field',
            );
            world.clock = DateTime(2026, 11, 12, 14);
            await world.state.item(
              sync.token,
              'retry',
              kind: StateItemKind.fix,
              title: 'Retry backoff',
              markdown: 'Caps at 30 s',
            );
          });

          group('when you open its state at 15:00, shown up to 14:00,', () {
            late List<StateOpen> opens;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 12, 15);
              await world.state.seen(
                sync.chatId,
                DateTime(2026, 11, 12, 14),
                opened: true,
              );
              opens = await world.opens();
            });

            test(
              'then one open is logged: its chat, at 15:00, with 2 items read, at 120,000 tokens.',
              () {
                expect(logged(opens), [
                  (sync.chatId, DateTime(2026, 11, 12, 15).toUtc(), 2, 120000),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator in sync whose feature conflict was written at 13:30, whose state you opened at 15:00, shown up to 13:30, and whose conflict moved on at 15:00:30,',
        () {
          late StateWorld world;
          late Teammate sync;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 12, 13, 30),
            );
            sync = await world.coordinatorOf('sync');
            await world.state.item(
              sync.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'Built: last-writer-wins per field',
            );
            world.clock = DateTime(2026, 11, 12, 15);
            await world.state.seen(
              sync.chatId,
              DateTime(2026, 11, 12, 13, 30),
              opened: true,
            );
            world.clock = DateTime(2026, 11, 12, 15, 0, 30);
            await world.state.item(
              sync.token,
              'conflict',
              markdown: 'In review',
            );
          });

          test(
            'when you open it again at 15:00:40, shown up to 15:00:30, '
            'then it counts once: one open, at 15:00, with 2 items read.',
            () async {
              world.clock = DateTime(2026, 11, 12, 15, 0, 40);
              await world.state.seen(
                sync.chatId,
                DateTime(2026, 11, 12, 15, 0, 30),
                opened: true,
              );

              expect(counted(await world.opens()), [
                (sync.chatId, DateTime(2026, 11, 12, 15).toUtc(), 2),
              ]);
            },
          );

          test(
            'when you open it again at 15:01:10, shown up to 15:00:30, '
            'then two opens are logged: at 15:00 with 1 item, and at 15:01:10 with 1.',
            () async {
              world.clock = DateTime(2026, 11, 12, 15, 1, 10);
              await world.state.seen(
                sync.chatId,
                DateTime(2026, 11, 12, 15, 0, 30),
                opened: true,
              );

              expect(counted(await world.opens()), [
                (sync.chatId, DateTime(2026, 11, 12, 15).toUtc(), 1),
                (sync.chatId, DateTime(2026, 11, 12, 15, 1, 10).toUtc(), 1),
              ]);
            },
          );
        },
      );

      group(
        'Given a coordinator in sync whose feature conflict was written at 13:30, and whose state you opened at 15:00, shown up to 13:30,',
        () {
          late StateWorld world;
          late Teammate sync;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 12, 13, 30),
            );
            sync = await world.coordinatorOf('sync');
            await world.state.item(
              sync.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'Built: last-writer-wins per field',
            );
            world.clock = DateTime(2026, 11, 12, 15);
            await world.state.seen(
              sync.chatId,
              DateTime(2026, 11, 12, 13, 30),
              opened: true,
            );
          });

          test(
            'when you open it again at 16:00, shown up to 13:30, nothing new since, '
            'then two opens are logged, the one at 16:00 with no item read.',
            () async {
              world.clock = DateTime(2026, 11, 12, 16);
              await world.state.seen(
                sync.chatId,
                DateTime(2026, 11, 12, 13, 30),
                opened: true,
              );

              expect(counted(await world.opens()), [
                (sync.chatId, DateTime(2026, 11, 12, 15).toUtc(), 1),
                (sync.chatId, DateTime(2026, 11, 12, 16).toUtc(), 0),
              ]);
            },
          );
        },
      );

      group(
        'Given a coordinator in sync whose feature conflict was written at 13:30, whose state you opened at 15:00, shown up to 13:30, still open, and whose conflict moved on at 15:02,',
        () {
          late StateWorld world;
          late Teammate sync;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 12, 13, 30),
            );
            sync = await world.coordinatorOf('sync');
            await world.state.item(
              sync.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'Built: last-writer-wins per field',
            );
            world.clock = DateTime(2026, 11, 12, 15);
            await world.state.seen(
              sync.chatId,
              DateTime(2026, 11, 12, 13, 30),
              opened: true,
            );
            world.clock = DateTime(2026, 11, 12, 15, 2);
            await world.state.item(
              sync.token,
              'conflict',
              markdown: 'In review',
            );
          });

          group(
            'when the open state shows that version at 15:02 and tells it seen, not opened,',
            () {
              late List<StateOpen> opens;
              late DateTime? mark;

              setUpAll(() async {
                await world.state.seen(
                  sync.chatId,
                  DateTime(2026, 11, 12, 15, 2),
                );
                opens = await world.opens();
                mark = (await untilDone(
                  world.state.watch(sync.chatId).first,
                  'the read of its state',
                )).seenAt;
              });

              test(
                'then the log keeps the one open, at 15:00, with 2 items read, conflict as it opened and again as it moved on.',
                () {
                  expect(counted(opens), [
                    (sync.chatId, DateTime(2026, 11, 12, 15).toUtc(), 2),
                  ]);
                },
              );

              test('then the state is marked seen up to 15:02.', () {
                expect(mark, DateTime(2026, 11, 12, 15, 2).toUtc());
              });
            },
          );
        },
      );

      group(
        'Given a coordinator in sync whose feature conflict was written at 13:30,',
        () {
          late StateWorld world;
          late Teammate sync;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 12, 13, 30),
            );
            RuddrServices.state = world.state;
            addTearDown(() => RuddrServices.state = null);
            sync = await world.coordinatorOf('sync');
            await world.state.item(
              sync.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'Built: last-writer-wins per field',
            );
          });

          group(
            'when an app built before S87 tells it seen up to 13:30 at 15:00, saying nothing of an open,',
            () {
              late List<StateOpen> opens;
              late DateTime? mark;

              setUpAll(() async {
                world.clock = DateTime(2026, 11, 12, 15);
                await endpoints.state.seen(
                  asOwner(sessionBuilder),
                  sync.chatId,
                  DateTime(2026, 11, 12, 13, 30),
                );
                opens = await world.opens();
                mark = (await untilDone(
                  world.state.watch(sync.chatId).first,
                  'the read of its state',
                )).seenAt;
              });

              test('then no open is logged.', () {
                expect(opens, isEmpty);
              });

              test('then the state is marked seen up to 13:30.', () {
                expect(mark, DateTime(2026, 11, 12, 13, 30).toUtc());
              });
            },
          );
        },
      );

      group(
        'Given a coordinator in sync whose feature conflict was written at 13:30, whose state you opened at 15:00, shown up to 13:30, whose conflict moved on at 15:00:30, and the server restarted at 15:00:35,',
        () {
          late StateWorld world;
          late Teammate sync;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 12, 13, 30),
            );
            sync = await world.coordinatorOf('sync');
            await world.state.item(
              sync.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'Built: last-writer-wins per field',
            );
            world.clock = DateTime(2026, 11, 12, 15);
            await world.state.seen(
              sync.chatId,
              DateTime(2026, 11, 12, 13, 30),
              opened: true,
            );
            world.clock = DateTime(2026, 11, 12, 15, 0, 30);
            await world.state.item(
              sync.token,
              'conflict',
              markdown: 'In review',
            );
            await world.restart(at: DateTime(2026, 11, 12, 15, 0, 35));
          });

          group(
            'when you open it again at 15:00:40, shown up to 15:00:30,',
            () {
              late List<StateOpen> opens;

              setUpAll(() async {
                world.clock = DateTime(2026, 11, 12, 15, 0, 40);
                await world.state.seen(
                  sync.chatId,
                  DateTime(2026, 11, 12, 15, 0, 30),
                  opened: true,
                );
                opens = await world.opens();
              });

              test(
                'then it still counts once: one open, at 15:00, with 2 items read.',
                () {
                  expect(counted(opens), [
                    (sync.chatId, DateTime(2026, 11, 12, 15).toUtc(), 2),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator in sync whose state you opened on 2025-11-10 at 09:00 and on 2026-03-01 at 09:00,',
        () {
          late StateWorld world;
          late Teammate sync;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2025, 11, 10, 9),
            );
            sync = await world.coordinatorOf('sync');
            await world.state.seen(
              sync.chatId,
              DateTime(2025, 11, 10, 9),
              opened: true,
            );
            world.clock = DateTime(2026, 3, 1, 9);
            await world.state.seen(
              sync.chatId,
              DateTime(2026, 3, 1, 9),
              opened: true,
            );
          });

          group('when the server restarts on 2026-11-12 at 09:00,', () {
            late List<StateOpen> opens;

            setUpAll(() async {
              await world.restart(at: DateTime(2026, 11, 12, 9));
              opens = await world.opens();
            });

            test(
              'then the log keeps the open of 2026-03-01 alone, the other older than a year.',
              () {
                expect(counted(opens), [
                  (sync.chatId, DateTime(2026, 3, 1, 9).toUtc(), 0),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator in sync whose state you opened on 2025-11-10 at 09:00,',
        () {
          late StateWorld world;
          late Teammate sync;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2025, 11, 10, 9),
            );
            sync = await world.coordinatorOf('sync');
            await world.state.seen(
              sync.chatId,
              DateTime(2025, 11, 10, 9),
              opened: true,
            );
          });

          group('when you open it again on 2026-11-12 at 09:00,', () {
            late List<StateOpen> opens;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 12, 9);
              await world.state.seen(
                sync.chatId,
                DateTime(2025, 11, 10, 9),
                opened: true,
              );
              opens = await world.opens();
            });

            test(
              'then the log keeps the new open alone, the other older than a year.',
              () {
                expect(counted(opens), [
                  (sync.chatId, DateTime(2026, 11, 12, 9).toUtc(), 0),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given chats you named "Sync" and "Batch", and one with no name yet: Sync at 100,000 tokens of context, opened on 2026-11-04 with 1 item new, on 2026-11-10 with 2 and on 2026-11-11 with 1; Batch at 50,000 tokens, opened on 2026-11-11 with nothing new; and the one with no name, whose context is unknown, opened on 2026-11-12,',
        () {
          late StateWorld world;
          late Teammate sync;
          late Teammate batch;
          late Teammate review;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 4, 9),
            );
            RuddrServices.state = world.state;
            addTearDown(() => RuddrServices.state = null);
            sync = await world.coordinatorOf('sync');
            batch = await world.coordinatorOf('batch');
            review = await world.coordinatorOf('review');
            final rail = world.rail();
            await world.giveContext(rail, sync, 100000);
            await world.giveContext(rail, batch, 50000);
            await world.chats.agents.rename(sync.chatId, 'Sync');
            await world.chats.agents.rename(batch.chatId, 'Batch');
            await until(
              () =>
                  rail.rowOf(sync.chatId)?.name == 'Sync' &&
                  rail.rowOf(batch.chatId)?.name == 'Batch',
              what: 'their names on the rail',
            );
            await world.state.item(
              sync.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'Built: last-writer-wins per field',
            );
            world.clock = DateTime(2026, 11, 4, 9, 5);
            await world.state.seen(
              sync.chatId,
              DateTime(2026, 11, 4, 9),
              opened: true,
            );
            world.clock = DateTime(2026, 11, 10, 9);
            await world.state.item(
              sync.token,
              'conflict',
              markdown: 'In review',
            );
            await world.state.item(
              sync.token,
              'retry',
              kind: StateItemKind.fix,
              title: 'Retry backoff',
              markdown: 'Caps at 30 s',
            );
            world.clock = DateTime(2026, 11, 10, 9, 30);
            await world.state.seen(
              sync.chatId,
              DateTime(2026, 11, 10, 9),
              opened: true,
            );
            world.clock = DateTime(2026, 11, 11, 10);
            await world.state.item(
              sync.token,
              'conflict',
              markdown: 'Re-reviewed',
            );
            world.clock = DateTime(2026, 11, 11, 10, 30);
            await world.state.seen(
              sync.chatId,
              DateTime(2026, 11, 11, 10),
              opened: true,
            );
            world.clock = DateTime(2026, 11, 11, 15);
            await world.state.set(
              batch.token,
              'now',
              markdown: 'Uploads in review',
            );
            world.clock = DateTime(2026, 11, 11, 16);
            await world.state.seen(
              batch.chatId,
              DateTime(2026, 11, 11, 15),
              opened: true,
            );
            world.clock = DateTime(2026, 11, 12, 11);
            await world.state.set(
              review.token,
              'now',
              markdown: 'Reading the parser',
            );
            await world.state.seen(
              review.chatId,
              DateTime(2026, 11, 12, 11),
              opened: true,
            );
            world.clock = DateTime(2026, 11, 12, 12);
          });

          group('when you ask for the last 7 days on 2026-11-12,', () {
            late String read;

            setUpAll(() async {
              read = await world.state.savings(days: 7);
            });

            test(
              'then it reads the opens per day and per chat, with their items and tokens, the one of 2026-11-04 left out.',
              () {
                expect(
                  read,
                  '2026-11-06 to 2026-11-12: where things stand opened 4 '
                  'times, 3 items read, 250,000 tokens a question would have '
                  'had the agent read again, 1 open\'s context unknown\n'
                  'by day:\n'
                  '  2026-11-10: opened once, 2 items read, 100,000 tokens\n'
                  '  2026-11-11: opened twice, 1 item read, 150,000 tokens\n'
                  '  2026-11-12: opened once, 0 items read, 0 tokens, 1 '
                  'open\'s context unknown\n'
                  'by chat:\n'
                  '  chat ${sync.chatId} Sync: opened twice, 3 items read, '
                  '200,000 tokens\n'
                  '  chat ${batch.chatId} Batch: opened once, 0 items read, '
                  '50,000 tokens\n'
                  '  chat ${review.chatId} New chat: opened once, 0 items read, '
                  '0 tokens, 1 open\'s context unknown',
                );
              },
            );
          });

          group('when you ask for the last day alone,', () {
            late String read;

            setUpAll(() async {
              read = await world.state.savings(days: 1);
            });

            test(
              'then it reads the one open of today, of the chat with no name, as the rail has it.',
              () {
                expect(
                  read,
                  '2026-11-12: where things stand opened once, 0 items read, '
                  '0 tokens a question would have had the agent read again, 1 '
                  'open\'s context unknown\n'
                  'by day:\n'
                  '  2026-11-12: opened once, 0 items read, 0 tokens, 1 open\'s '
                  'context unknown\n'
                  'by chat:\n'
                  '  chat ${review.chatId} New chat: opened once, 0 items read, '
                  '0 tokens, 1 open\'s context unknown',
                );
              },
            );
          });

          group('when the CLI asks for the last 3 days through the endpoint,', () {
            late String read;

            setUpAll(() async {
              read = await endpoints.ruddr.savings(sessionBuilder, 3);
            });

            test(
              'then it reads the opens of 2026-11-10 to 2026-11-12, as the state reads them.',
              () {
                expect(
                  read,
                  '2026-11-10 to 2026-11-12: where things stand opened 4 '
                  'times, 3 items read, 250,000 tokens a question would have '
                  'had the agent read again, 1 open\'s context unknown\n'
                  'by day:\n'
                  '  2026-11-10: opened once, 2 items read, 100,000 tokens\n'
                  '  2026-11-11: opened twice, 1 item read, 150,000 tokens\n'
                  '  2026-11-12: opened once, 0 items read, 0 tokens, 1 '
                  'open\'s context unknown\n'
                  'by chat:\n'
                  '  chat ${sync.chatId} Sync: opened twice, 3 items read, '
                  '200,000 tokens\n'
                  '  chat ${batch.chatId} Batch: opened once, 0 items read, '
                  '50,000 tokens\n'
                  '  chat ${review.chatId} New chat: opened once, 0 items read, '
                  '0 tokens, 1 open\'s context unknown',
                );
              },
            );
          });

          group('when the CLI asks for 0 days,', () {
            late Object? refused;

            setUpAll(() async {
              refused = await endpoints.ruddr
                  .savings(sessionBuilder, 0)
                  .then<Object?>((_) => null, onError: (Object e) => e);
            });

            test('then it is refused as invalid.', () {
              expect(
                refused,
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                    .having(
                      (e) => e.message,
                      'message',
                      'savings reads 1 to 366 days, the year the log keeps: '
                          'not 0',
                    ),
              );
            });
          });

          group('when the CLI asks for 367 days,', () {
            late Object? refused;

            setUpAll(() async {
              refused = await endpoints.ruddr
                  .savings(sessionBuilder, 367)
                  .then<Object?>((_) => null, onError: (Object e) => e);
            });

            test('then it is refused as invalid, the log keeping a year.', () {
              expect(
                refused,
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                    .having(
                      (e) => e.message,
                      'message',
                      'savings reads 1 to 366 days, the year the log keeps: '
                          'not 367',
                    ),
              );
            });
          });

          group('when you ask for the last 7 days on 2026-11-20,', () {
            late String read;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 20, 12);
              // Back to the Given's day, for the groups after it.
              addTearDown(() => world.clock = DateTime(2026, 11, 12, 12));
              read = await world.state.savings(days: 7);
            });

            test('then it reads that you never opened it then.', () {
              expect(
                read,
                '2026-11-14 to 2026-11-20: where things stand never opened',
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
