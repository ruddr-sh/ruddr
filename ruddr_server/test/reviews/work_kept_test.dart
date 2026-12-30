import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/work_events.dart';

/// Code's Work at once (S159; review-speed/p1, 4): a project's rows kept
/// from their first read, in memory and in the database, sent at once by
/// every watch, the first after a restart too, then read again behind them,
/// with `read` once done; a folder's follow starting reads no row again;
/// and a review's row counted from its diffs and your marks, never from
/// blame, generated code left out.
void main() {
  withServerpod('Code\'s Work at once', (sessionBuilder, _) {
    /// The git commands [trace] holds, as GIT_TRACE wrote them.
    List<String> traced(File trace) => [
      if (trace.existsSync())
        for (final line in trace.readAsLinesSync())
          if (line.contains('trace: built-in: git ')) line,
    ];

    /// What a watch of [work] told as its reading ended, each event's kind,
    /// and how many git commands [trace] held as its first came.
    Future<({List<WorkEvent> events, int called})> watching(
      Stream<WorkEvent> work,
      File trace,
    ) async {
      final events = <WorkEvent>[];
      int? called;
      final subscription = work.listen((event) {
        called ??= traced(trace).length;
        events.add(event);
      });
      addTearDown(subscription.cancel);
      await until(
        () => events.any((event) => event.kind == WorkEventKind.read),
        within: const Duration(seconds: 30),
      );
      return (events: events, called: called!);
    }

    /// Each of [events]' kind, and the keys, files and group of the rows it
    /// told.
    List<Object?> toldIn(List<WorkEvent> events) => [
      for (final event in events)
        [
          event.kind,
          for (final row in [...?event.rows, ?event.row])
            [row.key, row.files, row.group],
        ],
    ];

    group(
      'Given a coordinator in "app" on the branch "picker", one commit beyond main adding lib/picker.dart, git traced,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late File trace;
        late int projectId;

        setUp(() async {
          final scratch = await Directory.systemTemp.createTemp('work-kept.');
          addTearDown(() => scratch.delete(recursive: true));
          trace = File('${scratch.path}/git.trace');
          // As the server wires them: the reviews follow the chats.
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            gitEnvironment: {'GIT_TRACE': trace.path},
          );
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          // At rest in its record too, which hears hc's word after the fleet
          // shows it: that rest is a turn's end, whose folder is read (S896).
          await world.chats.agents.recordHeard(coordinator.chatId);
          projectId = world.projectOf(coordinator);
        });

        group('when the app follows its project\'s work for the first time,', () {
          late List<WorkEvent> events;
          late List<String> calls;

          setUp(() async {
            events = await followingWork(world.reviews.work(projectId));
            calls = traced(trace);
          });

          test(
            'then its snapshot holds no row, its row comes after it, to review with its one file, then read.',
            () {
              expect(toldIn(events), [
                [WorkEventKind.snapshot],
                [
                  WorkEventKind.changed,
                  ['chat:${coordinator.chatId}', 1, ReviewGroup.toReview],
                ],
                [WorkEventKind.read],
              ]);
            },
          );

          test(
            'then git found its folder\'s base once: its row was read once, its follow reading it no more as it started.',
            () {
              expect(
                calls.where((call) => call.contains(' git merge-base ')),
                hasLength(1),
              );
            },
          );
        });

        group(
          'when the app follows its project\'s work until it\'s read, leaves it, and follows it again,',
          () {
            late List<WorkEvent> events;
            late int before;
            late int called;

            setUp(() async {
              final first = <WorkEvent>[];
              final followed = world.reviews.work(projectId).listen(first.add);
              await until(
                () => first.any((event) => event.kind == WorkEventKind.read),
                within: const Duration(seconds: 30),
              );
              await followed.cancel();
              before = traced(trace).length;
              (:events, :called) = await watching(
                world.reviews.work(projectId),
                trace,
              );
            });

            test(
              'then its snapshot holds its row as it was read, to review with its one file, before git ran any command, and read comes after it, the row read again unchanged.',
              () {
                expect(
                  [called - before, toldIn(events)],
                  [
                    0,
                    [
                      [
                        WorkEventKind.snapshot,
                        ['chat:${coordinator.chatId}', 1, ReviewGroup.toReview],
                      ],
                      [WorkEventKind.read],
                    ],
                  ],
                );
              },
            );
          },
        );

        group(
          'when the app follows its project\'s work until it\'s read, the server restarts, and the app follows it again,',
          () {
            late List<WorkEvent> events;
            late int before;
            late int called;

            setUp(() async {
              final first = <WorkEvent>[];
              final followed = world.reviews.work(projectId).listen(first.add);
              await until(
                () => first.any((event) => event.kind == WorkEventKind.read),
                within: const Duration(seconds: 30),
              );
              await followed.cancel();
              await world.restart();
              before = traced(trace).length;
              (:events, :called) = await watching(
                world.reviews.work(projectId),
                trace,
              );
            });

            test(
              'then its snapshot holds its row as the server kept it, to review with its one file, before git ran any command, and read comes after it.',
              () {
                expect(
                  [called - before, toldIn(events)],
                  [
                    0,
                    [
                      [
                        WorkEventKind.snapshot,
                        ['chat:${coordinator.chatId}', 1, ReviewGroup.toReview],
                      ],
                      [WorkEventKind.read],
                    ],
                  ],
                );
              },
            );
          },
        );

        group(
          'when the app follows its project\'s work until it\'s read, and "test: Test the picker" is committed on picker, until its row comes with nothing uncommitted,',
          () {
            late List<WorkEvent> events;
            late int read;

            setUp(() async {
              events = await followingWork(world.reviews.work(projectId));
              read = events.length;
              await commitChanges(
                repository,
                'test: Test the picker',
                branch: 'picker',
                at: '2026-11-15T09:30:00Z',
                files: {'test/picker_test.dart': numberedLines(2)},
              );
              // The commit's add moves the folder's index before its
              // commit moves its branch: a follow that reads between the
              // two tells the row with the new file uncommitted first, as
              // the folder then held it, and the commit's row after it
              // (L536).
              await until(
                () => events
                    .skip(read)
                    .any(
                      (event) =>
                          event.row?.folders.every(
                            (folder) => !folder.uncommitted,
                          ) ??
                          false,
                    ),
                within: const Duration(seconds: 30),
                what: 'its row with nothing uncommitted',
              );
            });

            test(
              'then its row comes again on its own, once for the commit, or first for its add and then for the commit (L536), the last with its two files, all committed, and no snapshot after the first.',
              () {
                final after = events.skip(read).toList();
                expect(
                  [
                    {for (final event in after) (event.kind, event.row?.key)},
                    toldIn([after.last]),
                    [
                      for (final folder in after.last.row!.folders)
                        folder.uncommitted,
                    ],
                  ],
                  [
                    {(WorkEventKind.changed, 'chat:${coordinator.chatId}')},
                    [
                      [
                        WorkEventKind.changed,
                        ['chat:${coordinator.chatId}', 2, ReviewGroup.toReview],
                      ],
                    ],
                    [false],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in "regen" on the branch "regen", whose commit changes line 2 of lib/sled.dart and line 2 of the generated lib/brake.g.dart, its review open and nothing marked, the server restarted since, git traced,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late File trace;
        late List<String> numstat;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('work-kept.');
          addTearDown(() => scratch.delete(recursive: true));
          trace = File('${scratch.path}/git.trace');
          // As the server wires them: the reviews follow the chats.
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            gitEnvironment: {'GIT_TRACE': trace.path},
          );
          final repository = await gitRepository(name: 'regen');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-21T08:00:00Z',
            files: {
              'lib/sled.dart': numberedLines(3),
              'lib/brake.g.dart': numberedLines(3),
            },
          );
          await commitChanges(
            repository,
            'feat: Steer the sled',
            branch: 'regen',
            at: '2026-11-21T09:00:00Z',
            files: {
              'lib/sled.dart': numberedLines(3, replaced: {2: 'steered 2'}),
              'lib/brake.g.dart': numberedLines(
                3,
                replaced: {2: 'regenerated 2'},
              ),
            },
          );
          coordinator = await world.coordinatorInRepository(repository);
          await world.reviews.openForChat(coordinator.chatId);
          numstat = (await gitIn(repository, [
            'diff',
            '--numstat',
            'main',
            'regen',
          ])).trim().split('\n');
          await world.restart();
        });

        group('when the app follows its project\'s work,', () {
          late WorkRow row;
          late List<String> calls;

          setUpAll(() async {
            final from = traced(trace).length;
            final events = await followingWork(
              world.reviews.work(world.projectOf(coordinator)),
            );
            row = rowsHeld(events)['chat:${coordinator.chatId}']!;
            calls = traced(trace).skip(from).toList();
          });

          test(
            'then its row counts lib/sled.dart alone, its lines as numstat counts them, to review.',
            () {
              expect(
                [numstat, row.files, row.added, row.removed, row.group],
                [
                  ['1\t1\tlib/brake.g.dart', '1\t1\tlib/sled.dart'],
                  1,
                  1,
                  1,
                  ReviewGroup.toReview,
                ],
              );
            },
          );

          test('then git blamed nothing.', () {
            expect(
              calls.where((call) => call.contains(' git blame ')),
              isEmpty,
            );
          });
        });
      },
    );

    group(
      'Given a coordinator in "kept" on the branch "picker", one commit beyond main adding lib/picker.dart, and the database refusing the next operation once, the read of its project\'s kept work,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        var refuse = false;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            decisionSessions: <T>(action) async {
              if (refuse) {
                refuse = false;
                throw StateError('the database refused it once');
              }
              return action(sessionBuilder.build());
            },
          );
          final repository = await gitRepository(name: 'kept');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          await until(
            () =>
                world.chats.agents.rowOf(coordinator.chatId)?.hcAddress != null,
          );
          refuse = true;
        });

        group(
          'when the app follows its project\'s work, which fails, and follows it again,',
          () {
            Object? failed;
            late List<WorkEvent> again;

            setUpAll(() async {
              final projectId = world.projectOf(coordinator);
              try {
                await untilDone(
                  world.reviews.work(projectId).toList(),
                  'its work to fail',
                );
              } on StateError catch (error) {
                failed = error;
              }
              again = await followingWork(world.reviews.work(projectId));
            });

            test(
              'then the first follow fails with the database\'s refusal.',
              () {
                expect(
                  failed,
                  isA<StateError>().having(
                    (error) => error.message,
                    'message',
                    'the database refused it once',
                  ),
                );
              },
            );

            test(
              'then the second holds its row, to review with its one file.',
              () {
                final row = rowsHeld(again)['chat:${coordinator.chatId}'];

                expect([row?.files, row?.group], [1, ReviewGroup.toReview]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in "unkept" on the branch "picker", one commit beyond main adding lib/picker.dart, and its project\'s work followed until read, then left, while the database refused to keep it,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          final repository = await gitRepository(name: 'unkept');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          await until(
            () =>
                world.chats.agents.rowOf(coordinator.chatId)?.hcAddress != null,
          );
          final projectId = world.projectOf(coordinator);
          // A real refusal of SQLite's, as a full disk's.
          await sessionBuilder.build().db.unsafeExecute('''
            CREATE TRIGGER refuse_work_kept
            BEFORE INSERT ON work_kept
            BEGIN
              SELECT RAISE(FAIL, 'the disk is full');
            END
          ''');
          addTearDown(
            () => sessionBuilder.build().db.unsafeExecute(
              'DROP TRIGGER IF EXISTS refuse_work_kept',
            ),
          );
          await untilDone(
            world.reviews
                .work(projectId)
                .takeWhile((event) => event.kind != WorkEventKind.read)
                .toList(),
            'its work read',
          );
          await until(
            () => world.logLines.any(
              (line) => line.startsWith('could not keep project $projectId'),
            ),
          );
        });

        group(
          'when the database takes writes again, the app follows the work again until read, leaves it, and the server restarts,',
          () {
            late WorkEvent first;

            setUpAll(() async {
              final projectId = world.projectOf(coordinator);
              await sessionBuilder.build().db.unsafeExecute(
                'DROP TRIGGER refuse_work_kept',
              );
              await untilDone(
                world.reviews
                    .work(projectId)
                    .takeWhile((event) => event.kind != WorkEventKind.read)
                    .toList(),
                'its work read',
              );
              await world.restart();
              first = await untilDone(
                world.reviews.work(projectId).first,
                'its first event',
              );
            });

            test(
              'then the first event after the restart is a snapshot holding its row, to review with its one file.',
              () {
                expect(toldIn([first]), [
                  [
                    WorkEventKind.snapshot,
                    ['chat:${coordinator.chatId}', 1, ReviewGroup.toReview],
                  ],
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in "emptied" on the branch "picker", one commit beyond main adding lib/picker.dart, its project\'s work read and kept, '
      'then followed while the database refused to keep it, and picker reset to main, its row told gone,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          final repository = await gitRepository(name: 'emptied');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          await until(
            () =>
                world.chats.agents.rowOf(coordinator.chatId)?.hcAddress != null,
          );
          final projectId = world.projectOf(coordinator);
          await untilDone(
            world.reviews
                .work(projectId)
                .takeWhile((event) => event.kind != WorkEventKind.read)
                .toList(),
            'its work read',
          );
          final events = <WorkEvent>[];
          final followed = world.reviews.work(projectId).listen(events.add);
          await until(
            () => events.any((event) => event.kind == WorkEventKind.read),
            within: const Duration(seconds: 30),
          );
          // A real refusal of SQLite's, as a full disk's.
          await sessionBuilder.build().db.unsafeExecute('''
            CREATE TRIGGER refuse_work_emptied
            BEFORE INSERT ON work_kept
            BEGIN
              SELECT RAISE(FAIL, 'the disk is full');
            END
          ''');
          addTearDown(
            () => sessionBuilder.build().db.unsafeExecute(
              'DROP TRIGGER IF EXISTS refuse_work_emptied',
            ),
          );
          await gitIn(repository, ['reset', '-q', '--hard', 'main']);
          await until(
            () => events.any((event) => event.kind == WorkEventKind.removed),
            within: const Duration(seconds: 30),
          );
          await until(
            () => world.logLines.any(
              (line) => line.startsWith('could not keep project $projectId'),
            ),
          );
          await followed.cancel();
        });

        group(
          'when the database takes writes again, the app follows the work again until read, leaves it, and the server restarts,',
          () {
            late WorkEvent first;

            setUpAll(() async {
              final projectId = world.projectOf(coordinator);
              await sessionBuilder.build().db.unsafeExecute(
                'DROP TRIGGER refuse_work_emptied',
              );
              await untilDone(
                world.reviews
                    .work(projectId)
                    .takeWhile((event) => event.kind != WorkEventKind.read)
                    .toList(),
                'its work read',
              );
              await world.restart();
              first = await untilDone(
                world.reviews.work(projectId).first,
                'its first event',
              );
            });

            test(
              'then the first event after the restart is a snapshot holding no row.',
              () {
                expect(toldIn([first]), [
                  [WorkEventKind.snapshot],
                ]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
