import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../projects/support/folders.dart' show scratchFolder;

/// Seeing whether a patch applies (S812): it's tried in a folder of its
/// own, so the project's folder it's asked in keeps its files and its index
/// as they were, whatever comes of it, and what stands in that folder says
/// nothing of the patch.
void main() {
  group(
    'Given a project whose notes.txt reads "one", its folder with a change to it, a file staged and one never added, '
    'and S80\'s patch, which adds shared.txt and makes notes.txt "two",',
    () {
      late _Project project;
      late String s80;

      setUp(() async {
        project = await _Project.start({'notes.txt': 'one\n'});
        s80 = await project.patchOf('S80', {
          'shared.txt': 'shared\n',
          'notes.txt': 'two\n',
        });
        await project.leave(
          changed: {'notes.txt': 'one, half written\n'},
          staged: {'staged.txt': 'staged\n'},
          added: {'mine.txt': 'mine\n'},
        );
      });

      group(
        'when S81\'s patch, which adds shared.txt too and makes notes.txt "three", is tried over it,',
        () {
          late Map<String, String> before;
          late String? refused;
          late Map<String, String> after;

          setUp(() async {
            final s81 = await project.patchOf('S81', {
              'shared.txt': 'shared\n',
              'notes.txt': 'three\n',
            });
            before = await project.reads();
            refused = await ReviewWorktrees(environment: scratchGit).check(
              project.folder,
              [s80, s81],
              what: ReviewWorktrees.reviewOf(['S81']),
            );
            after = await project.reads();
          });

          test('then it\'s refused for its conflict in notes.txt.', () {
            expect(refused, 'a conflict in notes.txt');
          });

          test('then the folder and its index read as before.', () {
            expect(after, before);
          });
        },
      );

      group(
        'when S82\'s patch, which adds other.txt, that nothing holds, and makes notes.txt "three", is tried over it,',
        () {
          late Map<String, String> before;
          late String? refused;
          late Map<String, String> after;

          setUp(() async {
            final s82 = await project.patchOf('S82', {
              'other.txt': 'other\n',
              'notes.txt': 'three\n',
            });
            before = await project.reads();
            refused = await ReviewWorktrees(environment: scratchGit).check(
              project.folder,
              [s80, s82],
              what: ReviewWorktrees.reviewOf(['S82']),
            );
            after = await project.reads();
          });

          test('then it\'s refused for its conflict in notes.txt.', () {
            expect(refused, 'a conflict in notes.txt');
          });

          test('then the folder and its index read as before.', () {
            expect(after, before);
          });
        },
      );

      group(
        'when a review\'s commit is written with S81\'s patch, which adds shared.txt too and makes notes.txt "three", over it,',
        () {
          late Map<String, String> before;
          late Object? refused;
          late Map<String, String> after;

          setUp(() async {
            final s81 = await project.patchOf('S81', {
              'shared.txt': 'shared\n',
              'notes.txt': 'three\n',
            });
            before = await project.reads();
            refused = await ReviewGit(environment: scratchGit)
                .patched(
                  project.folder,
                  await project.head(),
                  [s80, s81],
                  store: await scratchFolder('objects'),
                  message: 'S81',
                  author: 'server-implementer',
                )
                .then<Object?>((_) => null, onError: (Object error) => error);
            after = await project.reads();
          });

          test('then it\'s refused for its conflict in notes.txt.', () {
            expect(
              (refused as ReviewGitException?)?.message,
              'git apply: a conflict in notes.txt',
            );
          });

          test('then the folder and its index read as before.', () {
            expect(after, before);
          });
        },
      );

      group(
        'when S81\'s patch, which adds shared.txt too, and page.txt, is composed over it with its reviewer\'s test,',
        () {
          late Map<String, String> before;
          late List<String> composed;
          late Map<String, String> after;

          setUp(() async {
            final s81 = await project.patchOf('S81', {
              'shared.txt': 'shared\n',
              'page.txt': 'page\n',
            });
            final tests = await project.patchOf('tests', {
              'page_test.txt': 'its test\n',
            });
            before = await project.reads();
            final (
              :patch,
              base: _,
              foreign: _,
              unmerged: _,
            ) = await ReviewWorktrees(environment: scratchGit).withTests(
              project.folder,
              chain: [s80],
              own: s81,
              tests: tests,
              files: ['page_test.txt'],
              what: ReviewWorktrees.reviewOf(['S81']),
            );
            composed = [
              for (final line in LineSplitter.split(utf8.decode(patch)))
                if (line.startsWith('+++ ')) line,
            ];
            after = await project.reads();
          });

          test('then it holds its own files and that test.', () {
            expect(composed, [
              '+++ b/page.txt',
              '+++ b/shared.txt',
              '+++ b/page_test.txt',
            ]);
          });

          test('then the folder and its index read as before.', () {
            expect(after, before);
          });
        },
      );
    },
  );

  group(
    'Given a project whose HEAD holds shared.txt, its folder with that file changed, '
    'and S81\'s patch, made before it, which adds shared.txt as HEAD has it, and page.txt,',
    () {
      late _Project project;
      late String s81;

      setUp(() async {
        project = await _Project.start({'notes.txt': 'one\n'});
        s81 = await project.patchOf('S81', {
          'shared.txt': 'shared\n',
          'page.txt': 'page\n',
        });
        await project.commit({'shared.txt': 'shared\n'});
        await project.leave(changed: {'shared.txt': 'shared, half written\n'});
      });

      group('when it\'s tried there,', () {
        late Map<String, String> before;
        late String? refused;
        late Map<String, String> after;

        setUp(() async {
          before = await project.reads();
          refused = await ReviewWorktrees(environment: scratchGit).check(
            project.folder,
            [s81],
            what: ReviewWorktrees.reviewOf(['S81']),
          );
          after = await project.reads();
        });

        test('then it applies.', () {
          expect(refused, isNull);
        });

        test('then the folder and its index read as before.', () {
          expect(after, before);
        });
      });

      group('when it\'s applied in its land\'s worktree,', () {
        late Map<String, String> landed;

        setUp(() async {
          final worktrees = ReviewWorktrees(environment: scratchGit);
          final (:path, home: _) = await worktrees.landPathOf(
            project.folder,
            'l1',
          );
          await worktrees.prepareLand(
            project.folder,
            path,
            ['S81'],
            await project.head(),
            [s81],
          );
          landed = {
            for (final name in ['shared.txt', 'page.txt'])
              name: await File('$path/$name').readAsString(),
          };
        });

        test('then it applies too, both its files there as it has them.', () {
          expect(landed, {'shared.txt': 'shared\n', 'page.txt': 'page\n'});
        });
      });
    },
  );

  group(
    'Given a project whose attributes have notes.txt merge by git\'s union, and docs/page.txt never merge, '
    'and for each a commit that changes its first line, and a pull request\'s that changes its last, '
    'and its folder closed to new files,',
    () {
      late _Project project;
      late ({String onto, String head}) notes;
      late ({String onto, String head}) page;

      setUp(() async {
        project = await _Project.start({
          '.gitattributes': 'notes.txt merge=union\n',
          'notes.txt': _fiveLines,
          'docs/.gitattributes': 'page.txt -merge\n',
          'docs/page.txt': _fiveLines,
        });
        final base = await project.head();
        notes = await project.apart(base, 'notes.txt');
        page = await project.apart(base, 'docs/page.txt');
        await project.close();
      });

      test(
        'when notes.txt\'s pull request is squashed onto its commit, to see that it merges, '
        'then it gives both lines\' changes, writing nothing in the folder.',
        () async {
          final tree = await Landing(
            environment: scratchGit,
          ).squashedOn(project.folder, notes.onto, notes.head);

          expect(
            await project.textAt('$tree:notes.txt'),
            'one, theirs\ntwo\nthree\nfour\nfive, ours\n',
          );
        },
      );

      test(
        'when docs/page.txt\'s pull request is squashed onto its commit, to see that it merges, '
        'then it conflicts, as the project has that file never merge.',
        () async {
          final tree = await Landing(
            environment: scratchGit,
          ).squashedOn(project.folder, page.onto, page.head);

          expect(tree, isNull);
        },
      );
    },
  );
}

