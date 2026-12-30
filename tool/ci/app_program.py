"""The app's test files as one program, which each of a job's processes runs
a batch of (A581; tool/ci/app.sh).

    python3 ../tool/ci/app_program.py compile <program> <files> [<define>...]
    python3 ../tool/ci/app_program.py run <program> [--chains]
        [--report <path>] <file>...

Both run from the app's folder, ruddr_flutter, on Linux on x64, once its
packages and those of Flutter's own tool are fetched.

compile: the test files the file <files> lists, a path a line from the app's
folder, as one program in the folder <program>, a new one, each <define> as
--dart-define gives one, and the assets the tests read, in the app's
build/unit_test_assets. Ends with 1 and the compiler's words when they
don't compile, and with 130 on an INT or a TERM.

run: those of the program's files given, one after another in one tester,
each in an engine of its own, its JIT already warm, which ends once the
file's tests have (A720). It says what flutter test says, writes its json
report to <path>, and ends as it does: 0, 79 when it ran no test, else 1. An
INT or a TERM goes on to the tester as an INT, which ends it, and run with
130: it has 3 s to, then a KILL. With --chains, a failure's stack goes on
through each await to what started it, which every test pays for, as each
callback's stack is taken: 5 to 10% of its CPU.

flutter test --experimental-faster-testing runs a batch this way too, and
compiles the whole app for each: a quarter of what the app's jobs took on
GitHub was that, the same app compiled 160 times a land. It has no way to
give one program to several testers, so this writes the two files it
writes, compiles them as it does, by Flutter's own compiler, and starts
Flutter's own tester as it does (flutter_tools' lib/src/test/runner.dart,
runTestsBySpawningLightweightEngines), but that Flutter's keeps each file's
engine, with all it holds, until the tester ends. None of that is Flutter's
to keep as it is, so this runs on the versions it was proven on alone
(_flutters), and stops at any other: compare that function there first, then
prove it by the app's whole suite under both.
"""
import json
import os
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import tempfile
from urllib.parse import urljoin

# Each Flutter this was proven on, and what its compiler calls the flag that
# keeps where each widget was made, which Flutter's tests are compiled with.
_flutters = {
    '3.44.4': '--track-widget-creation',
    '3.50.4': '--track-creation-locations',
}

# Runs on the tester's first isolate: package:test, whose files each load in
# an engine the program's own isolate spawns.
_root = r'''
import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:ffi/ffi.dart';
import 'package:stream_channel/isolate_channel.dart';
import 'package:test_core/src/executable.dart' as test;
import 'package:test_core/src/platform.dart';

@Native<Handle Function(Pointer<Utf8>)>(symbol: 'LoadLibraryFromKernel')
external Object _loadLibraryFromKernel(Pointer<Utf8> path);

@Native<Handle Function(Pointer<Utf8>, Pointer<Utf8>)>(
  symbol: 'LookupEntryPoint',
)
external Object _lookupEntryPoint(Pointer<Utf8> library, Pointer<Utf8> name);

@pragma('vm:entry-point')
void main() async {
  // An engine spawned for a test file starts here too, its route the file.
  if (PlatformDispatcher.instance.defaultRouteName != '/') {
    (_lookupEntryPoint(
          @library@.toNativeUtf8(),
          'testMain'.toNativeUtf8(),
        )
        as void Function())();
    return;
  }
  final ready = ReceivePort();
  await Isolate.spawn(
    _loadLibraryFromKernel(@program@.toNativeUtf8())
        as void Function(SendPort),
    ready.sendPort,
  );
  final engines = await ready.first as SendPort;
  registerPlatformPlugin([Runtime.vm], () => _Engines(engines));
  await test.main([
    ...(jsonDecode(Platform.environment['APP_PROGRAM_RUN']!) as List).cast(),
  ]);
  // package:test's word on the run.
  exit(exitCode);
}

/// Loads each test file in an engine of its own.
class _Engines extends PlatformPlugin {
  _Engines(this._spawns);

  final SendPort _spawns;

  @override
  Future<RunnerSuite> load(
    String path,
    SuitePlatform platform,
    SuiteConfiguration suiteConfig,
    Object message,
  ) async {
    final port = ReceivePort();
    final channel = IsolateChannel<dynamic>.connectReceive(port);
    _spawns.send([path, port.sendPort]);
    final controller = deserializeSuite(
      path,
      platform,
      suiteConfig,
      const PluginEnvironment(),
      channel,
      message,
    );
    final suite = await controller.suite;
    // package:test closes a suite once its tests have ended, and only leaves
    // its channel, which tells the file's engine nothing: the engine would
    // stay, with all it holds, and each file after it run slower (A720).
    return RunnerSuite(
      const PluginEnvironment(),
      suiteConfig,
      suite.group,
      platform,
      path: path,
      onClose: () {
        channel.sink.close();
        IsolateNameServer.lookupPortByName('end $path')?.send(null);
      },
    );
  }

  @override
  Future<void> close() async => _spawns.send(null);
}
'''

