import 'dart:io';

import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import '../support/server_process.dart' show compiledServer;
import '../transcripts/support/fixtures.dart';

/// A land's runner holds its lock until its command's exit is written, so
/// the server waiting on that lock reads the exit, however much the
/// command writes on its way (L471): a runner that let its lock go while
/// its command ran had its check called lost in a restart that never came.
/// The runner is the compiled one, as the server runs its own.
void main() {
  test(
    'Given a land whose command writes 200000 lines, then exits 7, '
    'when its runner runs it and the land waits for its outcome, '
    'then the outcome is the command\'s exit, 7, after its last line.',
    () async {
      final folder = (await scratchFolder()).path;
      final landing = Landing(
        runner: [await compiledServer(target: 'bin/land_run.dart')],
        serverEnvironment: {...Platform.environment, 'HOME': folder},
      );

      final ran = await landing.run(folder, 'seq 1 200000; exit 7', []);

      expect((ran.exit, ran.tail.split('\n').last), (7, '200000'));
    },
  );
}
