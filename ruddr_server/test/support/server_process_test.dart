import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'executables.dart' show writeExecutable;
import 'scratch_files.dart' show newScratch;
import 'server_process.dart';

void main() {
  group(
    'Given a test whose PATH holds a codex, and whose HOME\'s profile, ZDOTDIR\'s .zshenv and XDG_CONFIG_HOME\'s fish config each put another on PATH,',
    () {
      late Map<String, String> testVariables;

      setUp(() async {
        final scratch = await newScratch('host-codex');
        for (final folder in [
          'path',
          'home/.local/bin',
          'zdot/bin',
          'config/bin',
        ]) {
          writeExecutable('$scratch/$folder/codex', '#!/bin/sh\n');
        }
        await File(
          '$scratch/home/.profile',
        ).writeAsString('PATH="\$HOME/.local/bin:\$PATH"\n');
        await File(
          '$scratch/zdot/.zshenv',
        ).writeAsString('PATH="$scratch/zdot/bin:\$PATH"\n');
        await File('$scratch/config/fish/config.fish')
            .create(recursive: true)
            .then(
              (file) => file.writeAsString(
                'set -gx PATH $scratch/config/bin \$PATH\n',
              ),
            );
        testVariables = {
          'PATH': '$scratch/path:/usr/bin:/bin',
          'HOME': '$scratch/home',
          'ZDOTDIR': '$scratch/zdot',
          'XDG_CONFIG_HOME': '$scratch/config',
        };
      });

      test(
        'when bash, as a server\'s login shell in the environment the test starts it with, looks for codex, '
        'then it finds none.',
        () async {
          final found = await _codexFound(
            LoginShell.of('/bin/bash'),
            carrying: testVariables,
          );

          expect(found, '');
        },
      );

      test(
        'when zsh, as a server\'s login shell in the environment the test starts it with, looks for codex, '
        'then it finds none.',
        () async {
          final found = await _codexFound(
            LoginShell.of('/usr/bin/zsh'),
            carrying: testVariables,
          );

          expect(found, '');
        },
        skip: File('/usr/bin/zsh').existsSync() ? false : 'no zsh here',
      );

      test(
        'when fish, as a server\'s login shell in the environment the test starts it with, looks for codex, '
        'then it finds none.',
        () async {
          final found = await _codexFound(
            LoginShell.of('/usr/bin/fish'),
            carrying: testVariables,
          );

          expect(found, '');
        },
        skip: File('/usr/bin/fish').existsSync() ? false : 'no fish here',
      );
    },
    testOn: 'linux',
  );

  group('Given another process already listening on a loopback port,', () {
    late ServerSocket other;
    late _Child child;

    setUp(() async {
      other = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(other.close);
      child = await _Child.start();
      addTearDown(child.stop);
    });

    group('when the child binds its two sockets in separate steps,', () {
      late List<int> expected;
      late List<int> discovered;
      late List<String> addresses;

      setUp(() async {
        final finding = untilListening(
          child.process,
          output: () => '',
          count: 2,
        );
        final first = await child.bind();
        // A completed scan with the first socket present, before the next
        // bind. The waiter must keep looking until both ports are present.
        await listenersOf(child.process.pid);
        final second = await child.bind();
        expected = [first, second]..sort();
        discovered = await finding;
        addresses = [
          for (final listener in await listenersOf(child.process.pid))
            listener.address.address,
        ];
      });

      test('then the ports belong to the child, not the other process.', () {
        expect(discovered, expected);
        expect(discovered, isNot(contains(other.port)));
      });

      test('then the listener addresses are decoded as loopback.', () {
        expect(addresses, ['127.0.0.1', '127.0.0.1']);
      });
    });

    test(
      'when the child exits without binding a socket, '
      'then waiting reports its exit instead of accepting the other listener.',
      () async {
        await child.process.stdin.close();
        await child.process.exitCode;
        Object? failure;
        try {
          await untilListening(
            child.process,
            output: () => 'fixture exited',
          );
        } catch (error) {
          failure = error;
        }

        expect(failure, isA<StateError>());
        expect(
          failure.toString(),
          'Bad state: The server exited while starting:\nfixture exited',
        );
      },
    );
  });
}

class _Child {
  _Child(this.process, this.lines, this.errors);

  final Process process;
  final StreamIterator<String> lines;
  final Future<String> errors;

  static Future<_Child> start() async {
    final process = await Process.start('/usr/bin/python3', [
      '-u',
      '-c',
      r'''
import socket
import sys

sockets = []
for line in sys.stdin:
    listener = socket.socket()
    listener.bind(('127.0.0.1', 0))
    listener.listen()
    sockets.append(listener)
    print(listener.getsockname()[1], flush=True)
''',
    ]);
    return _Child(
      process,
      StreamIterator(
        process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      ),
      process.stderr.transform(utf8.decoder).join(),
    );
  }

  Future<int> bind() async {
    process.stdin.writeln('bind');
    await process.stdin.flush();
    if (!await lines.moveNext().timeout(hangAfter)) {
      throw StateError('The socket fixture exited: ${await errors}');
    }
    return int.parse(lines.current);
  }

  Future<void> stop() async {
    process.kill(ProcessSignal.sigkill);
    await process.exitCode;
    await lines.cancel();
    await errors;
  }
}

/// What [shell], run as the server runs a program through it
/// (LoginShell.exec), finds as `codex` on its PATH, in the environment a
/// test starts a server with in a scratch folder of its own
/// ([serverEnvironment]), carrying [carrying]: its full path, or nothing.
/// It goes to a file: a fresh HOME's interactive shell prints the system's
/// own lines, as bash.bashrc's.
Future<String> _codexFound(
  LoginShell shell, {
  required Map<String, String> carrying,
}) async {
  final server = await newScratch('server');
  final found = '$server/found';
  final command = shell.exec;
  await Process.run(
    command.first,
    [
      ...command.skip(1),
      '/bin/sh',
      '-c',
      'command -v codex > "\$1"',
      'sh',
      found,
    ],
    environment: serverEnvironment(server, carrying: carrying),
    includeParentEnvironment: false,
  );
  return File(found).readAsString();
}