# The program: every test file, and the isolate that spawns an engine for
# the one it's told.
_child = r'''
import 'dart:ffi';
import 'dart:isolate';
import 'dart:ui';

import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_channel/isolate_channel.dart';
import 'package:test_api/backend.dart';

@imports@

final _tests = <String, Function>{
@tests@
};

/// Lets an engine's own isolate end itself, which Isolate.exit refuses it
/// otherwise.
@Native<Void Function()>(symbol: 'ForceShutdownIsolate')
external void _mayExit();

@Native<Void Function(Pointer<Utf8>, Pointer<Utf8>)>(symbol: 'Spawn')
external void _spawn(Pointer<Utf8> entrypoint, Pointer<Utf8> route);

@pragma('vm:entry-point')
void main([dynamic root]) {
  if (root is! SendPort) return;
  final spawns = ReceivePort();
  spawns.listen((file) {
    if (file case [final String path, final SendPort port]) {
      IsolateNameServer.registerPortWithName(port, path);
      _spawn('main'.toNativeUtf8(), path.toNativeUtf8());
    } else {
      spawns.close();
    }
  });
  root.send(spawns.sendPort);
}

/// Runs on a spawned engine: the tests of the file its route names, until
/// the root says they've ended, which ends the engine.
@pragma('vm:entry-point')
void testMain() {
  final path = PlatformDispatcher.instance.defaultRouteName;
  goldenFileComparator = LocalFileComparator(Uri.file(path));
  autoUpdateGoldenFiles = false;
  final end = ReceivePort();
  IsolateNameServer.registerPortWithName(end.sendPort, 'end $path');
  end.listen((_) {
    IsolateNameServer.removePortNameMapping('end $path');
    IsolateNameServer.removePortNameMapping(path);
    end.close();
    _mayExit();
    Isolate.exit();
  });
  IsolateChannel<dynamic>.connectSend(
    IsolateNameServer.lookupPortByName(path)!,
  ).pipe(RemoteListener.start(() => _tests[path]!));
}
'''


def _flutter():
    """Flutter's folder, of the flutter on the PATH, and what it compiles
    tests with beyond the defines it's given: its flag, and its own version
    as defines."""
    found = shutil.which('flutter')
    if not found:
        sys.exit('app_program.py: no flutter on the PATH')
    root = pathlib.Path(found).resolve().parent.parent
    try:
        said = json.loads((root / 'bin/cache/flutter.version.json').read_text())
        version = said['frameworkVersion']
        defines = {
            'VERSION': version,
            'CHANNEL': said['channel'],
            'GIT_URL': said['repositoryUrl'],
            'FRAMEWORK_REVISION': said['frameworkRevision'][:10],
            'ENGINE_REVISION': said['engineRevision'][:10],
            'DART_VERSION': said['dartSdkVersion'],
        }
    except (OSError, ValueError, KeyError):
        sys.exit(f'app_program.py: {root} is no Flutter that says its version')
    if version not in _flutters:
        sys.exit(
            f'app_program.py: it runs the tests on Flutter '
            f'{" and ".join(_flutters)}, and this is {version}: its own '
            f'words say what to compare and prove first'
        )
    return root, [
        _flutters[version],
        *(f'-DFLUTTER_{name}={value}' for name, value in defines.items()),
    ]


def _dart(text):
    """[text] as a Dart string."""
    return "'" + re.sub(r"([\\'$])", r'\\\1', text) + "'"