const _fiveLines = 'one\ntwo\nthree\nfour\nfive\n';

/// A project's folder, a git repository of one commit, and patches made
/// over it (mechanics only).
final class _Project {
  _Project._(this._scratch);

  final String _scratch;

  String get folder => '$_scratch/app';

  static Future<_Project> start(Map<String, String> files) async {
    final project = _Project._(await scratchFolder('project'));
    await Directory(project.folder).create();
    await project._git(['init', '-q', '-b', 'main']);
    await project.commit(files);
    return project;
  }

  /// Two commits over [base], where [path] reads [_fiveLines]: [onto], which
  /// changes its first line, and [head], which changes its last.
  Future<({String onto, String head})> apart(String base, String path) async {
    Future<String> changing(String line, String to) async {
      await _git(['reset', '-q', '--hard', base]);
      await commit({path: _fiveLines.replaceFirst(line, to)});
      return head();
    }

    return (
      onto: await changing('one', 'one, theirs'),
      head: await changing('five', 'five, ours'),
    );
  }

  /// Has its folder take no new file and lose none, whoever writes there; its
  /// repository, in `.git`, still does.
  Future<void> close() async {
    Future<void> mode(String mode) async {
      final ran = await Process.run('chmod', [mode, folder]);
      if (ran.exitCode != 0) throw StateError('chmod: ${ran.stderr}');
    }

    await mode('555');
    addTearDown(() => mode('755'));
  }

