import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../hc/support/waits.dart';
import '../../support/executables.dart' show writeExecutable;

/// A private package plus a compiler double, in a folder of its own beside
/// which a package it takes from a path can go. The real cache script still
/// hashes, locks, publishes and prunes; the compiler records what it read.
final class BuildProject {
  BuildProject._(this.directory);

  final Directory directory;
  final _running = <Process>[];

  File file(String name) => File('${directory.path}/$name');

  static Future<BuildProject> create() async {
    final root = await Directory.systemTemp.createTemp('cache.');
    final project = BuildProject._(Directory('${root.path}/ruddr_server'));
    for (final path in ['lib/src/generated', 'bin', 'tool', 'tools']) {
      await Directory(
        '${project.directory.path}/$path',
      ).create(recursive: true);
    }
    await File(
      'tool/test_server.sh',
    ).copy(project.file('tool/test_server.sh').path);
    // The repository's build cache, which the script runs (S486), beside
    // the package as it is in the repository.
    await Directory('${root.path}/tool').create();
    await File(
      '../tool/test_build.sh',
    ).copy('${root.path}/tool/test_build.sh');
    await project.file('bin/main.dart').writeAsString('void main() {}\n');
    await project.file('pubspec.yaml').writeAsString('name: fixture\n');
    await project.file('pubspec.lock').writeAsString('packages: {}\n');
    await project._executable('tools/sdk-one', _compiler);
    await project._executable('tools/sdk-two', _compiler);
    await project._executable('tools/flock', _flock);
    await Directory('${project.directory.path}/tools/cut').create();
    await project._executable('tools/cut/mv', _cut);
    await project._executable('tools/cut/rm', _cut);
    return project;
  }

  Future<void> _executable(String path, String content) async {
    writeExecutable(file(path).path, content);
  }

  Future<void> source(String value) =>
      file('lib/src/generated/marker.dart').writeAsString(value);

  /// Has test/fixtures/servers.dart hold bin/main.dart and
  /// test/fixtures/[fixture].dart, as the server's own holds its whole servers,
  /// that fixture importing [part], a file beside it (S821).
  Future<void> servers({required String fixture, required String part}) async {
    await Directory(
      '${directory.path}/test/fixtures',
    ).create(recursive: true);
    await file('test/fixtures/servers.dart').writeAsString(
      "import '../../bin/main.dart' as main_server;\n"
      "import '$fixture.dart' as $fixture;\n\n"
      'const servers = {\n'
      "  'bin/main.dart': main_server.main,\n"
      "  'test/fixtures/$fixture.dart': $fixture.main,\n"
      '};\n',
    );
    await file('test/fixtures/$fixture.dart').writeAsString(
      "import '$part.dart';\n\nvoid main() {}\n",
    );
    await file('test/fixtures/$part.dart').writeAsString('');
  }

  /// Takes the package "package" from the folder beside this one, as the
  /// server takes ruddr_client, its source [value].
  Future<void> pathPackage(String value) async {
    final package = '${directory.parent.path}/package';
    await Directory('$package/lib').create(recursive: true);
    await File('$package/pubspec.yaml').writeAsString('name: package\n');
    await File('$package/lib/marker.dart').writeAsString(value);
    await file('pubspec.lock').writeAsString(_lockTakingPackage);
  }

  /// What its scripts run with: its own tools first on the PATH, [sdk] as
  /// the Dart they build with, and none of what a job of the CI's hands over
  /// to the tests' own builds (S735).
  Map<String, String> environment({String sdk = 'sdk-one'}) => {
    'PATH': '${directory.path}/tools:/usr/bin:/bin',
    'DART_BIN': file('tools/$sdk').path,
    'FIXTURE_ROOT': directory.path,
    'RUDDR_HANDED_OVER': '',
    'RUDDR_BUILDS_LOG': '',
  };

  /// Runs the script as the tests do, with [target] when given, else with
  /// none, as the app's started_server.dart runs it, and with [given] in its
  /// environment.
  Future<ProcessResult> invoke({
    String sdk = 'sdk-one',
    String? target,
    Map<String, String> given = const {},
  }) async {
    final process = await Process.start(
      'sh',
      [file('tool/test_server.sh').path, ?target],
      environment: {
        ...environment(sdk: sdk),
        ...given,
      },
    );
    _running.add(process);
    final out = process.stdout.transform(utf8.decoder).join();
    final err = process.stderr.transform(utf8.decoder).join();
    final exit = await process.exitCode;
    _running.remove(process);
    return ProcessResult(process.pid, exit, await out, await err);
  }

