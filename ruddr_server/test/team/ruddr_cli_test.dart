@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;

/// `ruddr_client/bin/ruddr.dart`, the agents' CLI (SPEC §20), against the
/// server on the port it bound, with a fake hc core: each call carries the
/// agent's RUDDR_TOKEN, prints one line, and exits 0, or 1 when refused.
void main() {
  final client = '${Directory.current.parent.path}/ruddr_client';
  late FakeHcCore core;
  late StartedServer server;

  setUpAll(() async {
    core = await FakeHcCore.start();
    addTearDown(core.stop);
    FakeTerminals(core);
    server = await StartedServer.start(
      environment: {'HC_SOCKET': core.socketPath},
    );
    addTearDown(server.stop);
    await until(() => core.connections > 0);
  });

  /// Runs the CLI with [args] and [token], piping in [input].
  Future<ProcessResult> ruddr(
    List<String> args, {
    String? token,
    String input = '',
  }) async {
    final process = await Process.start(
      Platform.resolvedExecutable,
      [
        '--packages=$client/.dart_tool/package_config.json',
        '$client/bin/ruddr.dart',
        ...args,
      ],
      environment: {
        'RUDDR_SERVER': 'http://127.0.0.1:${server.port}/',
        'RUDDR_TOKEN': ?token,
      },
      includeParentEnvironment: false,
    );
    process.stdin.write(input);
    await process.stdin.close();
    final out = process.stdout.transform(utf8.decoder).join();
    final err = process.stderr.transform(utf8.decoder).join();
    return ProcessResult(
      process.pid,
      await process.exitCode,
      await out,
      await err,
    );
  }

  group('Given a chat the server launched, and the token its agent got,', () {
    late String token;

    setUpAll(() async {
      final folder = await Directory.systemTemp.createTemp('work.');
      addTearDown(() => folder.delete(recursive: true));
      final http = HttpClient();
      addTearDown(() => http.close(force: true));
      final request = await http.post(
        '127.0.0.1',
        server.port,
        '/agents/launch',
      );
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({
          'request': {'kind': 'claude', 'cwd': folder.path},
        }),
      );
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw StateError('The launch answered ${response.statusCode}: $body');
      }
      token =
          ((core.calls.lastWhere((call) => call.$1 == 'terminal.run').$2['env']
                  as Map)['RUDDR_TOKEN'])
              as String;
    });

    group('when its agent lists its team,', () {
      late ProcessResult listed;

      setUpAll(() async {
        listed = await ruddr(['agent', 'ls'], token: token);
      });

      test('then it prints that it has no members.', () {
        expect(listed.stdout, 'no members\n', reason: '${listed.stderr}');
      });

      test('then it exits 0.', () {
        expect(listed.exitCode, 0);
      });
    });

    group('when its agent sends "Hi" to a name none in its team has,', () {
      late ProcessResult sent;

      setUpAll(() async {
        sent = await ruddr(
          ['agent', 'send', 'designer'],
          token: token,
          input: 'Hi\n',
        );
      });

      test('then it prints the refusal.', () {
        expect(
          sent.stdout,
          'refused: no designer in your team\n',
          reason: '${sent.stderr}',
        );
      });

      test('then it exits 1.', () {
        expect(sent.exitCode, 1);
      });
    });

    test(
      'when a call carries a token no launch gave, '
      'then it is refused, and exits 1.',
      () async {
        final result = await ruddr(['agent', 'ls'], token: 'made-up');

        expect(
          (result.stdout, result.exitCode),
          (
            'refused: this call carries no token of a live chat: only an '
                'agent the app started can call\n',
            1,
          ),
        );
      },
    );
  });

  test(
    'Given no RUDDR_TOKEN, '
    'when the CLI is called, '
    'then it refuses without asking the server, and exits 1.',
    () async {
      final calls = core.calls.length;
      final result = await ruddr(['agent', 'ls']);

      expect(
        (result.stdout, result.exitCode, core.calls.length),
        (
          'refused: no RUDDR_TOKEN: only an agent the app started can '
              'call\n',
          1,
          calls,
        ),
      );
    },
  );

  test(
    'Given a command line the CLI has no verb for, '
    'when it is called, '
    'then it prints its usage and exits 2.',
    () async {
      final result = await ruddr(['agent', 'pause', 'x'], token: 'any');

      expect(
        (result.exitCode, (result.stderr as String).startsWith('Usage:')),
        (2, true),
      );
    },
  );
}