  /// What [object], as `HEAD:notes.txt`, holds.
  Future<String> textAt(String object) => _git(['cat-file', 'blob', object]);

  /// The commit it stands on.
  Future<String> head() async => (await _git(['rev-parse', 'HEAD'])).trim();

  Future<void> commit(Map<String, String> files) async {
    await _write(files);
    await _git(['add', '-A']);
    await _git(['commit', '-q', '-m', files.keys.join(', ')]);
  }

  /// [name]'s patch, writing [files] over its first commit, made on an
  /// index of its own.
  Future<String> patchOf(String name, Map<String, String> files) async {
    final index = '$_scratch/$name.index';
    final base = (await _git(['rev-list', '--max-parents=0', 'HEAD'])).trim();
    await _git(['read-tree', base], index: index);
    for (final MapEntry(key: path, value: text) in files.entries) {
      final written = File('$_scratch/$name.text');
      await written.writeAsString(text);
      final object = (await _git(['hash-object', '-w', written.path])).trim();
      await _git([
        'update-index',
        '--add',
        '--cacheinfo',
        '100644,$object,$path',
      ], index: index);
    }
    final patch = '$_scratch/$name.patch';
    await File(patch).writeAsString(
      await _git([
        'diff',
        '--cached',
        '--binary',
        '--full-index',
        base,
      ], index: index),
    );
    return patch;
  }

  /// Leaves the folder as somebody working there does: files [changed],
  /// [staged] and [added], never in the index.
  Future<void> leave({
    Map<String, String> changed = const {},
    Map<String, String> staged = const {},
    Map<String, String> added = const {},
  }) async {
    await _write(staged);
    for (final path in staged.keys) {
      await _git(['add', '--', path]);
    }
    await _write({...changed, ...added});
  }

  /// Every file of the folder with its text, and its index, whole.
  Future<Map<String, String>> reads() async => {
    for (final file in Directory(
      folder,
    ).listSync(recursive: true).whereType<File>())
      if (file.path.substring(folder.length + 1) case final path
          when !path.startsWith('.git/'))
        path: await file.readAsString(),
    '.git/index': base64Encode(await File('$folder/.git/index').readAsBytes()),
  };

  Future<void> _write(Map<String, String> files) async {
    for (final MapEntry(key: path, value: text) in files.entries) {
      await File('$folder/$path').create(recursive: true);
      await File('$folder/$path').writeAsString(text);
    }
  }

  Future<String> _git(List<String> args, {String? index}) async {
    final ran = await Process.run(
      'git',
      [
        ...['-c', 'user.name=Test', '-c', 'user.email=test@example.com'],
        ...args,
      ],
      workingDirectory: folder,
      environment: {...scratchGit, 'GIT_INDEX_FILE': ?index},
    );
    if (ran.exitCode != 0) throw StateError('git $args: ${ran.stderr}');
    return '${ran.stdout}';
  }
}
