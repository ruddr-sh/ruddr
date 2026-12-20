import 'dart:io';

import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:ruddr_server/src/units/patch_apply.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../projects/support/folders.dart';

/// What git keeps of a review worktree and its index files (S312): a
/// removal prunes git's records only where `git worktree remove` couldn't
/// take its own, as one whose `.git` file is gone; a worktree's index is
/// found where its `.git` file says, relative paths too; a cached apply
/// that conflicts puts its index file back as it was; and a patch is
/// written once into a review's commit, though its lines' context comes
/// twice in its file. A review's index goes back by git, never as a copy
/// of its file; a land finds an index as git there would name it, and
/// says git's words where git can't.
void main() {
  group(
    'Given a git repository with one commit, and unit S1\'s review worktree, its .git file gone,',
    () {
      late String repository;
      late ReviewWorktrees worktrees;
      late String path;

      setUp(() async {
        repository = await _repositoryWith({'notes.txt': 'one\n'});
        worktrees = ReviewWorktrees(environment: scratchGit);
        path = (await worktrees.prepare(repository, 'S1', const [])).path;
        await File('$path/.git').delete();
      });

      test(
        'when its review worktree is removed, '
        'then it\'s gone, from git\'s list too.',
        () async {
          await worktrees.remove(repository, 'S1');

          expect(
            [await Directory(path).exists(), ...await _listed(repository)],
            [false, repository],
          );
        },
      );

      test(
        'when the sweep takes it, '
        'then it\'s gone, from git\'s list too.',
        () async {
          await worktrees.sweep(repository, (name) => name == 'review-s1');

          expect(
            [await Directory(path).exists(), ...await _listed(repository)],
            [false, repository],
          );
        },
      );
    },
  );

  group(
    'Given a git repository whose notes.txt reads "one", set to write its worktrees\' paths relative, '
    'and a patch making notes.txt "two",',
    () {
      late String repository;
      late String patch;

      setUp(() async {
        repository = await _repositoryWith({'notes.txt': 'one\n'});
        await _git(repository, ['config', 'worktree.useRelativePaths', 'true']);
        patch = await _patchOf(repository, {'notes.txt': 'two\n'});
      });

      test(
        'when unit S1\'s review worktree is prepared with the patch, '
        'then its notes.txt reads "two", and its index stages nothing.',
        () async {
          final path = (await ReviewWorktrees(
            environment: scratchGit,
          ).prepare(repository, 'S1', [patch])).path;

          expect(
            [
              await File('$path/notes.txt').readAsString(),
              await _git(path, ['diff', '--cached', '--name-only']),
            ],
            ['two\n', ''],
          );
        },
      );
    },
  );

  group(
    'Given a git repository whose notes.txt reads "one" then "two", a patch from that file making "two" "three", and a copy of the index after committing "two" as "four",',
    () {
      late String repository;
      late String patch;
      late String copy;
      late String before;

      setUpAll(() async {
        repository = await _repositoryWith({'notes.txt': 'one\ntwo\n'});
        patch = await _patchOf(repository, {'notes.txt': 'one\nthree\n'});
        await File('$repository/notes.txt').writeAsString('one\nfour\n');
        await _git(repository, ['commit', '-qam', 'Four']);
        copy = '$repository/../index';
        await File('$repository/.git/index').copy(copy);
        before = await _git(repository, ['ls-files', '-s'], index: copy);
      });

      group('when the patch is applied to that index alone,', () {
        String? refused;
        late String after;

        setUpAll(() async {
          try {
            await applyPatch(
              (args, {index}) => Process.run(
                'git',
                ['-C', repository, ...args],
                environment: {...scratchGit, 'GIT_INDEX_FILE': index ?? copy},
              ),
              patch,
              index: copy,
              cached: true,
            );
          } on PatchConflict catch (conflict) {
            refused = conflict.message;
          }
          after = await _git(repository, ['ls-files', '-s'], index: copy);
        });

        test('then it is refused with a conflict in notes.txt.', () {
          expect(refused, 'a conflict in notes.txt');
        });

        test('then the copied index keeps its entries.', () {
          expect(after, before);
        });
      });
    },
  );

  group(
    'Given a repository configured to fix trailing whitespace when applying patches, '
    'and a patch adding "two" with a trailing space to notes.txt at HEAD,',
    () {
      late String repository;
      late String head;
      late String patch;

      setUp(() async {
        repository = await _repositoryWith({'notes.txt': 'one\n'});
        await _git(repository, ['config', 'apply.whitespace', 'fix']);
        head = (await _git(repository, ['rev-parse', 'HEAD'])).trim();
        patch = await _patchOf(repository, {'notes.txt': 'one\ntwo \n'});
      });

      test(
        'when a land prepares the patch at HEAD, '
        'then no patch is reported as having needed a three-way adjustment.',
        () async {
          final land =
              await ReviewWorktrees(
                environment: scratchGit,
              ).prepareLand(
                repository,
                '$repository/.ruddr/land_test',
                ['S1'],
                head,
                [patch],
              );

          expect(land.threeWay, isEmpty);
        },
      );
    },
  );

  group(
    'Given a git repository whose notes.txt holds the lines a to g twice, '
    'and a patch adding "X" after the first d,',
    () {
      late String repository;
      late String patch;
      late String store;
      late String head;

      setUp(() async {
        const block = 'a\nb\nc\nd\ne\nf\ng\n';
        repository = await _repositoryWith({'notes.txt': '$block$block'});
        patch = await _patchOf(repository, {
          'notes.txt': 'a\nb\nc\nd\nX\ne\nf\ng\n$block',
        });
        store = await scratchFolder('objects');
        head = (await _git(repository, ['rev-parse', 'HEAD'])).trim();
      });

      test(
        'when a review\'s commit is written with the patch over its head, '
        'then its notes.txt holds "X" once, after the first d.',
        () async {
          final commit = await ReviewGit(environment: scratchGit).patched(
            repository,
            head,
            [patch],
            store: store,
            message: 'S1',
            author: 'server-implementer',
          );

          expect(
            await _git(
              repository,
              ['show', '$commit:notes.txt'],
              objects: store,
            ),
            'a\nb\nc\nd\nX\ne\nf\ng\na\nb\nc\nd\ne\nf\ng\n',
          );
        },
      );
    },
  );

  group(
    'Given a git repository whose notes.txt reads "old", set to core.ignoreStat, '
    'and a patch making notes.txt "new",',
    () {
      late String repository;
      late String patch;

      setUp(() async {
        repository = await _repositoryWith({'notes.txt': 'old\n'});
        patch = await _patchOf(repository, {'notes.txt': 'new\n'});
        await _git(repository, ['config', 'core.ignoreStat', 'true']);
      });

      test(
        'when unit S1\'s review worktree is prepared with the patch, '
        'then git\'s diff there names notes.txt, unstaged.',
        () async {
          final path = (await ReviewWorktrees(
            environment: scratchGit,
          ).prepare(repository, 'S1', [patch])).path;

          expect(await _git(path, ['diff', '--name-only']), 'notes.txt\n');
        },
      );
    },
  );

  group(
    'Given a git repository with one commit, set to split its index and expire its shared index at once, '
    'and a patch adding added.txt,',
    () {
      late String repository;
      late String patch;

      setUp(() async {
        repository = await _repositoryWith({'notes.txt': 'one\n'});
        await _git(repository, ['config', 'core.splitIndex', 'true']);
        await _git(repository, [
          'config',
          'splitIndex.sharedIndexExpire',
          'now',
        ]);
        await File('$repository/added.txt').writeAsString('added\n');
        await _git(repository, ['add', 'added.txt']);
        patch = '$repository/../added.patch';
        await File(patch).writeAsString(
          await _git(repository, ['diff', '--cached', '--full-index']),
        );
        await _git(repository, ['reset', '-q', '--hard', 'HEAD']);
      });

      test(
        'when unit S1\'s review worktree is prepared with the patch, '
        'then git\'s status there reads added.txt untracked.',
        () async {
          final path = (await ReviewWorktrees(
            environment: scratchGit,
          ).prepare(repository, 'S1', [patch])).path;

          expect(await _git(path, ['status', '--short']), '?? added.txt\n');
        },
      );
    },
  );

  group(
    'Given a git repository whose index git writes to "alternate-index", named relative to it,',
    () {
      late String repository;
      late Map<String, String> environment;

      setUp(() async {
        repository = await _repositoryWith({'notes.txt': 'one\n'});
        environment = {...scratchGit, 'GIT_INDEX_FILE': 'alternate-index'};
        await _git(repository, ['read-tree', 'HEAD'], index: 'alternate-index');
      });

      test(
        'when a land finds its index, '
        'then it names alternate-index in the repository, as git there reads it.',
        () async {
          final found = await Landing(
            environment: environment,
          ).indexOf(repository);

          expect(found, '$repository/alternate-index');
        },
      );
    },
  );

  group('Given a folder in no git repository,', () {
    late String folder;
    late String gitRefusal;

    setUp(() async {
      folder = await scratchFolder('loose');
      gitRefusal = await _gitIndexRefusal(folder);
    });

    test(
      'when a land finds its index, '
      'then it\'s refused in git\'s words.',
      () async {
        await expectLater(
          Landing(environment: scratchGit).indexOf(folder),
          throwsA(
            isA<LandException>().having(
              (error) => error.message,
              'message',
              gitRefusal,
            ),
          ),
        );
      },
    );
  });

  group('Given a folder whose .git file does not name a git directory,', () {
    late String folder;
    late String gitRefusal;

    setUp(() async {
      folder = await scratchFolder('loose');
      await File('$folder/.git').writeAsString('invalid git file\n');
      gitRefusal = await _gitIndexRefusal(folder);
    });

    test(
      'when a land finds its index, '
      'then it reports git\'s invalid git file error.',
      () async {
        await expectLater(
          Landing(environment: scratchGit).indexOf(folder),
          throwsA(
            isA<LandException>().having(
              (error) => error.message,
              'message',
              gitRefusal,
            ),
          ),
        );
      },
    );
  });
}

