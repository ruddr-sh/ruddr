import 'dart:io';

import 'package:ruddr_server/src/shell_word.dart';
import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart' show scratchGit;
import '../../support/executables.dart';
import '../../support/kernel_programs.dart';
import '../../team/support/team_support.dart' show gitRepository;

// The night's scripts, tool/ci/nightly.sh and tool/ci/github_night.sh, in a
// checkout of a test's own, run as a nightly's check runs them (S473,
// S635; mechanics only).

/// A [checkout] a night runs in, and the folder [bin] of its stand-ins,
/// first on its PATH.
typedef NightCheckout = ({String checkout, String bin});

/// The folder of this package's tools that a night's scripts run, compiled
/// ([compileNightTools]).
late final String _tools;

/// Compiles this package's tools that a night's scripts run, once, for a
/// test file's setUpAll, as the tests that run the CLI compile it (S486).
Future<void> compileNightTools() async => _tools = await kernelTools([
  'tool/test_batches.dart',
  'tool/github_night.dart',
]);

/// A checkout holding this repository's nightly.sh, github_night.sh,
/// units.sh and fetch.sh, with an empty ruddr_client, a ruddr_flutter and a
/// tool of one empty test each, and a ruddr_server whose test folder holds
/// [files], empty, as paths from it, and [texts], each holding its text.
/// [units], when given,
/// stands in for units.sh, and [fetch] for fetch.sh; [dart] for dart, and
/// [flutter] for flutter, in a bin folder beside it, first on its PATH, where
/// nothing the check puts back reaches (mechanics only).
Future<NightCheckout> nightCheckout({
  required List<String> files,
  Map<String, String> texts = const {},
  required String dart,
  String? flutter,
  String? units,
  String? fetch,
}) async {
  final checkout = await gitRepository(name: 'atlas');
  // Each by its path, which the units part's paths hold (S466).
  copyExecutable('../tool/ci/nightly.sh', '$checkout/tool/ci/nightly.sh');
  copyExecutable(
    '../tool/ci/github_night.sh',
    '$checkout/tool/ci/github_night.sh',
  );
  copyExecutable('../tool/ci/units.sh', '$checkout/tool/ci/units.sh');
  copyExecutable('../tool/ci/seconds.py', '$checkout/tool/ci/seconds.py');
  copyExecutable('../tool/ci/fetch.sh', '$checkout/tool/ci/fetch.sh');
  if (units != null) writeExecutable('$checkout/tool/ci/units.sh', units);
  if (fetch != null) writeExecutable('$checkout/tool/ci/fetch.sh', fetch);
  await Directory('$checkout/ruddr_client').create();
  for (final empty in [
    'ruddr_flutter/test/service/app_test.dart',
    'tool/test/tool_test.dart',
  ]) {
    await File('$checkout/$empty').create(recursive: true);
  }
  for (final file in files) {
    await File('$checkout/ruddr_server/$file').create(recursive: true);
  }
  for (final MapEntry(key: file, value: text) in texts.entries) {
    final at = File('$checkout/ruddr_server/$file');
    await at.create(recursive: true);
    await at.writeAsString(text);
  }
  final bin = await Directory.systemTemp.createTemp('atlas-bin.');
  addTearDown(() => bin.delete(recursive: true));
  writeExecutable('${bin.path}/dart', dart);
  if (flutter != null) writeExecutable('${bin.path}/flutter', flutter);
  return (checkout: checkout, bin: bin.path);
}

