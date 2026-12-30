// Its program's build takes minutes on a busy PC.
@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:ruddr_server/src/ends_in_time.dart';
import 'package:test/test.dart';

import 'hc/support/waits.dart';
import 'support/scratch_files.dart';
import 'support/server_process.dart' show compiledServer;

/// A process whose loop is held ends all the same (S983), as the server does
/// where one long piece of work holds it. Each runs a small program of its own
/// (test/fixtures/ends_in_time.dart).
void main() {
  late String program;

  setUpAll(() async {
    program = await compiledServer(target: 'test/fixtures/ends_in_time.dart');
  });

  /// Starts that program, which asks to end with [code] [within] so many
  /// seconds, done once its loop is held; killed after the test where it still
  /// runs (mechanics only).
  Future<Process> held({required int code, required int within}) async {
    final folder = await newScratch('ends-in-time');
    final process = await Process.start(program, [
      '$code',
      '$within',
    ], workingDirectory: folder);
    addTearDown(() => process.kill(ProcessSignal.sigkill));
    await until(File('$folder/held').existsSync, what: 'its loop held');
    return process;
  }

  test(
    'Given a process that asked to end by itself with 75 within a second, '
    'when one piece of work holds its loop, '
    'then it ends with 75.',
    () async {
      final process = await held(code: 75, within: 1);

      final ended = await untilDone(process.exitCode, 'its end');

      expect(ended, 75);
    },
  );

  test(
    'Given a process that asked to end by itself with 75 within an hour, its loop held, '
    'when its service asks it to end, '
    'then it ends in the time its service gives, with 0.',
    () async {
      final process = await held(code: 75, within: 3600);

      process.kill(ProcessSignal.sigterm);
      final ended = await process.exitCode
          .then<int?>((code) => code)
          .timeout(
            EndsInTime.endsWithin + const Duration(seconds: 5),
            onTimeout: () => null,
          );

      expect(ended, 0);
    },
  );
}
