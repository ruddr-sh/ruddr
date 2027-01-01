import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/work_events.dart';

/// A closed review keeps its threads, not its code (S291, review/p7 A):
/// Work's row under Reviewed, and its threads, each outdated, as an
/// outdated thread shows its lines. Its card and its row still say how much it
/// held as it closed (review-card/p1 A). Nothing of it reads git, so its
/// checkout may be gone and the server started again; its code's readers
/// refuse it, and its open again reads it live.
void main() {
  withServerpod(
    'A closed review keeps its threads, not its code',
    (sessionBuilder, _) {
      group(
        'Given a coordinator in the repository "app" on main, and the review of the branch "picker" of its worktree app-picker, holding "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened with `ruddr review open --branch picker`, '
        'and your note n1 on its lines 2 to 3, "Why two lines?", sent and answered by its agent, "One each.", '
        'and the review closed with `ruddr review close review-picker`, app-picker removed, and the server started again,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate first;
          late int pageId;
          late String draw;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            repository = await gitRepository(name: 'app');
            final worktree = '$repository-picker';
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'picker',
              worktree,
            ]);
            draw = await commitChanges(
              worktree,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-12-01T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(5)},
            );
            first = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(
              first.token,
              null,
              cwd: repository,
              branch: 'picker',
            );
            pageId = (await world.pageRowsOf(first)).single.id!;
            await _noted(
              world,
              pageId,
              path: 'lib/picker.dart:2-3',
              at: draw,
              text: 'Why two lines?',
            );
            await world.pages.reply(
              first.token,
              'review-picker/n1',
              'One each.',
            );
            await world.reviews.closeFor(first.token, 'review-picker');
            await gitIn(repository, ['worktree', 'remove', worktree]);
            await world.restart();
          });

          test(
            'when the app follows its project\'s work, '
            'then its row stands under Reviewed, closed, with the file and the five lines it closed with (review-card/p1 A), n1\'s answer unread waiting on you.',
            () async {
              final work = await followingWork(
                world.reviews.work(world.projectOf(first)),
              );
              final row = rowsHeld(work)['branch:$pageId'];

              expect(
                [
                  row?.group,
                  row?.closed,
                  row?.files,
                  row?.added,
                  row?.removed,
                  row?.waits,
                ],
                [
                  ReviewGroup.reviewed,
                  ReviewClose.closed,
                  1,
                  5,
                  0,
                  WorkWaits.answer,
                ],
              );
            },
          );

          test(
            'when you read n1\'s answer, and the app follows its project\'s work, '
            'then its row stands under Reviewed, closed, waiting on nothing, though you never opened it after its agent asked.',
            () async {
              await world.pages.read(pageId, 'n1');
              final work = await followingWork(
                world.reviews.work(world.projectOf(first)),
              );
              final row = rowsHeld(work)['branch:$pageId'];

              expect(
                [row?.group, row?.closed, row?.waits],
                [ReviewGroup.reviewed, ReviewClose.closed, null],
              );
            },
          );

          group('when the app opens its page,', () {
            late ReviewEvent snapshot;
            late PageViewEvent page;

            setUp(() async {
              snapshot = await untilDone(
                world.reviews.get(pageId).first,
                'the read of the review',
              );
              page = await untilDone(
                world.pages.get(pageId).first,
                'the read of its page',
              );
            });

            test(
              'then it holds no files, no commits and no folder on disk.',
              () {
                final view = snapshot.view!;

                expect(
                  [view.files, view.commits, view.path],
                  [isEmpty, isEmpty, isNull],
                );
              },
            );

            test(
              'then n1 stands outdated, on its head\'s side, its lines 2 to 3 as its note keeps them, "line 2" and "line 3".',
              () {
                final n1 = page.thread!.singleWhere(
                  (entry) => entry.id == 'n1',
                );

                expect(
                  [
                    for (final lines in snapshot.state!.lines!)
                      (lines.note, lines.path, lines.side),
                    n1.path,
                    n1.element,
                  ],
                  [
                    ('n1', null, ReviewSide.head),
                    'lib/picker.dart:2-3',
                    'line 2\nline 3',
                  ],
                );
              },
            );
          });

          test(
            'when its chat\'s card is read first, '
            'then it names picker\'s head, with the file, its five lines and the commit it closed with (review-card/p1 A).',
            () async {
              final card = await world.reviews.cardOf(pageId);

              expect(
                [
                  card?.head,
                  card?.files,
                  card?.commits,
                  card?.size?.files,
                  card?.size?.added,
                  card?.size?.removed,
                ],
                [draw, 1, 1, 1, 5, 0],
              );
            },
          );

          test(
            'when the app reads lib/picker.dart\'s lines 1 to 2 at its head, '
            'then it\'s refused: it keeps its threads, not its code.',
            () async {
              final failure = await failureOf(
                () => world.reviews.lines(
                  pageId,
                  'lib/picker.dart',
                  ReviewSide.head,
                  1,
                  2,
                ),
              );

              expect(failure, _closedError(pageId));
            },
          );

          test(
            'when the app opens "feat: Draw the picker" in History, '
            'then it\'s refused: it keeps its threads, not its code.',
            () async {
              final failure = await failureOf(
                () => world.reviews.commitDiff(pageId, draw),
              );

              expect(failure, _closedError(pageId));
            },
          );

          test(
            'when the app asks for the folder of its code, as Files\' find does, '
            'then it\'s refused: it keeps its threads, not its code.',
            () async {
              final failure = await failureOf(
                () => world.reviews.codeFolderOf(pageId, ''),
              );

              expect(failure, _closedError(pageId));
            },
          );

          test(
            'when its agent runs `ruddr review open --branch picker`, '
            'then the call prints it back, and its row stands in Work with no close, with its file and its five lines.',
            () async {
              final work = await followingWork(
                world.reviews.work(world.projectOf(first)),
              );

              final line = await world.reviews.openFor(
                first.token,
                null,
                cwd: repository,
                branch: 'picker',
              );
              await until(
                () => switch (rowsHeld(work)['branch:$pageId']) {
                  final row? => row.closed == null,
                  null => false,
                },
                what: 'its row in Work with no close',
              );

              final row = rowsHeld(work)['branch:$pageId'];

              expect(
                (line, row?.chatId, row?.files, row?.added, row?.removed),
                (
                  'review-picker · review · back · close it with ruddr review '
                      'close review-picker once its work is done',
                  first.chatId,
                  1,
                  5,
                  0,
                ),
              );
            },
          );

          test(
            'when its agent runs `ruddr review open --branch picker`, and the app opens its page, '
            'then it shows lib/picker.dart with its five lines added again, read live.',
            () async {
              await world.reviews.openFor(
                first.token,
                null,
                cwd: repository,
                branch: 'picker',
              );
              final view = (await world.reviews.get(pageId).first).view!;

              expect(
                [
                  for (final file in view.files)
                    (
                      file.path,
                      file.changes.fold(0, (all, change) => all + change.added),
                    ),
                ],
                [('lib/picker.dart', 5)],
              );
            },
          );

          test(
            'when picker gains "feat: Tint the picker", which adds lib/tint.dart\'s two lines, checked out again in app-picker, and its agent runs `ruddr review open --branch picker`, '
            'then each row of it Work shows with no close holds both files and their seven lines.',
            () async {
              final work = await followingWork(
                world.reviews.work(world.projectOf(first)),
              );

              final worktree = '$repository-picker';
              await gitIn(repository, [
                'worktree',
                'add',
                '-q',
                worktree,
                'picker',
              ]);
              await commitChanges(
                worktree,
                'feat: Tint the picker',
                branch: 'picker',
                at: '2026-12-01T10:00:00Z',
                files: {'lib/tint.dart': numberedLines(2)},
              );
              await world.reviews.openFor(
                first.token,
                null,
                cwd: repository,
                branch: 'picker',
              );
              await until(
                () => switch (rowsHeld(work)['branch:$pageId']) {
                  final row? => row.closed == null && row.files == 2,
                  null => false,
                },
                what: 'its row in Work with no close, and both files',
              );

              expect(
                {
                  for (final event in work)
                    if (event.row case final row?
                        when row.key == 'branch:$pageId' && row.closed == null)
                      (row.files, row.added),
                },
                {(2, 7)},
              );
            },
          );
        },
      );

      group(
        'Given a coordinator in the repository "app" on main, and the review of the branch "picker" of its worktree app-picker, holding "feat: Draw the picker", opened with `ruddr review open --branch picker`, '
        'and your note n1 on its lines 2 to 3, "Why two lines?", sent and answered by its agent, "One each.", '
        'and picker merged into main, the review closed with `ruddr review close review-picker`, app-picker removed, and the server started again,',
        () {
          late DecisionWorld world;
          late Teammate first;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            final repository = await gitRepository(name: 'app');
            final worktree = '$repository-picker';
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'picker',
              worktree,
            ]);
            final draw = await commitChanges(
              worktree,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-12-01T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(5)},
            );
            first = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(
              first.token,
              null,
              cwd: repository,
              branch: 'picker',
            );
            pageId = (await world.pageRowsOf(first)).single.id!;
            await _noted(
              world,
              pageId,
              path: 'lib/picker.dart:2-3',
              at: draw,
              text: 'Why two lines?',
            );
            await world.pages.reply(
              first.token,
              'review-picker/n1',
              'One each.',
            );
            await gitIn(repository, ['merge', '--ff-only', 'picker']);
            await world.reviews.closeFor(first.token, 'review-picker');
            await gitIn(repository, ['worktree', 'remove', worktree]);
            await world.restart();
          });

          test(
            'when the app follows its project\'s work, '
            'then its row stands under Reviewed, closed.',
            () async {
              final work = await followingWork(
                world.reviews.work(world.projectOf(first)),
              );
              final row = rowsHeld(work)['branch:$pageId'];

              expect(
                (row?.pageId, row?.group, row?.closed),
                (pageId, ReviewGroup.reviewed, ReviewClose.closed),
              );
            },
          );
        },
      );

      group(
        'Given a coordinator that started in the worktree app-picker of the repository "app", on its branch "picker", holding "feat: Draw the picker", which adds lib/picker.dart\'s five lines, and its work\'s review opened with `ruddr review open`, '
        'and your note n1 on its lines 2 to 3, "Why two lines?", sent and answered by its agent, "One each.", '
        'and the review closed with `ruddr review close review-picker`, app-picker removed, and the server started again,',
        () {
          late DecisionWorld world;
          late Teammate first;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            final repository = await gitRepository(name: 'app');
            final worktree = '$repository-picker';
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'picker',
              worktree,
            ]);
            final draw = await commitChanges(
              worktree,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-12-01T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(5)},
            );
            first = await world.coordinatorInRepository(worktree);
            await world.reviews.openFor(first.token, null);
            pageId = (await world.pageRowsOf(first)).single.id!;
            await _noted(
              world,
              pageId,
              path: 'lib/picker.dart:2-3',
              at: draw,
              text: 'Why two lines?',
            );
            await world.pages.reply(
              first.token,
              'review-picker/n1',
              'One each.',
            );
            await world.reviews.closeFor(first.token, 'review-picker');
            await gitIn(repository, ['worktree', 'remove', worktree]);
            await world.restart();
          });

          test(
            'when the app follows its project\'s work, '
            'then its chat\'s row stands under Reviewed, closed, with the file and the five lines it closed with (review-card/p1 A).',
            () async {
              final work = await followingWork(
                world.reviews.work(world.projectOf(first)),
              );
              final row = rowsHeld(work)['chat:${first.chatId}'];

              expect(
                (row?.group, row?.closed, row?.files, row?.added, row?.removed),
                (ReviewGroup.reviewed, ReviewClose.closed, 1, 5, 0),
              );
            },
          );

          test(
            'when the app opens its page, '
            'then it holds no files, no commits and no folder on disk, and n1 outdated.',
            () async {
              final snapshot = await world.reviews.get(pageId).first;

              expect(
                [
                  snapshot.view!.files,
                  snapshot.view!.commits,
                  snapshot.view!.path,
                  for (final lines in snapshot.state!.lines!)
                    (lines.note, lines.path),
                ],
                [isEmpty, isEmpty, isNull, ('n1', null)],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator that started in the worktree app-picker of the repository "app", on its branch "picker", holding "feat: Draw the picker", and its work\'s review opened with `ruddr review open` and read by the app once, '
        'and your note n1 on lib/picker.dart\'s line 1, "Why a picker?", sent and answered by its agent, "To choose.", '
        'and picker merged into main, and app-picker removed,',
        () {
          late DecisionWorld world;
          late Teammate first;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            final repository = await gitRepository(name: 'app');
            final worktree = '$repository-picker';
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'picker',
              worktree,
            ]);
            final draw = await commitChanges(
              worktree,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-12-01T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(5)},
            );
            first = await world.coordinatorInRepository(worktree);
            await world.reviews.openFor(first.token, null);
            pageId = (await world.pageRowsOf(first)).single.id!;
            await untilDone(
              world.reviews.get(pageId).first,
              'the read of the review',
            );
            await _noted(
              world,
              pageId,
              path: 'lib/picker.dart:1',
              at: draw,
              text: 'Why a picker?',
            );
            await world.pages.reply(
              first.token,
              'review-picker/n1',
              'To choose.',
            );
            await gitIn(repository, ['merge', '--ff-only', 'picker']);
            await gitIn(repository, ['worktree', 'remove', worktree]);
          });

          group('when its agent runs `ruddr review close review-picker`,', () {
            late String line;
            late List<WorkEvent> work;

            setUp(() async {
              line = await world.reviews.closeFor(
                first.token,
                'review-picker',
              );
              work = await followingWork(
                world.reviews.work(world.projectOf(first)),
              );
            });

            test('then the call prints it closed.', () {
              expect(line, 'review-picker · closed');
            });

            test('then its chat\'s row stands under Reviewed, closed.', () {
              final row = rowsHeld(work)['chat:${first.chatId}'];

              expect(
                (row?.pageId, row?.group, row?.closed),
                (pageId, ReviewGroup.reviewed, ReviewClose.closed),
              );
            });
          });
        },
      );

      group(
        'Given a coordinator in the repository "app" on main, and the review of the branch "picker" of its worktree app-picker, holding "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened with `ruddr review open --branch picker`, '
        'and your note n1 on its lines 2 to 3, "Why two lines?", sent and answered by its agent, "One each.", its answer not read yet, '
        'and the app following the review, lib/picker.dart waiting on you,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate first;
          late int pageId;
          late List<ReviewEvent> followed;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            repository = await gitRepository(name: 'app');
            final worktree = '$repository-picker';
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'picker',
              worktree,
            ]);
            final draw = await commitChanges(
              worktree,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-12-01T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(5)},
            );
            first = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(
              first.token,
              null,
              cwd: repository,
              branch: 'picker',
            );
            pageId = (await world.pageRowsOf(first)).single.id!;
            await _noted(
              world,
              pageId,
              path: 'lib/picker.dart:2-3',
              at: draw,
              text: 'Why two lines?',
            );
            await world.pages.reply(
              first.token,
              'review-picker/n1',
              'One each.',
            );
            followed = <ReviewEvent>[];
            final following = world.reviews.get(pageId).listen(followed.add);
            addTearDown(following.cancel);
            await until(
              () => followed.any(
                (event) =>
                    _groupOf(event, 'lib/picker.dart') ==
                    ReviewGroup.waitingOnYou,
              ),
              what: 'lib/picker.dart waiting on you',
            );
          });

          test(
            'when its agent runs `ruddr review close review-picker`, and app-picker is removed, '
            'then the app following it gets it as a fresh view does: no files, and n1 outdated.',
            () async {
              final before = followed.length;
              await world.reviews.closeFor(first.token, 'review-picker');
              await gitIn(repository, [
                'worktree',
                'remove',
                '$repository-picker',
              ]);
              await until(
                () => followed
                    .skip(before)
                    .any((event) => event.view?.files.isEmpty ?? false),
                what: 'the app following it to get it closed',
              );
              final fresh = await world.reviews.get(pageId).first;
              final told = followed.lastWhere((event) => event.view != null);

              expect(
                [
                  for (final event in [told, fresh]) ...[
                    event.view!.files.length,
                    for (final lines in event.state!.lines!)
                      (lines.note, lines.path),
                  ],
                ],
                [0, ('n1', null), 0, ('n1', null)],
              );
            },
          );

          test(
            'when its agent runs `ruddr review close review-picker`, app-picker is removed, and you read its answer on your phone, '
            'then the app following it is told its state after that read, as a fresh view has it: no files, and n1 outdated.',
            () async {
              final before = followed.length;
              await world.reviews.closeFor(first.token, 'review-picker');
              await gitIn(repository, [
                'worktree',
                'remove',
                '$repository-picker',
              ]);
              await until(
                () => followed
                    .skip(before)
                    .any((event) => event.view?.files.isEmpty ?? false),
                what: 'the app following it to get it closed',
              );
              // A snapshot taken in the review's work, after all its close
              // told, so what's told after it is the read's.
              await world.reviews.get(pageId).first;
              final beforeRead = followed.length;
              await world.pages.read(pageId, 'n1');
              await until(
                () => followed
                    .skip(beforeRead)
                    .any((event) => event.kind == ReviewEventKind.state),
                what: 'the app following it to be told the read',
              );
              final fresh = await world.reviews.get(pageId).first;
              final told = followed
                  .skip(beforeRead)
                  .firstWhere((event) => event.kind == ReviewEventKind.state);

              expect(
                [
                  for (final state in [told.state!, fresh.state!]) ...[
                    state.files.length,
                    for (final lines in state.lines!) (lines.note, lines.path),
                  ],
                ],
                [0, ('n1', null), 0, ('n1', null)],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The refusal of a read of closed review [pageId]'s code.
Matcher _closedError(int pageId) => agentError(
  AgentErrorKind.invalid,
  'review $pageId is closed: it keeps its threads, not its code; '
  '`ruddr review open` brings its code back',
);

/// Your note on review [pageId]'s lines [path] at commit [at], [text],
/// sent to its agent.
Future<void> _noted(
  DecisionWorld world,
  int pageId, {
  required String path,
  required String at,
  required String text,
}) async {
  await world.pages.note(
    pageId,
    version: 0,
    path: path,
    element: '',
    address: at,
    text: text,
  );
  await world.pages.sendNotes(pageId);
}

/// The group file [path] stands in, as review [event]'s state tells it;
/// null for an event with no state, or a state without it.
ReviewGroup? _groupOf(ReviewEvent event, String path) =>
    event.state?.files.where((row) => row.key == path).firstOrNull?.group;
