import 'dart:io';

import 'package:ruddr_server/src/units/job_flakes.dart';

import '../../chats/support/chat_world.dart' show scratchGit;
import '../../projects/support/folders.dart' show scratchFolder;
import '../../support/executables.dart';
import '../../support/kernel_programs.dart';
import '../../team/support/team_support.dart' show gitInit;
import 'app_suite.dart' show AppSuite;

/// A test file whose test `counts` passes.
const testPasses = '''
import 'package:test/test.dart';

void main() {
  test('counts', () {});
}
''';

/// A test file whose test `counts` fails each time it runs, saying [why].
String testFails(String why) =>
    '''
import 'package:test/test.dart';

void main() {
  test('counts', () => fail('$why'));
}
''';

/// A test file whose test `counts` fails its first run, saying [why], and
/// passes after it, as [mark] says once it ran: a path of no file yet, out
/// of its checkout, which a job puts back between its runs.
String testFailsOnce(String why, {required String mark}) =>
    '''
import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('counts', () {
    final mark = File('$mark');
    if (mark.existsSync()) return;
    mark.createSync();
    fail('$why');
  });
}
''';

/// What a job's run of a part's tests did (S619; mechanics only): its
/// [exit], what it printed, its [log], the flakes it kept and its first
/// run's output beside them, none for none, and its [summary] on GitHub.
typedef JobRan = ({
  int exit,
  String log,
  List<JobFlake>? flakes,
  String? firstRun,
  String summary,
});

/// The folder of this package's tools that a job's scripts run, compiled
/// ([compileJobTools]).
late final String _tools;

/// Compiles this package's tools that a job's scripts run, once, for a test
/// file's setUpAll: each job runs three of them or more, and a run from its
/// source compiles it first, test_batches.dart's analyzer whole (L548).
Future<void> compileJobTools() async => _tools = await kernelTools([
  'tool/ci_tests.dart',
  'tool/ci_touched.dart',
  'tool/test_batches.dart',
]);

/// A pull request's checkout as a job on GitHub has it (S619; mechanics
/// only): this repository's scripts of tool/ci and the tools they run of
/// ruddr_server's, a commit of [make]'s tests, then the pull request's. On
/// its PATH, a `dart` whose `pub` passes, which runs the tools with this
/// package's packages, as [compileJobTools] compiled them, and whose `test`
/// runs the files it's given from
/// this package's folder, for its packages, each call's noted
/// ([testCalls]).
final class JobCheckout {
  JobCheckout._(this.folder, this._aside);

  /// Its folder, the repository's root.
  final String folder;

  /// Where what it notes goes, out of it.
  final String _aside;

  /// Makes it, its packages' test files [tests], each a path from the
  /// repository's root to its text, and the pull request's files
  /// [changes], over them.
  static Future<JobCheckout> make({
    required Map<String, String> tests,
    required Map<String, String> changes,
  }) async {
    final folder = await scratchFolder('atlas');
    final aside = await scratchFolder('aside');
    final checkout = JobCheckout._(folder, aside);
    for (final package in ['ruddr_client', 'ruddr_server', 'ruddr_flutter']) {
      await Directory('$folder/$package').create();
    }
    await checkout._takesTools();
    await File(
      '$folder/ruddr_server/dart_test.yaml',
    ).writeAsString('tags:\n  here: {}\n');
    writeExecutable('$aside/bin/dart', _dart);
    await gitInit(folder);
    await checkout._commit(tests, 'main');
    await checkout._commit(changes, 'the pull request');
    return checkout;
  }

  /// The app's test suite [suite] as a job's checkout: its repository
  /// takes the scripts and the tools, and the pull request's files
  /// [changes], the `dart` on its PATH this one's.
  static Future<JobCheckout> ofApp(
    AppSuite suite, {
    required Map<String, String> changes,
  }) async {
    final aside = await scratchFolder('aside');
    final checkout = JobCheckout._(suite.repository, aside);
    await checkout._takesTools();
    writeExecutable('$aside/bin/dart', _dart);
    await checkout._commit(const {}, 'main');
    await checkout._commit(changes, 'the pull request');
    return checkout;
  }

  /// Puts this repository's scripts of tool/ci in it, and the tools of
  /// ruddr_server's they run.
  Future<void> _takesTools() async {
    // Its scripts' paths below lead through this folder.
    await Directory('$folder/ruddr_server').create(recursive: true);
    // Each path is written out, so that `ci_parts.dart reads` finds it and
    // the units' part runs these tests once it changes.
    for (final script in [
      '../tool/ci/tests.sh',
      '../tool/ci/app.sh',
      '../tool/ci/app_program.py',
      '../tool/ci/client.sh',
      '../tool/ci/dart_tests.sh',
      '../tool/ci/server.sh',
      '../tool/ci/hc.sh',
      '../tool/ci/units.sh',
      '../tool/ci/seconds.py',
      '../tool/ci/fetch.sh',
      '../tool/ci/flakes.sh',
    ]) {
      copyExecutable(script, '$folder/ruddr_server/$script');
    }
    for (final file in [
      '../tool/ci/parts.txt',
      '../ruddr_server/tool/ci_tests.dart',
      '../ruddr_server/tool/ci_touched.dart',
      '../ruddr_server/tool/test_batches.dart',
    ]) {
      final copy = File('$folder/ruddr_server/$file');
      await copy.parent.create(recursive: true);
      await File(file).copy(copy.path);
    }
    // Cursor's SDK stays where it is: these tests read none of Grok's.
    await File(
      '$folder/ruddr_server/tool/grok_sdk.dart',
    ).writeAsString('void main() {}\n');
  }

