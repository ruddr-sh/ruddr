@Tags(['here'])
@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';

/// A test file that binds Anywhere's endpoints ends its process (S479):
/// iroh_quic's binding keeps a Dart program alive after its endpoints
/// close, its callbacks' port open (flutter_rust_bridge's handler port,
/// which only its `RustLib.dispose` closes), so a test runner that waited
/// for its isolates to end by themselves would hold every land to its
/// timeout. The runner ends them itself.
void main() {
  group(
    'Given the endpoint\'s holding test, which binds the server\'s endpoint and a phone\'s, '
    'when it runs in a process of its own, and its tests pass,',
    () {
      late int exitCode;

      setUpAll(() async {
        final run = await Process.start(Platform.resolvedExecutable, [
          'test',
          '-r',
          'expanded',
          'test/pairing/anywhere_holding_test.dart',
          '--plain-name',
          'then the endpoint binds again',
        ]);
        // One that stalls is stopped with the test, so it never outlives it.
        addTearDown(() async {
          run.kill(ProcessSignal.sigkill);
          await untilDone(run.exitCode, 'the test\'s process to be gone');
        });
        final said = StringBuffer();
        run.stdout.transform(utf8.decoder).listen(said.write);
        run.stderr.transform(utf8.decoder).listen(said.write);
        await until(
          () => '$said'.contains('All tests passed!'),
          what: 'its tests to pass',
        );
        exitCode = await untilDone(
          run.exitCode,
          'its process to end within seconds of its tests',
          within: const Duration(seconds: 10),
        );
      });

      test('then its process ends within seconds of them.', () {
        expect(exitCode, 0);
      });
    },
  );
}
