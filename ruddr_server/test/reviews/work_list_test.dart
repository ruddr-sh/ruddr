import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart' show writeFiles;
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/review_repos.dart';
import 'support/work_events.dart';
import 'support/work_records.dart';

/// A project's work, as Code's Work lists it (S130; review.md, Round 3):
/// a row for each chat's work, with a review or with folders holding its
/// changes, and for each coordinator's team, in its group. Waiting on you:
/// its agent asked with `ruddr review open` and you haven't opened it
/// since, or a note of yours has an answer you haven't read. To review: a
/// change you haven't marked. Reviewed: every change marked, nothing new
/// since. A member has no row of its own. Streamed as the rows change.
void main() {
  withServerpod('A project\'s work', (sessionBuilder, _) {
    /// The rows [events] hold once read, by their chats.
    Map<int, WorkRow> rowsOf(List<WorkEvent> events) => {
      for (final row in rowsHeld(events).values) row.chatId: row,
    };

    /// The latest row of chat [chatId] [events] told.
    WorkRow? latestOf(List<WorkEvent> events, int chatId) => [
      for (final event in events)
        if (event.kind == WorkEventKind.snapshot)
          ...event.rows!.where((row) => row.chatId == chatId)
        else if (event.row case final row? when row.chatId == chatId)
          row,
    ].lastOrNull;

    /// Follows project [projectId]'s work until the test or group ends,
    /// its reading waited for (S159).
    Future<List<WorkEvent>> following(DecisionWorld world, int projectId) =>
        followingWork(world.reviews.work(projectId));

    group(
      'Given a project "app" with three coordinators: one on the branch "picker", one commit beyond main, whose agent ran `ruddr review open`; '
      'one in the worktree app-sled on the branch "sled", one commit beyond main, with no review; '
      'and one in the worktree app-rail on the branch "rail", one commit beyond main, whose review you opened and marked whole,',
      () {
        late DecisionWorld world;
        late Teammate asked;
        late Teammate unreviewed;
        late Teammate reviewed;

        setUpAll(() async {
          // As the server wires them: the reviews follow the chats.
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          final repository = await gitRepository(name: 'app');
          final parent = Directory(repository).parent.path;
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          for (final branch in ['sled', 'rail']) {
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              branch,
              '$parent/app-$branch',
              'main',
            ]);
          }
          await commitChanges(
            '$parent/app-sled',
            'feat: Steer the sled',
            branch: 'sled',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/sled.dart': numberedLines(2)},
          );
          await commitChanges(
            '$parent/app-rail',
            'feat: Lay the rail',
            branch: 'rail',
            at: '2026-11-15T09:45:00Z',
            files: {'lib/rail.dart': numberedLines(1)},
          );
          asked = await world.coordinatorInRepository(repository);
          unreviewed = await coordinatorIn(
            world.chats,
            cwd: '$parent/app-sled',
          );
          reviewed = await coordinatorIn(world.chats, cwd: '$parent/app-rail');
          await world.reviews.openFor(asked.token, null);
          final rail = (await world.reviews.openForChat(reviewed.chatId)).id!;
          await world.reviewViewing(rail);
          await world.reviews.markFile(rail, 'lib/rail.dart', marked: true);
        });

        group('when the app follows the project\'s work,', () {
          late Map<int, WorkRow> rows;

          setUpAll(() async {
            rows = rowsOf(await following(world, world.projectOf(asked)));
          });

          test(
            'then the asked one waits on you, the one with no review is to review, and the one marked whole is reviewed, each a chat\'s row.',
            () {
              expect(
                {
                  for (final MapEntry(key: chatId, value: row) in rows.entries)
                    chatId: (row.kind, row.group),
                },
                {
                  asked.chatId: (WorkRowKind.chat, ReviewGroup.waitingOnYou),
                  unreviewed.chatId: (WorkRowKind.chat, ReviewGroup.toReview),
                  reviewed.chatId: (WorkRowKind.chat, ReviewGroup.reviewed),
                },
              );
            },
          );

          test(
            'then the asked one says it waits on you as its agent asked, and the others wait on nothing.',
            () {
              expect(
                {
                  for (final MapEntry(key: chatId, value: row) in rows.entries)
                    chatId: row.waits,
                },
                {
                  asked.chatId: WorkWaits.ask,
                  unreviewed.chatId: null,
                  reviewed.chatId: null,
                },
              );
            },
          );

          test(
            'then each row names its folder and branch, nothing left not committed, its one file and the lines it adds.',
            () {
              expect(
                [
                  for (final teammate in [asked, unreviewed, reviewed])
                    if (rows[teammate.chatId] case final row?)
                      [
                        [
                          for (final folder in row.folders)
                            [folder.name, folder.branch, folder.uncommitted],
                        ],
                        row.files,
                        row.added,
                        row.removed,
                      ],
                ],
                [
                  [
                    [
                      ['app', 'picker', false],
                    ],
                    1,
                    3,
                    0,
                  ],
                  [
                    [
                      ['app-sled', 'sled', false],
                    ],
                    1,
                    2,
                    0,
                  ],
                  [
                    [
                      ['app-rail', 'rail', false],
                    ],
                    1,
                    1,
                    0,
                  ],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a coordinator on the branch "picker", one commit beyond main, the app following its project\'s work,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late List<WorkEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          first = await world.coordinatorInRepository(repository);
          events = await following(world, world.projectOf(first));
        });

        test(
          'when its agent runs `ruddr review open`, '
          'then its row, to review before, moves to Waiting on you, on its review.',
          () async {
            final before = latestOf(events, first.chatId)!.group;
            await world.reviews.openFor(first.token, null);
            await until(
              () =>
                  latestOf(events, first.chatId)?.pageId != null &&
                  latestOf(events, first.chatId)?.group != ReviewGroup.toReview,
              within: const Duration(seconds: 30),
            );
            final after = latestOf(events, first.chatId)!;

            expect(
              [before, after.group, after.kind],
              [
                ReviewGroup.toReview,
                ReviewGroup.waitingOnYou,
                WorkRowKind.chat,
              ],
            );
          },
        );

        group('and its agent having run `ruddr review open`,', () {
          late int pageId;

          setUp(() async {
            await world.reviews.openFor(first.token, null);
            pageId = (await world.pageRowsOf(first)).single.id!;
            await until(
              () =>
                  latestOf(events, first.chatId)?.group ==
                  ReviewGroup.waitingOnYou,
              within: const Duration(seconds: 30),
            );
          });

          test(
            'when you open its review, '
            'then its row moves to To review.',
            () async {
              await world.reviewViewing(pageId);
              await until(
                () =>
                    latestOf(events, first.chatId)?.group !=
                    ReviewGroup.waitingOnYou,
                within: const Duration(seconds: 30),
              );

              expect(
                latestOf(events, first.chatId)!.group,
                ReviewGroup.toReview,
              );
            },
          );
        });
      },
    );

    group(
      'Given a coordinator on the branch "picker", one commit beyond main, with a member "implementer" in its team,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late Teammate member;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            roles: await teamRoles(),
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          member = await startIn(
            world.chats,
            coordinator,
            'implementer',
            name: 'implementer',
          );
        });

        test(
          'when the app follows the project\'s work, '
          'then it lists one row, the team\'s, with the coordinator\'s face then the member\'s, and none of the member\'s own.',
          () async {
            final events = await following(
              world,
              world.projectOf(coordinator),
            );

            expect(
              [
                for (final row in rowsHeld(events).values)
                  [row.key, row.kind, row.chatId, row.faces],
              ],
              [
                [
                  'team:${coordinator.chatId}',
                  WorkRowKind.team,
                  coordinator.chatId,
                  [coordinator.chatId, member.chatId],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator on the branch "picker", one commit beyond main, the app following its project\'s work, its row a chat\'s,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late List<WorkEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            roles: await teamRoles(),
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          events = await following(world, world.projectOf(coordinator));
        });

        test(
          'when a member "implementer" starts in its team, '
          'then its chat\'s row goes, and its team\'s comes, with both faces.',
          () async {
            final member = await startIn(
              world.chats,
              coordinator,
              'implementer',
              name: 'implementer',
            );
            await until(
              () => events.any(
                (event) => event.row?.key == 'team:${coordinator.chatId}',
              ),
              within: const Duration(seconds: 30),
            );

            expect(
              [
                [
                  for (final event in events.skip(1))
                    if (event.kind == WorkEventKind.removed) event.key,
                ],
                [
                  for (final event in events)
                    if (event.row case final row?
                        when row.key == 'team:${coordinator.chatId}')
                      row.faces,
                ].last,
              ],
              [
                ['chat:${coordinator.chatId}'],
                [coordinator.chatId, member.chatId],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", nothing beyond main yet and no review, its agent running, '
      'the app following its project\'s work, which lists no row,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late List<WorkEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          repository = await gitRepository(name: 'app');
          await gitIn(repository, ['checkout', '-q', '-b', 'picker']);
          coordinator = await world.coordinatorInRepository(repository);
          // Its chat as it stays: no change of its row reads it again.
          await until(
            () =>
                world.chats.agents.rowOf(coordinator.chatId)?.hcAddress != null,
          );
          events = await following(world, world.projectOf(coordinator));
        });

        test(
          'when "feat: Draw the picker" is committed on picker, '
          'then its row joins, to review, with its one file.',
          () async {
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            await until(
              () => latestOf(events, coordinator.chatId) != null,
              within: const Duration(seconds: 30),
            );
            final row = latestOf(events, coordinator.chatId)!;

            expect(
              [events.first.rows, row.group, row.files],
              [isEmpty, ReviewGroup.toReview, 1],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator on the branch "picker", one commit beyond main adding lib/picker.dart, '
      'whose review holds your note on lib/picker.dart\'s line 1 and its agent\'s answer you haven\'t read, '
      'the app following its project\'s work, its row waiting on you,',
      () {
        late DecisionWorld world;
        late String repository;
        late String head;
        late Teammate coordinator;
        late List<WorkEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          repository = await gitRepository(name: 'app');
          head = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          await world.reviewViewing(pageId);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'lib/picker.dart:1',
            element: '',
            text: 'Why a picker?',
          );
          await world.pages.reply(
            coordinator.token,
            'review-picker/n1',
            'It holds the choice.',
          );
          events = await following(world, world.projectOf(coordinator));
          await until(
            () =>
                latestOf(events, coordinator.chatId)?.group ==
                ReviewGroup.waitingOnYou,
            within: const Duration(seconds: 30),
          );
        });

        test(
          'when you look at its row, '
          'then it says it waits on you for that answer.',
          () async {
            expect(
              latestOf(events, coordinator.chatId)!.waits,
              WorkWaits.answer,
            );
          },
        );

        test(
          'when main takes that commit, '
          'then its row, its file gone, still waits on you.',
          () async {
            await gitIn(repository, ['branch', '-f', 'main', head]);
            await until(
              () => latestOf(events, coordinator.chatId)?.files == 0,
              within: const Duration(seconds: 30),
            );
            final row = latestOf(events, coordinator.chatId)!;

            expect(
              [row.files, row.group],
              [0, ReviewGroup.waitingOnYou],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", nothing beyond main yet and no review, its agent running, '
      'the app following its project\'s work, whose read of app is done and whose follow of it holds before it starts,',
      () {
        late DecisionWorld world;
        late HeldGit git;
        late String repository;
        late Teammate coordinator;
        late List<WorkEvent> events;

        setUp(() async {
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            git: git.git,
            gitEnvironment: git.environment,
          );
          repository = await gitRepository(name: 'app');
          await gitIn(repository, ['checkout', '-q', '-b', 'picker']);
          coordinator = await world.coordinatorInRepository(repository);
          // Its chat as it stays: no change of its row reads it again.
          await until(
            () =>
                world.chats.agents.rowOf(coordinator.chatId)?.hcAddress != null,
          );
          // The first call naming a working tree's index is its follow's.
          await git.holdLast('index');
          events = <WorkEvent>[];
          final listening = world.reviews
              .work(world.projectOf(coordinator))
              .listen(events.add);
          addTearDown(listening.cancel);
          await until(() => git.held, within: const Duration(seconds: 30));
        });

        test(
          'when "feat: Draw the picker" is committed on picker before the follow starts, '
          'then its row joins once it starts, to review, with its one file.',
          () async {
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            await git.release();
            await until(
              () => latestOf(events, coordinator.chatId) != null,
            );
            final row = latestOf(events, coordinator.chatId)!;

            expect([row.group, row.files], [ReviewGroup.toReview, 1]);
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", its one commit "feat: Draw the picker" beyond main and no review, its agent running, '
      'the app following its project\'s work, its follow of app watching, '
      'whose agent then wrote lib/sled.dart in the worktree app-sled on the branch "sled", committed as "feat: Steer the sled", '
      'and ended its turn, the read of app-sled for its row holding,',
      () {
        late DecisionWorld world;
        late HeldGit git;
        late HeldWatches watches;
        late Teammate coordinator;
        late List<WorkEvent> events;

        setUp(() async {
          git = await HeldGit.make();
          watches = HeldWatches();
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            git: git.git,
            gitEnvironment: git.environment,
            watch: watches.watch,
          );
          final repository = await gitRepository(name: 'app');
          final sled = '${Directory(repository).parent.path}/app-sled';
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'sled',
            sled,
            'main',
          ]);
          final steer = await commitChanges(
            sled,
            'feat: Steer the sled',
            branch: 'sled',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/sled.dart': numberedLines(2)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          await until(
            () =>
                world.chats.agents.rowOf(coordinator.chatId)?.hcAddress != null,
          );
          final record = await world.recordFor(coordinator, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 15, 8, 50),
            ),
          ], session: 'work-stopping');
          world.chats.terminals.status(coordinator.agent.id, 'working');
          events = await following(world, world.projectOf(coordinator));
          // app's index, picker's ref and main's.
          await until(
            () => watches.started == 3,
          );
          // The first call naming sled's commit last is its folder's read.
          await git.holdLast(steer);
          await appendLines(record, [
            claudeWrite(
              '$sled/lib/sled.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 15, 9, 20),
            ),
          ]);
          world.chats.terminals.status(coordinator.agent.id, 'idle');
          await until(() => git.held, within: const Duration(seconds: 30));
        });

        test(
          'when the server stops while a watch of app holds its end, and the read goes on meanwhile, '
          'then the stop ends with no error.',
          () async {
            watches.holdNextEnd();
            final stopping = world.decisions.close().then<Object?>(
              (_) => null,
              onError: (Object error) => error,
            );
            await until(
              () => watches.held,
            );
            await git.release();
            // The read told its row, app-sled in it.
            await until(
              () => latestOf(events, coordinator.chatId)?.folders.length == 2,
            );
            watches.release();

            expect(await stopping, isNull);
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", one commit beyond main, with no review, the app following its project\'s work, '
      'and lib/sled.dart written there since by its agent, not committed, its turn ended, git holding as its row\'s read writes it in the server\'s data directory,',
      () {
        late DecisionWorld world;
        late HeldGit git;
        late HeldWatches watches;

        setUp(() async {
          git = await HeldGit.make();
          watches = HeldWatches();
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            git: git.git,
            gitEnvironment: git.environment,
            watch: watches.watch,
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          await until(
            () =>
                world.chats.agents.rowOf(coordinator.chatId)?.hcAddress != null,
            what: 'the coordinator\'s terminal',
          );
          final record = await world.recordFor(coordinator, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 15, 8, 50),
            ),
          ], session: 'work-writing');
          world.chats.terminals.status(coordinator.agent.id, 'working');
          await following(world, world.projectOf(coordinator));
          // app's index, picker's ref and main's.
          await until(() => watches.started == 3, what: 'app followed');
          await git.holdLast('write-tree');
          await writeFiles(repository, {'lib/sled.dart': numberedLines(2)});
          await appendLines(record, [
            claudeWrite(
              '$repository/lib/sled.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 15, 9, 20),
            ),
          ]);
          world.chats.terminals.status(coordinator.agent.id, 'idle');
          await until(() => git.held, what: 'the row\'s read\'s write held');
        });

        test(
          'when the decisions close, git let go once they stopped following app, '
          'then they close only once git has written it (S681).',
          () async {
            final closed = world.decisions.close().then((_) => git.heldEnded);
            await until(
              () => watches.ended == 3,
              what: 'app followed no more',
            );
            await pumpEventQueue();
            await git.release();

            expect(await closed, isTrue);
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", with no review, whose agent wrote there and in the worktree scratch/sled on the branch "sled", '
      'and the app following its project\'s work, both folders watched, '
      'and its row read again as its turn ended, scratch ignored since and lib/rail.dart written in the worktree app-rail, the end of sled\'s first watch holding,',
      () {
        late DecisionWorld world;
        late HeldWatches watches;

        setUp(() async {
          watches = HeldWatches();
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            watch: watches.watch,
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final sled = '$repository/scratch/sled';
          final rail = '${Directory(repository).parent.path}/app-rail';
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'sled',
            sled,
            'main',
          ]);
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'rail',
            rail,
            'main',
          ]);
          final coordinator = await world.coordinatorInRepository(repository);
          await until(
            () =>
                world.chats.agents.rowOf(coordinator.chatId)?.hcAddress != null,
            what: 'the coordinator\'s terminal',
          );
          final record = await world.recordFor(coordinator, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 15, 8, 50),
            ),
            claudeWrite(
              '$sled/lib/sled.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 15, 8, 55),
            ),
          ], session: 'work-moving-as-it-stops');
          world.chats.terminals.status(coordinator.agent.id, 'working');
          await following(world, world.projectOf(coordinator));
          // app's index, picker's ref and main's; sled's index, its ref and
          // main's.
          await until(
            () => watches.started == 6,
            what: 'app and sled followed',
          );
          watches.holdNextEnd();
          await writeFiles(repository, {'.gitignore': 'scratch/\n'});
          await writeFiles(rail, {'lib/rail.dart': numberedLines(2)});
          await appendLines(record, [
            claudeWrite(
              '$rail/lib/rail.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 15, 9, 20),
            ),
          ]);
          world.chats.terminals.status(coordinator.agent.id, 'idle');
          await until(
            () => watches.held,
            within: const Duration(seconds: 30),
            what: 'the end of sled\'s first watch held',
          );
        });

        test(
          'when the server stops, that end let go once it stopped following app, '
          'then it follows neither app-rail nor app once it stopped (S930).',
          () async {
            final stopping = world.decisions.close();
            await until(
              () => watches.ended == 3,
              what: 'app followed no more',
            );
            watches.release();
            await stopping;

            expect(
              (started: watches.started, ended: watches.ended),
              (
                started: 6,
                ended: 6,
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
