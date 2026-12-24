import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'programs.dart';

// The programs the app's tests run (programs.dart): what each gives, and
// that one goes with its test, by stopTree, which stops what a program
// started too, as Gradle's own processes run under Flutter's (A377), on
// Linux and macOS alike.

void main() {
  group('Given a program that started one of its own and waits for it,', () {
    late Process program;
    late int child;

    setUp(() async {
      program = await Process.start('bash', [
        '-c',
        r'sleep 300 & echo $!; wait',
      ]);
      addTearDown(() => program.kill(ProcessSignal.sigkill));
      child = int.parse(
        await program.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first
            .timeout(const Duration(seconds: 10)),
      );
      addTearDown(() => Process.killPid(child, ProcessSignal.sigkill));
    });

    test('when stopTree stops it, then neither it nor its own runs.', () async {
      await stopTree(program.pid);

      expect([isRunning(program.pid), isRunning(child)], [false, false]);
    });
  });

  test(
    'Given a test that runs a program, which starts one of its own and never ends, '
    'when the test ends, '
    'then neither runs by the time the folder it made before goes (L579).',
    () async {
      final folder = await Directory.systemTemp.createTemp('programs.');
      final said = '${folder.path}/pids';
      await Process.run('mkfifo', [said]);
      var pids = <int>[];
      // Its last teardown to run, as the first given: where a test's folder
      // goes.
      addTearDown(() async {
        final running = [for (final pid in pids) isRunning(pid)];
        await folder.delete(recursive: true);
        expect(running, [false, false]);
      });

      unawaited(
        runProgram('sh', [
          '-c',
          r'sleep 300 & printf "%s\n%s\n" $$ $! > "$1"; wait',
          'sh',
          said,
        ]),
      );
      // Its reading waits for the program to write them.
      pids = [for (final pid in await File(said).readAsLines()) int.parse(pid)];
    },
  );

  test('Given a program that reads its input to its end, then says "read", '
      'when a test runs it, '
      'then it reads nothing and ends, with nobody to answer it.', () async {
    final ran = await runProgram('sh', ['-c', 'cat; echo read']);

    expect(ran.stdout, 'read\n');
  });

  test('Given a program that says "built" and "no key" apart, and ends with 3, '
      'when a test runs it, '
      'then it gives both and its end, as Process.run does.', () async {
    final ran = await runProgram('sh', [
      '-c',
      'echo built; echo "no key" >&2; exit 3',
    ]);

    expect((ran.stdout, ran.stderr, ran.exitCode), ('built\n', 'no key\n', 3));
  });
}
