import 'dart:io';

import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:ruddr_server/src/shell_word.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../support/executables.dart';
import '../support/kernel_programs.dart';
import '../team/support/team_support.dart' show gitRepository;

/// tool/ci/nightly.sh, the nightly's tests (S473; lands-speed/p5 C), as a
/// nightly's check runs them, each failing file again by itself: its files
/// line lists every test file of ruddr_server/test before they start, and
/// the night passes only when each of them passed whole in a json report
/// of the server's dart test or of units.sh, never by an exit (the ruling
/// on S473's round 3). A units runner that stops before its tests, however
/// it stops, leaves its files unrun, and the night fails though a server
/// file that flaked passes alone: server-reviewer's three repros.
void main() {
  setUpAll(() async {
    final folder = await Directory.systemTemp.createTemp('atlas-listing.');
    addTearDown(() => folder.delete(recursive: true));
    // The files line's tool, compiled once, as the tests that run the CLI
    // compile it (S486).
    _listing = await kernelProgram(
      'tool/test_batches.dart',
      packages: '.dart_tool/package_config.json',
      folder: folder.path,
    );
  });

  test(
    'Given a checkout whose ruddr_server holds test/notes/a_test.dart, test/b_test.dart at the top and test/units/c_test.dart, '
    'when nightly.sh lists its files, '
    'then it prints each of the three from ruddr_server, sorted (S473).',
    () async {
      final (:checkout, :bin) = await _checkout(
        files: [
          'test/notes/a_test.dart',
          'test/b_test.dart',
          'test/units/c_test.dart',
        ],
        dart: _dart(''),
      );

      final listed = await _listed(checkout, bin);

      expect(listed.stdout, '''
test/b_test.dart
test/notes/a_test.dart
test/units/c_test.dart
''');
    },
  );

  test(
    "Given a checkout whose ruddr_server holds test/notes/a_test.dart, test/units/c_test.dart and test/machine/mac_test.dart, which has the library annotation @TestOn('mac-os'), "
    'when nightly.sh lists its files on Linux, '
    'then it prints test/notes/a_test.dart and test/units/c_test.dart alone, as test/machine/mac_test.dart runs no test here (L449).',
    () async {
      final (:checkout, :bin) = await _checkout(
        files: ['test/notes/a_test.dart', 'test/units/c_test.dart'],
        texts: {
          'test/machine/mac_test.dart': """
@TestOn('mac-os')
library;

import 'package:test/test.dart';

void main() {
  test('a Mac', () {});
}
""",
        },
        dart: _dart(''),
      );

      final listed = await _listed(checkout, bin);

      expect(listed.stdout, '''
test/notes/a_test.dart
test/units/c_test.dart
''');
    },
    testOn: 'linux',
  );

  group(
    'Given a checkout whose server test test/notes/a_test.dart fails in its batch, then fails again alone, and whose units.sh runs no file, passing,',
    () {
      late ({String checkout, String bin}) checkout;

      setUpAll(() async {
        checkout = await _checkout(
          files: ['test/notes/a_test.dart'],
          dart: _dart('''
      *.dart_tool/test_batches/*)
        echo '+0 -1: .dart_tool/test_batches/batch_000_test.dart: test/notes/a_test.dart a note [E]'
        exit 1 ;;
      *test/notes/a_test.dart*)
        echo '+0 -1: test/notes/a_test.dart: a note [E]'
        exit 1 ;;
'''),
          units: '#!/bin/bash\nexit 0\n',
        );
      });

      test(
        "when its nightly's check runs, "
        "then test/notes/a_test.dart is said failing, so the night didn't pass whole (L449).",
        () async {
          final steps = await _night(checkout);

          expect(
            [steps.notWhole, steps.passedWhole],
            [
              [(file: 'test/notes/a_test.dart', failing: true)],
              false,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a checkout whose server test test/notes/a_test.dart flakes in its batch, failing, then passing alone, '
    'and whose units.sh fails in its setup with exit 70 before any units test runs,',
    () {
      late ({String checkout, String bin}) checkout;

      setUpAll(() async {
        checkout = await _checkout(
          files: ['test/notes/a_test.dart', 'test/units/c_test.dart'],
          dart: _dart('''
      *.dart_tool/test_batches/*)
        echo '+0 -1: .dart_tool/test_batches/batch_000_test.dart: test/notes/a_test.dart a note [E]'
        exit 1 ;;
      *test/notes/a_test.dart*)
        passed "\$@"
        exit 0 ;;
'''),
          units: '#!/bin/bash\necho units setup failed before tests\nexit 70\n',
        );
      });

      group('when its nightly\'s check runs,', () {
        late LandStepsRan steps;

        setUpAll(() async {
          steps = await _night(checkout);
        });

        test(
          'then test/notes/a_test.dart passed alone, a flake (S473).',
          () {
            expect(
              [
                for (final rerun in steps.reruns) [rerun.files, rerun.passed],
              ],
              [
                [
                  ['test/notes/a_test.dart'],
                  true,
                ],
              ],
            );
          },
        );

        test(
          'then test/units/c_test.dart is said not run, so the night didn\'t pass whole (S473; the ruling on its round 3).',
          () {
            expect(
              [steps.notWhole, steps.passedWhole],
              [
                [(file: 'test/units/c_test.dart', failing: false)],
                false,
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a checkout whose server test test/notes/a_test.dart flakes in its batch, failing, then passing alone, '
    'and whose units file test/units/c_test.dart\'s dart test exits 70 before running any test, under the real units.sh,',
    () {
      late ({String checkout, String bin}) checkout;

      setUpAll(() async {
        checkout = await _checkout(
          files: ['test/notes/a_test.dart', 'test/units/c_test.dart'],
          dart: _dart('''
      *test/units/c_test.dart*)
        echo 'Unhandled exception: the test runner failed to start' >&2
        exit 70 ;;
      *.dart_tool/test_batches/*)
        echo '+0 -1: .dart_tool/test_batches/batch_000_test.dart: test/notes/a_test.dart a note [E]'
        exit 1 ;;
      *test/notes/a_test.dart*)
        passed "\$@"
        exit 0 ;;
'''),
        );
      });

      test(
        'when its nightly\'s check runs, '
        'then test/units/c_test.dart is said not run, so the night didn\'t pass whole, though test/notes/a_test.dart passed alone (S473; the ruling on its round 3).',
        () async {
          final steps = await _night(checkout);

          expect(
            [
              [for (final rerun in steps.reruns) rerun.passed],
              steps.notWhole,
              steps.passedWhole,
            ],
            [
              [true],
              [(file: 'test/units/c_test.dart', failing: false)],
              false,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a checkout whose server test test/grok/reader_test.dart and units setup install Cursor\'s SDK with the real grok_sdk.sh, npm failing on its first two calls, as a registry outage, then working, under the real units.sh,',
    () {
      late ({String checkout, String bin}) checkout;
      late String calls;

      setUpAll(() async {
        checkout = await _checkout(
          files: ['test/grok/reader_test.dart', 'test/units/c_test.dart'],
          dart: _dart('''
      *.dart_tool/test_batches/*)
        if ! tool/grok_sdk.sh; then
          echo '+0 -1: .dart_tool/test_batches/batch_000_test.dart: test/grok/reader_test.dart the SDK reader [E]'
          exit 1
        fi
        exit 0 ;;
      *test/grok/reader_test.dart*)
        tool/grok_sdk.sh || exit 1
        passed "\$@"
        exit 0 ;;
      *test/units/c_test.dart*)
        echo 'the units test started'
        passed "\$@"
        exit 0 ;;
'''),
          grok: true,
        );
        calls = '${checkout.bin}/npm-calls';
        writeExecutable('${checkout.bin}/npm', r'''#!/bin/bash
printf '%s\n' 'npm ci' >> "$ATLAS_NPM_CALLS"
if [ "$(wc -l < "$ATLAS_NPM_CALLS")" -le 2 ]; then
  echo 'npm error code EAI_AGAIN' >&2
  exit 1
fi
mkdir -p node_modules
''');
      });

      group(
        'when its nightly\'s check runs, the registry back before the rerun,',
        () {
          late LandStepsRan steps;
          late String log;

          setUpAll(() async {
            final ran = await _nightWith(checkout, {'ATLAS_NPM_CALLS': calls});
            steps = ran.steps;
            log = ran.log;
          });

          test(
            'then the units\' setup stopped before any units test ran, and test/grok/reader_test.dart passed alone (S473).',
            () {
              expect(
                [
                  'npm error code EAI_AGAIN'.allMatches(log).length,
                  log.contains('the units test started'),
                  [for (final rerun in steps.reruns) rerun.passed],
                ],
                [
                  2,
                  false,
                  [true],
                ],
                reason: log,
              );
            },
          );

          test(
            'then test/units/c_test.dart is said not run, so the night didn\'t pass whole (S473; the ruling on its round 3).',
            () {
              expect(
                [steps.notWhole, steps.passedWhole],
                [
                  [(file: 'test/units/c_test.dart', failing: false)],
                  false,
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a checkout whose server tests test/notes/a_test.dart and test/notes/b_test.dart pass in their batch, '
    'and whose units test test/units/c_test.dart passes, writing a report of a job of its own where the report it\'s given goes, as ci_jobs_test runs tool/ci/app.sh, under the real units.sh,',
    () {
      late ({String checkout, String bin}) checkout;

      setUpAll(() async {
        checkout = await _checkout(
          files: [
            'test/notes/a_test.dart',
            'test/notes/b_test.dart',
            'test/units/c_test.dart',
          ],
          dart: _dart('''
      *test/units/c_test.dart*)
        $_writesOverItsReport
        passed "\$@"
        exit 0 ;;
      *.dart_tool/test_batches/*)
        batched "\$@" -- test/notes/a_test.dart:success test/notes/b_test.dart:success
        exit 0 ;;
'''),
        );
      });

      test(
        'when its nightly\'s check runs, '
        'then it counts each of the three whole, the batch\'s two among them, so the night passed whole (L486).',
        () async {
          final steps = await _night(checkout);

          expect(
            [steps.whole, steps.notWhole, steps.passedWhole],
            [(passed: 3, listed: 3), isEmpty, true],
          );
        },
      );
    },
  );

  group(
    'Given a checkout whose server test test/notes/a_test.dart fails in its batch, then passes alone, and test/notes/b_test.dart passes in that batch, '
    'and whose units test test/units/c_test.dart passes, writing a report of a job of its own where the report it\'s given goes, as ci_jobs_test runs tool/ci/app.sh, under the real units.sh,',
    () {
      late ({String checkout, String bin}) checkout;

      setUpAll(() async {
        checkout = await _checkout(
          files: [
            'test/notes/a_test.dart',
            'test/notes/b_test.dart',
            'test/units/c_test.dart',
          ],
          dart: _dart('''
      *test/units/c_test.dart*)
        $_writesOverItsReport
        passed "\$@"
        exit 0 ;;
      *.dart_tool/test_batches/*)
        batched "\$@" -- test/notes/a_test.dart:failure test/notes/b_test.dart:success
        echo '+1 -1: .dart_tool/test_batches/batch_000_test.dart: test/notes/a_test.dart a note [E]'
        exit 1 ;;
      *test/notes/a_test.dart*)
        passed "\$@"
        exit 0 ;;
'''),
        );
      });

      group('when its nightly\'s check runs,', () {
        late LandStepsRan steps;

        setUpAll(() async {
          steps = await _night(checkout);
        });

        test('then test/notes/a_test.dart passed alone, a flake (L486).', () {
          expect(
            [
              for (final rerun in steps.reruns) [rerun.files, rerun.passed],
            ],
            [
              [
                ['test/notes/a_test.dart'],
                true,
              ],
            ],
          );
        });

        test(
          'then it counts each of the three whole, test/notes/b_test.dart in its batch, so the night passed whole (L486).',
          () {
            expect(
              [steps.whole, steps.notWhole, steps.passedWhole],
              [(passed: 3, listed: 3), isEmpty, true],
            );
          },
        );
      });
    },
  );
}

/// What a units test does that runs a job of its own, as ci_jobs_test
/// runs tool/ci/app.sh, which writes its report where RUDDR_TESTS_REPORT
/// says, from its start (mechanics only): over the check's, when that
/// reaches it.
const _writesOverItsReport =
    r'''if [ -n "${RUDDR_TESTS_REPORT:-}" ]; then echo '{"type":"start","time":0}' > "$RUDDR_TESTS_REPORT"; fi''';

/// A checkout holding this repository's nightly.sh, units.sh and fetch.sh,
/// with an empty ruddr_client and a ruddr_server whose test folder holds
/// [files], empty, as paths from it, and [texts], each holding its text,
/// and whose grok_sdk.sh does nothing;
/// with [grok], the real one, over a lock of no package. [units], when
/// given, stands in for units.sh; [dart] for dart, in a bin folder beside
/// it, first on its PATH, where nothing the check puts back reaches
/// (mechanics only).
Future<({String checkout, String bin})> _checkout({
  required List<String> files,
  Map<String, String> texts = const {},
  required String dart,
  String? units,
  bool grok = false,
}) async {
  final checkout = await gitRepository(name: 'atlas');
  // Each by its path, which the units part's paths hold (S466).
  copyExecutable('../tool/ci/nightly.sh', '$checkout/tool/ci/nightly.sh');
  copyExecutable('../tool/ci/units.sh', '$checkout/tool/ci/units.sh');
  copyExecutable('../tool/ci/fetch.sh', '$checkout/tool/ci/fetch.sh');
  if (units != null) writeExecutable('$checkout/tool/ci/units.sh', units);
  await Directory('$checkout/ruddr_client').create();
  for (final file in files) {
    await File('$checkout/ruddr_server/$file').create(recursive: true);
  }
  for (final MapEntry(key: file, value: text) in texts.entries) {
    final at = File('$checkout/ruddr_server/$file');
    await at.create(recursive: true);
    await at.writeAsString(text);
  }
  if (grok) {
    copyExecutable(
      'tool/grok_sdk.sh',
      '$checkout/ruddr_server/tool/grok_sdk.sh',
    );
    final lock = File('$checkout/ruddr_server/grok/package-lock.json');
    await lock.create(recursive: true);
    await lock.writeAsString('{}\n');
  } else {
    writeExecutable(
      '$checkout/ruddr_server/tool/grok_sdk.sh',
      '#!/bin/sh\nexit 0\n',
    );
  }
  final bin = await Directory.systemTemp.createTemp('atlas-bin.');
  addTearDown(() => bin.delete(recursive: true));
  writeExecutable('${bin.path}/dart', dart);
  return (checkout: checkout, bin: bin.path);
}

/// This package's tool/test_batches.dart, compiled once.
late final String _listing;

/// A stand-in dart (mechanics only): `pub` passes; `run`, as test_batches
/// is run, prints one batch, or with `--here`, as the files line lists the
/// files, runs this package's own tool/test_batches.dart, the real one,
/// compiled once, there; `test` runs [cases], a case statement's
/// branches on its words, and exits 71 on any other. `passed` writes each
/// test file of its words into the json report its `--file-reporter`
/// names, as passing whole, its one test done, as dart test writes it.
/// `batched`, given dart test's words, `--`, then a batch's files, each
/// with its one test's result after a colon, as `test/a_test.dart:success`,
/// writes them into that report as a batch's groups, by their paths, as
/// dart test writes tool/test_batches.dart's batch.
String _dart(String cases) =>
    '''#!/bin/bash
batched() {
  local out= id=2 held file
  while [ "\$1" != -- ]; do
    case \$1 in json:*) out=\${1#json:} ;; esac
    shift
  done
  shift
  [ -n "\$out" ] || return 0
  {
    echo '{"protocolVersion":"0.1.2","type":"start","time":0}'
    echo '{"suite":{"id":0,"platform":"vm","path":".dart_tool/test_batches/batch_000_test.dart"},"type":"suite","time":0}'
    echo "{\\"group\\":{\\"id\\":1,\\"suiteID\\":0,\\"parentID\\":null,\\"name\\":\\"\\",\\"testCount\\":\$#},\\"type\\":\\"group\\",\\"time\\":0}"
    for held; do
      file=\${held%:*}
      echo "{\\"group\\":{\\"id\\":\$id,\\"suiteID\\":0,\\"parentID\\":1,\\"name\\":\\"\$file\\",\\"testCount\\":1},\\"type\\":\\"group\\",\\"time\\":0}"
      echo "{\\"test\\":{\\"id\\":\$((id + 1)),\\"name\\":\\"\$file a note\\",\\"suiteID\\":0,\\"groupIDs\\":[1,\$id]},\\"type\\":\\"testStart\\",\\"time\\":0}"
      echo "{\\"testID\\":\$((id + 1)),\\"result\\":\\"\${held##*:}\\",\\"skipped\\":false,\\"hidden\\":false,\\"type\\":\\"testDone\\",\\"time\\":0}"
      id=\$((id + 2))
    done
  } >> "\$out"
}
passed() {
  local out= id=0 arg
  for arg; do
    case \$arg in json:*) out=\${arg#json:} ;; esac
  done
  [ -n "\$out" ] || return 0
  echo '{"protocolVersion":"0.1.2","type":"start","time":0}' >> "\$out"
  for arg; do
    case \$arg in
      *_test.dart)
        {
          echo "{\\"suite\\":{\\"id\\":\$id,\\"platform\\":\\"vm\\",\\"path\\":\\"\$arg\\"},\\"type\\":\\"suite\\",\\"time\\":0}"
          echo "{\\"group\\":{\\"id\\":\$((id + 1)),\\"suiteID\\":\$id,\\"parentID\\":null,\\"name\\":\\"\\",\\"testCount\\":1},\\"type\\":\\"group\\",\\"time\\":0}"
          echo "{\\"test\\":{\\"id\\":\$((id + 2)),\\"name\\":\\"a test\\",\\"suiteID\\":\$id,\\"groupIDs\\":[\$((id + 1))]},\\"type\\":\\"testStart\\",\\"time\\":0}"
          echo "{\\"testID\\":\$((id + 2)),\\"result\\":\\"success\\",\\"skipped\\":false,\\"hidden\\":false,\\"type\\":\\"testDone\\",\\"time\\":0}"
        } >> "\$out"
        id=\$((id + 3)) ;;
    esac
  done
}
case "\$1" in
  pub) exit 0 ;;
  run)
    case "\$*" in
      *--here*)
        shift 2
        exec ${shellWord(Platform.resolvedExecutable)} ${shellWord('--packages=${Directory.current.path}/.dart_tool/package_config.json')} ${shellWord(_listing)} "\$@" ;;
      *) echo .dart_tool/test_batches/batch_000_test.dart ;;
    esac
    exit 0 ;;
  test)
    case "\$*" in
$cases    esac ;;
esac
exit 71
''';

/// What nightly.sh's files line prints in [checkout], its stand-ins in
/// [bin] first on its PATH (mechanics only).
Future<ProcessResult> _listed(String checkout, String bin) => Process.run(
  '/bin/bash',
  ['-c', 'cd ruddr_server && ../tool/ci/nightly.sh --files'],
  workingDirectory: checkout,
  environment: {'PATH': '$bin:${Platform.environment['PATH']}'},
);

/// How [checkout]'s nightly ran, as its check runs it, each failing file
/// again by itself, as its log says (mechanics only).
Future<LandStepsRan> _night(({String checkout, String bin}) checkout) async =>
    (await _nightWith(checkout, const {})).steps;

/// How [checkout]'s nightly ran, its stand-ins first on its PATH, with
/// [environment] added: its steps as its log says them, and its output
/// (mechanics only).
Future<({LandStepsRan steps, String log})> _nightWith(
  ({String checkout, String bin}) checkout,
  Map<String, String> environment,
) async {
  final ran = await Process.run(
    '/bin/bash',
    [
      '-c',
      landStepsScript('qa', [
        (
          part: 'nightly',
          tests: true,
          command: 'tool/ci/nightly.sh',
          rerun: r'tool/ci/nightly.sh "$@"',
          files: 'cd ruddr_server && ../tool/ci/nightly.sh --files',
          changed: const [],
          guard: null,
        ),
      ], alone: true),
    ],
    workingDirectory: checkout.checkout,
    environment: {
      ...scratchGit,
      'PATH': '${checkout.bin}:${Platform.environment['PATH']}',
      'RUDDR_TEST_JOBS': '1',
      ...environment,
    },
  );
  return (
    steps: LandStepsRan.read(ran.stdout as String, 'qa'),
    log: '${ran.stdout}\n${ran.stderr}',
  );
}