/// A stand-in dart (mechanics only): `pub` passes; `run`, as test_batches
/// is run, prints one batch, then [leftOut], or with `--here`, as the files
/// line lists the files, or `--tagged`, as nightly.sh finds those tagged
/// suite, runs this package's own tool/test_batches.dart, the real one,
/// compiled once ([compileNightTools]), there, as it runs its
/// tool/github_night.dart; `test` runs [cases], a case statement's
/// branches on its words, and exits 71 on any other. `passed` writes each
/// test file of its words into the json report its `--file-reporter`
/// names, as passing whole, its one test done, as dart test writes it.
/// `batched`, given dart test's words, `--`, then a batch's files, each
/// with its one test's result after a colon, as `test/a_test.dart:success`,
/// writes them into that report as a batch's groups, by their paths, as
/// dart test writes tool/test_batches.dart's batch.
String standInDart(String cases, {List<String> leftOut = const []}) =>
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
# Tests started with no switch (S754; tool/ci/server.sh) fail.
[[ "\$1" != test ]] || { echo "dart test, with no switch" >&2; exit 71; }
[[ "\$1" != --max-polymorphic-checks=1 ]] || shift
case "\$1" in
  pub) exit 0 ;;
  run)
    tool=\$2
    case "\$*" in
      *tool/github_night.dart* | *--here* | *--tagged*)
        shift 2
        exec ${shellWord(Platform.resolvedExecutable)} ${shellWord('--packages=${Directory.current.path}/.dart_tool/package_config.json')} ${shellWord(_tools)}/"\$(basename "\$tool" .dart).dill" "\$@" ;;
      *) printf '%s\\n' .dart_tool/test_batches/batch_000_test.dart ${leftOut.join(' ')} ;;
    esac
    exit 0 ;;
  test)
    case "\$*" in
$cases    esac ;;
esac
exit 71
''';

/// A stand-in flutter (mechanics only): `pub` passes; `test` logs its words in
/// the file [calls], but for its json report's, then runs the test file they
/// end with, whose one test, `the server answers`, passes, or [fails] with
/// the words given, said and reported as flutter test does, which names the
/// file in its report by its whole path.
String standInFlutter({required String calls, String? fails}) {
  final report = [
    '{"protocolVersion":"0.1.1","type":"start","time":0}',
    '{"suite":{"id":0,"platform":"vm","path":"%s"},"type":"suite","time":0}',
    '{"group":{"id":1,"suiteID":0,"parentID":null,"name":"","testCount":1},"type":"group","time":0}',
    '{"test":{"id":2,"name":"the server answers","suiteID":0,"groupIDs":[1]},"type":"testStart","time":0}',
    '{"testID":2,"result":"${fails == null ? 'success' : 'failure'}","skipped":false,"hidden":false,"type":"testDone","time":0}',
  ].join(r'\n');
  final said = fails == null
      ? '00:01 +1: All tests passed!'
      : '00:01 +0 -1: the server answers [E]\n  $fails';
  return '''#!/bin/bash
[ "\$1" != pub ] || exit 0
echo "flutter \$*" | sed -E 's/ --file-reporter [^ ]+//' >> ${shellWord(calls)}
for arg; do
  case \$arg in json:*) out=\${arg#json:} ;; esac
done
printf ${shellWord('$report\n')} "\$PWD/\${!#}" > "\$out"
printf '%s\n' ${shellWord(said)}
exit ${fails == null ? 0 : 1}
''';
}

/// What [script]'s files line prints in [night]'s checkout.
Future<ProcessResult> filesListed(NightCheckout night, String script) =>
    Process.run(
      '/bin/bash',
      ['-c', 'cd ruddr_server && ../$script --files'],
      workingDirectory: night.checkout,
      environment: {'PATH': '${night.bin}:${Platform.environment['PATH']}'},
    );

/// How [night] ran on [script], as a nightly's check runs it, each failing
/// file again by itself, its stand-ins first on its PATH, with
/// [environment] added: its steps as its log says them, and its output.
Future<({LandStepsRan steps, String log})> nightRan(
  NightCheckout night,
  String script, {
  Map<String, String> environment = const {},
}) async {
  final ran = await Process.run(
    '/bin/bash',
    [
      '-c',
      landStepsScript('qa', [
        (
          part: 'nightly',
          tests: true,
          command: script,
          rerun: '$script "\$@"',
          files: 'cd ruddr_server && ../$script --files',
          changed: const [],
          guard: null,
        ),
      ], alone: true),
    ],
    workingDirectory: night.checkout,
    environment: {
      ...scratchGit,
      'PATH': '${night.bin}:${Platform.environment['PATH']}',
      'RUDDR_TEST_JOBS': '1',
      ...environment,
    },
  );
  return (
    steps: LandStepsRan.read(ran.stdout as String, 'qa'),
    log: '${ran.stdout}\n${ran.stderr}',
  );
}
