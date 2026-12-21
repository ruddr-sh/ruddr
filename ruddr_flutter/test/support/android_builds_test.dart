import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'android_builds.dart';

// android_builds.dart's stopTree, which stops an Android build its test's
// timeout cut off, as Gradle's own processes run under Flutter's (A377),
// on Linux and macOS alike.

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
}
