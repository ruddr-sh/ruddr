import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/ci_jobs.dart';
import '../../support/executables.dart';
import '../../team/support/team_support.dart' show gitRepository;

/// A test file of the app's that passes ([appSuite]).
const passes = '// fake: passes';

/// A test file of the app's whose test draws the capture `drawn`, which its
/// run writes where `--dart-define=CAPTURES_DIR=` says, as the app's own
/// do, and passes ([appSuite]).
const drawsACapture = '// fake: draws a capture';

/// A test file of the app's whose test fails its first run, once the file
/// [after], from the app's folder, has started, and passes after it
/// ([appSuite]).
String failsItsFirstRunOnce(String after) =>
    '// fake: fails its first run once $after runs';

/// A test file of the app's whose test runs till it's ended its first run,
/// as flutter test's ends on an INT, exit 0 and its report cut short,
/// noting the INT it took in [AppSuite.took]; it passes after it
/// ([appSuite]).
const runsTillEndedItsFirstRun = "// fake: runs till it's ended its first run";

/// A test file of the app's whose tests run on a Mac alone: a run of it here
/// has none of them, and one of such files alone ends as flutter test's
/// does, with 79 ([appSuite]).
const runsOnAMacAlone = '// fake: runs on a Mac alone';

/// A test file of the app's that doesn't compile, as [compilerSays] says
/// ([appSuite]).
const doesNotCompile = "// fake: doesn't compile";

/// What [appSuite]'s compiler says of a file that [doesNotCompile].
const compilerSays = 'Error: The buoy is out.';

/// The version [appSuite]'s Flutter says it is, unless a test gives another:
/// one tool/ci/app_program.py runs the tests on.
const provenFlutter = '3.44.4';

/// A repository like this one for the app's tests as tool/ci/app.sh runs
/// them (S538; mechanics only): this checkout's app.sh, app_program.py,
/// seconds.py, fetch.sh and page.sh in its tool/ci; its ruddr_client; and
/// its app, ruddr_flutter, holding [tests], each a path from the app's
/// folder to its text, one of [passes], [drawsACapture],
/// [failsItsFirstRunOnce], [runsTillEndedItsFirstRun] and
/// [doesNotCompile], and every other folder app.sh lists, empty. A test's
/// file may hold more lines after its first, such as an import. On
/// [AppSuite.environment]'s PATH, in [AppSuite.bin], a dart whose every call
/// passes and a flutter that stands in for Flutter's [flutter], each call
/// but a test noted in [AppSuite.fetches]: `pub get` passes, and `test`
/// makes the app's assets and has no test to run. Its compiler notes each
/// time it compiles the tests ([AppSuite.compiles]), and its tester runs the
/// files it's given, each as its text says, writing what package:test's
/// expanded reporter writes, its test lines naming their file but in a run
/// of one file, and its json report where `--file-reporter=json:` says.
Future<AppSuite> appSuite(
  Map<String, String> tests, {
  String flutter = provenFlutter,
}) async {
  final repository = await gitRepository(name: 'atlas');
  final fakes = '${Directory(repository).parent.path}/fakes';
  await Directory(fakes).create();
  final checkout = Directory.current.parent.path;
  for (final script in [
    'tool/ci/seconds.py',
    'tool/ci/app.sh',
    'tool/ci/app_program.py',
    'tool/ci/fetch.sh',
    'tool/ci/page.sh',
  ]) {
    copyExecutable('$checkout/$script', '$repository/$script');
  }
  await Directory('$repository/ruddr_client').create();
  final app = '$repository/ruddr_flutter';
  await File(
    '$app/.dart_tool/package_config.json',
  ).create(recursive: true).then((file) => file.writeAsString(_config));
  final listed = ciPartTestsIn(checkout)['app']!;
  for (final path in listed) {
    final inApp = path.substring('ruddr_flutter/'.length);
    if (path.endsWith('/')) {
      await Directory('$app/$inApp').create(recursive: true);
    } else if (!tests.containsKey(inApp)) {
      throw ArgumentError('app.sh lists $inApp: give it a text');
    }
  }
  for (final MapEntry(key: path, value: text) in tests.entries) {
    await File('$app/$path').create(recursive: true);
    await File('$app/$path').writeAsString('$text\n');
  }
  final bin = '${Directory(repository).parent.path}/bin';
  writeExecutable(
    '$bin/dart',
    '#!/bin/sh\necho "\${PWD##*/}: dart \$*" >> "\$FAKES/fetches"\n',
  );
  writeExecutable('$bin/flutter', _flutter);
  writeExecutable('$bin/cache/dart-sdk/bin/dartaotruntime', _compiler);
  writeExecutable(
    '$bin/cache/artifacts/engine/linux-x64/flutter_tester',
    _tester,
  );
  await File('$bin/cache/flutter.version.json').writeAsString(
    jsonEncode({
      'frameworkVersion': flutter,
      for (final said in [
        'channel',
        'repositoryUrl',
        'frameworkRevision',
        'engineRevision',
        'dartSdkVersion',
      ])
        said: said,
    }),
  );
  await File(
    '${Directory(bin).parent.path}/packages/flutter_tools/.dart_tool/package_config.json',
  ).create(recursive: true).then((file) => file.writeAsString(_config));
  return AppSuite._(
    repository,
    fakes,
    bin,
    {'PATH': '$bin:${Platform.environment['PATH']}', 'FAKES': fakes},
    'cd ruddr_flutter && find '
    '${[for (final path in listed) path.substring('ruddr_flutter/'.length).replaceFirst(RegExp(r'/$'), '')].join(' ')} '
    '-name "*_test.dart" | LC_ALL=C sort -u',
  );
}

