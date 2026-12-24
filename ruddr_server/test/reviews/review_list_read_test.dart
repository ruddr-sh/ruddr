import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart' show takeAway;
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/sled_reviews.dart';
import 'support/traced_reviews.dart';

/// A review's list, read in one git pass, off the main isolate, keeping
/// none of its lines (S606): a large one's files read by several workers
/// come in git's order, their same changes told across them, and a file
/// that changes its type, whose patch is two blocks, takes both, the files
/// after it theirs.
void main() {
  withServerpod(
    'A review\'s list, read by its workers',
    (sessionBuilder, _) {
      /// [count] lines of about a hundred bytes each, each naming [name] and
      /// its number.
      String longLines(String name, int count) => [
        for (var line = 1; line <= count; line++)
          '$name line $line ${'·' * 40}\n',
      ].join();

      group(
        'Given the review of the branch "atlas", whose commit "feat: Grow the atlas" writes the nine files lib/a.txt to lib/i.txt, each 6,500 lines of about a hundred bytes, more patch than one worker takes, '
        'and lib/a.txt and lib/i.txt hold the same lines, the others each its own,',
        () {
          late ReviewView view;

          setUpAll(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            final (:pageId, repository: _) = await branchReview(
              world,
              branch: 'atlas',
              message: 'feat: Grow the atlas',
              base: {'README.md': 'atlas\n'},
              head: {
                'lib/a.txt': longLines('shared', 6500),
                'lib/b.txt': longLines('b', 6500),
                'lib/c.txt': longLines('c', 6500),
                'lib/d.txt': longLines('d', 6500),
                'lib/e.txt': longLines('e', 6500),
                'lib/f.txt': longLines('f', 6500),
                'lib/g.txt': longLines('g', 6500),
                'lib/h.txt': longLines('h', 6500),
                'lib/i.txt': longLines('shared', 6500),
              },
            );
            view = (await world.reviewViewing(pageId)).first.view!;
          });

          test(
            'then its list holds the nine files in git\'s order, each one change of 6,500 lines added, none folded.',
            () {
              expect(
                [
                  for (final file in view.files)
                    [
                      file.path,
                      file.folded,
                      for (final change in file.changes)
                        (change.added, change.removed),
                    ],
                ],
                [
                  for (final name in [
                    'a',
                    'b',
                    'c',
                    'd',
                    'e',
                    'f',
                    'g',
                    'h',
                    'i',
                  ])
                    ['lib/$name.txt', false, (6500, 0)],
                ],
              );
            },
          );

          test(
            'then lib/a.txt\'s change and lib/i.txt\'s are told the same change, and no other.',
            () {
              final same = {
                for (final file in view.files)
                  file.path: file.changes.single.same,
              };

              expect(
                [
                  same['lib/a.txt'],
                  same['lib/a.txt'] == same['lib/i.txt'],
                  [
                    for (final name in ['b', 'c', 'd', 'e', 'f', 'g', 'h'])
                      same['lib/$name.txt'],
                  ],
                ],
                [isNotNull, true, List.filled(7, null)],
              );
            },
          );
        },
      );

      group(
        'Given the branch "atlas" of a repository whose main holds README.md, its one commit "feat: Grow the atlas" writing the nine files lib/a.txt to lib/i.txt, each 6,500 lines of about a hundred bytes, more patch than one worker takes, so that its list keeps none of their lines,',
        () {
          late String repository;
          late String grown;

          setUpAll(() async {
            repository = await gitRepository(name: 'atlas');
            await commitChanges(
              repository,
              'chore: Start the atlas',
              branch: 'main',
              at: '2026-12-22T08:00:00Z',
              files: {'README.md': 'atlas\n'},
            );
            grown = await commitChanges(
              repository,
              'feat: Grow the atlas',
              branch: 'atlas',
              at: '2026-12-22T09:00:00Z',
              files: {
                for (final name in [
                  'a',
                  'b',
                  'c',
                  'd',
                  'e',
                  'f',
                  'g',
                  'h',
                  'i',
                ])
                  'lib/$name.txt': longLines(name, 6500),
              },
            );
          });

          group('when the app asks the lens of "feat: Grow the atlas",', () {
            late ReviewView view;
            late List<String> lens;
            late List<String> blamed;

            setUpAll(() async {
              final opened = await tracedReviewOn(sessionBuilder, repository);
              view = (await opened.world.reviewViewing(
                opened.pageId,
              )).first.view!;
              lens = (await opened.world.reviews.commitChanges(opened.pageId, [
                grown,
              ])).single.changes;
              blamed = blamedIn(await opened.git.calls());
            });

            test(
              'then it holds the nine files\' changes, in the list\'s order.',
              () {
                expect(lens, [
                  for (final file in view.files)
                    for (final change in file.changes) change.id,
                ]);
                expect(lens, hasLength(9));
              },
            );

            test('then git blamed no file, each that commit\'s alone.', () {
              expect(blamed, isEmpty);
            });
          });

          group('when the app asks the lines of lib/b.txt,', () {
            late List<ReviewChange> changes;

            setUpAll(() async {
              final opened = await tracedReviewOn(sessionBuilder, repository);
              await opened.world.reviewViewing(opened.pageId);
              changes = (await opened.world.reviews.changes(
                opened.pageId,
                'lib/b.txt',
              ))!.changes;
            });

            test(
              'then its one change holds its 6,500 lines, each "feat: Grow the atlas"\'s.',
              () {
                expect(
                  [
                    for (final change in changes) change.lines.length,
                    {
                      for (final change in changes)
                        for (final line in change.lines) line.commit,
                    },
                  ],
                  [
                    6500,
                    {grown},
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given the review of the branch "link", whose commit "feat: Link the notes" turns lib/notes.txt from a file of 3 lines into a link to lib/map.txt, '
        'and changes line 2 of lib/route.txt, listed after it, from "line 2" to "east",',
        () {
          late ReviewView view;

          setUpAll(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'notes');
            await commitChanges(
              repository,
              'chore: Lay the notes out',
              branch: 'main',
              at: '2026-11-15T08:00:00Z',
              files: {
                'lib/map.txt': numberedLines(3),
                'lib/notes.txt': numberedLines(3),
                'lib/route.txt': numberedLines(3),
              },
            );
            await gitIn(repository, ['checkout', '-q', '-b', 'link']);
            await File('$repository/lib/notes.txt').delete();
            await Link('$repository/lib/notes.txt').create('map.txt');
            await gitIn(repository, ['add', 'lib/notes.txt']);
            await commitChanges(
              repository,
              'feat: Link the notes',
              branch: 'link',
              at: '2026-11-15T09:00:00Z',
              files: {
                'lib/route.txt': numberedLines(3, replaced: {2: 'east'}),
              },
            );
            final chat = await world.coordinatorInRepository(repository);
            final page = await world.reviews.openForChat(chat.chatId);
            view = (await world.reviewViewing(page.id!)).first.view!;
          });

          test(
            'then its list holds lib/notes.txt\'s two changes, the file\'s 3 lines removed and the link\'s 1 added, '
            'and lib/route.txt\'s one, its line 2 changed.',
            () {
              expect(
                [
                  for (final file in view.files)
                    [
                      file.path,
                      for (final change in file.changes)
                        (change.removed, change.added),
                    ],
                ],
                [
                  ['lib/notes.txt', (3, 0), (0, 1)],
                  ['lib/route.txt', (1, 1)],
                ],
              );
            },
          );
        },
      );

      group(
        'Given the review of the branch "atlas", whose commit "feat: Grow the atlas" writes the nine files lib/a.txt to lib/i.txt, each 6,500 lines of about a hundred bytes, more patch than one worker takes, '
        'and a git whose patch of it names lib/a.txt\'s first line past any number a line can have, then holds its end, as one still streaming,',
        () {
          late DecisionWorld world;
          late int pageId;

          setUp(() async {
            final folder = await Directory('/dev/shm').createTemp('git.');
            addTearDown(() => takeAway(folder));
            final git = writeExecutable(
              '${folder.path}/git',
              '#!/bin/sh\n'
                  'case " \$* " in\n'
                  '  *" --raw --numstat --patch "*)\n'
                  '    git "\$@" | sed \'0,/^@@ -0,0 +1,6500 @@/s//@@ -0,0 +99999999999999999999,6500 @@/\'\n'
                  '    while [ -d \'${folder.path}\' ]; do sleep 0.01; done\n'
                  '    exit 0 ;;\n'
                  'esac\n'
                  'exec git "\$@"\n',
            );
            world = await DecisionWorld.start(
              sessionBuilder,
              git: git.path,
            );
            (:pageId, repository: _) = await branchReview(
              world,
              branch: 'atlas',
              message: 'feat: Grow the atlas',
              base: {'README.md': 'atlas\n'},
              head: {
                for (final name in [
                  'a',
                  'b',
                  'c',
                  'd',
                  'e',
                  'f',
                  'g',
                  'h',
                  'i',
                ])
                  'lib/$name.txt': longLines(name, 6500),
              },
            );
          });

          test(
            'when the app follows it, then its read fails with the worker\'s error, that number, git stopped though it still streams.',
            () async {
              final failure = await world.reviews
                  .get(pageId, tellsOpened: true)
                  .first
                  .then<Object?>((_) => null, onError: (Object error) => error)
                  .timeout(hangAfter);

              expect(
                failure,
                isA<FormatException>().having(
                  (error) => error.source,
                  'what it read',
                  '99999999999999999999',
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
