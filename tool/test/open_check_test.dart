import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The check, compiled once for every run.
late String tool;

/// The check that the open paths name none of the owner's other projects
/// (S441; go-to-market/p1 A), run in scratch repositories on made-up words
/// kept beside them: a word a tracked file under an open path holds fails
/// it, at its file and line, in any case, a terminal recording's decoded,
/// and so does one in the commit's message it's given; one in a private
/// path, in a file git doesn't track, or in a phrase the words' file says to
/// leave (S584), doesn't. In the public repository,
/// whose tree holds tool/build_offset, no path is private (S570).
void main() {
  setUpAll(() async {
    final build = await Directory.systemTemp.createTemp('open-check-tool-');
    addTearDown(() => build.delete(recursive: true));
    tool = '${build.path}/open_check.dill';
    final compiled = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'open_check.dart',
      '-o',
      tool,
    ]);
    if (compiled.exitCode != 0) throw StateError('${compiled.stderr}');
  });

  group(
    'Given a words file that holds orchard and /home/ana, '
    'and a repository whose tracked ruddr_server/lib/notes.dart says ORCHARD on its line 2,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo(words: 'orchard\n/home/ana\n', {
          'ruddr_server/lib/notes.dart':
              '// Notes.\n// The ORCHARD keeps them.\n',
        });
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check(repo);
        });

        test('then it fails, naming the file, its line and the word.', () {
          expect(
            [checked.exitCode, checked.stderr],
            [
              1,
              'open: 1 line under the open paths names a word of '
                  '../private.words. Rename each to a made-up one:\n'
                  '  ruddr_server/lib/notes.dart:2: orchard\n',
            ],
          );
        });
      });
    },
  );

  group(
    'Given a words file that holds orchard and the phrase to leave "an orchard or vineyard of the Licensor", '
    'and a repository whose tracked ruddr_server/NOTICES says that phrase alone,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo(
          words: 'orchard\nleave: an orchard or vineyard of the Licensor\n',
          {
            'ruddr_server/NOTICES':
                'You may not enter\n'
                'an orchard or vineyard of the Licensor.\n',
          },
        );
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check(repo);
        });

        test('then it passes, counting the phrase as no word.', () {
          expect(
            [checked.exitCode, checked.stdout],
            [
              0,
              'open: 1 tracked file under the open paths names none of the '
                  '1 word in ../private.words\n',
            ],
          );
        });
      });
    },
  );

  group(
    'Given a words file that holds orchard and the phrase to leave "an orchard or vineyard of the Licensor", '
    'and a repository whose tracked ruddr_server/NOTICES says that phrase on its line 1, the phrase and then orchard on its line 2, and the phrase in capitals on its line 3,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo(
          words: 'orchard\nleave: an orchard or vineyard of the Licensor\n',
          {
            'ruddr_server/NOTICES':
                'Not an orchard or vineyard of the Licensor.\n'
                'Not an orchard or vineyard of the Licensor, nor orchard.\n'
                'NOT AN ORCHARD OR VINEYARD OF THE LICENSOR.\n',
          },
        );
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check(repo);
        });

        test('then it fails, naming lines 2 and 3 alone.', () {
          expect(
            [checked.exitCode, checked.stderr],
            [
              1,
              'open: 2 lines under the open paths name a word of '
                  '../private.words. Rename each to a made-up one:\n'
                  '  ruddr_server/NOTICES:2: orchard\n'
                  '  ruddr_server/NOTICES:3: orchard\n',
            ],
          );
        });
      });
    },
  );

  group('Given a words file that holds orchard, '
      'and a repository with a tracked terminal recording, ruddr_server/test/contract/kits/atlas/terminal/launch.jsonl, whose base64 output is "Hello. " on its line 1, "The Orch" on its line 2 and "ard." on its line 3, '
      'and whose base64 input is "orchard" on its line 4,', () {
    late Directory repo;
    late ProcessResult checked;

    setUpAll(() async {
      String chunk(String way, String text) =>
          jsonEncode({way: base64.encode(utf8.encode(text))});
      repo = await scratchRepo(words: 'orchard\n', {
        'ruddr_server/test/contract/kits/atlas/terminal/launch.jsonl': [
          chunk('out', 'Hello. '),
          chunk('out', 'The Orch'),
          chunk('out', 'ard.'),
          chunk('in', 'orchard'),
          '',
        ].join('\n'),
      });
      addTearDown(() => repo.parent.delete(recursive: true));
      await git(repo, ['add', '.']);
    });

    group('when the check runs,', () {
      setUpAll(() async {
        checked = await check(repo);
      });

      test('then it fails, naming line 2, where the output\'s word starts, '
          'and line 4, where the input\'s does.', () {
        expect(
          [checked.exitCode, checked.stderr],
          [
            1,
            'open: 2 lines under the open paths name a word of '
                '../private.words. Rename each to a made-up one:\n'
                '  ruddr_server/test/contract/kits/atlas/terminal/launch.jsonl:2: '
                'orchard (in its decoded output)\n'
                '  ruddr_server/test/contract/kits/atlas/terminal/launch.jsonl:4: '
                'orchard (in its decoded input)\n',
          ],
        );
      });
    });
  });

  group(
    'Given a words file that holds orchard, '
    'and a repository whose tracked docs/notes.md and design/page.html, which stay private, say orchard,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo(words: 'orchard\n', {
          'docs/notes.md': 'The orchard keeps them.\n',
          'design/page.html': '<p>orchard</p>\n',
          'ruddr_server/lib/notes.dart': '// Notes.\n',
        });
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check(repo);
        });

        test('then it passes, telling the files it read and its words.', () {
          expect(
            [checked.exitCode, checked.stdout],
            [
              0,
              'open: 1 tracked file under the open paths names none of the '
                  '1 word in ../private.words\n',
            ],
          );
        });
      });
    },
  );

  group(
    'Given a words file that holds orchard, '
    'and a repository whose tracked AGENTS.md, a private file at its root, says orchard,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo(words: 'orchard\n', {
          'AGENTS.md': 'The orchard keeps them.\n',
          'ruddr_server/lib/notes.dart': '// Notes.\n',
        });
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check(repo);
        });

        test('then it passes, having read the server\'s file alone.', () {
          expect(
            [checked.exitCode, checked.stdout],
            [
              0,
              'open: 1 tracked file under the open paths names none of the '
                  '1 word in ../private.words\n',
            ],
          );
        });
      });
    },
  );

  group(
    'Given a words file that holds orchard, '
    'and the public repository, whose tree holds tool/build_offset, '
    'and whose tracked AGENTS.md, at its root, and docs/notes.md each say orchard on their line 1,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo(words: 'orchard\n', {
          'tool/build_offset': '700\n',
          'AGENTS.md': 'The orchard keeps them.\n',
          'docs/notes.md': 'The orchard keeps them.\n',
          'ruddr_server/lib/notes.dart': '// Notes.\n',
        });
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check(repo);
        });

        test('then it fails, naming both files\' lines.', () {
          expect(
            [checked.exitCode, checked.stderr],
            [
              1,
              'open: 2 lines under the open paths name a word of '
                  '../private.words. Rename each to a made-up one:\n'
                  '  AGENTS.md:1: orchard\n'
                  '  docs/notes.md:1: orchard\n',
            ],
          );
        });
      });

      group('when the check runs on AGENTS.md,', () {
        setUpAll(() async {
          checked = await check(repo, paths: ['AGENTS.md']);
        });

        test('then it fails, naming that file\'s line alone.', () {
          expect(
            [checked.exitCode, checked.stderr],
            [
              1,
              'open: 1 line under the open paths names a word of '
                  '../private.words. Rename each to a made-up one:\n'
                  '  AGENTS.md:1: orchard\n',
            ],
          );
        });
      });

      group('when the check runs on ../private.words,', () {
        setUpAll(() async {
          checked = await check(repo, paths: ['../private.words']);
        });

        test('then it refuses, saying the path is outside the repository.', () {
          expect(
            [checked.exitCode, checked.stderr],
            [1, 'open: ../private.words is outside this repository.\n'],
          );
        });
      });
    },
  );

  group('Given a words file that holds orchard, '
      'and a repository whose tracked ruddr_cloud/ruddr_cloud_client/lib/client.dart and ruddr_cloud/ruddr_cloud_server/lib/server.dart, which stay private, each say orchard on their line 1, '
      'and whose ruddr_server/lib/notes.dart says nothing of it,', () {
    late Directory repo;
    late ProcessResult checked;

    setUpAll(() async {
      repo = await scratchRepo(words: 'orchard\n', {
        'ruddr_cloud/ruddr_cloud_client/lib/client.dart': '// The orchard.\n',
        'ruddr_cloud/ruddr_cloud_server/lib/server.dart': '// The orchard.\n',
        'ruddr_server/lib/notes.dart': '// Notes.\n',
      });
      addTearDown(() => repo.parent.delete(recursive: true));
      await git(repo, ['add', '.']);
    });

    group('when the check runs,', () {
      setUpAll(() async {
        checked = await check(repo);
      });

      test(
        'then it passes, reading the server\'s file alone, as the cloud\'s folder is in none of the open paths (L500).',
        () {
          expect(
            [checked.exitCode, checked.stdout],
            [
              0,
              'open: 1 tracked file under the open paths names none of the '
                  '1 word in ../private.words\n',
            ],
          );
        },
      );
    });
  });

  group(
    'Given a words file that holds orchard, '
    'and a repository with an untracked ruddr_server/lib/scratch.dart that says orchard,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo(words: 'orchard\n', {
          'ruddr_server/lib/notes.dart': '// Notes.\n',
        });
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
        File(
          '${repo.path}/ruddr_server/lib/scratch.dart',
        ).writeAsStringSync('// The orchard.\n');
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check(repo);
        });

        test('then it passes.', () {
          expect(checked.exitCode, 0);
        });
      });
    },
  );

  group(
    'Given a words file that holds orchard, '
    'and a repository whose tracked ruddr_flutter/lib/app.dart says orchard,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo(words: 'orchard\n', {
          'ruddr_flutter/lib/app.dart': '// The orchard.\n',
          'ruddr_server/lib/notes.dart': '// Notes.\n',
        });
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      group('when the check runs on ruddr_server alone,', () {
        setUpAll(() async {
          checked = await check(repo, paths: ['ruddr_server']);
        });

        test('then it passes, having read ruddr_server\'s file alone.', () {
          expect(
            [checked.exitCode, checked.stdout],
            [
              0,
              'open: 1 tracked file under the open paths names none of the '
                  '1 word in ../private.words\n',
            ],
          );
        });
      });
    },
  );

  group(
    'Given a words file that holds orchard, '
    'and a repository whose tracked docs/notes.md, which stays private, says orchard,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo(words: 'orchard\n', {
          'docs/notes.md': 'The orchard keeps them.\n',
        });
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      group('when the check runs on ruddr_server/../docs,', () {
        setUpAll(() async {
          checked = await check(repo, paths: ['ruddr_server/../docs']);
        });

        test(
          'then it refuses, saying the path is in none of the open paths.',
          () {
            expect(
              [checked.exitCode, checked.stderr],
              [
                1,
                'open: ruddr_server/../docs is in none of the open paths: '
                    'ruddr_flutter, ruddr_server, ruddr_client, '
                    'tool, .github, '
                    '.agents/skills/design-qa-coordinator/scripts, changelog.d, '
                    'CHANGELOG.md, .gitignore\n',
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a words file that holds orchard, '
    'and a repository whose tracked CHANGELOG.md, changelog.d/20261111090000-L80.md, .gitignore and guard script each say orchard on their line 1,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo(words: 'orchard\n', {
          'CHANGELOG.md':
              '- fix: The orchard. <!-- 20261111080000-L79.md -->\n',
          'changelog.d/20261111090000-L80.md': '- feat: Adds the orchard.\n',
          '.gitignore': 'orchard/\n',
          '.agents/skills/design-qa-coordinator/scripts/guarded-test.sh':
              '# The orchard.\n',
          '.agents/skills/design-qa-coordinator/SKILL.md': 'The orchard.\n',
        });
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check(repo);
        });

        test(
          'then it fails, naming each of the four, and not the skill beside the script, which stays private.',
          () {
            expect(
              [checked.exitCode, checked.stderr],
              [
                1,
                'open: 4 lines under the open paths name a word of '
                    '../private.words. Rename each to a made-up one:\n'
                    '  .agents/skills/design-qa-coordinator/scripts/guarded-test.sh:1: orchard\n'
                    '  .gitignore:1: orchard\n'
                    '  CHANGELOG.md:1: orchard\n'
                    '  changelog.d/20261111090000-L80.md:1: orchard\n',
              ],
            );
          },
        );
      });
    },
  );

  group('Given a words file that holds orchard, '
      'and a repository whose tracked files say none of it, '
      'and a commit\'s message that says Orchard on its line 3,', () {
    late Directory repo;
    late ProcessResult checked;

    setUpAll(() async {
      repo = await scratchRepo(words: 'orchard\n', {
        'ruddr_server/lib/notes.dart': '// Notes.\n',
      });
      addTearDown(() => repo.parent.delete(recursive: true));
      await git(repo, ['add', '.']);
      File(
        '${repo.parent.path}/message',
      ).writeAsStringSync('fix: Keeps notes\n\nAs the Orchard does.\n');
    });

    group('when the check runs with the message,', () {
      setUpAll(() async {
        checked = await check(repo, message: '../message');
      });

      test('then it fails, naming the message\'s line.', () {
        expect(
          [checked.exitCode, checked.stderr],
          [
            1,
            'open: 1 line under the open paths and the message names a word of '
                '../private.words. Rename each to a made-up one:\n'
                '  ../message:3: orchard\n',
          ],
        );
      });
    });
  });

  group('Given a words file that holds orchard, '
      'and a repository and a commit\'s message that say none of it,', () {
    late Directory repo;
    late ProcessResult checked;

    setUpAll(() async {
      repo = await scratchRepo(words: 'orchard\n', {
        'ruddr_server/lib/notes.dart': '// Notes.\n',
      });
      addTearDown(() => repo.parent.delete(recursive: true));
      await git(repo, ['add', '.']);
      File(
        '${repo.parent.path}/message',
      ).writeAsStringSync('fix: Keeps notes\n');
    });

    group('when the check runs with the message,', () {
      setUpAll(() async {
        checked = await check(repo, message: '../message');
      });

      test('then it passes, telling it read the message too.', () {
        expect(
          [checked.exitCode, checked.stdout],
          [
            0,
            'open: 1 tracked file under the open paths and the message name '
                'none of the 1 word in ../private.words\n',
          ],
        );
      });
    });
  });

  group(
    'Given a repository whose tracked ruddr_server/lib/notes.dart says orchard, '
    'and no words file beside it,',
    () {
      late Directory repo;

      setUpAll(() async {
        repo = await scratchRepo(words: null, {
          'ruddr_server/lib/notes.dart': '// The orchard.\n',
        });
        addTearDown(() => repo.parent.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      test('when the check runs with no words file named, '
          'then it passes, saying it checked no words.', () async {
        final checked = await check(repo, words: null);

        expect(
          [checked.exitCode, checked.stdout],
          [
            0,
            'open: no words file named (--words <file>): checked no words.\n',
          ],
        );
      });

      test('when the check runs with ../private.words named, '
          'then it fails, saying the file isn\'t there.', () async {
        final checked = await check(repo, words: '../private.words');

        expect(
          [checked.exitCode, checked.stdout, checked.stderr],
          [1, '', 'open: no words file at ../private.words.\n'],
        );
      });
    },
  );
}

/// A scratch git repository holding [files], by their paths from its root,
/// none of them added yet, in a folder of its own, where `private.words`
/// beside it holds [words], when there are any (mechanics only).
Future<Directory> scratchRepo(
  Map<String, String> files, {
  required String? words,
}) async {
  final folder = await Directory.systemTemp.createTemp('open-check-repo-');
  if (words != null) {
    File('${folder.path}/private.words').writeAsStringSync(words);
  }
  final repo = await Directory('${folder.path}/repo').create();
  await git(repo, ['init', '--quiet']);
  for (final MapEntry(key: path, value: content) in files.entries) {
    File('${repo.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }
  return repo;
}

/// Runs git in [repo], with no settings of the machine's (mechanics only).
Future<void> git(Directory repo, List<String> arguments) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: repo.path,
    environment: const {
      'GIT_CONFIG_GLOBAL': '/dev/null',
      'GIT_CONFIG_NOSYSTEM': '1',
    },
  );
  if (result.exitCode != 0) {
    throw StateError('git ${arguments.join(' ')}: ${result.stderr}');
  }
}

/// Runs the check from [repo]'s root on the words file beside it, or the one
/// [words] names, none when null, with [message], a file, and on [paths]
/// when given (mechanics only).
Future<ProcessResult> check(
  Directory repo, {
  String? words = '../private.words',
  String? message,
  List<String> paths = const [],
}) => Process.run(Platform.resolvedExecutable, [
  tool,
  if (words != null) ...['--words', words],
  if (message != null) ...['--message', message],
  ...paths,
], workingDirectory: repo.path);