/// What [appSuite] made.
final class AppSuite {
  AppSuite._(
    this.repository,
    this._fakes,
    this.bin,
    this.environment,
    this.filesLine,
  );

  /// Its folder, the repository's root.
  final String repository;

  final String _fakes;

  /// The folder first on [environment]'s PATH, its stand-ins', where a
  /// test may put another.
  final String bin;

  /// What its checks run with: its stand-ins first on its PATH, and where
  /// they keep what they note.
  final Map<String, String> environment;

  /// A files line that prints the app's test files, as the app part's
  /// lists them, from the app's folder.
  final String filesLine;

  /// The files of each run of its tester, by their paths from the app's
  /// folder, apart by a space, a run a line, as each started.
  List<String> runs() {
    final file = File('$_fakes/runs');
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }

  /// How many times its test files were compiled.
  int compiles() {
    final file = File('$_fakes/compiles');
    return file.existsSync() ? file.readAsLinesSync().length : 0;
  }

  /// Whether each run of its tester, in the order of [runs], kept what
  /// started each callback, for the stacks of what fails.
  List<bool> keptChains() {
    final file = File('$_fakes/chains');
    return [
      if (file.existsSync())
        for (final line in file.readAsLinesSync()) line == 'kept',
    ];
  }

  /// Each call of its dart and flutter but a test, `<folder>: <call>`, by
  /// the name of the folder it ran in, as each was made.
  List<String> fetches() {
    final file = File('$_fakes/fetches');
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }

  /// Whether its test file [file], from the app's folder, has started.
  bool started(String file) =>
      File('$_fakes/${file.replaceAll('/', '_')}.started').existsSync();

  /// Each INT one of its test files took, `INT <file>`, as it took it.
  List<String> took() {
    final file = File('$_fakes/took');
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }
}

const _config = '{"configVersion":2,"packages":[]}\n';

const _flutter = r'''#!/usr/bin/env bash
# flutter, as tool/ci/app.sh and app_program.py run it (S538): `pub get`
# passes, noted in $FAKES/fetches; `test`, given a file with no test, makes
# the assets the app's tests read.
set -u
if [ "${1:-}" != test ]; then
  echo "${PWD##*/}: flutter $*" >> "$FAKES/fetches"
  exit 0
fi
mkdir -p build/unit_test_assets
echo 'No tests ran.'
exit 79
''';

const _compiler = r'''#!/usr/bin/env bash
# Flutter's compiler, as app_program.py starts it (A581): it answers each
# source it's told to compile as compiled, noting the program's, the child
# its tests are in, in $FAKES/compiles, and leaves the folder the tests'
# captures go in, as CAPTURES_DIR defines it, beside what it compiled. One
# that imports a file whose text says it doesn't compile has one error.
set -u
dill=
captures=
while [ $# -gt 0 ]; do
  case $1 in
    --output-dill) dill=$2; shift 2 ;;
    -DCAPTURES_DIR=*) captures=${1#-DCAPTURES_DIR=}; shift ;;
    *) shift ;;
  esac
done
while read -r told source; do
  [ "$told" = compile ] || exit 0
  case $source in */child.dart) echo "$source" >> "$FAKES/compiles" ;; esac
  broken=$(sed -n "s#^import 'file://\\([^']*\\)'.*#\\1#p" "${source#file://}" |
    xargs -r grep -l "^// fake: doesn't compile" | head -n 1)
  if [ -n "$broken" ]; then
    printf 'result key\n%s:1:1: %s\nkey\nkey %s 1\n' \
      "$broken" 'Error: The buoy is out.' "$dill"
    continue
  fi
  echo compiled > "$dill"
  printf '%s' "$captures" > "${dill%/*}/captures"
  printf 'result key\nkey\n+%s\nkey %s 0\n' "$source" "$dill"
done
''';