Future<String> _gitIndexRefusal(String folder) async {
  final result = await Process.run(
    'git',
    ['-C', folder, 'rev-parse', '--git-path', 'index'],
    environment: scratchGit,
  );
  if (result.exitCode == 0) throw StateError('git found an index in $folder');
  return '${result.stderr}'.trim();
}

/// A git repository of its own, holding [files] in its one commit.
Future<String> _repositoryWith(Map<String, String> files) async {
  final repository = await scratchFolder('app');
  await _git(repository, ['init', '-q']);
  for (final MapEntry(key: path, value: text) in files.entries) {
    await File('$repository/$path').writeAsString(text);
  }
  await _git(repository, ['add', '-A']);
  await _git(repository, ['commit', '-q', '-m', 'One']);
  return repository;
}

/// A patch file, beside [repository], writing [files] over its commit,
/// its tree left as it was.
Future<String> _patchOf(String repository, Map<String, String> files) async {
  for (final MapEntry(key: path, value: text) in files.entries) {
    await File('$repository/$path').writeAsString(text);
  }
  final patch = '$repository/../changes.patch';
  await File(patch).writeAsString(
    await _git(repository, ['diff', '--full-index']),
  );
  await _git(repository, ['checkout', '--', '.']);
  return patch;
}

/// What git prints for [args] in [repository], with the index file
/// [index], and the objects of [objects] beside the repository's, when
/// given.
Future<String> _git(
  String repository,
  List<String> args, {
  String? index,
  String? objects,
}) async {
  final ran = await Process.run(
    'git',
    ['-C', repository, ...args],
    environment: {
      ...scratchGit,
      'GIT_AUTHOR_NAME': 'Test',
      'GIT_AUTHOR_EMAIL': 'test@example.com',
      'GIT_COMMITTER_NAME': 'Test',
      'GIT_COMMITTER_EMAIL': 'test@example.com',
      'GIT_INDEX_FILE': ?index,
      'GIT_ALTERNATE_OBJECT_DIRECTORIES': ?objects,
    },
  );
  if (ran.exitCode != 0) throw StateError('git $args: ${ran.stderr}');
  return '${ran.stdout}';
}

/// The worktrees git's list of [repository] holds, by their paths.
Future<List<String>> _listed(String repository) async => [
  for (final line in (await _git(repository, [
    'worktree',
    'list',
    '--porcelain',
  ])).split('\n'))
    if (line.startsWith('worktree ')) line.substring('worktree '.length),
];
