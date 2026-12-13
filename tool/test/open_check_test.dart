import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The check, compiled once for every run.
late String tool;

/// The check that the open paths name none of the owner's other projects
/// (S441; go-to-market/p1 A), run in scratch repositories whose words are
/// made up: a word a tracked file under an open path holds fails it, at
/// its file and line, in any case, a terminal recording's decoded; one in a
/// private path, or in a file git doesn't track, doesn't.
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
    'Given a repository whose open_check.words holds orchard and /home/ana, '
    'and whose tracked ruddr_server/lib/notes.dart says ORCHARD on its line 2,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo({
          'open_check.words': 'orchard\n/home/ana\n',
          'ruddr_server/lib/notes.dart':
              '// Notes.\n// The ORCHARD keeps them.\n',
        });
        addTearDown(() => repo.delete(recursive: true));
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
                  'open_check.words. Rename each to a made-up one:\n'
                  '  ruddr_server/lib/notes.dart:2: orchard\n',
            ],
          );
        });
      });
    },
  );

  group('Given a repository whose open_check.words holds orchard, '
      'and a tracked terminal recording, ruddr_server/test/contract/kits/atlas/terminal/launch.jsonl, whose base64 output is "Hello. " on its line 1, "The Orch" on its line 2 and "ard." on its line 3, '
      'and whose base64 input is "orchard" on its line 4,', () {
    late Directory repo;
    late ProcessResult checked;

    setUpAll(() async {
      String chunk(String way, String text) =>
          jsonEncode({way: base64.encode(utf8.encode(text))});
      repo = await scratchRepo({
        'open_check.words': 'orchard\n',
        'ruddr_server/test/contract/kits/atlas/terminal/launch.jsonl': [
          chunk('out', 'Hello. '),
          chunk('out', 'The Orch'),
          chunk('out', 'ard.'),
          chunk('in', 'orchard'),
          '',
        ].join('\n'),
      });
      addTearDown(() => repo.delete(recursive: true));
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
                'open_check.words. Rename each to a made-up one:\n'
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
    'Given a repository whose open_check.words holds orchard, '
    'and whose tracked docs/notes.md and design/page.html, which stay private, say orchard,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo({
          'open_check.words': 'orchard\n',
          'docs/notes.md': 'The orchard keeps them.\n',
          'design/page.html': '<p>orchard</p>\n',
          'ruddr_server/lib/notes.dart': '// Notes.\n',
        });
        addTearDown(() => repo.delete(recursive: true));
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
                  '1 word in open_check.words\n',
            ],
          );
        });
      });
    },
  );

  group(
    'Given a repository whose open_check.words holds orchard, '
    'and whose tracked ruddr_cloud/ruddr_cloud_client/lib/client.dart and ruddr_cloud/ruddr_pass/lib/pass.dart, which go public, '
    'and ruddr_cloud/ruddr_cloud_server/lib/server.dart, which stays private, each say orchard on their line 1,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo({
          'open_check.words': 'orchard\n',
          'ruddr_cloud/ruddr_cloud_client/lib/client.dart': '// The orchard.\n',
          'ruddr_cloud/ruddr_pass/lib/pass.dart': '// The orchard.\n',
          'ruddr_cloud/ruddr_cloud_server/lib/server.dart': '// The orchard.\n',
        });
        addTearDown(() => repo.delete(recursive: true));
        await git(repo, ['add', '.']);
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check(repo);
        });

        test(
          'then it fails, naming the client\'s line and the pass\'s alone.',
          () {
            expect(
              [checked.exitCode, checked.stderr],
              [
                1,
                'open: 2 lines under the open paths name a word of '
                    'open_check.words. Rename each to a made-up one:\n'
                    '  ruddr_cloud/ruddr_cloud_client/lib/client.dart:1: orchard\n'
                    '  ruddr_cloud/ruddr_pass/lib/pass.dart:1: orchard\n',
              ],
            );
          },
        );
      });
    },
  );

  group('Given a repository whose open_check.words holds orchard, '
      'and an untracked ruddr_server/lib/scratch.dart that says orchard,', () {
    late Directory repo;
    late ProcessResult checked;

    setUpAll(() async {
      repo = await scratchRepo({
        'open_check.words': 'orchard\n',
        'ruddr_server/lib/notes.dart': '// Notes.\n',
      });
      addTearDown(() => repo.delete(recursive: true));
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
  });

  group('Given a repository whose open_check.words holds orchard, '
      'and whose tracked ruddr_flutter/lib/app.dart says orchard,', () {
    late Directory repo;
    late ProcessResult checked;

    setUpAll(() async {
      repo = await scratchRepo({
        'open_check.words': 'orchard\n',
        'ruddr_flutter/lib/app.dart': '// The orchard.\n',
        'ruddr_server/lib/notes.dart': '// Notes.\n',
      });
      addTearDown(() => repo.delete(recursive: true));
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
                '1 word in open_check.words\n',
          ],
        );
      });
    });
  });

  group(
    'Given a repository whose open_check.words holds orchard, '
    'and whose tracked docs/notes.md, which stays private, says orchard,',
    () {
      late Directory repo;
      late ProcessResult checked;

      setUpAll(() async {
        repo = await scratchRepo({
          'open_check.words': 'orchard\n',
          'docs/notes.md': 'The orchard keeps them.\n',
        });
        addTearDown(() => repo.delete(recursive: true));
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
                    'ruddr_cloud/ruddr_cloud_client, ruddr_cloud/ruddr_pass, '
                    'tool, .github\n',
              ],
            );
          },
        );
      });
    },
  );

  group('Given a repository with no open_check.words,', () {
    late Directory repo;
    late ProcessResult checked;

    setUpAll(() async {
      repo = await scratchRepo({'ruddr_server/lib/notes.dart': '// Notes.\n'});
      addTearDown(() => repo.delete(recursive: true));
      await git(repo, ['add', '.']);
    });

    group('when the check runs,', () {
      setUpAll(() async {
        checked = await check(repo);
      });

      test('then it refuses, saying the file is missing.', () {
        expect(
          [checked.exitCode, checked.stderr],
          [
            1,
            'open: no open_check.words here. Run this script from the root '
                'of the repository: `dart run tool/open_check.dart`.\n',
          ],
        );
      });
    });
  });
}

/// A scratch git repository holding [files], by their paths from its root,
/// none of them added yet (mechanics only).
Future<Directory> scratchRepo(Map<String, String> files) async {
  final repo = await Directory.systemTemp.createTemp('open-check-repo-');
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

/// Runs the check from [repo]'s root, on [paths] when given (mechanics
/// only).
Future<ProcessResult> check(Directory repo, {List<String> paths = const []}) =>
    Process.run(Platform.resolvedExecutable, [
      tool,
      ...paths,
    ], workingDirectory: repo.path);