def _packages(app, flutter, program):
    """Writes the packages the program is compiled with: the app's, then
    those of Flutter's own tool that the app hasn't, as flutter test takes
    package:test's runner from them; each root by its whole path."""
    merged = None
    for folder in (app, flutter / 'packages/flutter_tools'):
        path = folder / '.dart_tool/package_config.json'
        config = json.loads(path.read_text())
        for package in config['packages']:
            root = package['rootUri']
            if ':' not in root:
                package['rootUri'] = urljoin(path.as_uri(), root.rstrip('/') + '/')
        if merged is None:
            merged = config
        else:
            held = {package['name'] for package in merged['packages']}
            merged['packages'] += [
                package
                for package in config['packages']
                if package['name'] not in held
            ]
    path = program / 'package_config.json'
    path.write_text(json.dumps(merged))
    return path


def _config_of(file, app):
    """The flutter_test_config.dart nearest over [file], as flutter test
    finds a test's; none when no folder up to the app's has one."""
    for folder in file.parents:
        config = folder / 'flutter_test_config.dart'
        if config.is_file():
            return config
        if folder == app:
            return None
    return None


def _write_sources(app, program, files):
    imports, tests, configs = [], [], {}
    for at, file in enumerate(files):
        path = app / file
        imports.append(f'import {_dart(path.as_uri())} as t{at};')
        config = _config_of(path, app)
        main = f't{at}.main'
        if config:
            if config not in configs:
                configs[config] = f'config{len(configs)}'
                imports.append(
                    f'import {_dart(config.as_uri())} as {configs[config]};'
                )
            main = f'() => {configs[config]}.testExecutable(t{at}.main)'
        tests.append(f'  {_dart(str(path))}: {main},')
    child = program / 'child.dart'
    child.write_text(
        _child.replace('@imports@', '\n'.join(imports)).replace(
            '@tests@', '\n'.join(tests)
        )
    )
    root = program / 'root.dart'
    root.write_text(
        _root.replace('@library@', _dart(child.as_uri())).replace(
            '@program@', _dart(str(program / 'child.dill'))
        )
    )
    return child, root


class _Compiling:
    """Flutter's compiler on [source], as flutter test starts it."""

    def __init__(self, app, flutter, flags, packages, source, defines):
        sdk = flutter / 'bin/cache/dart-sdk/bin'
        self.source = source
        self.dill = source.with_suffix('.dill')
        self.process = subprocess.Popen(
            [
                sdk / 'dartaotruntime',
                sdk / 'snapshots/frontend_server_aot.dart.snapshot',
                '--sdk-root',
                f'{flutter}/bin/cache/artifacts/engine/common/flutter_patched_sdk/',
                '--incremental',
                '--no-print-incremental-dependencies',
                '--target=flutter',
                '--experimental-emit-debug-metadata',
                *(f'-D{define}' for define in defines),
                '--output-dill',
                self.dill,
                '--packages',
                packages,
                '-Ddart.vm.profile=false',
                '-Ddart.vm.product=false',
                '--enable-asserts',
                *flags,
                '--verbosity=error',
            ],
            cwd=app,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            text=True,
        )
        self._say(f'compile {source.as_uri()}')

    def _say(self, line):
        try:
            self.process.stdin.write(f'{line}\n')
            self.process.stdin.flush()
        except BrokenPipeError:
            pass

    def end(self):
        """Whether it compiled, once it has: it answers `result <key>`, what
        it has to say, `<key>`, the files it read, then `<key> <dill>
        <errors>`, or `<key>` alone when it broke."""
        key, said, errors, sources = None, [], None, False
        for line in self.process.stdout:
            line = line.rstrip('\n')
            if key is None:
                if line.startswith('result '):
                    key = line[len('result '):]
            elif line == key and not sources:
                sources = True
            elif line == key or line.startswith(f'{key} '):
                errors = line.removeprefix(key).split()[-1:]
                break
            elif not sources:
                said.append(line)
        self._say('quit')
        ended = self.process.wait()
        if errors == ['0'] and self.dill.is_file():
            return True
        if said:
            print('\n'.join(said), file=sys.stderr)
        else:
            print(
                f"app_program.py: Flutter's compiler ended with {ended} on "
                f'{self.source.name}',
                file=sys.stderr,
            )
        return False


# A test file that runs on no machine's Dart VM, so flutter test starts and
# compiles nothing for it.
_no_test = '''
@TestOn('browser')
library;

import 'package:test_api/scaffolding.dart';

void main() {}
'''


