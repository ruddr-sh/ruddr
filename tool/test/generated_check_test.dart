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

    test('when the check runs, '
        'then it passes, telling how many files it compared.', () {
      expect(checked.exitCode, 0);
      expect(
        checked.stdout,
        matches(
          RegExp(r'^generated: \d+ files as the generator makes them \('),
        ),
      );
    });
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
