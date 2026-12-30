import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../support/kernel_programs.dart';

/// A live run's lost connection (S183; tool/live/stops.dart): whatever
/// fails once its proxy listens, the proxy closes, so the run ends.
void main() {
  group('Given an hc that never starts a core,', () {
    late Directory scratch;
    late String program;
    late String hc;

    setUpAll(() async {
      hc = '/bin/false';
      scratch = await Directory.systemTemp.createTemp('stops.');
      final tool = '${Directory.current.path}/tool/live';
      final script = '${scratch.path}/record.dart';
      await File(script).writeAsString('''
import '$tool/agents.dart';
import '$tool/stops.dart';

Future<void> main() async {
  try {
    await recordConnection(
      LiveAgent.claude,
      '${scratch.path}/out',
      '${Directory.current.path}/hooks',
      // No launch is reached: the core never starts.
      cli: '/bin/true',
      note: (_) {},
    );
    print('recorded');
  } catch (error) {
    print('failed: \$error');
  }
}
''');
      program = await kernelProgram(
        script,
        packages: '.dart_tool/package_config.json',
        folder: scratch.path,
      );
    });

    tearDownAll(() => scratch.delete(recursive: true));

    group('when a lost connection is recorded,', () {
      late String said;
      late int ended;

      setUpAll(() async {
        final process = await Process.start(
          Platform.resolvedExecutable,
          [program],
          environment: {'HC_BIN': hc},
        );
        // A listener left open keeps it running: it ends here then.
        addTearDown(() => process.kill(ProcessSignal.sigkill));
        final out = process.stdout.transform(const SystemEncoding().decoder);
        final text = StringBuffer();
        final read = out.forEach(text.write);
        unawaited(process.stderr.drain<void>());
        ended = await untilDone(process.exitCode, 'its process to end');
        await untilDone(read, 'its output to end');
        said = '$text';
      });

      test('then it says it failed: its core didn\'t start.', () {
        expect(
          said,
          contains('failed: Bad state: the scratch core did not start'),
        );
      });

      test('then its process ends.', () {
        expect(ended, 0);
      });
    });
  });
}
