import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The tool, compiled once for every run.
late String tool;

/// A scratch git repository with an empty `changelog.d`, where the tool runs.
late Directory repo;

void main() {
  setUpAll(() async {
    final build = await Directory.systemTemp.createTemp('changelog-tool-');
    addTearDown(() => build.delete(recursive: true));
    tool = '${build.path}/changelog.dill';
    final compiled = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'changelog.dart',
      '-o',
      tool,
    ]);
    if (compiled.exitCode != 0) throw StateError('${compiled.stderr}');
  });

  setUp(() async {
    repo = await Directory.systemTemp.createTemp('changelog-repo-');
    addTearDown(() => repo.delete(recursive: true));
    await git(['init', '--quiet']);
    write('changelog.d/README.md', '# Changelog.d\n');
  });

  group('Given an entry file named for a pull request,', () {
    setUp(() {
      write('changelog.d/20261112120000-PR12-john_doe.md', '- feat: Adds X.\n');
    });

    test('when the files are checked, '
        'then check refuses the file by its name.', () async {
      final result = await changelog(['check']);

      expect(result.exitCode, 1);
      expect(
        result.stderr,
        contains(
          '20261112120000-PR12-john_doe.md: '
          'must be named <yyyyMMddHHmmss>-<unit>.md.',
        ),
      );
    });
  });

  group('Given an entry file whose time is no time,', () {
    setUp(() {
      write('changelog.d/20261312120000-L82.md', '- feat: Adds X.\n');
    });

    test('when the files are checked, '
        'then check refuses the file by its time.', () async {
      final result = await changelog(['check']);

      expect(result.exitCode, 1);
      expect(
        result.stderr,
        contains(
          '20261312120000-L82.md: '
          '"20261312120000" is not a valid yyyyMMddHHmmss time.',
        ),
      );
    });
  });

  group('Given an entry of an internal type,', () {
    setUp(() {
      write('changelog.d/20261112120000-L82.md', '- test: Covers X.\n');
    });

    test('when the files are checked, '
        'then check refuses the entry by its line.', () async {
      final result = await changelog(['check']);

      expect(result.exitCode, 1);
      expect(
        result.stderr,
        contains(
          '20261112120000-L82.md:1: "test" changes are internal and do not '
          'get a changelog entry',
        ),
      );
    });
  });

  group('Given an entry whose description starts in lowercase,', () {
    setUp(() {
      write('changelog.d/20261112120000-L82.md', '- feat: adds X.\n');
    });

    test('when the files are checked, '
        'then check refuses the entry by its line.', () async {
      final result = await changelog(['check']);

      expect(result.exitCode, 1);
      expect(
        result.stderr,
        contains('20261112120000-L82.md:1: expected "<type>: <Description>"'),
      );
    });
  });

  group('Given an entry file for L82 with two entries, one wrapped,', () {
    setUp(() {
      write(
        'changelog.d/20261112120000-L82.md',
        '- feat: Adds X.\n- fix: Fixes Y\n  when Z.\n',
      );
    });

    test('when the files are checked, '
        'then check passes with both entries counted.', () async {
      final result = await changelog(['check']);

      expect(result.exitCode, 0);
      expect(
        result.stdout,
        'changelog.d: 1 files with 2 pending entries are valid.\n',
      );
    });
  });

  group('Given no entry file for L82,', () {
    group('when its entries are added twice,', () {
      setUp(() async {
        await changelog(['add', '--unit', 'L82', '--entry', 'feat: Adds X.']);
        await changelog(['add', '--unit', 'L82', '--entry', 'fix: Fixes Y.']);
      });

      test('then changelog.d holds one file for L82, named by its time.', () {
        expect(entryFiles(), [matches(r'^\d{14}-L82\.md$')]);
      });

      test('then the file holds both entries, in the order added.', () {
        expect(
          read('changelog.d/${entryFiles().single}'),
          '- feat: Adds X.\n- fix: Fixes Y.\n',
        );
      });
    });

    test('when an entry is added for a pull request number, '
        'then add refuses it as no unit.', () async {
      final result = await changelog([
        'add',
        '--unit',
        'PR12',
        '--entry',
        'feat: Adds X.',
      ]);

      expect(result.exitCode, 1);
      expect(result.stderr, 'Unit: Expected a unit, e.g. L82 or S89.\n');
    });
  });

  group('Given entry files for S89 and L80 at one time, and L81 before,', () {
    setUp(() {
      write('changelog.d/20261112100000-S89.md', '- feat: Adds S.\n');
      write('changelog.d/20261111090000-L81.md', '- fix: Fixes L.\n');
      write('changelog.d/20261112100000-L80.md', '- feat: Adds L.\n');
    });

    test('when the entries are previewed, '
        'then they list by time, then by unit.', () async {
      final result = await changelog(['preview']);

      expect(
        result.stdout,
        '## Unreleased\n\n- fix: Fixes L.\n- feat: Adds L.\n- feat: Adds S.\n',
      );
    });
  });

  group(
    'Given a changelog with version 1, and entry files for L80 and L81,',
    () {
      setUp(() {
        write('CHANGELOG.md', '# Changelog\n\n## 1\n\n- feat: Adds A.\n');
        write('changelog.d/20261111090000-L80.md', '- feat: Adds B.\n');
        write('changelog.d/20261112100000-L81.md', '- fix: Fixes C.\n');
      });

      group('when they are collected as version 2,', () {
        setUp(() async {
          await changelog(['collect', '--version', '2']);
        });

        test('then the changelog gains version 2 above version 1.', () {
          expect(
            read('CHANGELOG.md'),
            '# Changelog\n\n'
            '## 2\n\n- feat: Adds B.\n- fix: Fixes C.\n\n'
            '## 1\n\n- feat: Adds A.\n',
          );
        });

        test('then the entry files are gone.', () {
          expect(entryFiles(), isEmpty);
        });
      });

      group('when they are collected as version 1,', () {
        late ProcessResult result;

        setUp(() async {
          result = await changelog(['collect', '--version', '1']);
        });

        test('then collect refuses the version it has.', () {
          expect(result.exitCode, 1);
          expect(result.stderr, 'CHANGELOG.md already has a "## 1" section.\n');
        });

        test('then the changelog is as it was.', () {
          expect(
            read('CHANGELOG.md'),
            '# Changelog\n\n## 1\n\n- feat: Adds A.\n',
          );
        });

        test('then the entry files stay.', () {
          expect(entryFiles(), [
            '20261111090000-L80.md',
            '20261112100000-L81.md',
          ]);
        });
      });
    },
  );

  group('Given L80 landed in the app at 10:00, S89 in the server at 11:00, '
      'S90 in the server and the client at 12:00, '
      'and L81 in the app at 13:00 with the earliest file of all,', () {
    setUp(() async {
      write('ruddr_flutter/lib/src/shell/a.dart', '');
      write('changelog.d/20261112100000-L80.md', '- feat: Adds A.\n');
      await commit(at: '2026-11-12T10:00:00Z');
      write('ruddr_server/lib/b.dart', '');
      write('changelog.d/20261112110000-S89.md', '- feat: Adds B.\n');
      await commit(at: '2026-11-12T11:00:00Z');
      write('ruddr_server/lib/c.dart', '');
      write('ruddr_client/lib/c.dart', '');
      write('changelog.d/20261112120000-S90.md', '- fix: Fixes C.\n');
      await commit(at: '2026-11-12T12:00:00Z');
      write('ruddr_flutter/lib/src/shell/d.dart', '');
      write('changelog.d/20261111090000-L81.md', '- perf: Speeds up D.\n');
      await commit(at: '2026-11-12T13:00:00Z');
    });

    test('when the app\'s entries are baked, '
        'then they are the app\'s alone, the newest landing first.', () async {
      final result = await changelog(['bake', '--for', 'app']);

      expect(units(result), ['L81', 'L80']);
    });

    test('when the server\'s entries are baked, '
        'then they are the server\'s, S90\'s with its client, the newest '
        'landing first.', () async {
      final result = await changelog(['bake', '--for', 'server']);

      expect(units(result), ['S90', 'S89']);
    });

    test(
      'when the app\'s entries are baked to a file, '
      'then the file holds each with its file, type, text and landing.',
      () async {
        await changelog(['bake', '--for', 'app', '--out', 'baked.json']);

        final head = await git(['rev-parse', 'HEAD']);
        expect(jsonDecode(read('baked.json')), [
          {
            'file': '20261111090000-L81.md',
            'unit': 'L81',
            'type': 'perf',
            'text': 'Speeds up D.',
            'commit': head.stdout.toString().trim(),
            'at': '2026-11-12T13:00:00.000Z',
            'only': null,
          },
          containsPair('unit', 'L80'),
        ]);
      },
    );
  });

  group('Given L80 landed and L81\'s entry file not committed yet,', () {
    setUp(() async {
      write('ruddr_flutter/lib/src/shell/a.dart', '');
      write('changelog.d/20261112100000-L80.md', '- feat: Adds A.\n');
      await commit(at: '2026-11-12T10:00:00Z');
      write('changelog.d/20261112110000-L81.md', '- fix: Fixes B.\n');
    });

    test('when the app\'s entries are baked, '
        'then L81\'s comes first, with no commit and no time.', () async {
      final result = await changelog(['bake', '--for', 'app']);

      expect(baked(result).first, {
        'file': '20261112110000-L81.md',
        'unit': 'L81',
        'type': 'fix',
        'text': 'Fixes B.',
        'commit': null,
        'at': null,
        'only': null,
      });
    });
  });

  group('Given L80 landed in the app at 10:00 without an entry, '
      'and its entry file, named for 10:00, added on its own at 14:00,', () {
    late String landing;

    setUp(() async {
      write('ruddr_flutter/lib/src/shell/a.dart', '');
      await commit(at: '2026-11-12T10:00:00Z');
      landing = (await git(['rev-parse', 'HEAD'])).stdout.toString().trim();
      write('changelog.d/20261112100000-L80.md', '- feat: Adds A.\n');
      await commit(at: '2026-11-12T14:00:00Z');
    });

    test('when the app\'s entries are baked, '
        'then L80\'s carries its landing at 10:00.', () async {
      final result = await changelog(['bake', '--for', 'app']);

      expect(baked(result), [
        allOf(
          containsPair('commit', landing),
          containsPair('at', '2026-11-12T10:00:00.000Z'),
        ),
      ]);
    });
  });

  group('Given L80 landed in the phone\'s code with its test, '
      'L81 in Windows\' runner, '
      'L82 in the phone\'s code and the shell\'s, '
      'and L83 in the fork of Windows\' web view plugin,', () {
    setUp(() async {
      write('ruddr_flutter/lib/src/phone/a.dart', '');
      write('ruddr_flutter/test/phone/a_test.dart', '');
      write('changelog.d/20261112100000-L80.md', '- feat: Adds A.\n');
      await commit(at: '2026-11-12T10:00:00Z');
      write('ruddr_flutter/windows/runner/b.cpp', '');
      write('changelog.d/20261112110000-L81.md', '- fix: Fixes B.\n');
      await commit(at: '2026-11-12T11:00:00Z');
      write('ruddr_flutter/lib/src/phone/c.dart', '');
      write('ruddr_flutter/lib/src/shell/c.dart', '');
      write('changelog.d/20261112120000-L82.md', '- feat: Adds C.\n');
      await commit(at: '2026-11-12T12:00:00Z');
      write(
        'ruddr_flutter/third_party/flutter_inappwebview_windows/windows/d.cpp',
        '',
      );
      write('changelog.d/20261112130000-L83.md', '- fix: Fixes D.\n');
      await commit(at: '2026-11-12T13:00:00Z');
    });

    test('when the app\'s entries are baked, '
        'then L80\'s is marked phone, L81\'s and L83\'s windows, '
        'and L82\'s neither.', () async {
      final result = await changelog(['bake', '--for', 'app']);

      expect(
        {for (final entry in baked(result)) entry['unit']: entry['only']},
        {'L83': 'windows', 'L82': null, 'L81': 'windows', 'L80': 'phone'},
      );
    });
  });

  group(
    'Given L84 landed in macOS\' runner, L85 in Linux\'s runner, and L86 in both,',
    () {
      setUp(() async {
        write('ruddr_flutter/macos/Runner/a.swift', '');
        write('changelog.d/20261112100000-L84.md', '- fix: Fixes A.\n');
        await commit(at: '2026-11-12T10:00:00Z');
        write('ruddr_flutter/linux/runner/b.cc', '');
        write('changelog.d/20261112110000-L85.md', '- fix: Fixes B.\n');
        await commit(at: '2026-11-12T11:00:00Z');
        write('ruddr_flutter/macos/Runner/c.swift', '');
        write('ruddr_flutter/linux/runner/c.cc', '');
        write('changelog.d/20261112120000-L86.md', '- fix: Fixes C.\n');
        await commit(at: '2026-11-12T12:00:00Z');
      });

      test('when the app\'s entries are baked, '
          'then L84\'s is marked macOS, L85\'s linux, '
          'and L86\'s neither.', () async {
        final result = await changelog(['bake', '--for', 'app']);

        expect(
          {for (final entry in baked(result)) entry['unit']: entry['only']},
          {'L86': null, 'L85': 'linux', 'L84': 'macOS'},
        );
      });
    },
  );
}