def _build_assets(app, program):
    """Starts Flutter's build of the app's assets for tests, which flutter
    test makes before any test: here before one file it has none to run of.
    The pubspec beside it is where Flutter stops looking up its folders for
    a flutter_test_config.dart, which one above, as in /tmp, would give
    it."""
    empty = program / 'assets/no_test.dart'
    empty.parent.mkdir()
    empty.write_text(_no_test)
    (empty.parent / 'pubspec.yaml').touch()
    return subprocess.Popen(
        ['flutter', 'test', '--no-pub', empty],
        cwd=app,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )


def compile_program(program, listed, defines):
    app = pathlib.Path.cwd()
    flutter, flags = _flutter()
    program = pathlib.Path(program).absolute()
    program.mkdir(parents=True)
    files = pathlib.Path(listed).read_text().split()
    packages = _packages(app, flutter, program)
    sources = _write_sources(app, program, files)
    (program / 'fonts.conf').write_text(
        f'<fontconfig><dir>{flutter}/bin/cache/artifacts/material_fonts</dir>'
        '<cachedir>/var/cache/fontconfig</cachedir></fontconfig>\n'
    )
    assets = _build_assets(app, program)
    compiling = [
        _Compiling(app, flutter, flags, packages, source, defines)
        for source in sources
    ]

    def stop(_signal, _frame):
        for process in (assets, *(each.process for each in compiling)):
            if process.poll() is None:
                process.kill()
        os._exit(130)

    for each in (signal.SIGINT, signal.SIGTERM):
        signal.signal(each, stop)
    compiled = [each.end() for each in compiling]
    said, _ = assets.communicate()
    if assets.returncode not in (0, 79):
        sys.exit(f"app_program.py: the app's assets weren't built:\n{said}")
    if not all(compiled):
        sys.exit(1)


def run(program, arguments):
    app = pathlib.Path.cwd()
    flutter, _ = _flutter()
    program = pathlib.Path(program).absolute()
    test = ['--no-color', '--concurrency=1']
    chains = {}
    while arguments[0].startswith('--'):
        flag = arguments.pop(0)
        if flag == '--chains':
            test.append('--chain-stack-traces')
            # The app's tests drop them unless it says so (MotionBinding).
            chains = {'RUDDR_TEST_CHAINS': '1'}
        elif flag == '--report':
            test.append(f'--file-reporter=json:{arguments.pop(0)}')
        else:
            sys.exit(f'app_program.py: no flag {flag}')
    test += ['--', *(str(app / file) for file in arguments)]
    assets = app / 'build/unit_test_assets'
    tester = subprocess.Popen(
        [
            flutter / 'bin/cache/artifacts/engine/linux-x64/flutter_tester',
            '--disable-vm-service',
            '--enable-checked-mode',
            '--verify-entry-points',
            '--enable-software-rendering',
            '--skia-deterministic-rendering',
            '--non-interactive',
            '--use-test-fonts',
            '--disable-asset-fonts',
            f'--packages={app}/.dart_tool/package_config.json',
            f'--flutter-assets-dir={assets}',
            program / 'root.dill',
        ],
        env={
            **os.environ,
            **chains,
            'FLUTTER_TEST': 'true',
            # The flutter command gives its own to all it starts, and a test
            # finds Flutter's fonts by it.
            'FLUTTER_ROOT': str(flutter),
            'FONTCONFIG_FILE': str(program / 'fonts.conf'),
            'APP_NAME': 'ruddr_flutter',
            'UNIT_TEST_ASSETS': str(assets),
            'APP_PROGRAM_RUN': json.dumps(test),
        },
        stdin=subprocess.DEVNULL,
        stderr=subprocess.STDOUT,
        # A stop sent to the job's group comes to it from here alone, once:
        # a second would end package:test before it closes its report.
        process_group=0,
    )
    stopped = []

    def stop(_signal, _frame):
        stopped.append(True)
        tester.send_signal(signal.SIGINT)
        signal.alarm(3)

    signal.signal(signal.SIGALRM, lambda *_: tester.kill())
    for each in (signal.SIGINT, signal.SIGTERM):
        signal.signal(each, stop)
    ended = tester.wait()
    if stopped:
        sys.exit(130)
    # A tester a signal ended, as one out of memory, failed.
    sys.exit(ended if ended >= 0 else 128 - ended)


if __name__ == '__main__':
    command, folder, *rest = sys.argv[1:]
    if command == 'compile':
        compile_program(folder, rest[0], rest[1:])
    elif command == 'run':
        run(folder, rest)
    else:
        sys.exit(f'app_program.py: no command {command}')
