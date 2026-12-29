@Tags(['night'])
@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:test/test.dart';

/// A worktree of this repository at its HEAD, with the changes the tree
/// holds now applied, its server's and its client's packages fetched,
/// where the check runs.
late Directory tree;

void main() {
  setUpAll(() async {
    final scratch = await Directory.systemTemp.createTemp('generated-check-');
    tree = Directory('${scratch.path}/tree');
    await run('git', ['worktree', 'add', '--detach', tree.path, 'HEAD'], '..');
    addTearDown(() async {
      await run('git', ['worktree', 'remove', '--force', tree.path], '..');
      await scratch.delete(recursive: true);
    });
    final changes = await run('git', [
      'diff',
      'HEAD',
      '--binary',
      '--',
      'ruddr_server',
      'ruddr_client',
    ], '..');
    if (changes.trim().isNotEmpty) {
      final patch = File('${scratch.path}/changes.patch')
        ..writeAsStringSync(changes);
      await run('git', ['apply', patch.path], tree.path);
    }
    await run('dart', ['pub', 'get', '--offline'], '${tree.path}/ruddr_client');
    await File('generated_check.dart').copy('${tree.path}/check.dart');
  });

  group('Given the generated code as the generator makes it,', () {
    late ProcessResult checked;

    setUpAll(() async {
      checked = await check();
    });

    test(
      'when the check runs, '
      'then it passes, telling how many files it compared, and the newest migration.',
      () {
        expect(checked.exitCode, 0);
        expect(
          checked.stdout,
          matches(
            RegExp(
              r'^generated: \d+ files as the generator makes them, and the '
              r'newest migration, \d+, what the models give \(',
            ),
          ),
        );
      },
    );
  });

  group(
    "Given ruddr_server/lib/src/generated/endpoints.dart edited by hand, a comment added at its end,",
    () {
      final endpoints = 'ruddr_server/lib/src/generated/endpoints.dart';
      late String edited;
      late ProcessResult checked;
      late String after;

      setUpAll(() async {
        final file = File('${tree.path}/$endpoints');
        final before = file.readAsStringSync();
        addTearDown(() => file.writeAsStringSync(before));
        edited = '$before// By hand.\n';
        file.writeAsStringSync(edited);
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check();
          after = File('${tree.path}/$endpoints').readAsStringSync();
        });

        test('then it fails, naming the file alone.', () {
          expect(checked.exitCode, 1);
          expect((checked.stderr as String).split('\n').skip(1).toList(), [
            "  $endpoints: differs from the generator's",
            '',
          ]);
        });

        test('then the file holds the edit still, as the tree had it.', () {
          expect(after, edited);
        });
      });
    },
  );

  group(
    "Given a value, shelved, added to UnitStatus's model, ruddr_server/lib/src/units/unit_status.spy.yaml, without generating again,",
    () {
      late ProcessResult checked;

      setUpAll(() async {
        final model = File(
          '${tree.path}/ruddr_server/lib/src/units/unit_status.spy.yaml',
        );
        final before = model.readAsStringSync();
        addTearDown(() => model.writeAsStringSync(before));
        model.writeAsStringSync('$before  - shelved\n');
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check();
        });

        test(
          "then it fails, naming the server's and the client's UnitStatus.",
          () {
            expect(checked.exitCode, 1);
            expect((checked.stderr as String).split('\n').skip(1).toList(), [
              '  ruddr_client/lib/src/protocol/units/unit_status.dart: '
                  "differs from the generator's",
              '  ruddr_server/lib/src/generated/units/unit_status.dart: '
                  "differs from the generator's",
              '',
            ]);
          },
        );
      });
    },
  );

  group(
    "Given a column, asked, added to table pause_all_choice, generated again, and its migration put by hand before the newest (S750),",
    () {
      const migration = '20261101000000000';
      late String newest;
      late String before;
      late ProcessResult checked;
      late String after;

      setUpAll(() async {
        final server = '${tree.path}/ruddr_server';
        final registry = File('$server/migrations/migration_registry.txt');
        final listed = registry.readAsLinesSync();
        newest = listed.last;
        await run('git', ['add', '-A'], tree.path);
        final held = (await run('git', ['write-tree'], tree.path)).trim();
        addTearDown(() async {
          await run('git', ['add', '-A'], tree.path);
          await run('git', ['read-tree', '-u', '--reset', held], tree.path);
        });
        final model = File('$server/lib/src/chats/pause_all_choice.spy.yaml');
        model.writeAsStringSync('${model.readAsStringSync()}  asked: bool?\n');
        await run('dart', ['pub', 'get', '--offline'], server);
        for (final command in ['generate', 'create-migration']) {
          await run('dart', [
            'run',
            'serverpod_cli',
            '--no-analytics',
            command,
          ], server);
        }
        final made = registry.readAsLinesSync().last;
        await Directory(
          '$server/migrations/$made',
        ).rename('$server/migrations/$migration');
        registry.writeAsStringSync(
          '${[...listed.take(listed.length - 1), migration, newest].join('\n')}\n',
        );
        before = await files();
      });

      group('when the check runs,', () {
        setUpAll(() async {
          checked = await check();
          after = await files();
        });

        test(
          'then it fails, naming the newest migration and the table it lacks a column of (S769).',
          () {
            expect(checked.exitCode, 1);
            final lines = (checked.stderr as String).split('\n');
            expect(
              lines.first,
              startsWith(
                'generated: the newest migration, $newest, is not what the '
                'models give (',
              ),
            );
            expect(lines.skip(1).toList(), [
              "  pause_all_choice: differs from the models'",
              '',
            ]);
          },
        );

        test(
          'then the migrations are as the tree had them, none made more.',
          () {
            expect(after, before);
          },
        );
      });
    },
  );
}

/// The name git gives [tree]'s files as they are, committed or not: the same
/// for the same files alone (mechanics only).
Future<String> files() async {
  final folder = await Directory.systemTemp.createTemp('files-');
  try {
    return await run('bash', [
      '-c',
      'cp "\$(git rev-parse --git-path index)" "\$1/index" && '
          'GIT_INDEX_FILE="\$1/index" git add -A && '
          'GIT_INDEX_FILE="\$1/index" git write-tree',
      'files',
      folder.path,
    ], tree.path);
  } finally {
    await folder.delete(recursive: true);
  }
}

/// Runs the check from [tree]'s root (mechanics only).
Future<ProcessResult> check() =>
    Process.run('dart', ['run', 'check.dart'], workingDirectory: tree.path);

/// Runs [executable] with [arguments] in [folder], and gives its output;
/// throws when it fails (mechanics only).
Future<String> run(
  String executable,
  List<String> arguments,
  String folder,
) async {
  final result = await Process.run(
    executable,
    arguments,
    workingDirectory: folder,
  );
  if (result.exitCode != 0) {
    throw StateError(
      '$executable ${arguments.join(' ')}: ${result.stdout}${result.stderr}',
    );
  }
  return result.stdout as String;
}