  /// Runs job [shard] of [total] of [part]'s tests, tool/ci/tests.sh, as
  /// GitHub runs it on the pull request, with [environment]'s over it.
  Future<JobRan> run(
    String part, {
    required int shard,
    required int total,
    Map<String, String> environment = const {},
  }) async {
    final flakes = '$_aside/flakes';
    final summary = '$_aside/summary.md';
    final ran = await Process.run(
      '$folder/tool/ci/tests.sh',
      [part, '$shard', '$total'],
      workingDirectory: folder,
      environment: {
        ...scratchGit,
        ...environment,
        'PATH':
            '$_aside/bin:${environment['PATH'] ?? Platform.environment['PATH']}',
        'REAL_DART': Platform.resolvedExecutable,
        'PACKAGES': '${Directory.current.path}/.dart_tool/package_config.json',
        'TOOLS': _tools,
        'SERVER': Directory.current.path,
        'TEST_CALLS': '$_aside/calls',
        'RUDDR_TEST_JOBS': '1',
        'GITHUB_ACTIONS': 'true',
        'GITHUB_EVENT_NAME': 'pull_request',
        'GITHUB_STEP_SUMMARY': summary,
        'FLAKES_DIR': flakes,
      },
    );
    String? read(String path) {
      final file = File(path);
      return file.existsSync() ? file.readAsStringSync() : null;
    }

    return (
      exit: ran.exitCode,
      log: '${ran.stdout}${ran.stderr}',
      flakes: switch (read('$flakes/$jobFlakesFile')) {
        final text? => jobFlakesIn(text),
        null => null,
      },
      firstRun: read('$flakes/$jobFirstRunFile'),
      summary: read(summary) ?? '',
    );
  }

  /// Runs [runs] of [part]'s tests as one machine of a hunt or a try does,
  /// by tool/ci/flakes.sh, its reports in [machine]'s folder of the one it
  /// returns (S675).
  Future<Directory> machineRuns(
    String part,
    String machine,
    List<String> runs,
  ) async {
    final reports = Directory('$_aside/reports');
    final ran = await Process.run(
      '$folder/tool/ci/flakes.sh',
      [part, '${reports.path}/$machine', ...runs],
      workingDirectory: folder,
      environment: {
        'PATH': '$_aside/bin:${Platform.environment['PATH']}',
        'REAL_DART': Platform.resolvedExecutable,
        'PACKAGES': '${Directory.current.path}/.dart_tool/package_config.json',
        'TOOLS': _tools,
        'SERVER': Directory.current.path,
        'TEST_CALLS': '$_aside/calls',
        'RUDDR_TEST_JOBS': '1',
      },
    );
    if (ran.exitCode != 0) throw StateError('${ran.stdout}${ran.stderr}');
    return reports;
  }

  /// The test files each call of its `dart test` was given, or folders, by
  /// their paths from its package's folder, a call a list, in their order.
  List<List<String>> get testCalls => [
    for (final line in File('$_aside/calls').readAsLinesSync())
      line.trim().split(' '),
  ];

  Future<void> _commit(Map<String, String> files, String message) async {
    for (final MapEntry(key: path, value: text) in files.entries) {
      await File('$folder/$path').create(recursive: true);
      await File('$folder/$path').writeAsString(text);
    }
    await _git(['add', '-A']);
    await _git(['commit', '-q', '--allow-empty', '-m', message]);
  }

  Future<void> _git(List<String> args) async {
    final done = await Process.run('git', [
      '-C',
      folder,
      '-c',
      'user.name=Test',
      '-c',
      'user.email=test@example.com',
      ...args,
    ], environment: scratchGit);
    if (done.exitCode != 0) throw StateError('git $args: ${done.stderr}');
  }
}

const _dart = r'''#!/usr/bin/env bash
set -euo pipefail
# Tests started with no switch (S754; tool/ci/server.sh) fail.
[[ $1 != test ]] || { echo "dart test, with no switch" >&2; exit 2; }
[[ $1 != --max-polymorphic-checks=1 ]] || shift
case $1 in
  pub) exit 0 ;;
  --packages=* | run)
    shift
    [ "$1" != .dart_tool/ci_hooks.dart ] || exit 0
    tool=$TOOLS/$(basename "$1" .dart).dill
    if [ -f "$tool" ]; then
      shift
      set -- "$tool" "$@"
    fi
    exec "$REAL_DART" --packages="$PACKAGES" "$@"
    ;;
  test) shift ;;
  *) exit 2 ;;
esac
args=()
given=()
for arg in "$@"; do
  case $arg in
    /*_test.dart) args+=("$arg"); given+=("${arg#"$PWD/"}") ;;
    test | test/* | .dart_tool/test_batches/*)
      args+=("$PWD/$arg"); given+=("$arg")
      ;;
    *) args+=("$arg") ;;
  esac
done
echo "${given[*]}" >> "$TEST_CALLS"
cd "$SERVER"
exec "$REAL_DART" test "${args[@]}"
''';