const _tester = r'''#!/usr/bin/env bash
# Flutter's tester, as app_program.py starts it (S538; A581): it runs the
# files package:test is given in $APP_PROGRAM_RUN, each as its `// fake:`
# line says, noting them, by their paths from the folder it runs in, a run a
# line, in $FAKES/runs.
set -u
program=${!#}
captures=$(cat "${program%/*}/captures")
report=/dev/null
chains=dropped
files=()
mapfile -t given < <(python3 -c 'import json, os
print("\n".join(json.loads(os.environ["APP_PROGRAM_RUN"])))')
for each in "${given[@]}"; do
  case $each in
    --file-reporter=json:*) report=${each#--file-reporter=json:} ;;
    # The app's tests keep them only where they're told to as well (L695).
    --chain-stack-traces) if [ "${RUDDR_TEST_CHAINS-}" = 1 ]; then chains=kept; fi ;;
    -*) ;;
    *) files+=("${each#"$PWD/"}") ;;
  esac
done
echo "${files[*]}" >> "$FAKES/runs"
echo "$chains" >> "$FAKES/chains"
: > "$report"
json() { printf '%s\n' "$1" >> "$report"; }
json '{"protocolVersion":"0.1.1","runnerVersion":null,"pid":'"$$"',"type":"start","time":0}'
passed=0
failed=0
id=0
count() {
  if [ "$failed" = 0 ]; then printf '+%s' "$passed"; else printf '+%s -%s' "$passed" "$failed"; fi
}
named() {
  if [ "${#files[@]}" = 1 ]; then printf 'a test'; else printf '%s: a test' "$1"; fi
}
markOf() { printf '%s/%s' "$FAKES" "$(printf '%s' "$1" | tr / _)"; }
for file in "${files[@]}"; do
  path=$PWD/$file
  mark=$(markOf "$file")
  how=$(sed -n 's#^// fake: ##p' "$file")
  hangs=0
  if [ "$how" = "runs till it's ended its first run" ] && [ ! -e "$mark.ended" ]; then
    : > "$mark.ended"
    hangs=1
    # What it waits on is up, and its trap, before it's said to have
    # started, so an INT sent once it has always finds it able to take it;
    # and holds none of its output, which the job reads to its end.
    sleep 1000 > /dev/null 2>&1 &
    sleeper=$!
    trap 'kill "$sleeper"; echo "INT $file" >> "$FAKES/took"; exit 0' INT
  fi
  : > "$mark.started"
  suite=$id loading=$((id + 1)) group=$((id + 2)) test=$((id + 3))
  id=$((id + 4))
  json '{"suite":{"id":'$suite',"platform":"vm","path":"'"$path"'"},"type":"suite","time":0}'
  json '{"test":{"id":'$loading',"name":"loading '"$path"'","suiteID":'$suite',"groupIDs":[]},"type":"testStart","time":0}'
  if [ "$suite" = 0 ]; then
    json '{"count":'${#files[@]}',"time":0,"type":"allSuites"}'
  fi
  echo "00:00 $(count): loading $path"
  json '{"testID":'$loading',"result":"success","skipped":false,"hidden":true,"type":"testDone","time":0}'
  if [ "$how" = 'runs on a Mac alone' ]; then
    continue
  fi
  json '{"group":{"id":'$group',"suiteID":'$suite',"parentID":null,"name":"","testCount":1},"type":"group","time":0}'
  json '{"test":{"id":'$test',"name":"a test","suiteID":'$suite',"groupIDs":['$group']},"type":"testStart","time":0}'
  echo "00:00 $(count): $(named "$path")"
  if [ "$hangs" = 1 ]; then
    wait "$sleeper"
    exit 0
  fi
  after=${how#fails its first run once }
  after=${after% runs}
  if [ "$after" != "$how" ] && [ ! -e "$mark.failed" ]; then
    : > "$mark.failed"
    until [ -e "$(markOf "$after").started" ]; do sleep 0.1; done
    failed=$((failed + 1))
    echo "00:00 $(count): $(named "$path") [E]"
    json '{"testID":'$test',"error":"failed","stackTrace":"","isFailure":true,"type":"error","time":0}'
    json '{"testID":'$test',"result":"failure","skipped":false,"hidden":false,"type":"testDone","time":0}'
    continue
  fi
  if [ "$how" = 'draws a capture' ] && [ -n "$captures" ]; then
    mkdir -p "$captures"
    echo drawn > "$captures/drawn.png"
  fi
  passed=$((passed + 1))
  json '{"testID":'$test',"result":"success","skipped":false,"hidden":false,"type":"testDone","time":0}'
done
if [ "$passed$failed" = 00 ]; then
  echo 'No tests ran.'
  exit 79
fi
if [ "$failed" = 0 ]; then
  echo "00:00 $(count): All tests passed!"
  exit 0
fi
echo "00:00 $(count): Some tests failed."
exit 1
''';
