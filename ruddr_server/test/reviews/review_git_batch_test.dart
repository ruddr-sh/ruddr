import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart' show gitRepository;
import 'support/review_repos.dart';

/// What a review reads through its repository's batches (S205), the
/// `git cat-file --batch` it holds, is what git gives each read with a git
/// of its own: a commit's dates, its author and committer, the commit of
/// what isn't committed over it, its author's name in UTF-8 whatever its
/// commit's encoding, and a folder's path, which holds no text. Reads at
/// once start a batch each, up to four, and no git of their own; past
/// four they wait for one. And a folder's refs, read in one
/// `git for-each-ref`, name its default branch as git does.
void main() {
  group(
    'Given a repository on the branch "bleed" whose commit "feat: Bleed the brakes", holding lib/sled.sled, was authored by Ann at 09:00 +01:00 and committed by Bob at 10:30 -03:00, '
    'and lib/sled.sled rewritten since and not committed, read by a git whose batches a review holds, and by one with none,',
    () {
      late String repository;
      late String head;
      late ReviewGit held;
      late ReviewGit alone;

      setUpAll(() async {
        repository = await gitRepository(name: 'sled');
        await gitIn(repository, ['checkout', '-q', '-b', 'bleed']);
        await Directory('$repository/lib').create();
        await File('$repository/lib/sled.sled').writeAsString('slow 1\n');
        await gitIn(repository, ['add', 'lib/sled.sled']);
        final committed = await Process.run(
          'git',
          ['-C', repository, 'commit', '-q', '-m', 'feat: Bleed the brakes'],
          environment: {
            ...scratchGit,
            'GIT_AUTHOR_NAME': 'Ann',
            'GIT_AUTHOR_EMAIL': 'ann@example.com',
            'GIT_AUTHOR_DATE': '2026-11-15T09:00:00+01:00',
            'GIT_COMMITTER_NAME': 'Bob',
            'GIT_COMMITTER_EMAIL': 'bob@example.com',
            'GIT_COMMITTER_DATE': '2026-11-15T10:30:00-03:00',
          },
        );
        if (committed.exitCode != 0) throw StateError('${committed.stderr}');
        head = await gitIn(repository, ['rev-parse', 'HEAD']);
        await File('$repository/lib/sled.sled').writeAsString('slow 2\n');
        final scratch = await Directory.systemTemp.createTemp('batch.');
        addTearDown(() => scratch.delete(recursive: true));
        ReviewGit storing() => ReviewGit(
          environment: {
            ...scratchGit,
            'GIT_ALTERNATE_OBJECT_DIRECTORIES': '${scratch.path}/objects',
          },
        );
        held = storing();
        alone = storing();
        final release = await held.hold(repository);
        addTearDown(release);
      });

      test(
        'when when it was committed is read by each, '
        'then each says 13:30 UTC, Bob\'s time, not Ann\'s.',
        () async {
          expect(
            [
              await held.committedAt(repository, head),
              await alone.committedAt(repository, head),
            ],
            [
              DateTime.utc(2026, 11, 15, 13, 30),
              DateTime.utc(2026, 11, 15, 13, 30),
            ],
          );
        },
      );

      test(
        'when what it doesn\'t commit is read by each, '
        'then each gives the same commit over it, its dates and names its head\'s.',
        () async {
          final store = Directory.systemTemp.createTempSync('store.').path;
          addTearDown(() => Directory(store).delete(recursive: true));
          final throughBatch = await held.notCommitted(
            repository,
            head,
            store: '$store/batch',
          );
          final byItself = await alone.notCommitted(
            repository,
            head,
            store: '$store/alone',
          );

          expect([throughBatch, throughBatch == byItself], [isNotNull, true]);
        },
      );

      test(
        'when lib\'s text at the commit is read by each, '
        'then neither gives one, lib being a folder.',
        () async {
          expect(
            [
              await held.show(repository, head, 'lib'),
              await alone.show(repository, head, 'lib'),
            ],
            [null, null],
          );
        },
      );
    },
  );

  group(
    'Given a repository on main whose origin has main and trunk, its HEAD naming origin/gone, a branch no longer there,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await gitRepository(name: 'sled');
        for (final branch in ['main', 'trunk']) {
          await gitIn(repository, [
            'update-ref',
            'refs/remotes/origin/$branch',
            'HEAD',
          ]);
        }
        await gitIn(repository, [
          'symbolic-ref',
          'refs/remotes/origin/HEAD',
          'refs/remotes/origin/gone',
        ]);
      });

      test(
        'when its refs are read, '
        'then its default branch is "gone", as git names origin\'s HEAD.',
        () async {
          final refs = await ReviewGit(
            environment: scratchGit,
          ).refsOf(repository);

          expect(await refs.defaultBranch(), 'gone');
        },
      );
    },
  );

  group(
    'Given a repository on main whose origin has main and trunk, its HEAD naming origin/trunk,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await gitRepository(name: 'sled');
        for (final branch in ['main', 'trunk']) {
          await gitIn(repository, [
            'update-ref',
            'refs/remotes/origin/$branch',
            'HEAD',
          ]);
        }
        await gitIn(repository, [
          'symbolic-ref',
          'refs/remotes/origin/HEAD',
          'refs/remotes/origin/trunk',
        ]);
      });

      test(
        'when its refs are read, '
        'then its default branch is "trunk", and its HEAD is on main.',
        () async {
          final refs = await ReviewGit(
            environment: scratchGit,
          ).refsOf(repository);

          expect(
            [await refs.defaultBranch(), refs.branch],
            ['trunk', 'main'],
          );
        },
      );
    },
  );

  group(
    'Given a repository on main whose head commit, "feat: Bleed the brakes", José wrote in ISO-8859-1, '
    'and lib/sled.sled rewritten since and not committed, read by a git whose batches a review holds, and by one with none,',
    () {
      late String repository;
      late String head;
      late ReviewGit held;
      late ReviewGit alone;

      setUpAll(() async {
        repository = await gitRepository(name: 'sled');
        await Directory('$repository/lib').create();
        await File('$repository/lib/sled.sled').writeAsString('slow 1\n');
        await gitIn(repository, ['add', 'lib/sled.sled']);
        final tree = await gitIn(repository, ['write-tree']);
        final parent = await gitIn(repository, ['rev-parse', 'HEAD']);
        // Its bytes as git keeps them, José's é one byte.
        final written = await Process.start('git', [
          '-C',
          repository,
          'hash-object',
          '-t',
          'commit',
          '-w',
          '--stdin',
        ], environment: scratchGit);
        written.stdin.add(
          latin1.encode(
            'tree $tree\n'
            'parent $parent\n'
            'author José <jose@example.com> 1763197200 +0000\n'
            'committer José <jose@example.com> 1763197200 +0000\n'
            'encoding ISO-8859-1\n'
            '\n'
            'feat: Bleed the brakes\n',
          ),
        );
        await written.stdin.close();
        final (id, _) = await (
          written.stdout.transform(utf8.decoder).join(),
          written.stderr.drain<void>(),
        ).wait;
        if (await written.exitCode != 0) throw StateError('hash-object');
        head = id.trim();
        await gitIn(repository, ['update-ref', 'refs/heads/main', head]);
        await File('$repository/lib/sled.sled').writeAsString('slow 2\n');
        final scratch = await Directory.systemTemp.createTemp('batch.');
        addTearDown(() => scratch.delete(recursive: true));
        ReviewGit storing() => ReviewGit(
          environment: {
            ...scratchGit,
            'GIT_ALTERNATE_OBJECT_DIRECTORIES': '${scratch.path}/objects',
          },
        );
        held = storing();
        alone = storing();
        final release = await held.hold(repository);
        addTearDown(release);
      });

      test(
        'when what it doesn\'t commit is read by each, '
        'then each gives the same commit over it, José\'s name read as git\'s log gives it.',
        () async {
          final store = Directory.systemTemp.createTempSync('store.').path;
          addTearDown(() => Directory(store).delete(recursive: true));
          final throughBatch = await held.notCommitted(
            repository,
            head,
            store: '$store/batch',
          );
          final byItself = await alone.notCommitted(
            repository,
            head,
            store: '$store/alone',
          );

          expect([throughBatch, throughBatch == byItself], [isNotNull, true]);
        },
      );
    },
  );

  group(
    'Given a repository on main whose commit "feat: Lay the sleds out" holds a.sled to h.sled, each its letter, '
    'and read by a git whose batches a review holds, a.sled\'s text read through them first,',
    () {
      const letters = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
      late String repository;
      late String head;
      late HeldGit noted;
      late ReviewGit git;
      late int before;

      setUpAll(() async {
        repository = await gitRepository(name: 'sled');
        head = await commitChanges(
          repository,
          'feat: Lay the sleds out',
          branch: 'main',
          at: '2026-11-15T09:00:00Z',
          files: {for (final letter in letters) '$letter.sled': '$letter\n'},
        );
        noted = await HeldGit.make();
        git = ReviewGit(
          git: noted.git,
          environment: {...scratchGit, ...noted.environment},
        );
        final release = await git.hold(repository);
        addTearDown(release);
        await git.show(repository, head, 'a.sled');
        before = (await noted.calls()).length;
      });

      group('when the eight texts are read at once,', () {
        late List<String?> texts;
        late List<String> calls;

        setUpAll(() async {
          texts = await Future.wait([
            for (final letter in letters)
              git.show(repository, head, '$letter.sled'),
          ]);
          calls = await noted.calls();
        });

        test('then each is its file\'s letter.', () {
          expect(texts, [
            'a\n',
            'b\n',
            'c\n',
            'd\n',
            'e\n',
            'f\n',
            'g\n',
            'h\n',
          ]);
        });

        test(
          'then git started four batches in all, and no git of its own for a read.',
          () {
            bool startsBatch(String call) =>
                call.startsWith('--git-dir=') &&
                call.endsWith(' cat-file --batch');
            expect(
              [
                calls.where(startsBatch).length,
                [
                  for (final call in calls.skip(before))
                    if (!startsBatch(call) &&
                        !call.startsWith('cat-file --batch '))
                      call,
                ],
              ],
              [4, isEmpty],
            );
          },
        );
      });
    },
  );
}