  Future<String> build({
    String sdk = 'sdk-one',
    String? target,
    Map<String, String> given = const {},
  }) async {
    final result = await invoke(sdk: sdk, target: target, given: given);
    if (result.exitCode != 0) throw StateError('${result.stderr}');
    return (result.stdout as String).trim();
  }

  Future<String> run(String executable) async {
    final result = await Process.run(executable, []);
    if (result.exitCode != 0) throw StateError('${result.stderr}');
    return (result.stdout as String).trim();
  }

  /// Which SDK made each build, in their order; none before the first.
  Future<List<String>> builds() async => await file('builds').exists()
      ? await file('builds').readAsLines()
      : const [];

  /// The mark of [executable]'s build, beside its bundle, that every start
  /// renews.
  File _mark(String executable) =>
      File('${File(executable).parent.parent.parent.path}/used');

  /// Dates the last start of [executable]'s build at [time], in its mark.
  Future<void> startedAt(String executable, DateTime time) =>
      _mark(executable).setLastModified(time);

  /// When [executable]'s build was last started, as its mark has it.
  Future<DateTime> lastStartOf(String executable) =>
      _mark(executable).lastModified();

  /// Dates the last start of every build here at [time], as [startedAt] does
  /// one's.
  Future<void> noneStartedSince(DateTime time) async {
    final builds = Directory('${directory.path}/.dart_tool/test_server');
    for (final build in builds.listSync().whereType<Directory>()) {
      final mark = File('${build.path}/used');
      if (mark.existsSync()) await mark.setLastModified(time);
    }
  }

  /// Asks for [target]'s build, already here, and kills that request, and all
  /// it runs, once the prune it does has moved or removed [steps] files or
  /// folders. Whether it was killed: false when its prune took fewer.
  Future<bool> prunedInPart({
    required int steps,
    required String target,
  }) async {
    await file('steps').writeAsString('$steps');
    // A group of its own, so the kill ends the script with what it runs.
    final process = await Process.start(
      'setsid',
      ['--wait', 'sh', file('tool/test_server.sh').path, target],
      environment: {
        ...environment(),
        'PATH': '${directory.path}/tools/cut:${environment()['PATH']}',
      },
    );
    _running.add(process);
    final err = process.stderr.transform(utf8.decoder).join();
    await process.stdout.drain<void>();
    final exit = await process.exitCode;
    _running.remove(process);
    if (exit == -ProcessSignal.sigkill.signalNumber) return true;
    if (exit != 0) throw StateError(await err);
    return false;
  }

  /// The builds here, whole or in part, each by its folder's name up to its
  /// key.
  List<String> folders() => [
    for (final folder in Directory(
      '${directory.path}/.dart_tool/test_server',
    ).listSync().whereType<Directory>())
      folder.path.split('/').last.split('-').first,
  ]..sort();

  /// Has another machine hand over [executable]'s build, which leaves this
  /// one; the variable that names it to the script ([build]'s `given`). While
  /// [gateHandOver] holds, it's still on its way.
  Future<Map<String, String>> handedOver(String executable) async {
    final build = File(executable).parent.parent.parent;
    final name = build.path.split('/').last;
    final away = await build.rename('${directory.path}/handed-over');
    await Directory('${directory.parent.path}/tool/ci').create();
    writeExecutable('${directory.parent.path}/tool/ci/programs.sh', '''
#!/bin/sh
set -eu
if [ -e "\$FIXTURE_ROOT/hold-hand-over" ]; then
  touch "\$FIXTURE_ROOT/at-hand-over"
  while [ -e "\$FIXTURE_ROOT/hold-hand-over" ]; do sleep 0.01; done
fi
[ "\$1 \$2" = 'take $name' ]
cp -R '${away.path}' "\$3"
''');
    return {'RUDDR_HANDED_OVER': name};
  }

  Future<void> gateHandOver() => file('hold-hand-over').writeAsString('hold');

  Future<void> atHandOver() => _waitFor('at-hand-over');

  Future<void> releaseHandOver() async {
    if (await file('hold-hand-over').exists()) {
      await file('hold-hand-over').delete();
    }
  }

  Future<void> gateLock() => file('hold-lock').writeAsString('hold');

  Future<void> atLock() async {
    await _waitFor('at-lock');
  }

