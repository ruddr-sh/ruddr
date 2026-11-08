import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'server_process.dart';

void main() {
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
          within: const Duration(seconds: 5),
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
            within: const Duration(seconds: 5),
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
    if (!await lines.moveNext().timeout(const Duration(seconds: 5))) {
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