/// Runs the tool in [repo] with [arguments].
Future<ProcessResult> changelog(List<String> arguments) => Process.run(
  Platform.resolvedExecutable,
  [tool, ...arguments],
  workingDirectory: repo.path,
);

/// Runs git in [repo], with no settings of the machine's.
Future<ProcessResult> git(
  List<String> arguments, {
  Map<String, String> environment = const {},
}) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: repo.path,
    environment: {
      'GIT_CONFIG_GLOBAL': '/dev/null',
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_AUTHOR_NAME': 'Test',
      'GIT_AUTHOR_EMAIL': 'test@example.com',
      'GIT_COMMITTER_NAME': 'Test',
      'GIT_COMMITTER_EMAIL': 'test@example.com',
      ...environment,
    },
  );
  if (result.exitCode != 0) {
    throw StateError('git $arguments: ${result.stderr}');
  }
  return result;
}

/// Commits everything in [repo] as landed [at].
Future<void> commit({required String at}) async {
  await git(['add', '--all']);
  await git(
    ['commit', '--quiet', '--message', 'Land'],
    environment: {'GIT_AUTHOR_DATE': at, 'GIT_COMMITTER_DATE': at},
  );
}

void write(String path, String content) {
  File('${repo.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(content);
}

String read(String path) => File('${repo.path}/$path').readAsStringSync();

/// The entry files in `changelog.d`, by name.
List<String> entryFiles() => [
  for (final entity in Directory('${repo.path}/changelog.d').listSync())
    if (entity.uri.pathSegments.last != 'README.md')
      entity.uri.pathSegments.last,
]..sort();

List<Map<String, Object?>> baked(ProcessResult result) => [
  for (final entry in jsonDecode(result.stdout as String) as List)
    entry as Map<String, Object?>,
];

List<Object?> units(ProcessResult result) => [
  for (final entry in baked(result)) entry['unit'],
];
