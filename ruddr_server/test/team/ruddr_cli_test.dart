@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// `ruddr_client/bin/ruddr.dart`, the agents' CLI (SPEC §20), against the
/// server on the port it bound, with a fake hc core: each call carries the
/// agent's RUDDR_TOKEN, prints one line, and exits 0, or 1 when refused.
/// `decision show` prints a version back, and `decision list` a line per
/// decision.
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

  /// Runs the CLI with [args] and [token], piping in [input], in
  /// [workingDirectory] if given.
  Future<ProcessResult> ruddr(
    List<String> args, {
    String? token,
    String input = '',
    String? workingDirectory,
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
      workingDirectory: workingDirectory,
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

  /// Has the server launch Claude in a scratch folder of its own, so in a
  /// project of its own, and returns the token its agent got.
  Future<String> launchedToken() async {
    final folder = await Directory.systemTemp.createTemp('work.');
    addTearDown(() => folder.delete(recursive: true));
    final http = HttpClient();
    addTearDown(() => http.close(force: true));
    final request = await http.post('127.0.0.1', server.port, '/agents/launch');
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
    return ((core.calls.lastWhere((call) => call.$1 == 'terminal.run').$2['env']
            as Map)['RUDDR_TOKEN'])
        as String;
  }

  group('Given a chat the server launched, and the token its agent got,', () {
    late String token;

    setUpAll(() async {
      token = await launchedToken();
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

  group('Given a chat the server launched, and the token its agent got,', () {
    late String token;

    setUpAll(() async {
      token = await launchedToken();
    });

    group(
      'when its agent opens "Where does the live app\'s window go?" in topic shell, waiting, its Markdown piped in,',
      () {
        late ProcessResult opened;

        setUpAll(() async {
          opened = await ruddr(
            ['decision', 'open', '--topic', 'shell', '--waits'],
            token: token,
            input: '$window\n',
          );
        });

        test('then it prints "shell/p1 · waiting · v1".', () {
          expect(
            opened.stdout,
            'shell/p1 · waiting · v1\n',
            reason: '${opened.stderr}',
          );
        });

        test('then it exits 0.', () {
          expect(opened.exitCode, 0);
        });
      },
    );
  });

  group(
    'Given a chat the server launched, with shell/p1 "Where does the live app\'s window go?" open, waiting,',
    () {
      late String token;

      setUpAll(() async {
        token = await launchedToken();
        final opened = await ruddr(
          ['decision', 'open', '--topic', 'shell', '--waits'],
          token: token,
          input: '$window\n',
        );
        if (opened.exitCode != 0) throw StateError('${opened.stdout}');
      });

      test(
        'when its agent shows shell/p1 at version 1, '
        'then it prints its id, state and version, then the Markdown as sent, and exits 0.',
        () async {
          final shown = await ruddr([
            'decision',
            'show',
            'shell/p1',
            '--version',
            '1',
          ], token: token);

          expect(
            (shown.stdout, shown.exitCode),
            ('shell/p1 · waiting · v1\n$window\n', 0),
          );
        },
      );

      test(
        'when its agent lists the open decisions, '
        'then it prints shell/p1\'s line, and exits 0.',
        () async {
          final listed = await ruddr([
            'decision',
            'list',
            '--open',
          ], token: token);

          expect(
            (listed.stdout, listed.exitCode),
            (
              "shell/p1 · waiting · Where does the live app's window go?\n",
              0,
            ),
          );
        },
      );

      test(
        'when its agent finds "pop out", '
        'then it prints shell/p1, and exits 0.',
        () async {
          final found = await ruddr([
            'decision',
            'find',
            'pop',
            'out',
          ], token: token);

          expect((found.stdout, found.exitCode), ('shell/p1\n', 0));
        },
      );

      test(
        'when its agent shows shell/p1 at version 2, '
        'then it prints that it is not found, and exits 1.',
        () async {
          final shown = await ruddr([
            'decision',
            'show',
            'shell/p1',
            '--version',
            '2',
          ], token: token);

          expect(
            (shown.stdout, shown.exitCode),
            (
              'refused: shell/p1 has no v2\n',
              1,
            ),
          );
        },
      );
    },
  );

  group('Given a chat the server launched, and the token its agent got,', () {
    late String token;

    setUpAll(() async {
      token = await launchedToken();
    });

    test(
      'when its agent opens one in topic "Shell", '
      'then it prints the refusal, and exits 1.',
      () async {
        final opened = await ruddr(
          ['decision', 'open', '--topic', 'Shell', '--waits'],
          token: token,
          input: '$window\n',
        );

        expect(
          (opened.stdout, opened.exitCode),
          (
            'refused: topic "Shell": a topic is lowercase letters, digits and '
                '-\n',
            1,
          ),
        );
      },
    );

    test(
      'when its agent opens one with both --several and --check, '
      'then it prints its usage, and exits 2.',
      () async {
        final opened = await ruddr(
          [
            'decision',
            'open',
            '--topic',
            'shell',
            '--several',
            '--check',
          ],
          token: token,
          input: '$window\n',
        );

        expect(
          (opened.exitCode, (opened.stderr as String).startsWith('Usage:')),
          (2, true),
        );
      },
    );
  });

  group(
    'Given a chat the server launched, with shell/p1 "Where does the live app\'s window go?" open, waiting,',
    () {
      late String token;

      setUp(() async {
        token = await launchedToken();
        final opened = await ruddr(
          ['decision', 'open', '--topic', 'shell', '--waits'],
          token: token,
          input: '$window\n',
        );
        if (opened.exitCode != 0) throw StateError('${opened.stdout}');
      });

      test(
        'when its agent patches block A, its Markdown piped in, '
        'then it prints "shell/p1 · v2 · block A", and exits 0.',
        () async {
          final patched = await ruddr(
            ['decision', 'patch', 'shell/p1', 'A'],
            token: token,
            input: '## A. Docked, with Expand {rec}\n',
          );

          expect(
            (patched.stdout, patched.exitCode),
            (
              'shell/p1 · v2 · block A\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent captures out/a.desktop.2560.light.png, a path from its folder, '
        'then it prints "1 capture: a × desktop × 2560 × light", and exits 0.',
        () async {
          final folder = await Directory.systemTemp.createTemp('work.');
          addTearDown(() => folder.delete(recursive: true));
          await Directory('${folder.path}/out').create();
          await File(
            '${folder.path}/out/a.desktop.2560.light.png',
          ).writeAsBytes(
            [137, 80, 78, 71, 13, 10, 26, 10],
          );

          final captured = await ruddr(
            ['decision', 'capture', 'shell/p1', 'out/a.desktop.2560.light.png'],
            token: token,
            workingDirectory: folder.path,
          );

          expect(
            (captured.stdout, captured.exitCode),
            (
              '1 capture: a × desktop × 2560 × light\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent settles it on A, '
        'then it prints "shell/p1 · settled on A · 0 captures kept, 0 deleted", and exits 0.',
        () async {
          final settled = await ruddr([
            'decision',
            'settle',
            'shell/p1',
            'A',
          ], token: token);

          expect(
            (settled.stdout, settled.exitCode),
            (
              'shell/p1 · settled on A · 0 captures kept, 0 deleted\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent waits for it, '
        'then it prints "shell/p1 · waiting · in Needs you", and exits 0.',
        () async {
          final waited = await ruddr([
            'decision',
            'wait',
            'shell/p1',
          ], token: token);

          expect(
            (waited.stdout, waited.exitCode),
            (
              'shell/p1 · waiting · in Needs you\n',
              0,
            ),
          );
        },
      );

      test(
        'when its agent links "main", '
        'then it prints the refusal, and exits 1.',
        () async {
          final linked = await ruddr([
            'decision',
            'link',
            'shell/p1',
            'main',
          ], token: token);

          expect(
            (linked.stdout, linked.exitCode),
            (
              'refused: "main" is no commit: one is 7 to 40 hex digits\n',
              1,
            ),
          );
        },
      );

      test(
        'when its agent captures nothing, '
        'then it prints its usage, and exits 2.',
        () async {
          final captured = await ruddr([
            'decision',
            'capture',
            'shell/p1',
          ], token: token);

          expect(
            (
              captured.exitCode,
              (captured.stderr as String).startsWith('Usage:'),
            ),
            (2, true),
          );
        },
      );
    },
  );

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