  Future<void> _waitFor(String name) async {
    final deadline = DateTime.now().add(hangAfter);
    while (!await file(name).exists()) {
      if (DateTime.now().isAfter(deadline)) {
        throw StateError('The fixture did not reach $name');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<void> releaseLock() async {
    if (await file('hold-lock').exists()) await file('hold-lock').delete();
  }

  /// Holds each compilation from now, or [target]'s alone.
  Future<void> gateCompiler({String? target}) =>
      file('hold-compiler').writeAsString(target ?? 'any');

  Future<void> atCompiler() => _waitFor('at-compiler');

  Future<void> releaseCompiler() async {
    if (await file('hold-compiler').exists()) {
      await file('hold-compiler').delete();
    }
  }

  Future<void> close() async {
    await releaseLock();
    await releaseCompiler();
    await releaseHandOver();
    for (final process in _running.toList()) {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
    }
    await directory.parent.delete(recursive: true);
  }
}

/// The lock of a project taking "package" from the folder beside its own,
/// as `dart pub get` writes it.
const _lockTakingPackage = '''
packages:
  package:
    dependency: "direct main"
    description:
      path: "../package"
      relative: true
    source: path
    version: "0.0.0"
sdks:
  dart: ">=3.12.2 <4.0.0"
''';

const _compiler = r'''#!/usr/bin/python3
import os
import pathlib
import sys
import time

root = pathlib.Path(os.environ['FIXTURE_ROOT'])
sdk = pathlib.Path(sys.argv[0]).name
if sys.argv[1:] == ['--version']:
    print('Dart SDK version: ' + sdk)
    sys.exit(0)

target = sys.argv[sys.argv.index('--target') + 1]
output = pathlib.Path(sys.argv[sys.argv.index('--output') + 1])
executable = output / 'bundle' / 'bin' / pathlib.Path(target).stem
executable.parent.mkdir(parents=True, exist_ok=True)
with (root / 'builds').open('a') as builds:
    builds.write(sdk + '\n')

if (root / ('fail-' + executable.name)).exists():
    sys.exit(1)

if (root / 'fail').exists():
    (root / 'fail').unlink()
    executable.write_text('incomplete')
    sys.exit(1)

hold = root / 'hold-compiler'
if hold.exists() and hold.read_text() in ('any', target):
    (root / 'at-compiler').touch()
    while hold.exists():
        time.sleep(0.005)

source = (root / 'lib/src/generated/marker.dart').read_text()
package = root.parent / 'package' / 'lib' / 'marker.dart'
if package.exists():
    source += '+' + package.read_text()
named = ''
if executable.name == 'servers':
    named = " + '|' + __file__.rsplit('/', 1)[-1]"
# As Dart builds one since 3.14: a program of Dart's own, which runs what stands
# in lib/ by the program's name (A379).
code = output / 'bundle' / 'lib' / ('libdartaot' + executable.name + '.so')
code.parent.mkdir()
code.write_text('print(' + repr(source + '|' + sdk) + named + ')\n')
executable.write_text("""#!/usr/bin/python3
import pathlib
program = pathlib.Path(__file__)
code = program.parent.parent / 'lib' / ('libdartaot' + program.name + '.so')
exec(code.read_text())
""")
executable.chmod(0o755)
''';

// Observe the request at the build lock's boundary (`flock 9`; the prune
// lock is fd 8) without a timing guess, then delegate to the real lock.
// Only this scratch package sees the wrapper.
const _flock = r'''#!/usr/bin/python3
import os
import pathlib
import sys
import time

root = pathlib.Path(os.environ['FIXTURE_ROOT'])
if sys.argv[1:] == ['9'] and (root / 'hold-lock').exists():
    (root / 'at-lock').touch()
    while (root / 'hold-lock').exists():
        time.sleep(0.005)

os.execv('/usr/bin/flock', ['flock'] + sys.argv[1:])
''';

// mv and rm as a prune runs them, a step for each file or folder they move or
// remove, that end the request at the step the test names ([prunedInPart]):
// what a kill at that moment leaves, with no timing guess.
const _cut = r'''#!/usr/bin/python3
import os
import pathlib
import signal
import sys

left = pathlib.Path(os.environ['FIXTURE_ROOT']) / 'steps'


def step():
    steps = int(left.read_text()) - 1
    left.write_text(str(steps))
    if steps == 0:
        os.killpg(0, signal.SIGKILL)


paths = [path for path in sys.argv[1:] if not path.startswith('-')]
if pathlib.Path(sys.argv[0]).name == 'mv':
    old, new = paths
    if os.path.isdir(new):
        new = os.path.join(new, os.path.basename(old))
    os.rename(old, new)
    step()
    sys.exit(0)

for path in paths:
    for folder, _, files in os.walk(path, topdown=False):
        for file in files:
            os.unlink(os.path.join(folder, file))
            step()
        os.rmdir(folder)
        step()
''';
