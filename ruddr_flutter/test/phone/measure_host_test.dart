import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/sheets_flow.dart' show ActionFailure, WebTold;
import '../support/programs.dart';

// The phone measure's own checks (A178, A184; measure_sheets.dart): a
// page's moves count from where it stood as an action began, a reset must
// leave it at its top, and the host's script reads the device only for a
// measuring app, stopping unanswered on a read that fails.

/// What page [from] tells of its moves over the 200 ms that began at
/// [since], as `LongSheets.tells` has it tell them.
Uri movesOf(
  String from, {
  required int since,
  required double low,
  required double high,
  required double at,
}) => Uri.parse(
  'http://127.0.0.1/told?from=$from&low=$low&high=$high&at=$at&since=$since',
);

/// Now, in ms since the epoch, as a page tells its moves' start.
int now() => DateTime.now().millisecondsSinceEpoch;

/// What the host's script did, run with [package] on a device whose
/// measuring app logs [lines], each read of the device answering `read`
/// but one whose words match [fails], which fails: how it exited, what it
/// asked the device, and the words it gave the app.
Future<({int exit, List<String> device, List<String> words})> runHost(
  Directory folder, {
  required String package,
  required List<String> lines,
  String? fails,
}) async {
  final adb = File('${folder.path}/adb');
  final curl = File('${folder.path}/curl');
  final device = File('${folder.path}/device');
  final words = File('${folder.path}/words');
  await device.create();
  await words.create();
  await adb.writeAsString('''#!/usr/bin/env bash
shift 2
printf '%s\\n' "\$*" >> "${device.path}"
case "\$*" in
  *logcat*) printf '%s\\n' ${lines.map((line) => "'$line'").join(' ')} ;;
  'forward tcp:0 '*) printf '%s\\n' 43002 ;;
  ${fails ?? '__none__'}) echo 'failed' >&2; exit 1 ;;
  *) echo read ;;
esac
''');
  await curl.writeAsString('''#!/usr/bin/env bash
printf '%s\\n' "\${!#}" >> "${words.path}"
''');
  await Process.run('chmod', ['u+x', adb.path, curl.path]);
  final result = await runProgram(
    'bash',
    [
      'integration_test/measure_android.sh',
      'phone',
      package,
      '${folder.path}/out',
    ],
    environment: {'ADB': adb.path, 'CURL': curl.path},
  );
  return (
    exit: result.exitCode,
    device: await device.readAsLines(),
    words: await words.readAsLines(),
  );
}

/// The host's [words] to the app, by what each says it read, in order.
String wordsOf(List<String> words) =>
    words.map((word) => Uri.parse(word).query).join(', ');

/// A folder of its own, gone after the test.
Future<Directory> scratch() async {
  final folder = await Directory.systemTemp.createTemp('measure-host-');
  addTearDown(() => folder.delete(recursive: true));
  return folder;
}

/// The measuring app's lines for its one step, page: drag.
const oneStep = [
  'A184-HOST port 43001',
  'A184-HOST begin 1 page: drag',
  'A184-HOST end 1 page: drag',
  'A184-HOST done',
];

void main() {
  group(
    'Given the page told it stands 600 px down, after its moves a second before,',
    () {
      late WebTold told;

      setUp(() {
        told = WebTold()
          ..heard(
            movesOf('page', since: now() - 1000, low: 0, high: 600, at: 600),
          );
      });

      test('when an action moves its content one pixel down, '
          'then the action fails, its content moved under 100 px.', () async {
        final moving = told.moves('page', () async {
          told.heard(
            movesOf('page', since: now(), low: 600, high: 601, at: 601),
          );
        });

        await expectLater(moving, throwsStateError);
      });

      test('when the run checks it stands at its top, '
          'then the check fails.', () {
        expect(() => told.atTop('page'), throwsStateError);
      });
    },
  );

  test('Given the page at its top, as it loaded, '
      'when an action drags its content 420 px down and back, '
      'then the action passes.', () async {
    final told = WebTold();

    final moving = told.moves('page', () async {
      told.heard(movesOf('page', since: now(), low: 0, high: 420, at: 0));
    });

    await expectLater(moving, completes);
  });

  test(
    'Given an action that fails, its sheet gone, '
    'when a later pass of its step runs it kept, '
    "then the pass ends, and the action's failure is thrown after it, to fail the run (A420).",
    () async {
      final failure = ActionFailure();
      var ended = false;
      Future<void> pass(Future<void> Function() action) async {
        await action();
        ended = true;
      }

      await pass(
        failure.keeping(
          () async => throw StateError('the sheet holds no PageThreadList'),
        ),
      );

      expect(ended, isTrue);
      expect(
        failure.rethrowIt,
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'the sheet holds no PageThreadList',
          ),
        ),
      );
    },
  );

  group("Given a measuring app's one step, page: drag,", () {
    late Directory folder;

    setUp(() async => folder = await scratch());

    test(
      'when the host reads it on a device that answers each read, '
      'then the host gives its word for its begin and its end, and exits 0.',
      () async {
        final run = await runHost(
          folder,
          package: 'sh.ruddr.app.measure',
          lines: oneStep,
        );

        expect((run.exit, wordsOf(run.words)), (0, 'read=1-begin, read=1-end'));
      },
    );

    test(
      "when the host reads it on a device whose gfxinfo can't read its frame stats, "
      'then the host gives no word for its end, and exits 1.',
      () async {
        final run = await runHost(
          folder,
          package: 'sh.ruddr.app.measure',
          lines: oneStep,
          fails: '*framestats',
        );

        expect((run.exit, wordsOf(run.words)), (1, 'read=1-begin'));
      },
    );

    test(
      'when the host reads it on a device that answers each read, and the app then says its run failed, '
      'then the host gives its word for its begin and its end, and exits 1.',
      () async {
        final run = await runHost(
          folder,
          package: 'sh.ruddr.app.measure',
          lines: [...oneStep.take(3), 'A184-HOST failed', 'A184-HOST done'],
        );

        expect((run.exit, wordsOf(run.words)), (1, 'read=1-begin, read=1-end'));
      },
    );

    test("when the host is given the app's own id, not the measuring app's, "
        'then the host asks the device nothing, and exits 2.', () async {
      final run = await runHost(
        folder,
        package: 'sh.ruddr.app',
        lines: oneStep,
      );

      expect((run.exit, run.device.length), (2, 0));
    });
  });
}
