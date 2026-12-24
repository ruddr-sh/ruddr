import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart' show scratchFolder;
import '../support/scratch_files.dart' show writeFiles;
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/git_processes.dart';
import 'support/review_repos.dart';
import 'support/work_records.dart';

/// A chat's review holds its work (S130; review.md, Round 3): every folder
/// its agent started in, wrote in or ran commands in that holds a change
/// of its own, on a branch of its project's repository, each with its
/// branch's commits beyond its base and what isn't committed yet, read in
/// the folder itself. A file another chat's tools wrote there stays out.
/// Folders join as the agent works in them, with a line in the chat, and
/// leave once nothing of theirs is left. The records are made up.
void main() {
  withServerpod('A chat\'s review of its work', (sessionBuilder, _) {
    DateTime at(int hour, int minute) =>
        DateTime.utc(2026, 11, 15, hour, minute);

    /// The view of review [pageId] as the app's open reads it.
    Future<ReviewView> viewOf(DecisionWorld world, int pageId) async =>
        (await world.reviewViewing(pageId)).first.view!;

    /// The page of [caller]'s review on [topic].
    Future<int> pageOf(
      DecisionWorld world,
      Teammate caller,
      String topic,
    ) async => (await world.pageRowsOf(
      caller,
    )).singleWhere((page) => page.topic == topic).id!;

    group(
      'Given a coordinator in "app" on the branch "picker", whose agent wrote lib/picker.dart there, committed as "feat: Draw the picker" at 9:00, '
      'then made the worktree app-sled beside it on the branch "sled", wrote lib/sled.dart there and committed it as "feat: Steer the sled" at 9:30,',
      () {
        late DecisionWorld world;
        late String repository;
        late String sled;
        late String draw;
        late String steer;
        late Teammate first;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          sled = '${Directory(repository).parent.path}/app-sled';
          draw = await commitChanges(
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
          steer = await commitChanges(
            sled,
            'feat: Steer the sled',
            branch: 'sled',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/sled.dart': numberedLines(2)},
          );
          first = await world.coordinatorInRepository(repository);
          await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
            claudeCommand(
              'git worktree add -b sled ../app-sled main',
              cwd: repository,
              at: at(9, 10),
            ),
            claudeWrite('$sled/lib/sled.dart', cwd: repository, at: at(9, 20)),
          ], session: 'work-sled');
        });

        group('when its agent runs `ruddr review open`,', () {
          late String line;
          late ReviewView view;

          setUpAll(() async {
            line = await world.reviews.openFor(first.token, null);
            view = await viewOf(
              world,
              await pageOf(world, first, 'review-picker'),
            );
          });

          test('then it prints the review of its first folder\'s branch.', () {
            expect(
              line,
              'review-picker · review · close it with ruddr review close review-picker once its work is done',
            );
          });

          test(
            'then its folders are app, where it started, on picker, then app-sled, by its path from app, on sled.',
            () {
              expect(
                [
                  for (final folder in view.folders!)
                    (
                      folder.key,
                      folder.path,
                      folder.name,
                      folder.branch,
                      folder.started,
                    ),
                ],
                [
                  ('', repository, 'app', 'picker', true),
                  ('../app-sled', sled, 'app-sled', 'sled', false),
                ],
              );
            },
          );

          test(
            'then its files are lib/picker.dart in app, by its path alone, the same there (S626), and lib/sled.dart in app-sled, by its path there too.',
            () {
              expect(
                [
                  for (final file in view.files)
                    (file.path, file.folder, file.folderPath, file.uncommitted),
                ],
                [
                  ('lib/picker.dart', '', null, false),
                  (
                    '../app-sled/lib/sled.dart',
                    '../app-sled',
                    'lib/sled.dart',
                    false,
                  ),
                ],
              );
            },
          );

          test(
            'then its commits are each folder\'s, each keyed by its folder.',
            () {
              expect(
                [
                  for (final commit in view.commits)
                    (commit.subject, commit.folder, commit.key),
                ],
                [
                  ('feat: Draw the picker', '', draw),
                  ('feat: Steer the sled', '../app-sled', '../app-sled@$steer'),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", whose agent committed lib/picker.dart as "feat: Draw the picker", '
      'and wrote notes.md in a scratch folder outside the repository, lib/probe.dart in the detached worktree app-probe, '
      'build/out.txt in app\'s ignored build folder, and lib/review.dart in a worktree under app\'s ignored .ruddr,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate first;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'chore: Ignore what is built',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'.gitignore': 'build/\n.ruddr/\n'},
          );
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final scratch = await scratchFolder('scratch');
          await File('$scratch/notes.md').writeAsString('Notes\n');
          final probe = '${Directory(repository).parent.path}/app-probe';
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '--detach',
            probe,
            'main',
          ]);
          await writeIn(probe, 'lib/probe.dart', 'probe\n');
          await writeIn(repository, 'build/out.txt', 'built\n');
          final ruddr = '$repository/.ruddr/review-sled';
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'review-sled',
            ruddr,
            'main',
          ]);
          await commitChanges(
            ruddr,
            'feat: Review the sled',
            branch: 'review-sled',
            at: '2026-11-15T09:10:00Z',
            files: {'lib/review.dart': 'review\n'},
          );
          first = await world.coordinatorInRepository(repository);
          await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
            claudeWrite('$scratch/notes.md', cwd: repository, at: at(9, 1)),
            claudeWrite('$probe/lib/probe.dart', cwd: repository, at: at(9, 2)),
            claudeWrite(
              '$repository/build/out.txt',
              cwd: repository,
              at: at(9, 3),
            ),
            claudeWrite('$ruddr/lib/review.dart', cwd: ruddr, at: at(9, 4)),
          ], session: 'work-left-out');
        });

        test(
          'when its agent runs `ruddr review open`, '
          'then its review holds app alone, its one file lib/picker.dart.',
          () async {
            await world.reviews.openFor(first.token, null);
            final view = await viewOf(
              world,
              await pageOf(world, first, 'review-picker'),
            );

            expect(
              [
                [for (final folder in view.folders!) folder.name],
                [for (final file in view.files) file.path],
              ],
              [
                ['app'],
                ['lib/picker.dart'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given two coordinators in "app" on the branch "picker", main at 8:00: '
      'the first\'s agent wrote lib/picker.dart at 8:50, committed as "feat: Draw the picker" at 9:00, '
      'and the second\'s wrote lib/sled.dart at 9:30, not committed,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late Teammate second;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'chore: Start the app',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'README.md': 'App\n'},
          );
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          await writeIn(repository, 'lib/sled.dart', numberedLines(2));
          first = await world.coordinatorInRepository(repository);
          second = await world.coordinatorBeside(first);
          await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
          ], session: 'work-first');
          await world.recordFor(second, [
            claudeWrite(
              '$repository/lib/sled.dart',
              cwd: repository,
              at: at(9, 30),
            ),
          ], session: 'work-second');
        });

        test(
          'when the first\'s agent runs `ruddr review open`, '
          'then its review holds lib/picker.dart alone, and only its commit.',
          () async {
            await world.reviews.openFor(first.token, null);
            final view = await viewOf(
              world,
              await pageOf(world, first, 'review-picker'),
            );

            expect(
              [
                [for (final file in view.files) file.path],
                [for (final commit in view.commits) commit.subject],
              ],
              [
                ['lib/picker.dart'],
                ['feat: Draw the picker'],
              ],
            );
          },
        );

        test(
          'when the second\'s agent runs `ruddr review open`, '
          'then it opens review-picker, holding lib/sled.dart alone, not committed.',
          () async {
            final line = await world.reviews.openFor(second.token, null);
            final view = await viewOf(
              world,
              await pageOf(world, second, 'review-picker'),
            );

            expect(
              [
                line,
                [
                  for (final file in view.files) (file.path, file.uncommitted),
                ],
              ],
              [
                'review-picker · review · close it with ruddr review close review-picker once its work is done',
                [('lib/sled.dart', true)],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", whose commit "feat: Draw the picker" adds lib/picker.dart, '
      'then lib/picker.dart\'s line 2 changed and lib/sled.dart added, neither committed,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate first;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          await writeIn(
            repository,
            'lib/picker.dart',
            numberedLines(3, replaced: {2: 'named 2'}),
          );
          await writeIn(repository, 'lib/sled.dart', numberedLines(2));
          first = await world.coordinatorInRepository(repository);
        });

        group('when its agent runs `ruddr review open`,', () {
          late String statusBefore;
          late String objectsBefore;
          late ReviewView view;
          late String statusAfter;
          late String objectsAfter;

          setUpAll(() async {
            statusBefore = await gitIn(repository, ['status', '--porcelain']);
            objectsBefore = await gitIn(repository, ['count-objects', '-v']);
            await world.reviews.openFor(first.token, null);
            view = await viewOf(
              world,
              await pageOf(world, first, 'review-picker'),
            );
            statusAfter = await gitIn(repository, ['status', '--porcelain']);
            objectsAfter = await gitIn(repository, ['count-objects', '-v']);
          });

          test(
            'then lib/picker.dart and lib/sled.dart are each marked not committed.',
            () {
              expect(
                [
                  for (final file in view.files) (file.path, file.uncommitted),
                ],
                [('lib/picker.dart', true), ('lib/sled.dart', true)],
              );
            },
          );

          test(
            'then its commits are "feat: Draw the picker", then what isn\'t committed, marked so, its line 2 of lib/picker.dart and lib/sled.dart.',
            () {
              expect(
                [
                  for (final commit in view.commits)
                    [commit.subject, commit.uncommitted, commit.files],
                ],
                [
                  [
                    'feat: Draw the picker',
                    false,
                    ['lib/picker.dart'],
                  ],
                  [
                    'Not committed',
                    true,
                    ['lib/picker.dart', 'lib/sled.dart'],
                  ],
                ],
              );
            },
          );

          test(
            'then the repository\'s status and its objects stay as they were.',
            () {
              expect(
                [statusAfter, objectsAfter],
                [statusBefore, objectsBefore],
              );
            },
          );
        });
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", made from main with no commit of its own, lib/picker.dart written and not committed,',
      () {
        late DecisionWorld world;
        late Teammate first;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'app');
          await gitIn(repository, ['checkout', '-q', '-b', 'picker']);
          await writeIn(repository, 'lib/picker.dart', numberedLines(3));
          first = await world.coordinatorInRepository(repository);
        });

        test(
          'when its agent runs `ruddr review open`, '
          'then it opens, its one commit what isn\'t committed, adding lib/picker.dart.',
          () async {
            final line = await world.reviews.openFor(first.token, null);
            final view = await viewOf(
              world,
              await pageOf(world, first, 'review-picker'),
            );

            expect(
              [
                line,
                [
                  for (final commit in view.commits)
                    [commit.subject, commit.uncommitted, commit.files],
                ],
              ],
              [
                'review-picker · review · close it with ruddr review close review-picker once its work is done',
                [
                  [
                    'Not committed',
                    true,
                    ['lib/picker.dart'],
                  ],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of a coordinator\'s work in "app" on the branch "picker" and in its worktree app-sled on the branch "sled", each with a commit, '
      'a device following it,',
      () {
        late DecisionWorld world;
        late String repository;
        late String sled;
        late List<ReviewEvent> following;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          sled = '${Directory(repository).parent.path}/app-sled';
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
          await commitChanges(
            sled,
            'feat: Steer the sled',
            branch: 'sled',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/sled.dart': numberedLines(2)},
          );
          final first = await world.coordinatorInRepository(repository);
          await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
            claudeWrite('$sled/lib/sled.dart', cwd: repository, at: at(9, 20)),
          ], session: 'work-dropped');
          await world.reviews.openFor(first.token, null);
          following = await world.reviewViewing(
            await pageOf(world, first, 'review-picker'),
          );
        });

        group('when app-sled is removed and its branch deleted,', () {
          late ReviewView view;

          setUpAll(() async {
            await gitIn(repository, ['worktree', 'remove', '--force', sled]);
            await gitIn(repository, ['branch', '-D', 'sled']);
            await until(
              () => following.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.folders!.length == 1,
              ),
              within: const Duration(seconds: 30),
            );
            view = following
                .lastWhere((event) => event.kind == ReviewEventKind.head)
                .view!;
          });

          test(
            'then the device is told the review holds app alone, its one file lib/picker.dart.',
            () {
              expect(
                [
                  [for (final folder in view.folders!) folder.name],
                  [for (final file in view.files) file.path],
                ],
                [
                  ['app'],
                  ['lib/picker.dart'],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given the review of a coordinator\'s work in "app" on the branch "picker", opened by its agent, a device following it,',
      () {
        late DecisionWorld world;
        late String repository;
        late String record;
        late Teammate first;
        late List<ReviewEvent> following;

        setUpAll(() async {
          // As the server wires them: the agents' turns reach the reviews.
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          first = await world.coordinatorInRepository(repository);
          record = await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
          ], session: 'work-joined');
          world.chats.terminals.status(first.agent.id, 'working');
          await world.reviews.openFor(first.token, null);
          following = await world.reviewViewing(
            await pageOf(world, first, 'review-picker'),
          );
        });

        group(
          'when its agent makes the worktree app-sled on the branch "sled", writes lib/sled.dart there, commits it as "feat: Steer the sled", and ends its turn,',
          () {
            late ReviewView view;
            late List<Object?> folderLines;

            setUpAll(() async {
              final sled = '${Directory(repository).parent.path}/app-sled';
              await gitIn(repository, [
                'worktree',
                'add',
                '-q',
                '-b',
                'sled',
                sled,
                'main',
              ]);
              await commitChanges(
                sled,
                'feat: Steer the sled',
                branch: 'sled',
                at: '2026-11-15T09:30:00Z',
                files: {'lib/sled.dart': numberedLines(2)},
              );
              await appendLines(record, [
                claudeCommand(
                  'git worktree add -b sled ../app-sled main',
                  cwd: repository,
                  at: at(9, 10),
                ),
                claudeWrite(
                  '$sled/lib/sled.dart',
                  cwd: repository,
                  at: at(9, 20),
                ),
              ]);
              world.chats.terminals.status(first.agent.id, 'idle');
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.folders!.length == 2,
                ),
                within: const Duration(seconds: 30),
              );
              view = following
                  .lastWhere((event) => event.kind == ReviewEventKind.head)
                  .view!;
              folderLines = [
                for (final line in world.pageThreadOf(first, 'review-picker'))
                  if (line['kind'] == 'folder') line['text'],
              ];
            });

            test(
              'then the device is told the review holds app, then app-sled, with lib/sled.dart.',
              () {
                expect(
                  [
                    [for (final folder in view.folders!) folder.name],
                    [for (final file in view.files) file.path],
                  ],
                  [
                    ['app', 'app-sled'],
                    ['lib/picker.dart', '../app-sled/lib/sled.dart'],
                  ],
                );
              },
            );

            test(
              'then the review\'s thread holds the folder\'s line, "app-sled · sled".',
              () {
                expect(folderLines, ['app-sled · sled']);
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of a coordinator\'s work in "app" on the branch "picker", '
      'whose agent had also made the worktree app-sled on the branch "sled" and run a command there, nothing in it its own yet, '
      'a device following it,',
      () {
        late DecisionWorld world;
        late String repository;
        late String sled;
        late Teammate first;
        late List<ReviewEvent> following;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          sled = '${Directory(repository).parent.path}/app-sled';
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
          first = await world.coordinatorInRepository(repository);
          await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
            claudeCommand('dart pub get', cwd: sled, at: at(9, 10)),
          ], session: 'work-gains');
          await world.reviews.openFor(first.token, null);
          following = await world.reviewViewing(
            await pageOf(world, first, 'review-picker'),
          );
        });

        group('when a commit "feat: Steer the sled" lands in app-sled,', () {
          late ReviewView view;
          late List<Object?> folderLines;

          setUpAll(() async {
            await commitChanges(
              sled,
              'feat: Steer the sled',
              branch: 'sled',
              at: '2026-11-15T09:30:00Z',
              files: {'lib/sled.dart': numberedLines(2)},
            );
            await until(
              () => following.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.folders!.length == 2,
              ),
              within: const Duration(seconds: 30),
            );
            view = following
                .lastWhere((event) => event.kind == ReviewEventKind.head)
                .view!;
            folderLines = [
              for (final line in world.pageThreadOf(first, 'review-picker'))
                if (line['kind'] == 'folder') line['text'],
            ];
          });

          test(
            'then the device is told the review holds app, then app-sled, with lib/sled.dart.',
            () {
              expect(
                [
                  [for (final folder in view.folders!) folder.name],
                  [for (final file in view.files) file.path],
                ],
                [
                  ['app', 'app-sled'],
                  ['lib/picker.dart', '../app-sled/lib/sled.dart'],
                ],
              );
            },
          );

          test(
            'then the review\'s thread holds the folder\'s line, "app-sled · sled".',
            () {
              expect(folderLines, ['app-sled · sled']);
            },
          );
        });
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", whose agent committed lib/picker.dart as "feat: Draw the picker", '
      'and committed lib/probe.dart in the worktree scratch/probe inside app, on the branch "probe", app ignoring scratch/,',
      () {
        late DecisionWorld world;
        late Teammate first;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'chore: Ignore the scratch folder',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'.gitignore': 'scratch/\n'},
          );
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final probe = '$repository/scratch/probe';
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'probe',
            probe,
            'main',
          ]);
          await commitChanges(
            probe,
            'test: Try the probe',
            branch: 'probe',
            at: '2026-11-15T09:10:00Z',
            files: {'lib/probe.dart': 'probe\n'},
          );
          first = await world.coordinatorInRepository(repository);
          await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
            claudeWrite('$probe/lib/probe.dart', cwd: repository, at: at(9, 5)),
          ], session: 'work-ignored');
        });

        test(
          'when its agent runs `ruddr review open`, '
          'then its review holds app alone, its one file lib/picker.dart.',
          () async {
            await world.reviews.openFor(first.token, null);
            final view = await viewOf(
              world,
              await pageOf(world, first, 'review-picker'),
            );

            expect(
              [
                [for (final folder in view.folders!) folder.name],
                [for (final file in view.files) file.path],
              ],
              [
                ['app'],
                ['lib/picker.dart'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of a coordinator\'s work in "app" on the branch "picker", its one commit "feat: Draw the picker" beyond main, '
      'a device following it,',
      () {
        late DecisionWorld world;
        late String repository;
        late String main;
        late List<ReviewEvent> following;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          main = await gitIn(repository, ['rev-parse', 'main']);
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final first = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(first.token, null);
          following = await world.reviewViewing(
            await pageOf(world, first, 'review-picker'),
          );
        });

        group('when picker is reset to main, dropping that commit,', () {
          late ReviewView view;

          setUpAll(() async {
            await gitIn(repository, ['reset', '-q', '--hard', main]);
            await until(
              () => following.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.head == main,
              ),
              within: const Duration(seconds: 30),
            );
            view = following
                .lastWhere((event) => event.kind == ReviewEventKind.head)
                .view!;
          });

          test(
            'then the device is told the review holds no folder and no file, at main\'s commit.',
            () {
              expect(
                [view.folders, view.files, view.head],
                [isEmpty, isEmpty, main],
              );
            },
          );
        });
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", its one commit "feat: Draw the picker" beyond main, '
      'whose review you opened from its chat, its read of app done and its follow of it holding before it starts,',
      () {
        late DecisionWorld world;
        late HeldGit git;
        late String repository;
        late int pageId;

        setUp(() async {
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            git: git.git,
            gitEnvironment: git.environment,
          );
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final first = await world.coordinatorInRepository(repository);
          // The first call naming a working tree's index is its follow's.
          await git.holdLast('index');
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          await until(() => git.held);
        });

        test(
          'when "fix: Name the picker" is committed on picker before the follow starts, '
          'then a device following the review is told that head once it starts.',
          () async {
            final fix = await commitChanges(
              repository,
              'fix: Name the picker',
              branch: 'picker',
              at: '2026-11-15T09:30:00Z',
              files: {
                'lib/picker.dart': numberedLines(3, replaced: {2: 'name'}),
              },
            );
            await git.release();
            final following = await world.reviewViewing(pageId);
            await until(
              () => following.any((event) => event.view?.head == fix),
            );

            expect(
              following.lastWhere((event) => event.view != null).view!.head,
              fix,
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", its one commit "feat: Draw the picker" beyond main, '
      'whose review you opened from its chat, its follow of app watching, '
      'whose agent then ran `dart pub get` in the worktree app-sled on the branch "sled" and ended its turn, '
      'the follow of app-sled holding before it starts,',
      () {
        late DecisionWorld world;
        late HeldGit git;
        late HeldWatches watches;

        setUp(() async {
          git = await HeldGit.make();
          watches = HeldWatches();
          // As the server wires them: the agents' turns reach the reviews.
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
          final first = await world.coordinatorInRepository(repository);
          final record = await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
          ], session: 'work-stopping');
          world.chats.terminals.status(first.agent.id, 'working');
          await world.reviews.openForChat(first.chatId);
          // app's index, picker's ref and main's.
          await until(
            () => watches.started == 3,
          );
          // The next call naming a working tree's index is app-sled's
          // follow's.
          await git.holdLast('index');
          await appendLines(record, [
            claudeCommand('dart pub get', cwd: sled, at: at(9, 10)),
          ]);
          world.chats.terminals.status(first.agent.id, 'idle');
          await until(() => git.held, within: const Duration(seconds: 30));
        });

        test(
          'when the server stops while a watch of app holds its end, and app-sled\'s follow starts meanwhile, '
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
            // app-sled's index, sled's ref and main's, started, then
            // stopped as the server stops.
            await until(
              () => watches.started == 6 && watches.ended == 3,
            );
            watches.release();

            expect(await stopping, isNull);
          },
        );
      },
    );

    group(
      'Given a coordinator in "app" on the branch "picker", whose agent wrote lib/picker.dart there, not committed, whose review you opened from its chat, '
      'and lib/picker.dart added to app\'s index since, git holding as the review\'s read writes it in the server\'s data directory,',
      () {
        late DecisionWorld world;
        late HeldGit git;
        late HeldWatches watches;
        late String repository;

        setUp(() async {
          git = await HeldGit.make();
          watches = HeldWatches();
          world = await DecisionWorld.start(
            sessionBuilder,
            git: git.git,
            gitEnvironment: git.environment,
            watch: watches.watch,
          );
          repository = await gitRepository(name: 'app');
          await gitIn(repository, ['checkout', '-q', '-b', 'picker']);
          await writeFiles(repository, {'lib/picker.dart': numberedLines(3)});
          final first = await world.coordinatorInRepository(repository);
          await world.recordFor(first, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: at(8, 50),
            ),
          ], session: 'work-writing');
          await world.reviews.openForChat(first.chatId);
          // app's index, picker's ref and main's.
          await until(() => watches.started == 3, what: 'app followed');
          await git.holdLast('write-tree');
          await gitIn(repository, ['add', 'lib/picker.dart']);
          await until(() => git.held, what: 'the read\'s write held');
        });

        test(
          'when the decisions close, git let go once they stopped following app, '
          'then they close only once git has written it (S681).',
          () async {
            final closed = world.decisions.close().then((_) => git.heldEnded);
            await until(
              () =>
                  watches.ended == 3 &&
                  !gitsReading(
                    repository,
                  ).any((running) => running.args.contains('--batch')),
              what: 'app followed no more',
            );
            await pumpEventQueue();
            await git.release();

            expect(await closed, isTrue);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
