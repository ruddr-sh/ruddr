import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/kernel_programs.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

/// `ruddr_client/bin/bring_in.dart`, the way in (SPEC §8.5), against the
/// server on the port it bound, with scratch agent homes and a fake hc core.
void main() {
  const listed = '0b0e5d9c-9999-4a1a-8a1a-000000000001';
  const brought = '0b0e5d9c-9999-4a1a-8a1a-000000000002';
  final client = '${Directory.current.parent.path}/ruddr_client';
  late OutsideHomes homes;
  late FakeHcCore core;
  late StartedServer server;
  late String program;

  setUpAll(() async {
    final folder = await Directory.systemTemp.createTemp('bring_in.');
    addTearDown(() => folder.delete(recursive: true));
    program = await kernelProgram(
      '$client/bin/bring_in.dart',
      packages: '$client/.dart_tool/package_config.json',
      folder: folder.path,
    );
    homes = await OutsideHomes.create();
    core = await FakeHcCore.start();
    addTearDown(core.stop);
    FakeTerminals(core, outside: homes.sessions);
    server = await StartedServer.start(
      environment: {
        'HC_SOCKET': core.socketPath,
        'CLAUDE_CONFIG_DIR': homes.claude,
        'CODEX_HOME': homes.codex,
      },
    );
    addTearDown(server.stop);
    await until(() => core.connections > 0);
  });

  /// Runs the script, compiled once, with [args] against the server, from
  /// [workingDirectory].
  Future<ProcessResult> bringIn(
    List<String> args, {
    String? workingDirectory,
  }) => Process.run(
    Platform.resolvedExecutable,
    [
      '--packages=$client/.dart_tool/package_config.json',
      program,
      ...args,
    ],
    environment: {'RUDDR_SERVER': 'http://127.0.0.1:${server.port}/'},
    workingDirectory: workingDirectory,
  );

  group('Given a folder with a Claude session that runs nowhere,', () {
    late String folder;
    late DateTime at;

    setUpAll(() async {
      folder = await homes.folder('listed');
      final path = await homes.claudeSession(
        listed,
        cwd: folder,
        firstMessage: 'Sort the imports',
      );
      at = await File(path).lastModified();
    });

    group('when the script lists the folder\'s sessions,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await bringIn(['--list', folder]);
      });

      test(
        'then it prints the session: its id, last activity, state and first message.',
        () {
          expect(
            result.stdout,
            '$listed  ${at.toLocal().toIso8601String()}  not running  '
            'Sort the imports\n',
            reason: '${result.stderr}',
          );
        },
      );

      test('then it exits 0.', () {
        expect(result.exitCode, 0);
      });
    });

    test(
      'when the script lists it with the folder named from its parent, '
      'then it prints the same session.',
      () async {
        final result = await bringIn([
          '--list',
          './listed',
        ], workingDirectory: File(folder).parent.path);

        expect(
          result.stdout,
          '$listed  ${at.toLocal().toIso8601String()}  not running  '
          'Sort the imports\n',
          reason: '${result.stderr}',
        );
        expect(result.exitCode, 0);
      },
    );
  });

  group('Given a folder with another Claude session that runs nowhere,', () {
    late String folder;

    setUpAll(() async {
      folder = await homes.folder('brought');
      await homes.claudeSession(brought, cwd: folder);
    });

    group('when the script brings it in with haiku,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await bringIn([folder, brought, '--model', 'haiku']);
      });

      test('then it says it brought it in, naming the new chat.', () {
        expect(
          result.stdout,
          matches(RegExp(r'^brought in \(chat \d+\)\n$')),
          reason: '${result.stderr}',
        );
      });

      test('then hc ran Claude resuming the session in its folder.', () {
        final run = core.calls
            .lastWhere((call) => call.$1 == 'terminal.run')
            .$2;

        final argv = run['argv'] as List;

        expect(argv.sublist(argv.length - 4), [
          '--model',
          'haiku',
          '--resume',
          brought,
        ]);
        expect(run['cwd'], folder);
      });

      group('and brings it in again while its agent runs,', () {
        late ProcessResult again;
        late int runs;

        setUpAll(() async {
          final before = core.calls.where((c) => c.$1 == 'terminal.run');
          final runsBefore = before.length;
          again = await bringIn([folder, brought]);
          runs =
              core.calls.where((c) => c.$1 == 'terminal.run').length -
              runsBefore;
        });

        test('then it says it is already in, naming the same chat.', () {
          final chat = RegExp(
            r'\(chat (\d+)\)',
          ).firstMatch(result.stdout as String)![1];

          expect(
            (again.stdout, again.exitCode),
            ('already in (chat $chat)\n', 0),
            reason: '${again.stderr}',
          );
        });

        test('then hc ran nothing more.', () {
          expect(runs, 0);
        });
      });
    });

    test(
      'when the script brings in a session the folder doesn\'t have, '
      'then it prints the refusal and exits 1.',
      () async {
        const missing = '0b0e5d9c-9999-4a1a-8a1a-000000000003';
        final result = await bringIn([folder, missing]);

        expect(
          (result.stderr, result.exitCode),
          ('refused (notFound): no session $missing in $folder\n', 1),
        );
      },
    );
  });

  test(
    'Given the server, '
    'when the script is given no folder, '
    'then it prints its usage and exits 2.',
    () async {
      final result = await bringIn(['--list']);

      expect(
        (
          (result.stderr as String).startsWith('Usage:\n'),
          result.exitCode,
        ),
        (true, 2),
      );
    },
  );
}
